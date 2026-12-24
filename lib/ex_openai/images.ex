defmodule ExOpenAI.Images do
  @moduledoc """
  OpenAI Images API (`/images`) operations: image generation and editing,
  including streaming (partial images).

  This module implements the two active `/images` operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `create_image/3` | `POST /images/generations` |
  | `stream_image/4` | `POST /images/generations` with SSE partial-image events via callback |
  | `create_image_edit/4` | `POST /images/edits` (multipart `image[]` uploads, JSON file references, or SSE) |

  plus `extract_images/1`, `extract_image_urls/1`, and `extract_image_b64/1`
  helpers, like `ExGrok.Images`. `POST /images/variations` is deprecated and
  intentionally not implemented.

  ## Generating images

      client = ExOpenAI.new("sk-...")

      {:ok, result} =
        ExOpenAI.Images.create_image(client, %{
          "model" => "gpt-image-2.6-flare",
          "prompt" => "A cute baby sea otter",
          "n" => 1,
          "size" => "1024x1024"
        })

      [image] = ExOpenAI.Images.extract_images(result)

  `params` is passed through as a JSON body: `"model"`, `"prompt"`,
  `"size"`, `"quality"`, `"n"`, `"stream"`, `"partial_images"`, and any other
  parameter the endpoint accepts. GPT image models return base64-encoded
  images in `"data"`. Pass `"stream" => true` (and `"partial_images" => n`)
  for `text/event-stream` responses of `image_generation.partial_image` /
  `image_generation.completed` events; those come back as parsed event maps.
  Use `stream_image/4` to deliver each event to a callback as it arrives.

  ## Editing images

  Edits are multipart uploads: pass one source image, or a list of up to 16
  (they are sent as repeated `image[]` parts). Each source is a local file
  `path`, `{:file, path}`, `{filename, contents}`, or
  `{:content, bytes, filename}`:

      {:ok, result} =
        ExOpenAI.Images.create_image_edit(client, [{"cat.png", png}, {"hat.png", png}], %{
          "model" => "gpt-image-2.6-flare",
          "prompt" => "Put the cat from the first image on the sofa"
        })

  Pass a fully transparent PNG `mask:` source to inpaint (the transparent
  areas are edited):

      {:ok, result} =
        ExOpenAI.Images.create_image_edit(
          client,
          {"photo.png", png},
          %{"model" => "gpt-image-2.6-flare", "prompt" => "Replace the sky"},
          mask: {"mask.png", mask_png}
        )

  JSON bodies with file references (`"images"` of `%{"file_id" => ...}` /
  `%{"image_url" => ...}` maps, or a `"previous_request_id"` continuation)
  are sent as `application/json` instead — pass the references as `images`
  (or as plain `params`), never as file sources.

  With `callback: fn event -> ... end` the request forces `"stream" => true`
  and each `image_edit.partial_image` / `image_edit.completed` event is
  delivered to the callback (SSE); it returns `:ok`. Without a callback the
  streamed events are collected and returned as `{:ok, [events]}`.

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes come back as
  `{:ok, body}` — including an unsupported upload (e.g. a missing local file
  raises from `File.read!/1`, like `ExGrok`).
  """

  alias ExOpenAI.{Client, Error, Multipart, Streaming}

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @type image_source ::
          Path.t()
          | {:file, Path.t()}
          | {String.t(), binary()}
          | {:content, binary(), String.t()}

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @generations_path "/images/generations"
  @edits_path "/images/edits"

  @doc """
  Generates images from a text prompt (`POST /images/generations`).

  `params` is passed through as a JSON body: `"model"`, `"prompt"`,
  `"size"`, `"quality"`, `"n"`, `"stream"`, `"partial_images"`, and any other
  parameter the endpoint accepts.

  Returns `{:ok, body}` — the `ImagesResponse` map (`"created"`, a `"data"`
  list of base64-encoded `"b64_json"` images, `"usage"`) — or, when
  `"stream" => true` requests `text/event-stream`, `{:ok, [events]}` of
  parsed `image_generation.partial_image` / `image_generation.completed`
  event maps. Use `stream_image/4` for callback streaming.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, result} =
        ExOpenAI.Images.create_image(client, %{
          "model" => "gpt-image-2.6-flare",
          "prompt" => "A cute baby sea otter"
        })

      ExOpenAI.Images.extract_image_b64(result)
  """
  @spec create_image(client(), map(), keyword()) ::
          {:ok, map()} | {:ok, [map()]} | {:error, term()}
  def create_image(client, params, opts \\ []) do
    client
    |> Req.post(Keyword.merge(request_opts(opts), url: @generations_path, json: params))
    |> handle_image_response()
  end

  @doc """
  Streams image generation, invoking `callback` for each SSE event
  (`POST /images/generations` with `"stream" => true`; a caller-supplied
  `"stream"` value is overridden with `true`, like
  `ExOpenAI.Audio.stream_speech/4`).

  Each event is a map such as
  `%{"type" => "image_generation.partial_image", "b64_json" => ...,
  "partial_image_index" => 0}` or
  `%{"type" => "image_generation.completed", "b64_json" => ...,
  "usage" => ...}`. Returns `:ok` when the stream completes.

  ## Options

  Same per-request options as `create_image/3`.

  ## Examples

      :ok =
        ExOpenAI.Images.stream_image(
          client,
          %{"model" => "gpt-image-2.6-flare", "prompt" => "hi", "partial_images" => 2},
          fn event -> IO.inspect(event["type"]) end
        )
  """
  @spec stream_image(client(), map(), (map() -> any()), keyword()) :: :ok | {:error, term()}
  def stream_image(client, params, callback, opts \\ []) when is_function(callback, 1) do
    params = Map.put(params, "stream", true)

    Streaming.stream(
      client,
      request_opts(opts) ++ [url: @generations_path, json: params],
      callback
    )
  end

  @doc """
  Creates an edited or extended image from one or more source images
  (`POST /images/edits`, multipart).

  `images` is an image source or a list of up to 16 sources; each is one of:

    - `path` — read and upload a local file
    - `{:file, path}` — read and upload a local file
    - `{filename, contents}` — upload in-memory bytes
    - `{:content, bytes, filename}` — upload in-memory bytes

  Uploads are sent as repeated `image[]` multipart parts (the OpenAI
  multipart-array convention). `params` is passed through as multipart
  fields: `"model"`, `"prompt"`, `"size"`, `"quality"`, `"n"`, any other
  parameter the endpoint accepts.

  A transparent PNG `mask:` option uploads a `mask` part (its fully
  transparent areas indicate where `image` should be edited); with multiple
  images the mask applies to the first one.

  JSON bodies with file references — `images` as `%{"file_id" => ...}` /
  `%{"image_url" => ...}` maps, `nil` with the references in `params`, or a
  `"previous_request_id"` continuation — are sent as `application/json`
  instead.

  With `callback: fn event -> ... end` the request forces `"stream" => true`
  and each `image_edit.partial_image` / `image_edit.completed` event is
  delivered to the callback (SSE); it returns `:ok`. Without a callback the
  streamed events are collected and returned as `{:ok, [events]}`. A missing
  local file raises from `File.read!/1`, like `ExGrok`.

  ## Options

  Same per-request options as `create_image/3`, plus:

    - `:mask` — an image source (path, `{:file, path}`, `{filename,
      contents}`, or `{:content, bytes, filename}`) uploaded as the `mask`
      part
    - `:callback` — a `function/1` invoked per SSE event

  ## Examples

      {:ok, result} =
        ExOpenAI.Images.create_image_edit(
          client,
          [{"cat.png", cat}, {"hat.png", hat}],
          %{"model" => "gpt-image-2.6-flare", "prompt" => "Put the hat on the cat"}
        )
  """
  @spec create_image_edit(
          client(),
          image_source() | [image_source()] | map() | [map()] | nil,
          map(),
          keyword()
        ) :: response()
  def create_image_edit(client, images, params \\ %{}, opts \\ []) do
    req_opts = request_opts(opts)
    mask = Keyword.get(opts, :mask)

    case {json_edit?(images), Keyword.get(opts, :callback)} do
      {true, callback} when is_function(callback, 1) ->
        params = Map.put(json_body(images, params), "stream", true)

        Streaming.stream(
          client,
          req_opts ++ [url: @edits_path, json: params],
          callback
        )

      {true, _} ->
        client
        |> Req.post(Keyword.merge(req_opts, url: @edits_path, json: json_body(images, params)))
        |> handle_image_response()

      {false, callback} when is_function(callback, 1) ->
        params = Map.put(params, "stream", true)

        Streaming.stream(
          client,
          req_opts ++
            [
              url: @edits_path,
              form_multipart: edit_parts(images, mask, params)
            ],
          callback
        )

      {false, _} ->
        client
        |> Req.post(
          Keyword.merge(req_opts,
            url: @edits_path,
            form_multipart: edit_parts(images, mask, params)
          )
        )
        |> handle_image_response()
    end
  end

  @doc """
  Maps an image API result to `{:ok, body}` on 2xx — the decoded
  `ImagesResponse` map for JSON, parsed SSE event maps for
  `text/event-stream` — or `{:error, %ExOpenAI.Error{}}`, like
  `ExOpenAI.Client.handle_response/1`.
  """
  @spec handle_image_response({:ok, Req.Response.t()} | {:error, term()}) :: response()
  def handle_image_response({:ok, %Req.Response{status: status} = response})
      when status in 200..299 do
    if event_stream?(response) do
      {:ok, Streaming.parse_sse(response.body)}
    else
      {:ok, response.body}
    end
  end

  def handle_image_response({:ok, %Req.Response{} = response}) do
    {:error, Error.from_response(response)}
  end

  def handle_image_response({:error, reason}) do
    {:error, %Error{reason: :connection_error, message: transport_message(reason)}}
  end

  @doc """
  Extracts the generated image list from an Images API response, or `[]`
  when it carries none.

  ## Examples

      iex> ExOpenAI.Images.extract_images(%{"data" => [%{"b64_json" => "aGk="}]})
      [%{"b64_json" => "aGk="}]

      iex> ExOpenAI.Images.extract_images(%{})
      []
  """
  @spec extract_images(map()) :: [map()]
  def extract_images(%{"data" => data}) when is_list(data), do: data
  def extract_images(_), do: []

  @doc """
  Extracts image URLs from a response (models that return `"url"` assets).

  ## Examples

      iex> ExOpenAI.Images.extract_image_urls(%{"data" => [%{"url" => "https://example.com/img.png"}]})
      ["https://example.com/img.png"]
  """
  @spec extract_image_urls(map()) :: [String.t()]
  def extract_image_urls(response), do: pluck(response, "url")

  @doc """
  Extracts base64 image payloads from a response (`"b64_json"` assets).

  ## Examples

      iex> ExOpenAI.Images.extract_image_b64(%{"data" => [%{"b64_json" => "aGk="}]})
      ["aGk="]
  """
  @spec extract_image_b64(map()) :: [String.t()]
  def extract_image_b64(response), do: pluck(response, "b64_json")

  # ---------------------------------------------------------------------------
  # Response handling. JSON bodies decode normally; text/event-stream
  # responses (streamed generations, streamed edits without a callback) are
  # parsed into event maps.

  defp event_stream?(response) do
    response
    |> Req.Response.get_header("content-type")
    |> Enum.any?(fn value ->
      String.contains?(String.downcase(value), "text/event-stream")
    end)
  end

  defp transport_message(%{__exception__: true} = reason), do: Exception.message(reason)
  defp transport_message(reason), do: inspect(reason)

  # ---------------------------------------------------------------------------
  # Edit bodies. File sources become a `image[]` part per entry (the
  # OpenAI multipart-array convention, repeated for multi-image edits) plus
  # an optional `mask` part; reference maps go into the JSON "images" field.

  defp json_edit?(nil), do: true
  defp json_edit?(%{}), do: true
  defp json_edit?(list) when is_list(list), do: Enum.all?(list, &is_map/1)
  defp json_edit?(_source), do: false

  defp json_body(nil, params), do: params
  defp json_body(%{} = ref, params), do: Map.merge(%{"images" => [ref]}, params)

  defp json_body(list, params) when is_list(list),
    do: Map.merge(%{"images" => list}, params)

  defp edit_parts(images, mask, params) do
    image_parts = Enum.map(List.wrap(images), &upload_part("image[]", &1))
    mask_parts = if mask, do: [upload_part("mask", mask)], else: []

    field_parts(params) ++ image_parts ++ mask_parts
  end

  # Params as multipart fields. Multipart carries strings, so values are
  # stringified here rather than at each call site (ExGrok does the same).
  # List values become repeated `key[]` parts; nil values are dropped.
  defp field_parts(params) do
    Enum.flat_map(params, fn
      {_key, nil} ->
        []

      {key, values} when is_list(values) and not is_binary(values) ->
        Enum.map(values, &{to_string(key) <> "[]", to_string(&1)})

      {key, value} ->
        [Multipart.field(key, value)]
    end)
  end

  # Upload sources are the ones ExGrok uses: a path, `{:file, path}`,
  # `{filename, contents}`, or `{:content, bytes, filename}`.
  defp upload_part(name, path) when is_binary(path), do: Multipart.file(name, path)

  defp upload_part(name, {:file, path}) when is_binary(path), do: Multipart.file(name, path)

  defp upload_part(name, {:content, bytes, filename}) when is_binary(bytes),
    do: Multipart.file(name, {filename, bytes})

  defp upload_part(name, {filename, contents}) when is_binary(filename) and is_binary(contents),
    do: Multipart.file(name, {filename, contents})

  defp pluck(response, key) do
    response
    |> extract_images()
    |> Enum.map(&Map.get(&1, key))
    |> Enum.reject(&is_nil/1)
  end

  # ---------------------------------------------------------------------------

  defp request_opts(opts) do
    Keyword.take(opts, @forwarded_opts)
    |> put_org_project(Keyword.get(opts, :organization), Keyword.get(opts, :project))
  end

  # Per-request overrides of the client-level OpenAI-Organization and
  # OpenAI-Project headers (ExOpenAI.Auth reads these registered options).
  defp put_org_project(req_opts, organization, project) do
    req_opts
    |> maybe_put(:openai_organization, organization)
    |> maybe_put(:openai_project, project)
  end

  defp maybe_put(opts, _key, nil), do: opts
  defp maybe_put(opts, key, value), do: Keyword.put(opts, key, value)
end

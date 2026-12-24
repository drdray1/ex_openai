defmodule ExOpenAI.Client do
  @moduledoc """
  HTTP client for the OpenAI API.

  Handles Bearer token authentication, optional organization/project
  headers, and request/response formatting for every endpoint in
  `docs/openapi-surface.md`.

  ## Usage

      client = ExOpenAI.new("sk-...")

      {:ok, models} = ExOpenAI.Client.get(client, "/models")

  ## HIPAA / Zero Data Retention defaults

  A client can default to `store: false` (store nothing server-side):

      client = ExOpenAI.new("sk-...", store: false)
      # or: config :ex_openai, config: [store: false]

  With that default, JSON POST bodies to `/responses` and `/chat/completions`
  carry `"store" => false` unless the caller sets `store` explicitly.

  ## Retries

  By default the client keeps Req's transient retries (three attempts with
  exponential backoff), like `ex_grok`. Pass `retry: false` for callers that
  own retries themselves (for example Oban workers):

      client = ExOpenAI.new("sk-...", retry: false)

  ## Testing

      client = ExOpenAI.new("sk-test", plug: {Req.Test, MyStub})

  ## Configuration

  All configuration is optional — sensible defaults are provided:

      config :ex_openai,
        config: [
          base_url: "https://api.openai.com/v1",
          timeout: 60_000,
          store: false
        ]
  """

  alias ExOpenAI.{Auth, Error}

  @type client :: Req.Request.t()
  @type response :: {:ok, term()} | {:error, Error.t()}
  @type multipart_part :: {String.t(), term()}

  @default_base_url "https://api.openai.com/v1"
  @default_timeout 60_000

  # POST endpoints that honor the client-level `store` default.
  @store_default_paths ["/responses", "/chat/completions"]

  @doc """
  Creates a new OpenAI API client with Bearer token authentication.

  ## Options

    - `:base_url` - API base URL (default: `https://api.openai.com/v1`)
    - `:receive_timeout` - per-request timeout in milliseconds
    - `:organization` - `OpenAI-Organization` header value (optional)
    - `:project` - `OpenAI-Project` header value (optional)
    - `:store` - client-level default for the `store` parameter; when
      `false`, JSON POSTs to `/responses` and `/chat/completions` include
      `"store" => false` unless the caller sets `store` explicitly
    - `:retry` - Req retry mode (`:transient` by default; `false` disables)
    - `:max_retries` - maximum retry attempts (default: 3)
    - `:plug` - test plug for `Req.Test`

  ## Examples

      client = ExOpenAI.Client.new("sk-...")

      # HIPAA / ZDR friendly:
      client = ExOpenAI.Client.new("sk-...", store: false)

      # Testing with Req.Test
      client = ExOpenAI.Client.new("sk-test", plug: {Req.Test, MyStub})
  """
  @spec new(String.t(), keyword()) :: client()
  def new(api_key, opts \\ []) do
    [
      base_url: Keyword.get(opts, :base_url, base_url()),
      receive_timeout: Keyword.get(opts, :receive_timeout, timeout()),
      retry: Keyword.get(opts, :retry, :transient),
      max_retries: max_retries(opts),
      retry_delay: fn attempt -> 500 * Integer.pow(2, max(0, attempt)) end
    ]
    |> maybe_add_plug(Keyword.get(opts, :plug))
    |> Req.new()
    |> Auth.attach(api_key, opts)
    |> attach_store_default(store_default(opts))
  end

  @doc """
  Creates a client authenticated with an organization **Admin API key**.

  Admin endpoints (`GET /organization/*` and friends, see the `admin key`
  flag in `docs/openapi-surface.md`) reject regular API keys and require
  this key type. It is otherwise identical to `new/2`.

  ## Examples

      admin = ExOpenAI.Client.admin_client("sk-admin-...")
  """
  @spec admin_client(String.t(), keyword()) :: client()
  def admin_client(admin_api_key, opts \\ []) do
    new(admin_api_key, opts)
  end

  @doc """
  Returns the configured API base URL.
  """
  @spec base_url() :: String.t()
  def base_url do
    Keyword.get(config(), :base_url, @default_base_url)
  end

  @doc """
  Returns the configured timeout in milliseconds.
  """
  @spec timeout() :: non_neg_integer()
  def timeout do
    Keyword.get(config(), :timeout, @default_timeout)
  end

  @doc """
  Performs a health check by listing models.
  """
  @spec healthcheck(client()) :: :ok | {:error, Error.t()}
  def healthcheck(client) do
    case get(client, "/models") do
      {:ok, _models} -> :ok
      {:error, error} -> {:error, error}
    end
  end

  @doc """
  Performs a `GET` request and normalizes the response.

  Pass `decoders: false` in `opts` to receive raw bytes (audio, file
  content) instead of JSON-decoded bodies.
  """
  @spec get(client(), String.t(), keyword()) :: response()
  def get(client, path, opts \\ []) do
    client
    |> Req.get(Keyword.put(opts, :url, path))
    |> handle_response()
  end

  @doc """
  Performs a JSON `POST` request and normalizes the response.

  With a client-level `store: false` default, `params` for
  `/responses` and `/chat/completions` automatically gets `"store" => false`
  unless it already sets `store`.
  """
  @spec post(client(), String.t(), map(), keyword()) :: response()
  def post(client, path, params, opts \\ []) do
    client
    |> Req.post(opts |> Keyword.put(:url, path) |> Keyword.put(:json, params))
    |> handle_response()
  end

  @doc """
  Performs a `multipart/form-data` `POST` and normalizes the response.

  `parts` is a list of `{name, value}` pairs, typically built with
  `ExOpenAI.Multipart`.
  """
  @spec post_multipart(client(), String.t(), [multipart_part()], keyword()) :: response()
  def post_multipart(client, path, parts, opts \\ []) do
    client
    |> Req.post(opts |> Keyword.put(:url, path) |> Keyword.put(:form_multipart, parts))
    |> handle_response()
  end

  @doc """
  Performs a `DELETE` request and normalizes the response.
  """
  @spec delete(client(), String.t(), keyword()) :: response()
  def delete(client, path, opts \\ []) do
    client
    |> Req.delete(Keyword.put(opts, :url, path))
    |> handle_response()
  end

  @doc """
  Maps an API result to `{:ok, body}` on 2xx, or `{:error, %ExOpenAI.Error{}}`.

  The error `:reason` reflects the status:

    - 401 -> `:unauthorized`
    - 403 -> `:forbidden`
    - 404 -> `:not_found`
    - 429 -> `:rate_limited`
    - other 4xx/5xx -> `:api_error`
    - transport errors -> `:connection_error`

  The API's error message is always preserved, including for bodies that
  are not JSON.
  """
  @spec handle_response({:ok, Req.Response.t()} | {:error, term()}) :: response()
  def handle_response({:ok, %Req.Response{status: status} = response})
      when status in 200..299 do
    {:ok, response.body}
  end

  def handle_response({:ok, %Req.Response{} = response}) do
    {:error, Error.from_response(response)}
  end

  def handle_response({:error, reason}) do
    {:error, %Error{reason: :connection_error, message: transport_message(reason)}}
  end

  # ---------------------------------------------------------------------------

  defp config, do: Application.get_env(:ex_openai, :config, [])

  defp max_retries(opts) do
    case Keyword.get(opts, :retry, :transient) do
      false -> 0
      _ -> Keyword.get(opts, :max_retries, 3)
    end
  end

  defp store_default(opts) do
    Keyword.get(opts, :store, Keyword.get(config(), :store))
  end

  defp attach_store_default(request, false) do
    request
    |> Req.Request.register_options([:openai_store_default])
    |> Req.Request.merge_options(openai_store_default: false)
    # Prepended so it runs before Req encodes the JSON body.
    |> Req.Request.prepend_request_steps(openai_store_default: &apply_store_default/1)
  end

  defp attach_store_default(request, _other), do: request

  defp apply_store_default(request) do
    if store_default_path?(request) do
      case request.options[:json] do
        json when is_map(json) ->
          if Map.has_key?(json, "store") or Map.has_key?(json, :store) do
            request
          else
            Req.Request.merge_options(request, json: Map.put(json, "store", false))
          end

        _ ->
          request
      end
    else
      request
    end
  end

  defp store_default_path?(%Req.Request{method: :post} = request) do
    path =
      case request.url do
        %URI{path: path} -> path || ""
        url when is_binary(url) -> url
      end

    Enum.any?(@store_default_paths, &String.ends_with?(path, &1))
  end

  defp store_default_path?(%Req.Request{}), do: false

  defp transport_message(%{__exception__: true} = reason), do: Exception.message(reason)
  defp transport_message(reason), do: inspect(reason)

  defp maybe_add_plug(opts, nil), do: opts
  defp maybe_add_plug(opts, plug), do: Keyword.put(opts, :plug, plug)
end

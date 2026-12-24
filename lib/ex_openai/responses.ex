defmodule ExOpenAI.Responses do
  @moduledoc """
  OpenAI Responses API (`/responses`) operations.

  The Responses API is OpenAI's newer, agent-oriented interface: you send an
  `input` and get back a response object with a top-level `output` list of
  typed items (`reasoning`, `message`, `function_call`), with first-class
  support for reasoning effort, structured outputs (`text.format`), tool
  calling, background responses, and server-side conversation state
  (`previous_response_id`, `conversation`).

  This module implements the seven active `/responses` operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `create/3` | `POST /responses` |
  | `retrieve/3` | `GET /responses/{id}` (optionally `?stream=true`) |
  | `delete/3` | `DELETE /responses/{id}` |
  | `cancel/3` | `POST /responses/{id}/cancel` |
  | `list_input_items/3` | `GET /responses/{id}/input_items` |
  | `input_tokens/3` | `POST /responses/input_tokens` |
  | `compact/3` | `POST /responses/compact` |

  plus `stream/4` for `POST /responses` with `"stream" => true` and
  `extract_output_text/1` for pulling the assistant text out of a response.

  Request bodies are passed through to the API unchanged, so any parameter the
  API accepts (`text.format`, `reasoning.effort`, `tools`, `tool_choice`,
  `background`, `previous_response_id`, `conversation`, `instructions`, ...)
  works without a library change.

  Every function is also available as a top-level delegate on `ExOpenAI`
  (`create_response/3`, `stream_response/4`, `get_response/3`, ...).

  ## Basic usage

      client = ExOpenAI.new("sk-...")

      {:ok, response} =
        ExOpenAI.Responses.create(client, %{
          "model" => "gpt-6-luna",
          "input" => "Summarize this chart note"
        })

      ExOpenAI.Responses.extract_output_text(response)

  ## Streaming

      :ok =
        ExOpenAI.Responses.stream(client, %{"model" => "gpt-6-luna", "input" => "Hi"}, fn event ->
          case event["type"] do
            "response.output_text.delta" -> IO.write(event["delta"])
            _ -> :ok
          end
        end)

  Events are the Responses semantic events (`response.created`,
  `response.output_text.delta`, `response.completed`, ...) decoded by
  `ExOpenAI.Streaming`; each is a map with a `"type"` key. Errors that occur
  mid-stream arrive as events too (e.g. `"response.failed"`); an HTTP-level
  error before the stream starts is returned as `{:error, %ExOpenAI.Error{}}`.

  `retrieve/3` with `stream: true` reconnects to a running background
  response over SSE (`GET /responses/{id}?stream=true`).

  ## Structured outputs

      text = %{
        "format" => %{
          "type" => "json_schema",
          "name" => "answer",
          "schema" => %{"type" => "object", "properties" => %{}, "required" => []},
          "strict" => true
        }
      }

      ExOpenAI.Responses.create(client, %{
        "model" => "gpt-6-luna",
        "input" => "...",
        "text" => text
      })

  ## Reasoning effort

      ExOpenAI.Responses.create(client, %{
        "model" => "gpt-6-luna",
        "input" => "...",
        "reasoning" => %{"effort" => "high"}
      })

  ## HIPAA / Zero Data Retention

  Clients created with `store: false` (see `ExOpenAI.Client.new/2`) send
  `"store" => false` on `POST /responses` unless the request sets `store`
  itself; an explicit `"store" => true` always wins.

  ## Options and beta headers

  Every function accepts request options as its last argument:

    * `:headers` - extra request headers as `{name, value}` pairs, e.g.
      `[{"x-custom", "1"}]`
    * `:beta` - sends the `OpenAI-Beta` header for the Responses beta
      (`responses_multi_agent`): `beta: true` sends
      `OpenAI-Beta: responses_multi_agent=v1`; a string sends that value
    * `:params` - query parameters (e.g. pagination for `list_input_items/3`)
    * `:recv_timeout`, `:retry`, `:max_retries` - passed through to `Req`

      ExOpenAI.Responses.create(client, params, beta: true)

  The beta variants in `docs/openapi-surface.md` use the same paths and are
  selected only by that header — there are no separate functions.
  """

  alias ExOpenAI.{Client, Streaming}

  @type client :: Client.client()
  @type response :: Client.response()

  @beta_header "openai-beta"
  @default_beta_value "responses_multi_agent=v1"

  # Request options forwarded to Req by every function.
  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @doc """
  Creates a model response (`POST /responses`).

  `params` is passed through to the API unchanged: `"model"`, `"input"`
  (a string or a list of input items, including image inputs),
  `"instructions"`, `"text"` (structured outputs, see the module docs),
  `"reasoning"`, `"tools"`, `"tool_choice"`, `"previous_response_id"`,
  `"conversation"`, `"background"`, and `"store"`.

  With a client-level `store: false` default, the body carries
  `"store" => false` unless `params` sets `store` itself.

  ## Examples

      {:ok, response} =
        ExOpenAI.Responses.create(client, %{
          "model" => "gpt-6-luna",
          "input" => "Summarize this chart note"
        })

  Returns `{:ok, response}` or `{:error, %ExOpenAI.Error{}}`. For the SSE
  streaming form, see `stream/4`.
  """
  @spec create(client(), map(), keyword()) :: response()
  def create(client, params, opts \\ []) do
    Client.post(client, "/responses", params, request_opts(opts))
  end

  @doc """
  Retrieves a model response (`GET /responses/{response_id}`).

  ## Options

    * `:stream` - when `true`, requests the SSE streaming form
      (`?stream=true`). With `:callback`, each decoded event is delivered to
      the callback as it arrives and the function returns `:ok`; without
      `:callback`, the full event list is buffered and returned as
      `{:ok, events}`.
    * `:callback` - a function of arity 1, invoked per SSE event (only with
      `:stream`).
    * Plus the shared request options (`:headers`, `:beta`, `:params`, ...).

  Works for stored responses, including `background: true` responses that
  are still `"queued"` or `"in_progress"`. Returns `{:ok, response}`,
  `:ok`, `{:ok, events}`, or `{:error, %ExOpenAI.Error{}}`.
  """
  @spec retrieve(client(), String.t(), keyword()) ::
          {:ok, term()} | :ok | {:error, term()}
  def retrieve(client, response_id, opts \\ []) when is_binary(response_id) do
    path = "/responses/#{response_id}"

    if Keyword.get(opts, :stream, false) do
      stream_retrieve(client, path, opts)
    else
      Client.get(client, path, request_opts(opts))
    end
  end

  @doc """
  Deletes a stored response by id (`DELETE /responses/{response_id}`).

  Returns `{:ok, %{"id" => ..., "object" => "response.deleted",
  "deleted" => true}}` or `{:error, %ExOpenAI.Error{}}`.
  """
  @spec delete(client(), String.t(), keyword()) :: response()
  def delete(client, response_id, opts \\ []) when is_binary(response_id) do
    Client.delete(client, "/responses/#{response_id}", request_opts(opts))
  end

  @doc """
  Cancels an in-progress response (`POST /responses/{response_id}/cancel`).

  Only background (`"background" => true`) responses can be cancelled;
  cancelling anything else is a 400 from the API, returned as
  `{:error, %ExOpenAI.Error{}}`. On success, returns the cancelled response
  object.
  """
  @spec cancel(client(), String.t(), keyword()) :: response()
  def cancel(client, response_id, opts \\ []) when is_binary(response_id) do
    client
    |> Req.post(Keyword.put(request_opts(opts), :url, "/responses/#{response_id}/cancel"))
    |> Client.handle_response()
  end

  @doc """
  Lists the input items of a response
  (`GET /responses/{response_id}/input_items`).

  ## Options

    * `:params` - query parameters, e.g. `[after: "msg_...", limit: 100,
      order: "desc"]`
    * Plus the shared request options (`:headers`, `:beta`, ...).

  Returns `{:ok, %{"object" => "list", "data" => [...]}}` or
  `{:error, %ExOpenAI.Error{}}`.
  """
  @spec list_input_items(client(), String.t(), keyword()) :: response()
  def list_input_items(client, response_id, opts \\ []) when is_binary(response_id) do
    Client.get(client, "/responses/#{response_id}/input_items", request_opts(opts))
  end

  @doc """
  Gets input token counts without running the model
  (`POST /responses/input_tokens`).

  `params` takes the same `"model"` and `"input"` as `create/3` (plus
  `"instructions"`). Returns `{:ok, %{"input_tokens" => n, ...}}` or
  `{:error, %ExOpenAI.Error{}}`.
  """
  @spec input_tokens(client(), map(), keyword()) :: response()
  def input_tokens(client, params, opts \\ []) do
    Client.post(client, "/responses/input_tokens", params, request_opts(opts))
  end

  @doc """
  Compacts a conversation (`POST /responses/compact`).

  `params` takes the same shape as `create/3` and returns a condensed
  response the API can continue from. Returns `{:ok, response}` or
  `{:error, %ExOpenAI.Error{}}`.
  """
  @spec compact(client(), map(), keyword()) :: response()
  def compact(client, params, opts \\ []) do
    Client.post(client, "/responses/compact", params, request_opts(opts))
  end

  @doc """
  Streams a response (`POST /responses` with `"stream" => true`), invoking
  `callback` for each decoded SSE event.

  `"stream" => true` is always set on `params` (overriding any other value).
  Events are the Responses semantic events (`"response.created"`,
  `"response.output_text.delta"`, `"response.completed"`, ...) as maps with
  a `"type"` key; mid-stream errors arrive as events too. The stream stops
  at the `[DONE]` sentinel and returns `:ok`; an HTTP-level error is
  returned as `{:error, %ExOpenAI.Error{}}`.

  The client-level `store: false` default applies to the request body like
  it does for `create/3`.

  ## Examples

      :ok =
        ExOpenAI.Responses.stream(client, params, fn event ->
          IO.inspect(event["type"])
        end)
  """
  @spec stream(client(), map(), (map() -> any()), keyword()) :: :ok | {:error, term()}
  def stream(client, params, callback, opts \\ [])
      when is_map(params) and is_function(callback, 1) do
    request_opts =
      opts
      |> request_opts()
      |> Keyword.put(:url, "/responses")
      |> Keyword.put(:json, Map.put(params, "stream", true))

    Streaming.stream(client, request_opts, callback)
  end

  @doc """
  Concatenates the `output_text` of every `message` output item in a
  response.

  Returns `nil` when the response has no message output (for example a
  `"queued"` background response that has not produced output yet).

  ## Examples

      iex> ExOpenAI.Responses.extract_output_text(%{
      ...>   "output" => [
      ...>     %{
      ...>       "type" => "message",
      ...>       "content" => [
      ...>         %{"type" => "output_text", "text" => "Hello "},
      ...>         %{"type" => "output_text", "text" => "world"}
      ...>       ]
      ...>     }
      ...>   ]
      ...> })
      "Hello world"

      iex> ExOpenAI.Responses.extract_output_text(%{"status" => "queued"})
      nil
  """
  @spec extract_output_text(map()) :: String.t() | nil
  def extract_output_text(%{"output" => output}) when is_list(output) do
    output
    |> Enum.filter(&(&1["type"] == "message"))
    |> Enum.flat_map(&content_parts/1)
    |> Enum.filter(&(&1["type"] == "output_text"))
    |> Enum.map_join("", & &1["text"])
    |> blank_to_nil()
  end

  def extract_output_text(_), do: nil

  # ---------------------------------------------------------------------------

  defp stream_retrieve(client, path, opts) do
    req_opts =
      opts
      |> request_opts()
      |> put_param(:params, stream: true)

    case Keyword.fetch(opts, :callback) do
      {:ok, callback} when is_function(callback, 1) ->
        client
        |> Req.get(Keyword.put(req_opts, :url, path) |> Keyword.put(:into, sse_into(callback)))
        |> finish_stream()

      :error ->
        case Client.get(client, path, req_opts) do
          {:ok, body} when is_binary(body) -> {:ok, Streaming.parse_sse(body)}
          other -> other
        end

      {:ok, other} ->
        raise ArgumentError,
              ":callback must be a function of arity 1, got: #{inspect(other)}"
    end
  end

  # Delivers each parsed SSE event to `callback`, carrying a partial trailing
  # event across transport chunks and stopping at the `[DONE]` sentinel.
  defp sse_into(callback) do
    fn {:data, data}, {req, resp} ->
      {events, rest, done?} = Streaming.parse_chunk(data, req.private[:sse_buffer] || "")
      Enum.each(events, callback)
      req = Req.Request.put_private(req, :sse_buffer, rest)

      if done?, do: {:halt, {req, resp}}, else: {:cont, {req, resp}}
    end
  end

  # Same result mapping as ExOpenAI.Streaming.stream/3: 2xx is :ok, HTTP
  # errors go through the shared error mapping, transport errors stay raw.
  defp finish_stream(result) do
    case result do
      {:ok, %Req.Response{status: status}} when status in 200..299 ->
        :ok

      {:error, _} = error ->
        error

      other ->
        Client.handle_response(other)
    end
  end

  # Merges `extra` into the `:params` query option, with `extra` winning.
  defp put_param(opts, key, extra) do
    case Keyword.fetch(opts, key) do
      {:ok, existing} -> Keyword.put(opts, key, Keyword.merge(existing, extra))
      :error -> Keyword.put(opts, key, extra)
    end
  end

  defp request_opts(opts) do
    opts
    |> Keyword.take(@forwarded_opts)
    |> flatten_list_params()
    |> merge_beta_header(opts)
  end

  # List values (like OpenAI's `include` picker) expand into repeated query
  # keys, since Req's query encoder rejects raw lists.
  defp flatten_list_params(req_opts) do
    case Keyword.fetch(req_opts, :params) do
      {:ok, params} ->
        Keyword.put(req_opts, :params, Enum.flat_map(params, &expand_param/1))

      :error ->
        req_opts
    end
  end

  defp expand_param({key, values}) when is_list(values) do
    Enum.map(values, &{key, &1})
  end

  defp expand_param({key, value}) do
    [{key, value}]
  end

  defp merge_beta_header(req_opts, opts) do
    case Keyword.get(opts, :beta) do
      nil -> req_opts
      false -> req_opts
      true -> add_beta_header(req_opts, @default_beta_value)
      value when is_binary(value) -> add_beta_header(req_opts, value)
    end
  end

  defp add_beta_header(req_opts, value) do
    headers = Keyword.get(req_opts, :headers, []) ++ [{@beta_header, value}]
    Keyword.put(req_opts, :headers, headers)
  end

  defp content_parts(%{"content" => content}) when is_list(content), do: content
  defp content_parts(_), do: []

  defp blank_to_nil(""), do: nil
  defp blank_to_nil(text), do: text
end

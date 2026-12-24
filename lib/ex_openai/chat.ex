defmodule ExOpenAI.Chat do
  @moduledoc """
  OpenAI Chat Completions API (`/chat/completions`) operations.

  This module implements the six active `/chat/completions` operations from
  `docs/openapi-surface.md`, including stored completions:

  | Function | Operation |
  |---|---|
  | `create/3` | `POST /chat/completions` |
  | `list/2` | `GET /chat/completions` |
  | `retrieve/3` | `GET /chat/completions/{completion_id}` |
  | `update/4` | `POST /chat/completions/{completion_id}` |
  | `delete/3` | `DELETE /chat/completions/{completion_id}` |
  | `list_messages/3` | `GET /chat/completions/{completion_id}/messages` |

  plus `stream/4` for `POST /chat/completions` with `"stream" => true`
  (SSE, optionally with `stream_options: %{include_usage: true}`),
  message builders (`user_message/1`, `system_message/1`, ...) and
  extraction helpers (`extract_content/1`, `extract_tool_calls/1`, ...)
  like `ExGrok.Chat`.

  Request bodies are passed through to the API unchanged, so any parameter
  the API accepts (`temperature`, `max_completion_tokens`, `stop`, `n`,
  `logprobs`, `tools`, `tool_choice`, `reasoning_effort`, `store`, ...)
  works without a library change.

  Every function is also available as a top-level delegate on `ExOpenAI`
  (`create_chat_completion/3`, `stream_chat_completion/4`,
  `list_chat_completions/2`, `user_message/1`, ...).

  ## Basic usage

      client = ExOpenAI.new("sk-...")

      messages = [
        ExOpenAI.Chat.system_message("You are a helpful assistant."),
        ExOpenAI.Chat.user_message("What is 2 + 2?")
      ]

      {:ok, completion} =
        ExOpenAI.Chat.create(client, %{
          "model" => "gpt-4o-mini",
          "messages" => messages
        })

      ExOpenAI.Chat.extract_content(completion)

  ## Streaming

      :ok =
        ExOpenAI.Chat.stream(client, %{"model" => "gpt-4o-mini", "messages" => messages}, fn chunk ->
          case ExOpenAI.Streaming.extract_delta_content(chunk) do
            nil -> :ok
            content -> IO.write(content)
          end
        end)

  `"stream" => true` is always set on the request body. Chunks are
  `chat.completion.chunk` objects decoded by `ExOpenAI.Streaming`; the
  stream ends at the `data: [DONE]` sentinel and `stream/4` returns `:ok`.
  An HTTP-level error before the stream starts is returned as
  `{:error, %ExOpenAI.Error{}}`; an error frame sent mid-stream is
  delivered to the callback like any other chunk (`%{"error" => ...}`).

  Pass `include_usage: true` to also send
  `"stream_options" => %{"include_usage" => true}`; the final chunk then
  carries token `usage` with an empty `"choices"` list:

      :ok =
        ExOpenAI.Chat.stream(
          client,
          %{"model" => "gpt-4o-mini", "messages" => messages},
          fn chunk -> ExOpenAI.Chat.extract_usage(chunk) && IO.inspect(chunk["usage"]) end,
          include_usage: true
        )

  ## JSON mode and structured outputs

  `"response_format"` is passed through unchanged:

      # JSON mode
      ExOpenAI.Chat.create(client, %{
        "model" => "gpt-4o-mini",
        "messages" => messages,
        "response_format" => %{"type" => "json_object"}
      })

      # Structured outputs (JSON schema, strict mode)
      response_format = %{
        "type" => "json_schema",
        "json_schema" => %{
          "name" => "answer",
          "schema" => %{"type" => "object", "properties" => %{}, "required" => []},
          "strict" => true
        }
      }

      ExOpenAI.Chat.create(client, %{
        "model" => "gpt-4o-mini",
        "messages" => messages,
        "response_format" => response_format
      })

  ## Tool calling

      tools = [
        %{
          "type" => "function",
          "function" => %{
            "name" => "get_weather",
            "description" => "Get the current weather",
            "parameters" => %{"type" => "object", "properties" => %{}}
          }
        }
      ]

      {:ok, completion} =
        ExOpenAI.Chat.create(client, %{
          "model" => "gpt-4o-mini",
          "messages" => messages,
          "tools" => tools
        })

      ExOpenAI.Chat.extract_tool_calls(completion)

  Streaming tool calls arrive as `chat.completion.chunk` deltas with
  `"delta" => %{"tool_calls" => [...]}`; accumulate the `arguments`
  fragments across chunks and decode them once the stream ends.

  ## Stored completions

  With `"store" => true` (or a client-level `store: true` default),
  completions are kept server-side and can be listed (`list/2`),
  retrieved (`retrieve/3`), updated (`update/4`), deleted (`delete/3`),
  and read back message by message (`list_messages/3`).

  ## HIPAA / Zero Data Retention

  Clients created with `store: false` (see `ExOpenAI.Client.new/2`) send
  `"store" => false` on `POST /chat/completions` unless the request sets
  `store` itself; an explicit `"store" => true` always wins.

  ## Options

  Every function accepts request options as its last argument:

    * `:headers` - extra request headers as `{name, value}` pairs, e.g.
      `[{"x-custom", "1"}]`
    * `:params` - query parameters (e.g. pagination for `list/2` and
      `list_messages/3`)
    * `:recv_timeout`, `:retry`, `:max_retries` - passed through to `Req`

  `stream/4` additionally accepts `:include_usage` (see above).
  """

  alias ExOpenAI.{Client, Streaming}

  @type client :: Client.client()
  @type response :: Client.response()

  @base_path "/chat/completions"

  # Request options forwarded to Req by every function.
  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @doc """
  Creates a chat completion (`POST /chat/completions`).

  `params` is passed through to the API unchanged: `"model"` and
  `"messages"` are required; `"temperature"`, `"top_p"`,
  `"max_completion_tokens"`, `"stop"`, `"n"`, `"presence_penalty"`,
  `"frequency_penalty"`, `"logprobs"`, `"tools"`, `"tool_choice"`,
  `"parallel_tool_calls"`, `"reasoning_effort"`, `"response_format"`
  (JSON mode or JSON schema, see the module docs), `"seed"`, `"store"` and
  the rest of the API's parameters work as-is.

  With a client-level `store: false` default, the body carries
  `"store" => false` unless `params` sets `store` itself.

  ## Examples

      {:ok, completion} =
        ExOpenAI.Chat.create(client, %{
          "model" => "gpt-4o-mini",
          "messages" => [ExOpenAI.Chat.user_message("Hello")]
        })

      ExOpenAI.Chat.extract_content(completion)

  Returns `{:ok, completion}` or `{:error, %ExOpenAI.Error{}}`. For the SSE
  streaming form, see `stream/4`.
  """
  @spec create(client(), map(), keyword()) :: response()
  def create(client, params, opts \\ []) do
    Client.post(client, @base_path, params, request_opts(opts))
  end

  @doc """
  Lists stored chat completions (`GET /chat/completions`).

  ## Options

    * `:params` - query parameters, e.g. `[after: "chatcmpl_...",
      limit: 20, order: "desc", model: "gpt-4o-mini"]`
    * Plus the shared request options (`:headers`, ...)

  Returns `{:ok, %{"object" => "list", "data" => [...]}}` or
  `{:error, %ExOpenAI.Error{}}`.
  """
  @spec list(client(), keyword()) :: response()
  def list(client, opts \\ []) do
    Client.get(client, @base_path, request_opts(opts))
  end

  @doc """
  Retrieves a stored chat completion
  (`GET /chat/completions/{completion_id}`).

  Returns `{:ok, completion}` or `{:error, %ExOpenAI.Error{}}`. Stored
  completions require the completion to have been created with
  `"store" => true`.
  """
  @spec retrieve(client(), String.t(), keyword()) :: response()
  def retrieve(client, completion_id, opts \\ []) when is_binary(completion_id) do
    Client.get(client, completion_path(completion_id), request_opts(opts))
  end

  @doc """
  Updates a stored chat completion
  (`POST /chat/completions/{completion_id}`).

  `params` is passed through as the JSON body (for example a new
  `"metadata"` map). Returns the updated completion or
  `{:error, %ExOpenAI.Error{}}`.
  """
  @spec update(client(), String.t(), map(), keyword()) :: response()
  def update(client, completion_id, params, opts \\ []) when is_binary(completion_id) do
    Client.post(client, completion_path(completion_id), params, request_opts(opts))
  end

  @doc """
  Deletes a stored chat completion
  (`DELETE /chat/completions/{completion_id}`).

  Returns `{:ok, %{"id" => ..., "object" => "chat.completion.deleted",
  "deleted" => true}}` or `{:error, %ExOpenAI.Error{}}`.
  """
  @spec delete(client(), String.t(), keyword()) :: response()
  def delete(client, completion_id, opts \\ []) when is_binary(completion_id) do
    Client.delete(client, completion_path(completion_id), request_opts(opts))
  end

  @doc """
  Lists the messages of a stored chat completion
  (`GET /chat/completions/{completion_id}/messages`).

  ## Options

    * `:params` - query parameters, e.g. `[after: "msg_...", limit: 20,
      order: "asc"]`
    * Plus the shared request options (`:headers`, ...)

  Returns `{:ok, %{"object" => "list", "data" => [...]}}` or
  `{:error, %ExOpenAI.Error{}}`.
  """
  @spec list_messages(client(), String.t(), keyword()) :: response()
  def list_messages(client, completion_id, opts \\ []) when is_binary(completion_id) do
    Client.get(client, completion_path(completion_id) <> "/messages", request_opts(opts))
  end

  @doc """
  Streams a chat completion (`POST /chat/completions` with `"stream" => true`),
  invoking `callback` for each decoded SSE chunk.

  `"stream" => true` is always set on `params` (overriding any other value).
  Chunks are `chat.completion.chunk` objects; the stream stops at the
  `[DONE]` sentinel and returns `:ok`. An HTTP-level error before the
  stream starts is returned as `{:error, %ExOpenAI.Error{}}`; an error
  frame sent mid-stream is delivered to the callback like any other chunk.

  With `include_usage: true` the request also carries
  `"stream_options" => %{"include_usage" => true}`; the final chunk then
  holds token `usage` and an empty `"choices"` list. An explicit
  `"stream_options"` in `params` always wins.

  The client-level `store: false` default applies to the request body
  like it does for `create/3`.

  ## Examples

      :ok =
        ExOpenAI.Chat.stream(client, params, fn chunk ->
          IO.inspect(ExOpenAI.Streaming.extract_delta_content(chunk))
        end)
  """
  @spec stream(client(), map(), (map() -> any()), keyword()) :: :ok | {:error, term()}
  def stream(client, params, callback, opts \\ [])
      when is_map(params) and is_function(callback, 1) do
    request_opts =
      opts
      |> request_opts()
      |> Keyword.put(:url, @base_path)
      |> Keyword.put(:json, stream_body(params, opts))

    Streaming.stream(client, request_opts, callback)
  end

  # ===========================================================================
  # Message builders
  # ===========================================================================

  @doc """
  Builds a user message map.

  ## Examples

      iex> ExOpenAI.Chat.user_message("Hello")
      %{"role" => "user", "content" => "Hello"}
  """
  @spec user_message(String.t()) :: map()
  def user_message(content), do: %{"role" => "user", "content" => content}

  @doc """
  Builds a system message map. For o-series reasoning models the OpenAI
  docs recommend the `"developer"` role instead; see `developer_message/1`.

  ## Examples

      iex> ExOpenAI.Chat.system_message("You are a helpful assistant.")
      %{"role" => "system", "content" => "You are a helpful assistant."}
  """
  @spec system_message(String.t()) :: map()
  def system_message(content), do: %{"role" => "system", "content" => content}

  @doc """
  Builds a developer message map (the `"developer"` role that replaces
  `"system"` for o-series reasoning models).

  ## Examples

      iex> ExOpenAI.Chat.developer_message("Be terse.")
      %{"role" => "developer", "content" => "Be terse."}
  """
  @spec developer_message(String.t()) :: map()
  def developer_message(content), do: %{"role" => "developer", "content" => content}

  @doc """
  Builds an assistant message map, for priming a conversation or feeding a
  previous assistant turn back in.

  ## Examples

      iex> ExOpenAI.Chat.assistant_message("I can help with that.")
      %{"role" => "assistant", "content" => "I can help with that."}
  """
  @spec assistant_message(String.t()) :: map()
  def assistant_message(content), do: %{"role" => "assistant", "content" => content}

  @doc """
  Builds a tool result message map carrying the result of a tool call.

  ## Examples

      iex> ExOpenAI.Chat.tool_result_message("call_123", "72°F and sunny")
      %{"role" => "tool", "tool_call_id" => "call_123", "content" => "72°F and sunny"}
  """
  @spec tool_result_message(String.t(), String.t()) :: map()
  def tool_result_message(tool_call_id, content) do
    %{"role" => "tool", "tool_call_id" => tool_call_id, "content" => content}
  end

  # ===========================================================================
  # Extraction helpers
  # ===========================================================================

  @doc """
  Extracts the content from the first choice's message.

  ## Examples

      iex> ExOpenAI.Chat.extract_content(%{"choices" => [%{"message" => %{"content" => "Hello"}}]})
      "Hello"

      iex> ExOpenAI.Chat.extract_content(%{"choices" => []})
      nil
  """
  @spec extract_content(map()) :: String.t() | nil
  def extract_content(%{"choices" => [%{"message" => %{"content" => content}} | _]}), do: content
  def extract_content(_), do: nil

  @doc """
  Extracts the tool calls from the first choice's message.

  ## Examples

      iex> ExOpenAI.Chat.extract_tool_calls(%{
      ...>   "choices" => [%{"message" => %{"tool_calls" => [%{"id" => "c"}]}}]
      ...> })
      [%{"id" => "c"}]

      iex> ExOpenAI.Chat.extract_tool_calls(%{})
      []
  """
  @spec extract_tool_calls(map()) :: [map()]
  def extract_tool_calls(%{"choices" => [%{"message" => %{"tool_calls" => tool_calls}} | _]})
      when is_list(tool_calls),
      do: tool_calls

  def extract_tool_calls(_), do: []

  @doc """
  Extracts the token usage from a completion (or from a streaming chunk
  whose `"stream_options"` requested it).

  ## Examples

      iex> ExOpenAI.Chat.extract_usage(%{"usage" => %{"total_tokens" => 30}})
      %{"total_tokens" => 30}

      iex> ExOpenAI.Chat.extract_usage(%{})
      nil
  """
  @spec extract_usage(map()) :: map() | nil
  def extract_usage(%{"usage" => usage}) when is_map(usage), do: usage
  def extract_usage(_), do: nil

  @doc """
  Extracts the finish reason from the first choice of a completion (or
  chunk).

  ## Examples

      iex> ExOpenAI.Chat.extract_finish_reason(%{"choices" => [%{"finish_reason" => "stop"}]})
      "stop"

      iex> ExOpenAI.Chat.extract_finish_reason(%{})
      nil
  """
  @spec extract_finish_reason(map()) :: String.t() | nil
  def extract_finish_reason(%{"choices" => [%{"finish_reason" => reason} | _]}), do: reason
  def extract_finish_reason(_), do: nil

  # ---------------------------------------------------------------------------

  defp completion_path(completion_id), do: @base_path <> "/" <> completion_id

  defp stream_body(params, opts) do
    params
    |> Map.put("stream", true)
    |> maybe_usage_options(opts)
  end

  # An explicit "stream_options" in params always wins over :include_usage.
  defp maybe_usage_options(params, opts) do
    if Keyword.get(opts, :include_usage, false) and not Map.has_key?(params, "stream_options") do
      Map.put(params, "stream_options", %{"include_usage" => true})
    else
      params
    end
  end

  defp request_opts(opts) do
    opts
    |> Keyword.take(@forwarded_opts)
    |> flatten_list_params()
  end

  # List values expand into repeated query keys, since Req's query encoder
  # rejects raw lists (same handling as ExOpenAI.Responses).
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
end

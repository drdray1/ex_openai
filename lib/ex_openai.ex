defmodule ExOpenAI do
  @moduledoc """
  Elixir client for the OpenAI API.

  `ex_openai` is a thin, `Req`-based client for the OpenAI REST API, built
  against the official OpenAI OpenAPI 3.1 spec (see `docs/openapi-surface.md`
  for the full list of active endpoints) and following the same conventions as
  [`ex_grok`](https://github.com/drdray1/ex_grok).

  This is the initial scaffold. Endpoint modules are added phase by phase
  (see the README roadmap), and each phase adds its top-level delegates
  here; the Responses API (`ExOpenAI.Responses`) and the Chat Completions
  API (`ExOpenAI.Chat`) are implemented (Phase 1).

  ## Usage

      client = ExOpenAI.new("sk-...")

      # HIPAA / Zero Data Retention friendly: store nothing server-side.
      client = ExOpenAI.new("sk-...", store: false)

      {:ok, response} =
        ExOpenAI.Responses.create(client, %{
          "model" => "gpt-6-luna",
          "input" => "Summarize this chart note",
          "store" => false
        })

      {:ok, completion} =
        ExOpenAI.Chat.create(client, %{
          "model" => "gpt-4o-mini",
          "messages" => [ExOpenAI.Chat.user_message("Hello")]
        })

  ## Configuration

  All configuration is optional; sensible defaults are provided:

      config :ex_openai,
        config: [
          base_url: "https://api.openai.com/v1",
          timeout: 60_000
        ]
  """

  @version Mix.Project.config()[:version]

  alias ExOpenAI.{Chat, Client, Responses}

  @doc """
  Returns the library version.

  ## Examples

      iex> is_binary(ExOpenAI.version())
      true
  """
  @spec version() :: String.t()
  def version, do: @version

  @doc """
  Creates a new OpenAI API client with Bearer token authentication.

  See `ExOpenAI.Client.new/2` for all options (`plug`, `organization`,
  `project`, `store`, `retry`, `base_url`, ...).

  ## Examples

      client = ExOpenAI.new("sk-...")

      # HIPAA / ZDR friendly:
      client = ExOpenAI.new("sk-...", store: false)

      # Testing with Req.Test
      client = ExOpenAI.new("sk-test", plug: {Req.Test, MyStub})
  """
  @spec new(String.t(), keyword()) :: Client.client()
  def new(api_key, opts \\ []) do
    Client.new(api_key, opts)
  end

  @doc """
  Creates a client authenticated with an organization Admin API key.

  Needed for the admin endpoints (`GET /organization/*` and friends) in
  Phase 4. See `ExOpenAI.Client.admin_client/2`.
  """
  @spec admin_client(String.t(), keyword()) :: Client.client()
  def admin_client(admin_api_key, opts \\ []) do
    Client.admin_client(admin_api_key, opts)
  end

  @doc """
  Performs a health check (`GET /models`) on the client.

  See `ExOpenAI.Client.healthcheck/1`.
  """
  defdelegate healthcheck(client), to: Client

  @doc """
  Performs a `GET` request against the API.

  See `ExOpenAI.Client.get/3`.
  """
  @spec get(Client.client(), String.t(), keyword()) :: Client.response()
  def get(client, path, opts \\ []) do
    Client.get(client, path, opts)
  end

  @doc """
  Performs a JSON `POST` request against the API.

  See `ExOpenAI.Client.post/4`.
  """
  @spec post(Client.client(), String.t(), map(), keyword()) :: Client.response()
  def post(client, path, params, opts \\ []) do
    Client.post(client, path, params, opts)
  end

  @doc """
  Performs a `multipart/form-data` `POST` against the API.

  See `ExOpenAI.Client.post_multipart/4`.
  """
  @spec post_multipart(Client.client(), String.t(), [Client.multipart_part()], keyword()) ::
          Client.response()
  def post_multipart(client, path, parts, opts \\ []) do
    Client.post_multipart(client, path, parts, opts)
  end

  @doc """
  Performs a `DELETE` request against the API.

  See `ExOpenAI.Client.delete/3`.
  """
  @spec delete(Client.client(), String.t(), keyword()) :: Client.response()
  def delete(client, path, opts \\ []) do
    Client.delete(client, path, opts)
  end

  # ---------------------------------------------------------------------------
  # Responses API (/responses) — see ExOpenAI.Responses
  # ---------------------------------------------------------------------------

  @doc """
  Creates a model response via the Responses API (`POST /responses`).

  See `ExOpenAI.Responses.create/3`.
  """
  @spec create_response(Client.client(), map(), keyword()) :: Client.response()
  def create_response(client, params, opts \\ []) do
    Responses.create(client, params, opts)
  end

  @doc """
  Streams a response via the Responses API, invoking `callback` per SSE
  event (`POST /responses` with `"stream" => true`).

  See `ExOpenAI.Responses.stream/4`.
  """
  @spec stream_response(Client.client(), map(), (map() -> any()), keyword()) ::
          :ok | {:error, term()}
  def stream_response(client, params, callback, opts \\ []) do
    Responses.stream(client, params, callback, opts)
  end

  @doc """
  Retrieves a model response (`GET /responses/{response_id}`).

  See `ExOpenAI.Responses.retrieve/3`.
  """
  @spec get_response(Client.client(), String.t(), keyword()) ::
          {:ok, term()} | :ok | {:error, term()}
  def get_response(client, response_id, opts \\ []) do
    Responses.retrieve(client, response_id, opts)
  end

  @doc """
  Deletes a response (`DELETE /responses/{response_id}`).

  See `ExOpenAI.Responses.delete/3`.
  """
  @spec delete_response(Client.client(), String.t(), keyword()) :: Client.response()
  def delete_response(client, response_id, opts \\ []) do
    Responses.delete(client, response_id, opts)
  end

  @doc """
  Cancels an in-progress response (`POST /responses/{response_id}/cancel`).

  See `ExOpenAI.Responses.cancel/3`.
  """
  @spec cancel_response(Client.client(), String.t(), keyword()) :: Client.response()
  def cancel_response(client, response_id, opts \\ []) do
    Responses.cancel(client, response_id, opts)
  end

  @doc """
  Lists the input items of a response
  (`GET /responses/{response_id}/input_items`).

  See `ExOpenAI.Responses.list_input_items/3`.
  """
  @spec list_input_items(Client.client(), String.t(), keyword()) :: Client.response()
  def list_input_items(client, response_id, opts \\ []) do
    Responses.list_input_items(client, response_id, opts)
  end

  @doc """
  Gets input token counts without running the model
  (`POST /responses/input_tokens`).

  See `ExOpenAI.Responses.input_tokens/3`.
  """
  @spec input_tokens(Client.client(), map(), keyword()) :: Client.response()
  def input_tokens(client, params, opts \\ []) do
    Responses.input_tokens(client, params, opts)
  end

  @doc """
  Compacts a conversation (`POST /responses/compact`).

  See `ExOpenAI.Responses.compact/3`.
  """
  @spec compact_response(Client.client(), map(), keyword()) :: Client.response()
  def compact_response(client, params, opts \\ []) do
    Responses.compact(client, params, opts)
  end

  @doc """
  Extracts the concatenated output text from a Responses API response.

  See `ExOpenAI.Responses.extract_output_text/1`.
  """
  @spec extract_output_text(map()) :: String.t() | nil
  def extract_output_text(response) do
    Responses.extract_output_text(response)
  end

  # ---------------------------------------------------------------------------
  # Chat Completions API (/chat/completions) — see ExOpenAI.Chat
  # ---------------------------------------------------------------------------

  @doc """
  Creates a chat completion via the Chat Completions API
  (`POST /chat/completions`).

  See `ExOpenAI.Chat.create/3`.
  """
  @spec create_chat_completion(Client.client(), map(), keyword()) :: Client.response()
  defdelegate create_chat_completion(client, params, opts \\ []), to: Chat, as: :create

  @doc """
  Streams a chat completion via the Chat Completions API, invoking
  `callback` per SSE chunk (`POST /chat/completions` with `"stream" => true`;
  pass `include_usage: true` for `"stream_options" => %{"include_usage" => true}`).

  See `ExOpenAI.Chat.stream/4`.
  """
  @spec stream_chat_completion(Client.client(), map(), (map() -> any()), keyword()) ::
          :ok | {:error, term()}
  defdelegate stream_chat_completion(client, params, callback, opts \\ []), to: Chat, as: :stream

  @doc """
  Lists stored chat completions (`GET /chat/completions`).

  See `ExOpenAI.Chat.list/2`.
  """
  @spec list_chat_completions(Client.client(), keyword()) :: Client.response()
  defdelegate list_chat_completions(client, opts \\ []), to: Chat, as: :list

  @doc """
  Retrieves a stored chat completion
  (`GET /chat/completions/{completion_id}`).

  See `ExOpenAI.Chat.retrieve/3`.
  """
  @spec get_chat_completion(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate get_chat_completion(client, completion_id, opts \\ []), to: Chat, as: :retrieve

  @doc """
  Updates a stored chat completion
  (`POST /chat/completions/{completion_id}`).

  See `ExOpenAI.Chat.update/4`.
  """
  @spec update_chat_completion(Client.client(), String.t(), map(), keyword()) ::
          Client.response()
  defdelegate update_chat_completion(client, completion_id, params, opts \\ []),
    to: Chat,
    as: :update

  @doc """
  Deletes a stored chat completion
  (`DELETE /chat/completions/{completion_id}`).

  See `ExOpenAI.Chat.delete/3`.
  """
  @spec delete_chat_completion(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate delete_chat_completion(client, completion_id, opts \\ []), to: Chat, as: :delete

  @doc """
  Lists the messages of a stored chat completion
  (`GET /chat/completions/{completion_id}/messages`).

  See `ExOpenAI.Chat.list_messages/3`.
  """
  @spec list_chat_completion_messages(Client.client(), String.t(), keyword()) ::
          Client.response()
  defdelegate list_chat_completion_messages(client, completion_id, opts \\ []),
    to: Chat,
    as: :list_messages

  @doc """
  Builds a user message map for the Chat Completions API.

  See `ExOpenAI.Chat.user_message/1`.
  """
  @spec user_message(String.t()) :: map()
  defdelegate user_message(content), to: Chat

  @doc """
  Builds a system message map for the Chat Completions API.

  See `ExOpenAI.Chat.system_message/1`.
  """
  @spec system_message(String.t()) :: map()
  defdelegate system_message(content), to: Chat

  @doc """
  Builds a developer message map for the Chat Completions API.

  See `ExOpenAI.Chat.developer_message/1`.
  """
  @spec developer_message(String.t()) :: map()
  defdelegate developer_message(content), to: Chat

  @doc """
  Builds an assistant message map for the Chat Completions API.

  See `ExOpenAI.Chat.assistant_message/1`.
  """
  @spec assistant_message(String.t()) :: map()
  defdelegate assistant_message(content), to: Chat

  @doc """
  Builds a tool result message map for the Chat Completions API.

  See `ExOpenAI.Chat.tool_result_message/2`.
  """
  @spec tool_result_message(String.t(), String.t()) :: map()
  defdelegate tool_result_message(tool_call_id, content), to: Chat

  @doc """
  Extracts the content from the first choice's message of a chat
  completion.

  See `ExOpenAI.Chat.extract_content/1`.
  """
  @spec extract_content(map()) :: String.t() | nil
  defdelegate extract_content(response), to: Chat

  @doc """
  Extracts the tool calls from the first choice's message of a chat
  completion.

  See `ExOpenAI.Chat.extract_tool_calls/1`.
  """
  @spec extract_tool_calls(map()) :: [map()]
  defdelegate extract_tool_calls(response), to: Chat

  @doc """
  Extracts the token usage from a chat completion.

  See `ExOpenAI.Chat.extract_usage/1`.
  """
  @spec extract_usage(map()) :: map() | nil
  defdelegate extract_usage(response), to: Chat

  @doc """
  Extracts the finish reason from the first choice of a chat completion.

  See `ExOpenAI.Chat.extract_finish_reason/1`.
  """
  @spec extract_finish_reason(map()) :: String.t() | nil
  defdelegate extract_finish_reason(response), to: Chat
end

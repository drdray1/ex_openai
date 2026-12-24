defmodule ExOpenAI do
  @moduledoc """
  Elixir client for the OpenAI API.

  `ex_openai` is a thin, `Req`-based client for the OpenAI REST API, built
  against the official OpenAI OpenAPI 3.1 spec (see `docs/openapi-surface.md`
  for the full list of active endpoints) and following the same conventions as
  [`ex_grok`](https://github.com/drdray1/ex_grok).

  This is the initial scaffold. Endpoint modules are added phase by phase
  (see the README roadmap), and each phase adds its top-level delegates
  here; the Responses API (`ExOpenAI.Responses`), the Chat Completions API
  (`ExOpenAI.Chat`), the Conversations API (`ExOpenAI.Conversations`),
  Models (`ExOpenAI.Models`), Embeddings (`ExOpenAI.Embeddings`),
  Moderations (`ExOpenAI.Moderations`), Audio (`ExOpenAI.Audio`), Files
  & Uploads (`ExOpenAI.Files`, `ExOpenAI.Uploads`), Vector Stores
  (`ExOpenAI.VectorStores`), Images (`ExOpenAI.Images`), Batches
  (`ExOpenAI.Batches`), the Realtime API and its WebSocket session
  (`ExOpenAI.Realtime`, `ExOpenAI.Realtime.Connection`), the agent
  Live API (`ExOpenAI.Live`), Webhooks (`ExOpenAI.Webhooks`), the
  Agents API (`ExOpenAI.Agents` and the `ExOpenAI.Agents.*`
  sub-modules), and Containers, Skills, ChatKit, and Vaults
  (`ExOpenAI.Containers`, `ExOpenAI.Skills`, `ExOpenAI.ChatKit`,
  `ExOpenAI.Vaults`) are implemented.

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

      {:ok, mp3} =
        ExOpenAI.Audio.create_speech(client, %{
          "model" => "gpt-4o-mini-tts",
          "input" => "Hello from OpenAI",
          "voice" => "alloy"
        })

      ExOpenAI.Audio.save(mp3, "hello.mp3")

      {:ok, file} =
        ExOpenAI.upload_file(client, {"examples.jsonl", jsonl}, %{"purpose" => "fine-tune"})

  ## Configuration

  All configuration is optional; sensible defaults are provided:

      config :ex_openai,
        config: [
          base_url: "https://api.openai.com/v1",
          timeout: 60_000
        ]
  """

  @version Mix.Project.config()[:version]

  alias ExOpenAI.{
    Agents,
    Agents.Automations,
    Agents.Environments,
    Agents.HistoryStores,
    Agents.MemoryStores,
    Agents.Sessions,
    Audio,
    Batches,
    Chat,
    ChatKit,
    Client,
    Containers,
    Conversations,
    Embeddings,
    Files,
    Images,
    Live,
    Models,
    Moderations,
    Realtime,
    Responses,
    Skills,
    Uploads,
    Vaults,
    VectorStores,
    Webhooks
  }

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

  # ---------------------------------------------------------------------------
  # Conversations API (/conversations) — see ExOpenAI.Conversations
  # ---------------------------------------------------------------------------

  @doc """
  Creates a conversation (`POST /conversations`).

  See `ExOpenAI.Conversations.create/3`.
  """
  @spec create_conversation(Client.client(), map(), keyword()) :: Client.response()
  defdelegate create_conversation(client, params, opts \\ []), to: Conversations, as: :create

  @doc """
  Retrieves a conversation (`GET /conversations/{conversation_id}`).

  See `ExOpenAI.Conversations.retrieve/3`.
  """
  @spec get_conversation(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate get_conversation(client, conversation_id, opts \\ []),
    to: Conversations,
    as: :retrieve

  @doc """
  Updates a conversation (`POST /conversations/{conversation_id}`).

  See `ExOpenAI.Conversations.update/4`.
  """
  @spec update_conversation(Client.client(), String.t(), map(), keyword()) :: Client.response()
  defdelegate update_conversation(client, conversation_id, params, opts \\ []),
    to: Conversations,
    as: :update

  @doc """
  Deletes a conversation (`DELETE /conversations/{conversation_id}`).

  See `ExOpenAI.Conversations.delete/3`.
  """
  @spec delete_conversation(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate delete_conversation(client, conversation_id, opts \\ []),
    to: Conversations,
    as: :delete

  @doc """
  Appends items to a conversation
  (`POST /conversations/{conversation_id}/items`).

  See `ExOpenAI.Conversations.create_items/4`.
  """
  @spec create_conversation_items(Client.client(), String.t(), map(), keyword()) ::
          Client.response()
  defdelegate create_conversation_items(client, conversation_id, params, opts \\ []),
    to: Conversations,
    as: :create_items

  @doc """
  Lists the items of a conversation
  (`GET /conversations/{conversation_id}/items`).

  See `ExOpenAI.Conversations.list_items/3`.
  """
  @spec list_conversation_items(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate list_conversation_items(client, conversation_id, opts \\ []),
    to: Conversations,
    as: :list_items

  @doc """
  Retrieves a conversation item
  (`GET /conversations/{conversation_id}/items/{item_id}`).

  See `ExOpenAI.Conversations.get_item/4`.
  """
  @spec get_conversation_item(Client.client(), String.t(), String.t(), keyword()) ::
          Client.response()
  defdelegate get_conversation_item(client, conversation_id, item_id, opts \\ []),
    to: Conversations,
    as: :get_item

  @doc """
  Deletes a conversation item
  (`DELETE /conversations/{conversation_id}/items/{item_id}`).

  See `ExOpenAI.Conversations.delete_item/4`.
  """
  @spec delete_conversation_item(Client.client(), String.t(), String.t(), keyword()) ::
          Client.response()
  defdelegate delete_conversation_item(client, conversation_id, item_id, opts \\ []),
    to: Conversations,
    as: :delete_item

  # ---------------------------------------------------------------------------
  # Models API (/models) — see ExOpenAI.Models
  # ---------------------------------------------------------------------------

  @doc """
  Lists the available models (`GET /models`).

  See `ExOpenAI.Models.list/2`.
  """
  @spec list_models(Client.client(), keyword()) :: Client.response()
  defdelegate list_models(client, opts \\ []), to: Models, as: :list

  @doc """
  Retrieves a model (`GET /models/{model}`).

  See `ExOpenAI.Models.retrieve/3`.
  """
  @spec get_model(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate get_model(client, model, opts \\ []), to: Models, as: :retrieve

  @doc """
  Deletes a fine-tuned model (`DELETE /models/{model}`).

  See `ExOpenAI.Models.delete/3`.
  """
  @spec delete_model(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate delete_model(client, model, opts \\ []), to: Models, as: :delete

  @doc """
  Extracts the models list from a `list_models/2` response.

  See `ExOpenAI.Models.extract_models/1`.
  """
  @spec extract_models(map()) :: [map()]
  defdelegate extract_models(response), to: Models

  @doc """
  Extracts model id strings from a `list_models/2` response.

  See `ExOpenAI.Models.extract_model_ids/1`.
  """
  @spec extract_model_ids(map()) :: [String.t()]
  defdelegate extract_model_ids(response), to: Models

  # ---------------------------------------------------------------------------
  # Embeddings API (/embeddings) — see ExOpenAI.Embeddings
  # ---------------------------------------------------------------------------

  @doc """
  Creates embeddings (`POST /embeddings`).

  See `ExOpenAI.Embeddings.create/3`.
  """
  @spec create_embedding(Client.client(), map(), keyword()) :: Client.response()
  defdelegate create_embedding(client, params, opts \\ []), to: Embeddings, as: :create

  # ---------------------------------------------------------------------------
  # Moderations API (/moderations) — see ExOpenAI.Moderations
  # ---------------------------------------------------------------------------

  @doc """
  Classifies input with the moderation model (`POST /moderations`).

  See `ExOpenAI.Moderations.create/3`.
  """
  @spec create_moderation(Client.client(), map(), keyword()) :: Client.response()
  defdelegate create_moderation(client, params, opts \\ []), to: Moderations, as: :create

  # ---------------------------------------------------------------------------
  # Audio API (/audio) — see ExOpenAI.Audio
  # ---------------------------------------------------------------------------

  @doc """
  Synthesizes speech (`POST /audio/speech`); returns raw audio bytes, or
  parsed SSE event maps when `"stream" => true`.

  See `ExOpenAI.Audio.create_speech/3`.
  """
  @spec create_speech(Client.client(), map(), keyword()) ::
          {:ok, binary()} | {:ok, [map()]} | {:error, term()}
  defdelegate create_speech(client, params, opts \\ []), to: Audio, as: :create_speech

  @doc """
  Streams speech synthesis, invoking `callback` per SSE event
  (`POST /audio/speech` with `"stream" => true`).

  See `ExOpenAI.Audio.stream_speech/4`.
  """
  @spec stream_speech(Client.client(), map(), (map() -> any()), keyword()) ::
          :ok | {:error, term()}
  defdelegate stream_speech(client, params, callback, opts \\ []), to: Audio, as: :stream_speech

  @doc """
  Transcribes audio to text (`POST /audio/transcriptions`, multipart).

  See `ExOpenAI.Audio.create_transcription/4`.
  """
  @spec create_transcription(Client.client(), Audio.audio_source(), map(), keyword()) ::
          Client.response()
  defdelegate create_transcription(client, source, params \\ %{}, opts \\ []),
    to: Audio,
    as: :create_transcription

  @doc """
  Creates a voice consent from an uploaded recording
  (`POST /audio/voice_consents`, multipart).

  See `ExOpenAI.Audio.create_voice_consent/4`.
  """
  @spec create_voice_consent(Client.client(), Audio.audio_source(), map(), keyword()) ::
          Client.response()
  defdelegate create_voice_consent(client, source, params \\ %{}, opts \\ []),
    to: Audio,
    as: :create_voice_consent

  @doc """
  Lists voice consents (`GET /audio/voice_consents`).

  See `ExOpenAI.Audio.list_voice_consents/2`.
  """
  @spec list_voice_consents(Client.client(), keyword()) :: Client.response()
  defdelegate list_voice_consents(client, opts \\ []), to: Audio, as: :list_voice_consents

  @doc """
  Retrieves a voice consent (`GET /audio/voice_consents/{consent_id}`).

  See `ExOpenAI.Audio.get_voice_consent/3`.
  """
  @spec get_voice_consent(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate get_voice_consent(client, consent_id, opts \\ []), to: Audio, as: :get_voice_consent

  @doc """
  Updates a voice consent's label (`POST /audio/voice_consents/{consent_id}`).

  See `ExOpenAI.Audio.update_voice_consent/4`.
  """
  @spec update_voice_consent(Client.client(), String.t(), map(), keyword()) ::
          Client.response()
  defdelegate update_voice_consent(client, consent_id, params, opts \\ []),
    to: Audio,
    as: :update_voice_consent

  @doc """
  Deletes a voice consent (`DELETE /audio/voice_consents/{consent_id}`).

  See `ExOpenAI.Audio.delete_voice_consent/3`.
  """
  @spec delete_voice_consent(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate delete_voice_consent(client, consent_id, opts \\ []),
    to: Audio,
    as: :delete_voice_consent

  @doc """
  Creates a custom voice (`POST /audio/voices`); pass `audio_sample:` for
  consent voices, otherwise `params` is a JSON prompt-voice body.

  See `ExOpenAI.Audio.create_voice/3`.
  """
  @spec create_voice(Client.client(), map(), keyword()) :: Client.response()
  defdelegate create_voice(client, params, opts \\ []), to: Audio, as: :create_voice

  @doc """
  Deletes a custom voice (`DELETE /audio/voices/{voice_id}`).

  See `ExOpenAI.Audio.delete_voice/3`.
  """
  @spec delete_voice(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate delete_voice(client, voice_id, opts \\ []), to: Audio, as: :delete_voice

  @doc """
  Writes raw audio bytes (e.g. from `create_speech/3`) to `path`.

  See `ExOpenAI.Audio.save/2`.
  """
  @spec save(binary(), Path.t()) :: :ok | {:error, term()}
  defdelegate save(audio, path), to: Audio

  @doc """
  Extracts the transcript text from a `create_transcription/4` response.

  See `ExOpenAI.Audio.extract_transcript/1`.
  """
  @spec extract_transcript(map()) :: String.t() | nil
  defdelegate extract_transcript(response), to: Audio

  # ---------------------------------------------------------------------------
  # Files API (/files) — see ExOpenAI.Files
  # ---------------------------------------------------------------------------

  @doc """
  Uploads a file (`POST /files`, multipart); `params` carries the
  multipart fields (`"purpose"` and any other parameter the endpoint
  accepts).

  See `ExOpenAI.Files.upload/4`.
  """
  @spec upload_file(Client.client(), Files.file_source(), map(), keyword()) ::
          Client.response()
  defdelegate upload_file(client, source, params \\ %{}, opts \\ []), to: Files, as: :upload

  @doc """
  Splits a large binary into upload parts, uploads them, and completes
  the upload (the `ExOpenAI.Uploads` flow).

  See `ExOpenAI.Files.upload_large/4`.
  """
  @spec upload_large_file(Client.client(), Files.file_source(), map(), keyword()) ::
          Client.response()
  defdelegate upload_large_file(client, source, params \\ %{}, opts \\ []),
    to: Files,
    as: :upload_large

  @doc """
  Lists files (`GET /files`); query parameters (`:purpose`, `:limit`,
  `:order`, `:after`) pass through `params:`.

  See `ExOpenAI.Files.list/2`.
  """
  @spec list_files(Client.client(), keyword()) :: Client.response()
  defdelegate list_files(client, opts \\ []), to: Files, as: :list

  @doc """
  Retrieves a file's metadata (`GET /files/{file_id}`).

  See `ExOpenAI.Files.get/3`.
  """
  @spec get_file(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate get_file(client, file_id, opts \\ []), to: Files, as: :get

  @doc """
  Downloads a file's content as raw bytes (`GET /files/{file_id}/content`).

  See `ExOpenAI.Files.content/3`.
  """
  @spec download_file(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate download_file(client, file_id, opts \\ []), to: Files, as: :content

  @doc """
  Deletes a file (`DELETE /files/{file_id}`).

  See `ExOpenAI.Files.delete/3`.
  """
  @spec delete_file(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate delete_file(client, file_id, opts \\ []), to: Files, as: :delete

  @doc """
  Extracts the file id from a Files API response.

  See `ExOpenAI.Files.extract_file_id/1`.
  """
  @spec extract_file_id(map()) :: String.t() | nil
  defdelegate extract_file_id(response), to: Files

  @doc """
  Extracts the list of file maps from a `list_files/2` response.

  See `ExOpenAI.Files.extract_files/1`.
  """
  @spec extract_files(map()) :: [map()]
  defdelegate extract_files(response), to: Files

  # ---------------------------------------------------------------------------
  # Uploads API (/uploads) — see ExOpenAI.Uploads
  # ---------------------------------------------------------------------------

  @doc """
  Creates an in-progress upload (`POST /uploads`) for a chunked file
  upload.

  See `ExOpenAI.Uploads.create/3`.
  """
  @spec create_upload(Client.client(), map(), keyword()) :: Client.response()
  defdelegate create_upload(client, params, opts \\ []), to: Uploads, as: :create

  @doc """
  Uploads one part of an in-progress upload
  (`POST /uploads/{upload_id}/parts`, multipart).

  See `ExOpenAI.Uploads.add_part/4`.
  """
  @spec add_upload_part(Client.client(), String.t(), binary(), keyword()) :: Client.response()
  defdelegate add_upload_part(client, upload_id, data, opts \\ []), to: Uploads, as: :add_part

  @doc """
  Completes an in-progress upload with the part ids from
  `add_upload_part/4` (`POST /uploads/{upload_id}/complete`).

  See `ExOpenAI.Uploads.complete/4`.
  """
  @spec complete_upload(Client.client(), String.t(), map(), keyword()) :: Client.response()
  defdelegate complete_upload(client, upload_id, params, opts \\ []),
    to: Uploads,
    as: :complete

  @doc """
  Cancels an in-progress upload (`POST /uploads/{upload_id}/cancel`).

  See `ExOpenAI.Uploads.cancel/3`.
  """
  @spec cancel_upload(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate cancel_upload(client, upload_id, opts \\ []), to: Uploads, as: :cancel

  # ---------------------------------------------------------------------------
  # Vector Stores API (/vector_stores) — see ExOpenAI.VectorStores
  # ---------------------------------------------------------------------------

  @doc """
  Lists vector stores (`GET /vector_stores`); query parameters
  (`:limit`, `:order`, `:after`, `:before`, `:filter`) pass through
  `params:`.

  See `ExOpenAI.VectorStores.list/2`.
  """
  @spec list_vector_stores(Client.client(), keyword()) :: Client.response()
  defdelegate list_vector_stores(client, opts \\ []), to: VectorStores, as: :list

  @doc """
  Creates a vector store (`POST /vector_stores`).

  See `ExOpenAI.VectorStores.create/3`.
  """
  @spec create_vector_store(Client.client(), map(), keyword()) :: Client.response()
  defdelegate create_vector_store(client, params, opts \\ []), to: VectorStores, as: :create

  @doc """
  Retrieves a vector store (`GET /vector_stores/{vector_store_id}`).

  See `ExOpenAI.VectorStores.get/3`.
  """
  @spec get_vector_store(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate get_vector_store(client, vector_store_id, opts \\ []),
    to: VectorStores,
    as: :get

  @doc """
  Modifies a vector store (`POST /vector_stores/{vector_store_id}`).

  See `ExOpenAI.VectorStores.update/4`.
  """
  @spec update_vector_store(Client.client(), String.t(), map(), keyword()) :: Client.response()
  defdelegate update_vector_store(client, vector_store_id, params, opts \\ []),
    to: VectorStores,
    as: :update

  @doc """
  Deletes a vector store (`DELETE /vector_stores/{vector_store_id}`).

  See `ExOpenAI.VectorStores.delete/3`.
  """
  @spec delete_vector_store(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate delete_vector_store(client, vector_store_id, opts \\ []),
    to: VectorStores,
    as: :delete

  @doc """
  Lists the files attached to a vector store
  (`GET /vector_stores/{vector_store_id}/files`).

  See `ExOpenAI.VectorStores.list_files/3`.
  """
  @spec list_vector_store_files(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate list_vector_store_files(client, vector_store_id, opts \\ []),
    to: VectorStores,
    as: :list_files

  @doc """
  Attaches an existing file to a vector store
  (`POST /vector_stores/{vector_store_id}/files`); `params` carries
  `"file_id"`, an optional `"chunking_strategy"`, and optional
  `"attributes"`.

  See `ExOpenAI.VectorStores.create_file/4`.
  """
  @spec create_vector_store_file(Client.client(), String.t(), map(), keyword()) ::
          Client.response()
  defdelegate create_vector_store_file(client, vector_store_id, params, opts \\ []),
    to: VectorStores,
    as: :create_file

  @doc """
  Retrieves a vector store file's metadata
  (`GET /vector_stores/{vector_store_id}/files/{file_id}`).

  See `ExOpenAI.VectorStores.get_file/4`.
  """
  @spec get_vector_store_file(Client.client(), String.t(), String.t(), keyword()) ::
          Client.response()
  defdelegate get_vector_store_file(client, vector_store_id, file_id, opts \\ []),
    to: VectorStores,
    as: :get_file

  @doc """
  Updates a vector store file's attributes
  (`POST /vector_stores/{vector_store_id}/files/{file_id}`).

  See `ExOpenAI.VectorStores.update_file/5`.
  """
  @spec update_vector_store_file(
          Client.client(),
          String.t(),
          String.t(),
          map(),
          keyword()
        ) :: Client.response()
  defdelegate update_vector_store_file(client, vector_store_id, file_id, params, opts \\ []),
    to: VectorStores,
    as: :update_file

  @doc """
  Removes a file from a vector store
  (`DELETE /vector_stores/{vector_store_id}/files/{file_id}`).

  See `ExOpenAI.VectorStores.delete_file/4`.
  """
  @spec delete_vector_store_file(Client.client(), String.t(), String.t(), keyword()) ::
          Client.response()
  defdelegate delete_vector_store_file(client, vector_store_id, file_id, opts \\ []),
    to: VectorStores,
    as: :delete_file

  @doc """
  Downloads a vector store file's content as raw bytes
  (`GET /vector_stores/{vector_store_id}/files/{file_id}/content`).

  See `ExOpenAI.VectorStores.content/4`.
  """
  @spec download_vector_store_file(Client.client(), String.t(), String.t(), keyword()) ::
          Client.response()
  defdelegate download_vector_store_file(client, vector_store_id, file_id, opts \\ []),
    to: VectorStores,
    as: :content

  @doc """
  Attaches a batch of files to a vector store
  (`POST /vector_stores/{vector_store_id}/file_batches`); `params`
  carries `"file_ids"`.

  See `ExOpenAI.VectorStores.create_file_batch/4`.
  """
  @spec create_vector_store_file_batch(Client.client(), String.t(), map(), keyword()) ::
          Client.response()
  defdelegate create_vector_store_file_batch(client, vector_store_id, params, opts \\ []),
    to: VectorStores,
    as: :create_file_batch

  @doc """
  Retrieves a vector store file batch
  (`GET /vector_stores/{vector_store_id}/file_batches/{batch_id}`).

  See `ExOpenAI.VectorStores.get_file_batch/4`.
  """
  @spec get_vector_store_file_batch(Client.client(), String.t(), String.t(), keyword()) ::
          Client.response()
  defdelegate get_vector_store_file_batch(client, vector_store_id, batch_id, opts \\ []),
    to: VectorStores,
    as: :get_file_batch

  @doc """
  Cancels a vector store file batch
  (`POST /vector_stores/{vector_store_id}/file_batches/{batch_id}/cancel`).

  See `ExOpenAI.VectorStores.cancel_file_batch/4`.
  """
  @spec cancel_vector_store_file_batch(Client.client(), String.t(), String.t(), keyword()) ::
          Client.response()
  defdelegate cancel_vector_store_file_batch(client, vector_store_id, batch_id, opts \\ []),
    to: VectorStores,
    as: :cancel_file_batch

  @doc """
  Lists the files of a vector store file batch
  (`GET /vector_stores/{vector_store_id}/file_batches/{batch_id}/files`).

  See `ExOpenAI.VectorStores.list_file_batch_files/4`.
  """
  @spec list_vector_store_file_batch_files(Client.client(), String.t(), String.t(), keyword()) ::
          Client.response()
  defdelegate list_vector_store_file_batch_files(client, vector_store_id, batch_id, opts \\ []),
    to: VectorStores,
    as: :list_file_batch_files

  @doc """
  Searches a vector store (`POST /vector_stores/{vector_store_id}/search`);
  `params` carries `"query"` and any of `"filters"`,
  `"max_num_results"`, `"ranking_options"`.

  See `ExOpenAI.VectorStores.search/4`.
  """
  @spec search_vector_store(Client.client(), String.t(), map(), keyword()) :: Client.response()
  defdelegate search_vector_store(client, vector_store_id, params, opts \\ []),
    to: VectorStores,
    as: :search

  @doc """
  Extracts the list of vector store maps from a `list_vector_stores/2`
  response.

  See `ExOpenAI.VectorStores.extract_vector_stores/1`.
  """
  @spec extract_vector_stores(map()) :: [map()]
  defdelegate extract_vector_stores(response), to: VectorStores

  @doc """
  Extracts the list of vector store file maps from a
  `list_vector_store_files/3` or `list_vector_store_file_batch_files/4`
  response.

  See `ExOpenAI.VectorStores.extract_vector_store_files/1`.
  """
  @spec extract_vector_store_files(map()) :: [map()]
  defdelegate extract_vector_store_files(response), to: VectorStores

  # ---------------------------------------------------------------------------
  # Images API (/images) — see ExOpenAI.Images
  # ---------------------------------------------------------------------------

  @doc """
  Generates images from a text prompt (`POST /images/generations`);
  `params` carries `"model"`, `"prompt"`, `"size"`, `"quality"`, `"n"`,
  `"stream"`, `"partial_images"`, and any other parameter the endpoint
  accepts. A `"stream" => true` response of partial-image events comes back
  as `{:ok, [events]}`.

  See `ExOpenAI.Images.create_image/3`.
  """
  @spec create_image(Client.client(), map(), keyword()) ::
          {:ok, term()} | {:ok, [map()]} | {:error, term()}
  defdelegate create_image(client, params, opts \\ []), to: Images

  @doc """
  Streams image generation, invoking `callback` for each SSE event
  (`image_generation.partial_image` / `image_generation.completed`) as it
  arrives (`POST /images/generations` with `"stream" => true`).

  See `ExOpenAI.Images.stream_image/4`.
  """
  @spec stream_image(Client.client(), map(), (map() -> any()), keyword()) ::
          :ok | {:error, term()}
  defdelegate stream_image(client, params, callback, opts \\ []), to: Images

  @doc """
  Creates an edited or extended image from one or more source images
  (`POST /images/edits`). `images` is an image source or a list of them
  (paths, `{:file, path}`, `{filename, contents}`, or
  `{:content, bytes, filename}`), sent as repeated `image[]` multipart
  parts; a `mask:` option uploads the optional mask part. Reference maps or
  `nil` send a JSON body with file references instead. With `callback:` the
  request streams `image_edit.partial_image` / `image_edit.completed`
  events to it.

  See `ExOpenAI.Images.create_image_edit/4`.
  """
  @spec create_image_edit(Client.client(), term(), map(), keyword()) ::
          {:ok, term()} | {:ok, [map()]} | {:error, term()}
  defdelegate create_image_edit(client, images, params \\ %{}, opts \\ []), to: Images

  @doc """
  Extracts the generated image list from an Images API response.

  See `ExOpenAI.Images.extract_images/1`.
  """
  @spec extract_images(map()) :: [map()]
  defdelegate extract_images(response), to: Images

  @doc """
  Extracts image URLs from an Images API response.

  See `ExOpenAI.Images.extract_image_urls/1`.
  """
  @spec extract_image_urls(map()) :: [String.t()]
  defdelegate extract_image_urls(response), to: Images

  @doc """
  Extracts base64 image payloads from an Images API response.

  See `ExOpenAI.Images.extract_image_b64/1`.
  """
  @spec extract_image_b64(map()) :: [String.t()]
  defdelegate extract_image_b64(response), to: Images

  @doc """
  Maps an image API result to `{:ok, body}` or `{:error, %ExOpenAI.Error{}}`.

  See `ExOpenAI.Images.handle_image_response/1`.
  """
  @spec handle_image_response({:ok, Req.Response.t()} | {:error, term()}) ::
          {:ok, term()} | {:error, ExOpenAI.Error.t()}
  defdelegate handle_image_response(result), to: Images

  # ---------------------------------------------------------------------------
  # Batches API (/batches) — see ExOpenAI.Batches
  # ---------------------------------------------------------------------------

  @doc """
  Creates a batch (`POST /batches`); `params` carries `"input_file_id"`,
  `"endpoint"`, `"completion_window"`, and optional `"metadata"`.

  See `ExOpenAI.Batches.create/3`.
  """
  @spec create_batch(Client.client(), map(), keyword()) :: Client.response()
  defdelegate create_batch(client, params, opts \\ []), to: Batches, as: :create

  @doc """
  Lists batches (`GET /batches`); the `after` and `limit` query
  parameters pass through `params:`.

  See `ExOpenAI.Batches.list/2`.
  """
  @spec list_batches(Client.client(), keyword()) :: Client.response()
  defdelegate list_batches(client, opts \\ []), to: Batches, as: :list

  @doc """
  Retrieves a batch (`GET /batches/{batch_id}`).

  See `ExOpenAI.Batches.get/3`.
  """
  @spec get_batch(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate get_batch(client, batch_id, opts \\ []), to: Batches, as: :get

  @doc """
  Cancels a batch (`POST /batches/{batch_id}/cancel`); cancelling an
  already finished batch is a 400 from the API.

  See `ExOpenAI.Batches.cancel/3`.
  """
  @spec cancel_batch(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate cancel_batch(client, batch_id, opts \\ []), to: Batches, as: :cancel

  @doc """
  Polls a batch until it reaches a terminal status (`"completed"`,
  `"failed"`, `"expired"`, or `"cancelled"`).

  See `ExOpenAI.Batches.await/3`.
  """
  @spec await_batch(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate await_batch(client, batch_id, opts \\ []), to: Batches, as: :await

  @doc """
  Extracts the list of batch maps from a `list_batches/2` response.

  See `ExOpenAI.Batches.extract_batches/1`.
  """
  @spec extract_batches(map()) :: [map()]
  defdelegate extract_batches(response), to: Batches

  # ---------------------------------------------------------------------------
  # Realtime API (/realtime) — see ExOpenAI.Realtime
  # ---------------------------------------------------------------------------

  @doc """
  Creates a realtime call (`POST /realtime/calls`); `sdp` is the SDP offer
  text, sent as an `application/sdp` body. Pass `session:` to switch the
  request to multipart form data carrying the offer plus the JSON-encoded
  session configuration.

  See `ExOpenAI.Realtime.create_call/3`.
  """
  @spec create_realtime_call(Client.client(), binary(), keyword()) :: Client.response()
  defdelegate create_realtime_call(client, sdp, opts \\ []), to: Realtime, as: :create_call

  @doc """
  Accepts a realtime call (`POST /realtime/calls/{call_id}/accept`);
  `params` passes through as the JSON body and defaults to `%{}`.

  See `ExOpenAI.Realtime.accept_call/4`.
  """
  @spec accept_realtime_call(Client.client(), String.t(), map(), keyword()) :: Client.response()
  defdelegate accept_realtime_call(client, call_id, params \\ %{}, opts \\ []),
    to: Realtime,
    as: :accept_call

  @doc """
  Hangs up a realtime call (`POST /realtime/calls/{call_id}/hangup`).

  See `ExOpenAI.Realtime.hangup_call/3`.
  """
  @spec hangup_realtime_call(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate hangup_realtime_call(client, call_id, opts \\ []), to: Realtime, as: :hangup_call

  @doc """
  Refers (transfers) a realtime call (`POST /realtime/calls/{call_id}/refer`).

  See `ExOpenAI.Realtime.refer_call/4`.
  """
  @spec refer_realtime_call(Client.client(), String.t(), map(), keyword()) :: Client.response()
  defdelegate refer_realtime_call(client, call_id, params \\ %{}, opts \\ []),
    to: Realtime,
    as: :refer_call

  @doc """
  Rejects a realtime call (`POST /realtime/calls/{call_id}/reject`).

  See `ExOpenAI.Realtime.reject_call/4`.
  """
  @spec reject_realtime_call(Client.client(), String.t(), map(), keyword()) :: Client.response()
  defdelegate reject_realtime_call(client, call_id, params \\ %{}, opts \\ []),
    to: Realtime,
    as: :reject_call

  @doc """
  Creates a realtime client secret (`POST /realtime/client_secrets`) — the
  short-lived secret clients present when connecting to the realtime
  WebSocket.

  See `ExOpenAI.Realtime.create_client_secret/3`.
  """
  @spec create_realtime_client_secret(Client.client(), map(), keyword()) :: Client.response()
  defdelegate create_realtime_client_secret(client, params, opts \\ []),
    to: Realtime,
    as: :create_client_secret

  @doc """
  Creates a realtime session (`POST /realtime/sessions`).

  See `ExOpenAI.Realtime.create_session/3`.
  """
  @spec create_realtime_session(Client.client(), map(), keyword()) :: Client.response()
  defdelegate create_realtime_session(client, params, opts \\ []),
    to: Realtime,
    as: :create_session

  @doc """
  Creates a realtime transcription session
  (`POST /realtime/transcription_sessions`).

  See `ExOpenAI.Realtime.create_transcription_session/3`.
  """
  @spec create_realtime_transcription_session(Client.client(), map(), keyword()) ::
          Client.response()
  defdelegate create_realtime_transcription_session(client, params, opts \\ []),
    to: Realtime,
    as: :create_transcription_session

  @doc """
  Creates a realtime translation client secret
  (`POST /realtime/translations/client_secrets`).

  See `ExOpenAI.Realtime.create_translation_client_secret/3`.
  """
  @spec create_realtime_translation_client_secret(Client.client(), map(), keyword()) ::
          Client.response()
  defdelegate create_realtime_translation_client_secret(client, params, opts \\ []),
    to: Realtime,
    as: :create_translation_client_secret

  @doc """
  Builds a `session.update` client event wrapping the given session
  configuration map (realtime WebSocket codec).

  See `ExOpenAI.Realtime.session_update/1`.
  """
  @spec realtime_session_update(map()) :: map()
  defdelegate realtime_session_update(config), to: Realtime, as: :session_update

  @doc """
  Builds an `input_audio_buffer.append` client event carrying
  base64-encoded PCM audio (realtime WebSocket codec).

  See `ExOpenAI.Realtime.append_audio_event/1`.
  """
  @spec realtime_append_audio_event(binary()) :: map()
  defdelegate realtime_append_audio_event(pcm), to: Realtime, as: :append_audio_event

  @doc """
  Builds an `input_audio_buffer.commit` client event (manual turn end;
  realtime WebSocket codec).

  See `ExOpenAI.Realtime.commit_event/0`.
  """
  @spec realtime_commit_event() :: map()
  defdelegate realtime_commit_event(), to: Realtime, as: :commit_event

  @doc """
  Builds a `response.create` client event, optionally carrying a response
  configuration map (realtime WebSocket codec).

  See `ExOpenAI.Realtime.create_response_event/1`.
  """
  @spec realtime_create_response_event(map()) :: map()
  defdelegate realtime_create_response_event(config \\ %{}),
    to: Realtime,
    as: :create_response_event

  @doc """
  Builds a `conversation.item.create` client event carrying a user text
  message (realtime WebSocket codec).

  See `ExOpenAI.Realtime.text_item/1`.
  """
  @spec realtime_text_item(String.t()) :: map()
  defdelegate realtime_text_item(text), to: Realtime, as: :text_item

  @doc """
  Builds a `conversation.item.create` client event returning a
  function/tool result (realtime WebSocket codec).

  See `ExOpenAI.Realtime.function_call_output/2`.
  """
  @spec realtime_function_call_output(String.t(), String.t()) :: map()
  defdelegate realtime_function_call_output(call_id, output),
    to: Realtime,
    as: :function_call_output

  @doc """
  Encodes a client event map to a JSON string for the wire (realtime
  WebSocket codec).

  See `ExOpenAI.Realtime.encode/1`.
  """
  @spec realtime_encode_event(map()) :: String.t()
  defdelegate realtime_encode_event(event), to: Realtime, as: :encode

  @doc """
  Parses a realtime server event — a JSON string is decoded, a map passes
  through (realtime WebSocket codec).

  See `ExOpenAI.Realtime.parse_event/1`.
  """
  @spec realtime_parse_event(binary() | map()) :: {:ok, map()} | {:error, term()}
  defdelegate realtime_parse_event(event), to: Realtime, as: :parse_event

  @doc """
  Extracts base64 audio from a `response.output_audio.delta` event, or nil
  (realtime WebSocket codec).

  See `ExOpenAI.Realtime.audio_delta/1`.
  """
  @spec realtime_audio_delta(map()) :: String.t() | nil
  defdelegate realtime_audio_delta(event), to: Realtime, as: :audio_delta

  @doc """
  Returns the `type` of a realtime server event, or nil (realtime
  WebSocket codec).

  See `ExOpenAI.Realtime.event_type/1`.
  """
  @spec realtime_event_type(map()) :: String.t() | nil
  defdelegate realtime_event_type(event), to: Realtime, as: :event_type

  @doc """
  Opens a realtime Voice Agent WebSocket session.

  See `ExOpenAI.Realtime.Connection` for options and `ExOpenAI.Realtime`
  for the event builders/parsers.
  """
  defdelegate realtime_connect(opts), to: ExOpenAI.Realtime.Connection, as: :connect

  # ---------------------------------------------------------------------------
  # Live API (/live/sessions) — see ExOpenAI.Live
  # ---------------------------------------------------------------------------

  @doc """
  Creates a Live session (`POST /live/sessions`); an agent phone call you
  orchestrate through the Live API.

  See `ExOpenAI.Live.create_session/3`.
  """
  @spec create_live_session(Client.client(), map(), keyword()) :: Client.response()
  defdelegate create_live_session(client, params, opts \\ []), to: Live, as: :create_session

  @doc """
  Accepts a Live session (`POST /live/sessions/{session_id}/accept`).

  See `ExOpenAI.Live.accept_session/4`.
  """
  @spec accept_live_session(Client.client(), String.t(), map(), keyword()) :: Client.response()
  defdelegate accept_live_session(client, session_id, params \\ %{}, opts \\ []),
    to: Live,
    as: :accept_session

  @doc """
  Forks a Live session (`POST /live/sessions/{session_id}/fork`);
  `params` carries the fork configuration.

  See `ExOpenAI.Live.fork_session/4`.
  """
  @spec fork_live_session(Client.client(), String.t(), map(), keyword()) :: Client.response()
  defdelegate fork_live_session(client, session_id, params, opts \\ []),
    to: Live,
    as: :fork_session

  @doc """
  Hangs up a Live session (`POST /live/sessions/{session_id}/hangup`).

  See `ExOpenAI.Live.hangup_session/3`.
  """
  @spec hangup_live_session(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate hangup_live_session(client, session_id, opts \\ []), to: Live, as: :hangup_session

  @doc """
  Refers (transfers) a Live session (`POST /live/sessions/{session_id}/refer`).

  See `ExOpenAI.Live.refer_session/4`.
  """
  @spec refer_live_session(Client.client(), String.t(), map(), keyword()) :: Client.response()
  defdelegate refer_live_session(client, session_id, params \\ %{}, opts \\ []),
    to: Live,
    as: :refer_session

  @doc """
  Rejects a Live session (`POST /live/sessions/{session_id}/reject`).

  See `ExOpenAI.Live.reject_session/4`.
  """
  @spec reject_live_session(Client.client(), String.t(), map(), keyword()) :: Client.response()
  defdelegate reject_live_session(client, session_id, params \\ %{}, opts \\ []),
    to: Live,
    as: :reject_session

  @doc """
  Downloads a Live session's call recording as raw audio bytes
  (`GET /live/sessions/{session_id}/content`).

  See `ExOpenAI.Live.content/3`.
  """
  @spec download_live_recording(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate download_live_recording(client, session_id, opts \\ []),
    to: Live,
    as: :content

  # ---------------------------------------------------------------------------
  # Webhooks API (/webhook_endpoints, /webhook_event_types) —
  # see ExOpenAI.Webhooks
  # ---------------------------------------------------------------------------

  @doc """
  Lists webhook endpoints (`GET /webhook_endpoints`); query parameters
  pass through `params:`.

  See `ExOpenAI.Webhooks.list/2`.
  """
  @spec list_webhook_endpoints(Client.client(), keyword()) :: Client.response()
  defdelegate list_webhook_endpoints(client, opts \\ []), to: Webhooks, as: :list

  @doc """
  Creates a webhook endpoint (`POST /webhook_endpoints`); `params`
  carries `"url"`, `"description"`, and `"events"`. The response carries
  the endpoint's signing secret in `"secret"`, shown exactly once.

  See `ExOpenAI.Webhooks.create/3`.
  """
  @spec create_webhook_endpoint(Client.client(), map(), keyword()) :: Client.response()
  defdelegate create_webhook_endpoint(client, params, opts \\ []), to: Webhooks, as: :create

  @doc """
  Retrieves a webhook endpoint
  (`GET /webhook_endpoints/{webhook_endpoint_id}`).

  See `ExOpenAI.Webhooks.get/3`.
  """
  @spec get_webhook_endpoint(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate get_webhook_endpoint(client, webhook_endpoint_id, opts \\ []),
    to: Webhooks,
    as: :get

  @doc """
  Updates a webhook endpoint
  (`POST /webhook_endpoints/{webhook_endpoint_id}`).

  See `ExOpenAI.Webhooks.update/4`.
  """
  @spec update_webhook_endpoint(Client.client(), String.t(), map(), keyword()) ::
          Client.response()
  defdelegate update_webhook_endpoint(client, webhook_endpoint_id, params, opts \\ []),
    to: Webhooks,
    as: :update

  @doc """
  Deletes a webhook endpoint
  (`DELETE /webhook_endpoints/{webhook_endpoint_id}`).

  See `ExOpenAI.Webhooks.delete/3`.
  """
  @spec delete_webhook_endpoint(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate delete_webhook_endpoint(client, webhook_endpoint_id, opts \\ []),
    to: Webhooks,
    as: :delete

  @doc """
  Rotates a webhook endpoint's signing secret
  (`POST /webhook_endpoints/{webhook_endpoint_id}/rotate_secret`); the
  response carries the new secret in `"secret"`, shown exactly once.

  See `ExOpenAI.Webhooks.rotate_secret/4`.
  """
  @spec rotate_webhook_endpoint_secret(Client.client(), String.t(), map(), keyword()) ::
          Client.response()
  defdelegate rotate_webhook_endpoint_secret(
                client,
                webhook_endpoint_id,
                params \\ %{},
                opts \\ []
              ),
              to: Webhooks,
              as: :rotate_secret

  @doc """
  Sends a test event through a webhook endpoint
  (`POST /webhook_endpoints/{webhook_endpoint_id}/test`); `params`
  carries the event to deliver.

  See `ExOpenAI.Webhooks.test/4`.
  """
  @spec test_webhook_endpoint(Client.client(), String.t(), map(), keyword()) :: Client.response()
  defdelegate test_webhook_endpoint(client, webhook_endpoint_id, params \\ %{}, opts \\ []),
    to: Webhooks,
    as: :test

  @doc """
  Lists the webhook event types (`GET /webhook_event_types`).

  See `ExOpenAI.Webhooks.list_event_types/2`.
  """
  @spec list_webhook_event_types(Client.client(), keyword()) :: Client.response()
  defdelegate list_webhook_event_types(client, opts \\ []), to: Webhooks, as: :list_event_types

  @doc """
  Extracts the list of webhook endpoint maps from a
  `list_webhook_endpoints/2` response.

  See `ExOpenAI.Webhooks.extract_webhook_endpoints/1`.
  """
  @spec extract_webhook_endpoints(map()) :: [map()]
  defdelegate extract_webhook_endpoints(response), to: Webhooks

  @doc """
  Extracts the list of webhook event type maps from a
  `list_webhook_event_types/2` response.

  See `ExOpenAI.Webhooks.extract_webhook_event_types/1`.
  """
  @spec extract_webhook_event_types(map()) :: [map()]
  defdelegate extract_webhook_event_types(response), to: Webhooks

  @doc """
  Verifies the Standard Webhooks signature headers of an incoming
  webhook against an endpoint's signing secret; `body` is the raw
  request body and `headers` a list of `{name, value}` tuples or a map.

  See `ExOpenAI.Webhooks.verify_signature/4`.
  """
  @spec verify_webhook_signature(
          binary(),
          [{String.t() | atom(), String.t()}] | %{(String.t() | atom()) => String.t()},
          String.t(),
          keyword()
        ) :: :ok | {:error, atom()}
  defdelegate verify_webhook_signature(body, headers, secret, opts \\ []),
    to: Webhooks,
    as: :verify_signature

  # ---------------------------------------------------------------------------
  # Agents API (/agents) — see ExOpenAI.Agents and ExOpenAI.Agents.*
  # ---------------------------------------------------------------------------

  @doc """
  Lists agents (`GET /agents`); query parameters pass through `params:`.

  See `ExOpenAI.Agents.list/2`.
  """
  @spec list_agents(Client.client(), keyword()) :: Client.response()
  defdelegate list_agents(client, opts \\ []), to: Agents, as: :list

  @doc """
  Creates an agent (`POST /agents`); `params` carries the agent
  configuration ("name", "model", "instructions", ...).

  See `ExOpenAI.Agents.create/3`.
  """
  @spec create_agent(Client.client(), map(), keyword()) :: Client.response()
  defdelegate create_agent(client, params, opts \\ []), to: Agents, as: :create

  @doc """
  Retrieves an agent (`GET /agents/{agent_id}`).

  See `ExOpenAI.Agents.retrieve/3`.
  """
  @spec retrieve_agent(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate retrieve_agent(client, agent_id, opts \\ []), to: Agents, as: :retrieve

  @doc """
  Updates an agent (`POST /agents/{agent_id}`); `params` carries the
  fields to change.

  See `ExOpenAI.Agents.update/4`.
  """
  @spec update_agent(Client.client(), String.t(), map(), keyword()) :: Client.response()
  defdelegate update_agent(client, agent_id, params, opts \\ []), to: Agents, as: :update

  @doc """
  Deletes an agent (`DELETE /agents/{agent_id}`).

  See `ExOpenAI.Agents.delete/3`.
  """
  @spec delete_agent(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate delete_agent(client, agent_id, opts \\ []), to: Agents, as: :delete

  @doc """
  Creates an automation (`POST /agents/automations`); `params` carries
  the automation configuration (agent, trigger, input).

  See `ExOpenAI.Agents.Automations.create/3`.
  """
  @spec create_agent_automation(Client.client(), map(), keyword()) :: Client.response()
  defdelegate create_agent_automation(client, params, opts \\ []),
    to: Automations,
    as: :create

  @doc """
  Lists automations (`GET /agents/automations`); query parameters pass
  through `params:`.

  See `ExOpenAI.Agents.Automations.list/2`.
  """
  @spec list_agent_automations(Client.client(), keyword()) :: Client.response()
  defdelegate list_agent_automations(client, opts \\ []),
    to: Automations,
    as: :list

  @doc """
  Gets an automation
  (`GET /agents/automations/{automation_id}`).

  See `ExOpenAI.Agents.Automations.get/3`.
  """
  @spec get_agent_automation(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate get_agent_automation(client, automation_id, opts \\ []),
    to: Automations,
    as: :get

  @doc """
  Updates an automation
  (`POST /agents/automations/{automation_id}`); `params` carries the
  fields to change.

  See `ExOpenAI.Agents.Automations.update/4`.
  """
  @spec update_agent_automation(Client.client(), String.t(), map(), keyword()) ::
          Client.response()
  defdelegate update_agent_automation(client, automation_id, params, opts \\ []),
    to: Automations,
    as: :update

  @doc """
  Deletes an automation
  (`DELETE /agents/automations/{automation_id}`).

  See `ExOpenAI.Agents.Automations.delete/3`.
  """
  @spec delete_agent_automation(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate delete_agent_automation(client, automation_id, opts \\ []),
    to: Automations,
    as: :delete

  @doc """
  Pauses an automation
  (`POST /agents/automations/{automation_id}/pause`).

  See `ExOpenAI.Agents.Automations.pause/3`.
  """
  @spec pause_agent_automation(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate pause_agent_automation(client, automation_id, opts \\ []),
    to: Automations,
    as: :pause

  @doc """
  Resumes an automation
  (`POST /agents/automations/{automation_id}/resume`).

  See `ExOpenAI.Agents.Automations.resume/3`.
  """
  @spec resume_agent_automation(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate resume_agent_automation(client, automation_id, opts \\ []),
    to: Automations,
    as: :resume

  @doc """
  Invokes an automation
  (`POST /agents/automations/{automation_id}/invocations`); triggers one
  run now and returns its invocation object.

  See `ExOpenAI.Agents.Automations.create_invocation/3`.
  """
  @spec create_agent_automation_invocation(Client.client(), String.t(), keyword()) ::
          Client.response()
  defdelegate create_agent_automation_invocation(client, automation_id, opts \\ []),
    to: Automations,
    as: :create_invocation

  @doc """
  Lists automation invocations
  (`GET /agents/automations/{automation_id}/invocations`); query
  parameters pass through `params:`.

  See `ExOpenAI.Agents.Automations.list_invocations/3`.
  """
  @spec list_agent_automation_invocations(Client.client(), String.t(), keyword()) ::
          Client.response()
  defdelegate list_agent_automation_invocations(client, automation_id, opts \\ []),
    to: Automations,
    as: :list_invocations

  @doc """
  Gets an automation invocation
  (`GET /agents/automations/{automation_id}/invocations/{invocation_id}`).

  See `ExOpenAI.Agents.Automations.get_invocation/4`.
  """
  @spec get_agent_automation_invocation(Client.client(), String.t(), String.t(), keyword()) ::
          Client.response()
  defdelegate get_agent_automation_invocation(client, automation_id, invocation_id, opts \\ []),
    to: Automations,
    as: :get_invocation

  @doc """
  Lists agent environments (`GET /agents/environments`); query
  parameters pass through `params:`.

  See `ExOpenAI.Agents.Environments.list/2`.
  """
  @spec list_agent_environments(Client.client(), keyword()) :: Client.response()
  defdelegate list_agent_environments(client, opts \\ []),
    to: Environments,
    as: :list

  @doc """
  Creates an agent environment (`POST /agents/environments`); `params`
  carries the environment configuration. Pass `idempotency_key:` to send
  an `Idempotency-Key` header (only sent when provided).

  See `ExOpenAI.Agents.Environments.create/3`.
  """
  @spec create_agent_environment(Client.client(), map(), keyword()) :: Client.response()
  defdelegate create_agent_environment(client, params, opts \\ []),
    to: Environments,
    as: :create

  @doc """
  Retrieves an agent environment
  (`GET /agents/environments/{environment_id}`).

  See `ExOpenAI.Agents.Environments.retrieve/3`.
  """
  @spec retrieve_agent_environment(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate retrieve_agent_environment(client, environment_id, opts \\ []),
    to: Environments,
    as: :retrieve

  @doc """
  Lists agent environment files
  (`GET /agents/environments/{environment_id}/files`); query parameters
  pass through `params:`.

  See `ExOpenAI.Agents.Environments.list_files/3`.
  """
  @spec list_agent_environment_files(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate list_agent_environment_files(client, environment_id, opts \\ []),
    to: Environments,
    as: :list_files

  @doc """
  Writes an agent environment file
  (`POST /agents/environments/{environment_id}/files`); `params` carries
  the file to write.

  See `ExOpenAI.Agents.Environments.create_file/4`.
  """
  @spec create_agent_environment_file(Client.client(), String.t(), map(), keyword()) ::
          Client.response()
  defdelegate create_agent_environment_file(client, environment_id, params, opts \\ []),
    to: Environments,
    as: :create_file

  @doc """
  Lists agent environment templates
  (`GET /agents/environments/templates`).

  See `ExOpenAI.Agents.Environments.list_templates/2`.
  """
  @spec list_agent_environment_templates(Client.client(), keyword()) :: Client.response()
  defdelegate list_agent_environment_templates(client, opts \\ []),
    to: Environments,
    as: :list_templates

  @doc """
  Creates an agent environment template
  (`POST /agents/environments/templates`); `params` carries the
  environment definition the template captures.

  See `ExOpenAI.Agents.Environments.create_template/3`.
  """
  @spec create_agent_environment_template(Client.client(), map(), keyword()) ::
          Client.response()
  defdelegate create_agent_environment_template(client, params, opts \\ []),
    to: Environments,
    as: :create_template

  @doc """
  Retrieves an agent environment template
  (`GET /agents/environments/templates/{environment_template_id}`).

  See `ExOpenAI.Agents.Environments.retrieve_template/3`.
  """
  @spec retrieve_agent_environment_template(Client.client(), String.t(), keyword()) ::
          Client.response()
  defdelegate retrieve_agent_environment_template(client, environment_template_id, opts \\ []),
    to: Environments,
    as: :retrieve_template

  @doc """
  Updates an agent environment template
  (`POST /agents/environments/templates/{environment_template_id}`);
  `params` carries the fields to change.

  See `ExOpenAI.Agents.Environments.update_template/4`.
  """
  @spec update_agent_environment_template(Client.client(), String.t(), map(), keyword()) ::
          Client.response()
  defdelegate update_agent_environment_template(
                client,
                environment_template_id,
                params,
                opts \\ []
              ),
              to: Environments,
              as: :update_template

  @doc """
  Deletes an agent environment template
  (`DELETE /agents/environments/templates/{environment_template_id}`).

  See `ExOpenAI.Agents.Environments.delete_template/3`.
  """
  @spec delete_agent_environment_template(Client.client(), String.t(), keyword()) ::
          Client.response()
  defdelegate delete_agent_environment_template(client, environment_template_id, opts \\ []),
    to: Environments,
    as: :delete_template

  @doc """
  Creates a history store (`POST /agents/history_stores`); `params`
  carries the store configuration.

  See `ExOpenAI.Agents.HistoryStores.create/3`.
  """
  @spec create_history_store(Client.client(), map(), keyword()) :: Client.response()
  defdelegate create_history_store(client, params, opts \\ []),
    to: HistoryStores,
    as: :create

  @doc """
  Lists history stores (`GET /agents/history_stores`); query parameters
  pass through `params:`.

  See `ExOpenAI.Agents.HistoryStores.list/2`.
  """
  @spec list_history_stores(Client.client(), keyword()) :: Client.response()
  defdelegate list_history_stores(client, opts \\ []),
    to: HistoryStores,
    as: :list

  @doc """
  Retrieves a history store
  (`GET /agents/history_stores/{store_id}`).

  See `ExOpenAI.Agents.HistoryStores.retrieve/3`.
  """
  @spec retrieve_history_store(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate retrieve_history_store(client, store_id, opts \\ []),
    to: HistoryStores,
    as: :retrieve

  @doc """
  Updates a history store
  (`POST /agents/history_stores/{store_id}`); `params` carries the
  fields to change.

  See `ExOpenAI.Agents.HistoryStores.update/4`.
  """
  @spec update_history_store(Client.client(), String.t(), map(), keyword()) :: Client.response()
  defdelegate update_history_store(client, store_id, params, opts \\ []),
    to: HistoryStores,
    as: :update

  @doc """
  Deletes a history store (`DELETE /agents/history_stores/{store_id}`).

  See `ExOpenAI.Agents.HistoryStores.delete/3`.
  """
  @spec delete_history_store(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate delete_history_store(client, store_id, opts \\ []),
    to: HistoryStores,
    as: :delete

  @doc """
  Lists history store sessions
  (`GET /agents/history_stores/{store_id}/sessions`); query parameters
  pass through `params:`.

  See `ExOpenAI.Agents.HistoryStores.list_sessions/3`.
  """
  @spec list_history_store_sessions(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate list_history_store_sessions(client, store_id, opts \\ []),
    to: HistoryStores,
    as: :list_sessions

  @doc """
  Creates a memory store (`POST /agents/memory_stores`); `params`
  carries the store configuration.

  See `ExOpenAI.Agents.MemoryStores.create/3`.
  """
  @spec create_memory_store(Client.client(), map(), keyword()) :: Client.response()
  defdelegate create_memory_store(client, params, opts \\ []),
    to: MemoryStores,
    as: :create

  @doc """
  Lists memory stores (`GET /agents/memory_stores`); query parameters
  pass through `params:`.

  See `ExOpenAI.Agents.MemoryStores.list/2`.
  """
  @spec list_memory_stores(Client.client(), keyword()) :: Client.response()
  defdelegate list_memory_stores(client, opts \\ []),
    to: MemoryStores,
    as: :list

  @doc """
  Retrieves a memory store
  (`GET /agents/memory_stores/{store_id}`).

  See `ExOpenAI.Agents.MemoryStores.retrieve/3`.
  """
  @spec retrieve_memory_store(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate retrieve_memory_store(client, store_id, opts \\ []),
    to: MemoryStores,
    as: :retrieve

  @doc """
  Updates a memory store
  (`POST /agents/memory_stores/{store_id}`); `params` carries the
  fields to change.

  See `ExOpenAI.Agents.MemoryStores.update/4`.
  """
  @spec update_memory_store(Client.client(), String.t(), map(), keyword()) :: Client.response()
  defdelegate update_memory_store(client, store_id, params, opts \\ []),
    to: MemoryStores,
    as: :update

  @doc """
  Creates a memory note
  (`POST /agents/memory_stores/{store_id}/notes`); `params` carries the
  note (`"content"` and metadata).

  See `ExOpenAI.Agents.MemoryStores.create_note/4`.
  """
  @spec create_memory_note(Client.client(), String.t(), map(), keyword()) :: Client.response()
  defdelegate create_memory_note(client, store_id, params, opts \\ []),
    to: MemoryStores,
    as: :create_note

  @doc """
  Lists memory notes
  (`GET /agents/memory_stores/{store_id}/notes`); query parameters pass
  through `params:`.

  See `ExOpenAI.Agents.MemoryStores.list_notes/3`.
  """
  @spec list_memory_notes(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate list_memory_notes(client, store_id, opts \\ []),
    to: MemoryStores,
    as: :list_notes

  @doc """
  Retrieves a memory note
  (`GET /agents/memory_stores/{store_id}/notes/{note_id}`).

  See `ExOpenAI.Agents.MemoryStores.retrieve_note/4`.
  """
  @spec retrieve_memory_note(Client.client(), String.t(), String.t(), keyword()) ::
          Client.response()
  defdelegate retrieve_memory_note(client, store_id, note_id, opts \\ []),
    to: MemoryStores,
    as: :retrieve_note

  @doc """
  Updates a memory note
  (`POST /agents/memory_stores/{store_id}/notes/{note_id}`); `params`
  carries the fields to change.

  See `ExOpenAI.Agents.MemoryStores.update_note/5`.
  """
  @spec update_memory_note(Client.client(), String.t(), String.t(), map(), keyword()) ::
          Client.response()
  defdelegate update_memory_note(client, store_id, note_id, params, opts \\ []),
    to: MemoryStores,
    as: :update_note

  @doc """
  Deletes a memory note
  (`DELETE /agents/memory_stores/{store_id}/notes/{note_id}`).

  See `ExOpenAI.Agents.MemoryStores.delete_note/4`.
  """
  @spec delete_memory_note(Client.client(), String.t(), String.t(), keyword()) ::
          Client.response()
  defdelegate delete_memory_note(client, store_id, note_id, opts \\ []),
    to: MemoryStores,
    as: :delete_note

  @doc """
  Lists agent sessions (`GET /agents/sessions`); query parameters pass
  through `params:`.

  See `ExOpenAI.Agents.Sessions.list/2`.
  """
  @spec list_agent_sessions(Client.client(), keyword()) :: Client.response()
  defdelegate list_agent_sessions(client, opts \\ []), to: Sessions, as: :list

  @doc """
  Creates an agent session (`POST /agents/sessions`); `params` carries
  the agent to run and its input.

  See `ExOpenAI.Agents.Sessions.create/3`.
  """
  @spec create_agent_session(Client.client(), map(), keyword()) :: Client.response()
  defdelegate create_agent_session(client, params, opts \\ []), to: Sessions, as: :create

  @doc """
  Retrieves an agent session (`GET /agents/sessions/{session_id}`).

  See `ExOpenAI.Agents.Sessions.retrieve/3`.
  """
  @spec retrieve_agent_session(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate retrieve_agent_session(client, session_id, opts \\ []), to: Sessions, as: :retrieve

  @doc """
  Updates an agent session
  (`POST /agents/sessions/{session_id}`); `params` carries the fields to
  change.

  See `ExOpenAI.Agents.Sessions.update/4`.
  """
  @spec update_agent_session(Client.client(), String.t(), map(), keyword()) :: Client.response()
  defdelegate update_agent_session(client, session_id, params, opts \\ []),
    to: Sessions,
    as: :update

  @doc """
  Deletes an agent session (`DELETE /agents/sessions/{session_id}`).

  See `ExOpenAI.Agents.Sessions.delete/3`.
  """
  @spec delete_agent_session(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate delete_agent_session(client, session_id, opts \\ []), to: Sessions, as: :delete

  @doc """
  Lists agent session artifacts
  (`GET /agents/sessions/{session_id}/artifacts`); query parameters pass
  through `params:`.

  See `ExOpenAI.Agents.Sessions.list_artifacts/3`.
  """
  @spec list_agent_session_artifacts(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate list_agent_session_artifacts(client, session_id, opts \\ []),
    to: Sessions,
    as: :list_artifacts

  @doc """
  Retrieves an agent session artifact
  (`GET /agents/sessions/{session_id}/artifacts/{artifact_id}`).

  See `ExOpenAI.Agents.Sessions.retrieve_artifact/4`.
  """
  @spec retrieve_agent_session_artifact(Client.client(), String.t(), String.t(), keyword()) ::
          Client.response()
  defdelegate retrieve_agent_session_artifact(client, session_id, artifact_id, opts \\ []),
    to: Sessions,
    as: :retrieve_artifact

  @doc """
  Deletes an agent session artifact
  (`DELETE /agents/sessions/{session_id}/artifacts/{artifact_id}`).

  See `ExOpenAI.Agents.Sessions.delete_artifact/4`.
  """
  @spec delete_agent_session_artifact(Client.client(), String.t(), String.t(), keyword()) ::
          Client.response()
  defdelegate delete_agent_session_artifact(client, session_id, artifact_id, opts \\ []),
    to: Sessions,
    as: :delete_artifact

  @doc """
  Retrieves an agent session artifact's content
  (`GET /agents/sessions/{session_id}/artifacts/{artifact_id}/content`);
  raw bytes come back undecoded.

  See `ExOpenAI.Agents.Sessions.artifact_content/4`.
  """
  @spec retrieve_agent_session_artifact_content(
          Client.client(),
          String.t(),
          String.t(),
          keyword()
        ) ::
          Client.response()
  defdelegate retrieve_agent_session_artifact_content(
                client,
                session_id,
                artifact_id,
                opts \\ []
              ),
              to: Sessions,
              as: :artifact_content

  @doc """
  Streams agent session events
  (`GET /agents/sessions/{session_id}/events`); pass `callback:` for SSE
  delivery as events arrive, or omit it for the buffered event list.

  See `ExOpenAI.Agents.Sessions.list_events/3`.
  """
  @spec list_agent_session_events(Client.client(), String.t(), keyword()) ::
          {:ok, term()} | :ok | {:error, term()}
  defdelegate list_agent_session_events(client, session_id, opts \\ []),
    to: Sessions,
    as: :list_events

  @doc """
  Creates agent session input events
  (`POST /agents/sessions/{session_id}/events`); `params` carries the
  events. Pass `idempotency_key:` to send an `Idempotency-Key` header
  (only sent when provided).

  See `ExOpenAI.Agents.Sessions.create_events/4`.
  """
  @spec create_agent_session_events(Client.client(), String.t(), map(), keyword()) ::
          Client.response()
  defdelegate create_agent_session_events(client, session_id, params, opts \\ []),
    to: Sessions,
    as: :create_events

  @doc """
  Lists agent session items
  (`GET /agents/sessions/{session_id}/items`); query parameters pass
  through `params:`.

  See `ExOpenAI.Agents.Sessions.list_items/3`.
  """
  @spec list_agent_session_items(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate list_agent_session_items(client, session_id, opts \\ []),
    to: Sessions,
    as: :list_items

  @doc """
  Lists outcome evaluations
  (`GET /agents/sessions/{session_id}/outcomes/{outcome_id}/evaluations`);
  query parameters pass through `params:`.

  See `ExOpenAI.Agents.Sessions.list_outcome_evaluations/4`.
  """
  @spec list_agent_session_outcome_evaluations(Client.client(), String.t(), String.t(), keyword()) ::
          Client.response()
  defdelegate list_agent_session_outcome_evaluations(client, session_id, outcome_id, opts \\ []),
    to: Sessions,
    as: :list_outcome_evaluations

  @doc """
  Gets an outcome evaluation
  (`GET /agents/sessions/{session_id}/outcomes/{outcome_id}/evaluations/{evaluation_id}`).

  See `ExOpenAI.Agents.Sessions.get_outcome_evaluation/5`.
  """
  @spec get_agent_session_outcome_evaluation(
          Client.client(),
          String.t(),
          String.t(),
          String.t(),
          keyword()
        ) :: Client.response()
  defdelegate get_agent_session_outcome_evaluation(
                client,
                session_id,
                outcome_id,
                evaluation_id,
                opts \\ []
              ),
              to: Sessions,
              as: :get_outcome_evaluation

  @doc """
  Lists agent session traces
  (`GET /agents/sessions/{session_id}/traces`); query parameters pass
  through `params:`.

  See `ExOpenAI.Agents.Sessions.list_traces/3`.
  """
  @spec list_agent_session_traces(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate list_agent_session_traces(client, session_id, opts \\ []),
    to: Sessions,
    as: :list_traces

  @doc """
  Lists agent session turns
  (`GET /agents/sessions/{session_id}/turns`); query parameters pass
  through `params:`.

  See `ExOpenAI.Agents.Sessions.list_turns/3`.
  """
  @spec list_agent_session_turns(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate list_agent_session_turns(client, session_id, opts \\ []),
    to: Sessions,
    as: :list_turns

  @doc """
  Retrieves an agent session turn
  (`GET /agents/sessions/{session_id}/turns/{turn_id}`).

  See `ExOpenAI.Agents.Sessions.retrieve_turn/4`.
  """
  @spec retrieve_agent_session_turn(Client.client(), String.t(), String.t(), keyword()) ::
          Client.response()
  defdelegate retrieve_agent_session_turn(client, session_id, turn_id, opts \\ []),
    to: Sessions,
    as: :retrieve_turn

  @doc """
  Lists agent session turn items
  (`GET /agents/sessions/{session_id}/turns/{turn_id}/items`); query
  parameters pass through `params:`.

  See `ExOpenAI.Agents.Sessions.list_turn_items/4`.
  """
  @spec list_agent_session_turn_items(Client.client(), String.t(), String.t(), keyword()) ::
          Client.response()
  defdelegate list_agent_session_turn_items(client, session_id, turn_id, opts \\ []),
    to: Sessions,
    as: :list_turn_items

  @doc """
  Lists session subagents
  (`GET /agents/sessions/{session_id}/subagents`); query parameters pass
  through `params:`.

  See `ExOpenAI.Agents.Sessions.list_subagents/3`.
  """
  @spec list_agent_session_subagents(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate list_agent_session_subagents(client, session_id, opts \\ []),
    to: Sessions,
    as: :list_subagents

  @doc """
  Retrieves a session subagent
  (`GET /agents/sessions/{session_id}/subagents/{subagent_id}`).

  See `ExOpenAI.Agents.Sessions.retrieve_subagent/4`.
  """
  @spec retrieve_agent_session_subagent(Client.client(), String.t(), String.t(), keyword()) ::
          Client.response()
  defdelegate retrieve_agent_session_subagent(client, session_id, subagent_id, opts \\ []),
    to: Sessions,
    as: :retrieve_subagent

  @doc """
  Lists subagent items
  (`GET /agents/sessions/{session_id}/subagents/{subagent_id}/items`);
  query parameters pass through `params:`.

  See `ExOpenAI.Agents.Sessions.list_subagent_items/4`.
  """
  @spec list_agent_session_subagent_items(
          Client.client(),
          String.t(),
          String.t(),
          keyword()
        ) :: Client.response()
  defdelegate list_agent_session_subagent_items(client, session_id, subagent_id, opts \\ []),
    to: Sessions,
    as: :list_subagent_items

  @doc """
  Lists subagent turns
  (`GET /agents/sessions/{session_id}/subagents/{subagent_id}/turns`);
  query parameters pass through `params:`.

  See `ExOpenAI.Agents.Sessions.list_subagent_turns/4`.
  """
  @spec list_agent_session_subagent_turns(
          Client.client(),
          String.t(),
          String.t(),
          keyword()
        ) :: Client.response()
  defdelegate list_agent_session_subagent_turns(client, session_id, subagent_id, opts \\ []),
    to: Sessions,
    as: :list_subagent_turns

  @doc """
  Retrieves a subagent turn
  (`GET /agents/sessions/{session_id}/subagents/{subagent_id}/turns/{turn_id}`).

  See `ExOpenAI.Agents.Sessions.retrieve_subagent_turn/5`.
  """
  @spec retrieve_agent_session_subagent_turn(
          Client.client(),
          String.t(),
          String.t(),
          String.t(),
          keyword()
        ) :: Client.response()
  defdelegate retrieve_agent_session_subagent_turn(
                client,
                session_id,
                subagent_id,
                turn_id,
                opts \\ []
              ),
              to: Sessions,
              as: :retrieve_subagent_turn

  @doc """
  Lists subagent turn items
  (`GET /agents/sessions/{session_id}/subagents/{subagent_id}/turns/{turn_id}/items`);
  query parameters pass through `params:`.

  See `ExOpenAI.Agents.Sessions.list_subagent_turn_items/5`.
  """
  @spec list_agent_session_subagent_turn_items(
          Client.client(),
          String.t(),
          String.t(),
          String.t(),
          keyword()
        ) :: Client.response()
  defdelegate list_agent_session_subagent_turn_items(
                client,
                session_id,
                subagent_id,
                turn_id,
                opts \\ []
              ),
              to: Sessions,
              as: :list_subagent_turn_items

  # ---------------------------------------------------------------------------
  # Containers API (/containers) — see ExOpenAI.Containers
  # ---------------------------------------------------------------------------

  @doc """
  Lists containers (`GET /containers`); query parameters pass through
  `params:`.

  See `ExOpenAI.Containers.list/2`.
  """
  @spec list_containers(Client.client(), keyword()) :: Client.response()
  defdelegate list_containers(client, opts \\ []), to: Containers, as: :list

  @doc """
  Creates a container (`POST /containers`); `params` carries the
  container configuration ("name", ...).

  See `ExOpenAI.Containers.create/3`.
  """
  @spec create_container(Client.client(), map(), keyword()) :: Client.response()
  defdelegate create_container(client, params, opts \\ []), to: Containers, as: :create

  @doc """
  Retrieves a container (`GET /containers/{container_id}`).

  See `ExOpenAI.Containers.retrieve/3`.
  """
  @spec retrieve_container(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate retrieve_container(client, container_id, opts \\ []), to: Containers, as: :retrieve

  @doc """
  Deletes a container (`DELETE /containers/{container_id}`).

  See `ExOpenAI.Containers.delete/3`.
  """
  @spec delete_container(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate delete_container(client, container_id, opts \\ []), to: Containers, as: :delete

  @doc """
  Creates a container file (`POST /containers/{container_id}/files`);
  `params` is the JSON body, or pass a `:file` source to upload as
  multipart.

  See `ExOpenAI.Containers.create_file/4`.
  """
  @spec create_container_file(Client.client(), String.t(), map(), keyword()) ::
          Client.response()
  defdelegate create_container_file(client, container_id, params \\ %{}, opts \\ []),
    to: Containers,
    as: :create_file

  @doc """
  Lists a container's files (`GET /containers/{container_id}/files`).

  See `ExOpenAI.Containers.list_files/3`.
  """
  @spec list_container_files(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate list_container_files(client, container_id, opts \\ []),
    to: Containers,
    as: :list_files

  @doc """
  Retrieves a container file's metadata
  (`GET /containers/{container_id}/files/{file_id}`).

  See `ExOpenAI.Containers.retrieve_file/4`.
  """
  @spec retrieve_container_file(Client.client(), String.t(), String.t(), keyword()) ::
          Client.response()
  defdelegate retrieve_container_file(client, container_id, file_id, opts \\ []),
    to: Containers,
    as: :retrieve_file

  @doc """
  Deletes a container file
  (`DELETE /containers/{container_id}/files/{file_id}`).

  See `ExOpenAI.Containers.delete_file/4`.
  """
  @spec delete_container_file(Client.client(), String.t(), String.t(), keyword()) ::
          Client.response()
  defdelegate delete_container_file(client, container_id, file_id, opts \\ []),
    to: Containers,
    as: :delete_file

  @doc """
  Downloads a container file's content as raw bytes
  (`GET /containers/{container_id}/files/{file_id}/content`).

  See `ExOpenAI.Containers.content/4`.
  """
  @spec download_container_file(Client.client(), String.t(), String.t(), keyword()) ::
          Client.response()
  defdelegate download_container_file(client, container_id, file_id, opts \\ []),
    to: Containers,
    as: :content

  # ---------------------------------------------------------------------------
  # Skills API (/skills) — see ExOpenAI.Skills
  # ---------------------------------------------------------------------------

  @doc """
  Creates a skill (`POST /skills`); `params` is the JSON body, or pass a
  `:file` source to upload as multipart.

  See `ExOpenAI.Skills.create/3`.
  """
  @spec create_skill(Client.client(), map(), keyword()) :: Client.response()
  defdelegate create_skill(client, params \\ %{}, opts \\ []), to: Skills, as: :create

  @doc """
  Lists skills (`GET /skills`); query parameters pass through `params:`.

  See `ExOpenAI.Skills.list/2`.
  """
  @spec list_skills(Client.client(), keyword()) :: Client.response()
  defdelegate list_skills(client, opts \\ []), to: Skills, as: :list

  @doc """
  Retrieves a skill (`GET /skills/{skill_id}`).

  See `ExOpenAI.Skills.retrieve/3`.
  """
  @spec retrieve_skill(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate retrieve_skill(client, skill_id, opts \\ []), to: Skills, as: :retrieve

  @doc """
  Deletes a skill (`DELETE /skills/{skill_id}`).

  See `ExOpenAI.Skills.delete/3`.
  """
  @spec delete_skill(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate delete_skill(client, skill_id, opts \\ []), to: Skills, as: :delete

  @doc """
  Updates a skill's default version (`POST /skills/{skill_id}`);
  `params` carries `"default_version"`.

  See `ExOpenAI.Skills.update_default_version/4`.
  """
  @spec update_skill_default_version(Client.client(), String.t(), map(), keyword()) ::
          Client.response()
  defdelegate update_skill_default_version(client, skill_id, params, opts \\ []),
    to: Skills,
    as: :update_default_version

  @doc """
  Downloads a skill's content as raw bytes
  (`GET /skills/{skill_id}/content`).

  See `ExOpenAI.Skills.content/3`.
  """
  @spec get_skill_content(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate get_skill_content(client, skill_id, opts \\ []), to: Skills, as: :content

  @doc """
  Creates a skill version (`POST /skills/{skill_id}/versions`); `params`
  is the JSON body, or pass a `:file` source to upload as multipart.

  See `ExOpenAI.Skills.create_version/4`.
  """
  @spec create_skill_version(Client.client(), String.t(), map(), keyword()) ::
          Client.response()
  defdelegate create_skill_version(client, skill_id, params \\ %{}, opts \\ []),
    to: Skills,
    as: :create_version

  @doc """
  Lists a skill's versions (`GET /skills/{skill_id}/versions`).

  See `ExOpenAI.Skills.list_versions/3`.
  """
  @spec list_skill_versions(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate list_skill_versions(client, skill_id, opts \\ []), to: Skills, as: :list_versions

  @doc """
  Retrieves a skill version
  (`GET /skills/{skill_id}/versions/{version}`).

  See `ExOpenAI.Skills.retrieve_version/4`.
  """
  @spec get_skill_version(Client.client(), String.t(), String.t(), keyword()) ::
          Client.response()
  defdelegate get_skill_version(client, skill_id, version, opts \\ []),
    to: Skills,
    as: :retrieve_version

  @doc """
  Deletes a skill version
  (`DELETE /skills/{skill_id}/versions/{version}`).

  See `ExOpenAI.Skills.delete_version/4`.
  """
  @spec delete_skill_version(Client.client(), String.t(), String.t(), keyword()) ::
          Client.response()
  defdelegate delete_skill_version(client, skill_id, version, opts \\ []),
    to: Skills,
    as: :delete_version

  @doc """
  Downloads a skill version's content as raw bytes
  (`GET /skills/{skill_id}/versions/{version}/content`).

  See `ExOpenAI.Skills.version_content/4`.
  """
  @spec get_skill_version_content(Client.client(), String.t(), String.t(), keyword()) ::
          Client.response()
  defdelegate get_skill_version_content(client, skill_id, version, opts \\ []),
    to: Skills,
    as: :version_content

  # ---------------------------------------------------------------------------
  # ChatKit API (/chatkit) — see ExOpenAI.ChatKit
  # ---------------------------------------------------------------------------

  @doc """
  Creates a ChatKit session (`POST /chatkit/sessions`); `params` carries
  the session configuration ("workflow", ...).

  See `ExOpenAI.ChatKit.create_session/3`.
  """
  @spec create_chatkit_session(Client.client(), map(), keyword()) :: Client.response()
  defdelegate create_chatkit_session(client, params, opts \\ []), to: ChatKit, as: :create_session

  @doc """
  Cancels a ChatKit session
  (`POST /chatkit/sessions/{session_id}/cancel`).

  See `ExOpenAI.ChatKit.cancel_session/3`.
  """
  @spec cancel_chatkit_session(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate cancel_chatkit_session(client, session_id, opts \\ []),
    to: ChatKit,
    as: :cancel_session

  @doc """
  Lists ChatKit threads (`GET /chatkit/threads`); query parameters pass
  through `params:`.

  See `ExOpenAI.ChatKit.list_threads/2`.
  """
  @spec list_chatkit_threads(Client.client(), keyword()) :: Client.response()
  defdelegate list_chatkit_threads(client, opts \\ []), to: ChatKit, as: :list_threads

  @doc """
  Retrieves a ChatKit thread (`GET /chatkit/threads/{thread_id}`).

  See `ExOpenAI.ChatKit.retrieve_thread/3`.
  """
  @spec retrieve_chatkit_thread(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate retrieve_chatkit_thread(client, thread_id, opts \\ []),
    to: ChatKit,
    as: :retrieve_thread

  @doc """
  Deletes a ChatKit thread (`DELETE /chatkit/threads/{thread_id}`).

  See `ExOpenAI.ChatKit.delete_thread/3`.
  """
  @spec delete_chatkit_thread(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate delete_chatkit_thread(client, thread_id, opts \\ []),
    to: ChatKit,
    as: :delete_thread

  @doc """
  Lists a ChatKit thread's items
  (`GET /chatkit/threads/{thread_id}/items`).

  See `ExOpenAI.ChatKit.list_thread_items/3`.
  """
  @spec list_chatkit_thread_items(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate list_chatkit_thread_items(client, thread_id, opts \\ []),
    to: ChatKit,
    as: :list_thread_items

  # ---------------------------------------------------------------------------
  # Vaults API (/vaults) — see ExOpenAI.Vaults
  # ---------------------------------------------------------------------------

  @doc """
  Lists vaults (`GET /vaults`); query parameters pass through `params:`.

  See `ExOpenAI.Vaults.list/2`.
  """
  @spec list_vaults(Client.client(), keyword()) :: Client.response()
  defdelegate list_vaults(client, opts \\ []), to: Vaults, as: :list

  @doc """
  Creates a vault (`POST /vaults`); `params` carries the vault fields
  ("name", ...).

  See `ExOpenAI.Vaults.create/3`.
  """
  @spec create_vault(Client.client(), map(), keyword()) :: Client.response()
  defdelegate create_vault(client, params, opts \\ []), to: Vaults, as: :create

  @doc """
  Retrieves a vault (`GET /vaults/{vault_id}`).

  See `ExOpenAI.Vaults.retrieve/3`.
  """
  @spec retrieve_vault(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate retrieve_vault(client, vault_id, opts \\ []), to: Vaults, as: :retrieve

  @doc """
  Updates a vault (`POST /vaults/{vault_id}`); `params` carries the
  fields to change.

  See `ExOpenAI.Vaults.update/4`.
  """
  @spec update_vault(Client.client(), String.t(), map(), keyword()) :: Client.response()
  defdelegate update_vault(client, vault_id, params, opts \\ []), to: Vaults, as: :update

  @doc """
  Deletes a vault (`DELETE /vaults/{vault_id}`).

  See `ExOpenAI.Vaults.delete/3`.
  """
  @spec delete_vault(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate delete_vault(client, vault_id, opts \\ []), to: Vaults, as: :delete

  @doc """
  Lists a vault's credentials (`GET /vaults/{vault_id}/credentials`).

  See `ExOpenAI.Vaults.list_credentials/3`.
  """
  @spec list_vault_credentials(Client.client(), String.t(), keyword()) :: Client.response()
  defdelegate list_vault_credentials(client, vault_id, opts \\ []),
    to: Vaults,
    as: :list_credentials

  @doc """
  Creates a vault credential
  (`POST /vaults/{vault_id}/credentials`); `params` carries the
  credential fields ("name", "value").

  See `ExOpenAI.Vaults.create_credential/4`.
  """
  @spec create_vault_credential(Client.client(), String.t(), map(), keyword()) ::
          Client.response()
  defdelegate create_vault_credential(client, vault_id, params, opts \\ []),
    to: Vaults,
    as: :create_credential

  @doc """
  Retrieves a vault credential
  (`GET /vaults/{vault_id}/credentials/{credential_id}`).

  See `ExOpenAI.Vaults.retrieve_credential/4`.
  """
  @spec retrieve_vault_credential(Client.client(), String.t(), String.t(), keyword()) ::
          Client.response()
  defdelegate retrieve_vault_credential(client, vault_id, credential_id, opts \\ []),
    to: Vaults,
    as: :retrieve_credential

  @doc """
  Rotates (updates) a vault credential
  (`POST /vaults/{vault_id}/credentials/{credential_id}`); `params`
  carries the replacement fields ("value").

  See `ExOpenAI.Vaults.rotate_credential/5`.
  """
  @spec rotate_vault_credential(Client.client(), String.t(), String.t(), map(), keyword()) ::
          Client.response()
  defdelegate rotate_vault_credential(client, vault_id, credential_id, params, opts \\ []),
    to: Vaults,
    as: :rotate_credential

  @doc """
  Deletes a vault credential
  (`DELETE /vaults/{vault_id}/credentials/{credential_id}`).

  See `ExOpenAI.Vaults.delete_credential/4`.
  """
  @spec delete_vault_credential(Client.client(), String.t(), String.t(), keyword()) ::
          Client.response()
  defdelegate delete_vault_credential(client, vault_id, credential_id, opts \\ []),
    to: Vaults,
    as: :delete_credential
end

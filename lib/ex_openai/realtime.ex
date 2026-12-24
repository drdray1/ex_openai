defmodule ExOpenAI.Realtime do
  @moduledoc """
  OpenAI Realtime API (`/realtime`) operations, plus the pure event codec for
  the realtime WebSocket API (`wss://api.openai.com/v1/realtime`).

  This module implements the nine active `/realtime` operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `create_call/3` | `POST /realtime/calls` (application/sdp or multipart) |
  | `accept_call/4` | `POST /realtime/calls/{call_id}/accept` |
  | `hangup_call/3` | `POST /realtime/calls/{call_id}/hangup` |
  | `refer_call/4` | `POST /realtime/calls/{call_id}/refer` |
  | `reject_call/4` | `POST /realtime/calls/{call_id}/reject` |
  | `create_client_secret/3` | `POST /realtime/client_secrets` |
  | `create_session/3` | `POST /realtime/sessions` |
  | `create_transcription_session/3` | `POST /realtime/transcription_sessions` |
  | `create_translation_client_secret/3` | `POST /realtime/translations/client_secrets` |

  Like `ExGrok.Realtime`, this module is also the **pure codec** for the
  bidirectional, event-based realtime session: it builds outgoing client-event
  maps (`session_update/1`, `append_audio_event/1`, `commit_event/0`,
  `create_response_event/1`, `text_item/1`, `function_call_output/2`), encodes
  them with `encode/1`, and parses incoming server events with `parse_event/1`.
  No socket is involved (so it is fully unit-testable); the live connection
  lives in `ExOpenAI.Realtime.Connection`, which drives a `Mint.WebSocket`
  session and uses this codec on the wire.

  ## Creating calls

  `create_call/3` posts the SDP offer as an `application/sdp` body and
  returns the API's answer (an SDP answer string, or a JSON body such as a
  client secret or call object, depending on the flow):

      {:ok, answer} = ExOpenAI.Realtime.create_call(client, sdp_offer)

  Passing `session:` switches the request to `multipart/form-data` with an
  `sdp` file part plus a JSON-encoded `session` field:

      {:ok, body} =
        ExOpenAI.Realtime.create_call(client, sdp_offer,
          session: %{"type" => "client_secret"}
        )

  ## WebSocket codec example

      alias ExOpenAI.Realtime
      alias ExOpenAI.Realtime.Connection

      {:ok, conn} =
        Connection.connect(
          api_key: System.fetch_env!("OPENAI_API_KEY"),
          on_event: fn event ->
            case Realtime.audio_delta(event) do
              nil -> :ok
              b64 -> play(Base.decode64!(b64))
            end
          end
        )

      Connection.send_event(
        conn,
        Realtime.session_update(%{
          "type" => "realtime",
          "model" => "gpt-realtime",
          "instructions" => "You are a helpful assistant."
        })
      )

      Connection.append_audio(conn, mic_chunk_binary)
      Connection.commit(conn)
      Connection.create_response(conn)

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.{Client, Multipart}

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @calls_path "/realtime/calls"
  @client_secrets_path "/realtime/client_secrets"
  @sessions_path "/realtime/sessions"
  @transcription_sessions_path "/realtime/transcription_sessions"
  @translation_client_secrets_path "/realtime/translations/client_secrets"

  @doc """
  Creates a realtime call (`POST /realtime/calls`).

  `sdp` is the SDP offer text. Without `:session` it is sent as a plain
  `application/sdp` body; with `session:` (a map such as the call/session
  routing configuration) the request becomes `multipart/form-data` carrying the
  offer as the `sdp` file part (content type `application/sdp`) and the
  JSON-encoded configuration as the `session` field.

  The API answers with the matching party to the offer — an SDP answer string
  for `application/sdp` responses, or a JSON body (client secret, call
  object) depending on the flow — returned as `{:ok, body}`.

  ## Options

    - `:session` — call/session configuration map; switches the request to
      `multipart/form-data`
    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, answer} = ExOpenAI.Realtime.create_call(client, sdp_offer)

      {:ok, secret} =
        ExOpenAI.Realtime.create_call(client, sdp_offer,
          session: %{"type" => "client_secret"}
        )
  """
  @spec create_call(client(), binary(), keyword()) :: response()
  def create_call(client, sdp, opts \\ []) when is_binary(sdp) do
    req_opts = request_opts(opts)

    case Keyword.fetch(opts, :session) do
      {:ok, session} ->
        parts = [
          Multipart.file("sdp", {"sdp", sdp}, content_type: "application/sdp"),
          Multipart.field("session", session)
        ]

        Client.post_multipart(client, @calls_path, parts, req_opts)

      :error ->
        headers = Keyword.get(req_opts, :headers, []) ++ [{"content-type", "application/sdp"}]

        client
        |> Req.post(
          req_opts
          |> Keyword.put(:url, @calls_path)
          |> Keyword.put(:body, sdp)
          |> Keyword.put(:headers, headers)
        )
        |> Client.handle_response()
    end
  end

  @doc """
  Accepts a realtime call (`POST /realtime/calls/{call_id}/accept`).

  `params` is passed through as the JSON body (the client secret or call
  acceptance parameters the API defines); it defaults to an empty object.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, call} = ExOpenAI.Realtime.accept_call(client, "call_abc123", %{})
  """
  @spec accept_call(client(), String.t(), map(), keyword()) :: response()
  def accept_call(client, call_id, params \\ %{}, opts \\ []) when is_binary(call_id) do
    Client.post(client, call_path(call_id) <> "/accept", params, request_opts(opts))
  end

  @doc """
  Hangs up a realtime call (`POST /realtime/calls/{call_id}/hangup`).

  The endpoint takes no request body.

  ## Options

  Same per-request options as `accept_call/4`.

  ## Examples

      {:ok, call} = ExOpenAI.Realtime.hangup_call(client, "call_abc123")
  """
  @spec hangup_call(client(), String.t(), keyword()) :: response()
  def hangup_call(client, call_id, opts \\ []) when is_binary(call_id) do
    client
    |> Req.post(Keyword.put(request_opts(opts), :url, call_path(call_id) <> "/hangup"))
    |> Client.handle_response()
  end

  @doc """
  Refers (transfers) a realtime call (`POST /realtime/calls/{call_id}/refer`).

  `params` is passed through as the JSON body (for example the refer target
  the API defines).

  ## Options

  Same per-request options as `accept_call/4`.

  ## Examples

      {:ok, call} =
        ExOpenAI.Realtime.refer_call(client, "call_abc123", %{"sip" => %{"to" => "sip:..."}})
  """
  @spec refer_call(client(), String.t(), map(), keyword()) :: response()
  def refer_call(client, call_id, params \\ %{}, opts \\ []) when is_binary(call_id) do
    Client.post(client, call_path(call_id) <> "/refer", params, request_opts(opts))
  end

  @doc """
  Rejects a realtime call (`POST /realtime/calls/{call_id}/reject`).

  `params` is passed through as the JSON body (for example a rejection
  reason); it defaults to an empty object.

  ## Options

  Same per-request options as `accept_call/4`.

  ## Examples

      {:ok, call} = ExOpenAI.Realtime.reject_call(client, "call_abc123", %{})
  """
  @spec reject_call(client(), String.t(), map(), keyword()) :: response()
  def reject_call(client, call_id, params \\ %{}, opts \\ []) when is_binary(call_id) do
    Client.post(client, call_path(call_id) <> "/reject", params, request_opts(opts))
  end

  @doc """
  Creates a realtime client secret (`POST /realtime/client_secrets`).

  `params` is passed through as the JSON body — the session configuration
  (`"session"`) and optional expiration (`"expires_after"`) the client should
  use. The response carries the short-lived `"client_secret"` value clients
  present when connecting to the realtime WebSocket.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, %{"client_secret" => %{"value" => value}}} =
        ExOpenAI.Realtime.create_client_secret(client, %{
          "session" => %{"model" => "gpt-realtime"}
        })
  """
  @spec create_client_secret(client(), map(), keyword()) :: response()
  def create_client_secret(client, params, opts \\ []) do
    Client.post(client, @client_secrets_path, params, request_opts(opts))
  end

  @doc """
  Creates a realtime session (`POST /realtime/sessions`).

  `params` is passed through as the JSON body; the response describes the
  created session.

  ## Options

  Same per-request options as `create_client_secret/3`.

  ## Examples

      {:ok, session} =
        ExOpenAI.Realtime.create_session(client, %{"model" => "gpt-realtime"})
  """
  @spec create_session(client(), map(), keyword()) :: response()
  def create_session(client, params, opts \\ []) do
    Client.post(client, @sessions_path, params, request_opts(opts))
  end

  @doc """
  Creates a realtime transcription session
  (`POST /realtime/transcription_sessions`).

  `params` is passed through as the JSON body; the response describes the
  created transcription-only session.

  ## Options

  Same per-request options as `create_client_secret/3`.

  ## Examples

      {:ok, session} =
        ExOpenAI.Realtime.create_transcription_session(client, %{
          "model" => "gpt-realtime",
          "transcription" => %{"model" => "gpt-transcribe"}
        })
  """
  @spec create_transcription_session(client(), map(), keyword()) :: response()
  def create_transcription_session(client, params, opts \\ []) do
    Client.post(client, @transcription_sessions_path, params, request_opts(opts))
  end

  @doc """
  Creates a realtime translation client secret
  (`POST /realtime/translations/client_secrets`).

  `params` is passed through as the JSON body, like `create_client_secret/3`;
  the response carries the short-lived secret for translation sessions.

  ## Options

  Same per-request options as `create_client_secret/3`.

  ## Examples

      {:ok, %{"client_secret" => %{"value" => _value}}} =
        ExOpenAI.Realtime.create_translation_client_secret(client, %{
          "session" => %{"model" => "gpt-realtime-translate"}
        })
  """
  @spec create_translation_client_secret(client(), map(), keyword()) :: response()
  def create_translation_client_secret(client, params, opts \\ []) do
    Client.post(client, @translation_client_secrets_path, params, request_opts(opts))
  end

  # ---------------------------------------------------------------------------
  # Pure codec (mirrors ExGrok.Realtime): client-event builders and server
  # event parsing, with no socket involved.

  @doc ~s(A `session.update` client event wrapping the given session config map.)
  @spec session_update(map()) :: map()
  def session_update(config) when is_map(config),
    do: %{"type" => "session.update", "session" => config}

  @doc ~s(An `input_audio_buffer.append` event carrying base64-encoded PCM audio.)
  @spec append_audio_event(binary()) :: map()
  def append_audio_event(pcm) when is_binary(pcm),
    do: %{"type" => "input_audio_buffer.append", "audio" => Base.encode64(pcm)}

  @doc ~s(An `input_audio_buffer.commit` event \(manual turn end\).)
  @spec commit_event() :: map()
  def commit_event, do: %{"type" => "input_audio_buffer.commit"}

  @doc ~s(A `response.create` event, optionally carrying a response config map.)
  @spec create_response_event(map()) :: map()
  def create_response_event(config \\ %{}) when is_map(config) do
    base = %{"type" => "response.create"}
    if map_size(config) == 0, do: base, else: Map.put(base, "response", config)
  end

  @doc "A `conversation.item.create` event carrying a user text message."
  @spec text_item(String.t()) :: map()
  def text_item(text) do
    %{
      "type" => "conversation.item.create",
      "item" => %{
        "type" => "message",
        "role" => "user",
        "content" => [%{"type" => "input_text", "text" => text}]
      }
    }
  end

  @doc "A `conversation.item.create` event returning a function/tool result."
  @spec function_call_output(String.t(), String.t()) :: map()
  def function_call_output(call_id, output) do
    %{
      "type" => "conversation.item.create",
      "item" => %{"type" => "function_call_output", "call_id" => call_id, "output" => output}
    }
  end

  @doc "Encodes a client event map to a JSON string for the wire."
  @spec encode(map()) :: String.t()
  def encode(event) when is_map(event), do: Jason.encode!(event)

  @doc """
  Parses a server event. Accepts a JSON string (decodes it) or an already
  decoded map; returns `{:ok, map}` or `{:error, reason}`. Malformed frames —
  text that is not valid JSON — map to `{:error, %Jason.DecodeError{}}`, and
  `ExOpenAI.Realtime.Connection` drops them with a warning.
  """
  @spec parse_event(binary() | map()) :: {:ok, map()} | {:error, term()}
  def parse_event(event) when is_map(event), do: {:ok, event}
  def parse_event(json) when is_binary(json), do: Jason.decode(json)

  @doc "Extracts base64 audio from a `response.output_audio.delta` event, or nil."
  @spec audio_delta(map()) :: String.t() | nil
  def audio_delta(%{"type" => "response.output_audio.delta", "delta" => delta})
      when is_binary(delta),
      do: delta

  def audio_delta(_), do: nil

  @doc "The `type` of a server event (for routing), or nil."
  @spec event_type(map()) :: String.t() | nil
  def event_type(%{"type" => type}), do: type
  def event_type(_), do: nil

  # ---------------------------------------------------------------------------

  defp call_path(call_id), do: @calls_path <> "/" <> call_id

  defp request_opts(opts) do
    opts
    |> Keyword.take(@forwarded_opts)
    |> flatten_list_params()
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

  # List values expand into repeated query keys, since Req's query encoder
  # rejects raw lists (same handling as ExOpenAI.Batches).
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

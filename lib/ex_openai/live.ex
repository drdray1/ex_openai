defmodule ExOpenAI.Live do
  @moduledoc """
  OpenAI Live API (`/live/sessions`) — agent phone-call sessions.

  This module implements the seven active `/live` operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `create_session/3` | `POST /live/sessions` |
  | `accept_session/4` | `POST /live/sessions/{session_id}/accept` |
  | `fork_session/4` | `POST /live/sessions/{session_id}/fork` |
  | `hangup_session/3` | `POST /live/sessions/{session_id}/hangup` |
  | `refer_session/4` | `POST /live/sessions/{session_id}/refer` |
  | `reject_session/4` | `POST /live/sessions/{session_id}/reject` |
  | `content/3` | `GET /live/sessions/{session_id}/content` (recording, raw bytes) |

  A Live session is an agent phone call you orchestrate: create one, accept
  or reject it, fork it (branch an in-progress call), refer/transfer it,
  hang it up, and download its recording afterwards.

  ## Usage

      {:ok, session} = ExOpenAI.Live.create_session(client, params)
      {:ok, call} = ExOpenAI.Live.accept_session(client, session["id"], %{})
      {:ok, recording} = ExOpenAI.Live.content(client, session["id"])
      :ok = File.write!("recording.wav", recording)

  Unlike the websocket-based Realtime API (`ExOpenAI.Realtime`), Live
  sessions are driven entirely through these REST operations.

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @sessions_path "/live/sessions"

  @doc """
  Creates a Live session (`POST /live/sessions`); an agent phone call you
  orchestrate through the Live API.

  `params` is passed through as the JSON body (the session configuration
  the API defines); the response describes the created session, including
  its `"id"`.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, session} =
        ExOpenAI.Live.create_session(client, %{"session" => %{"model" => "gpt-realtime"}})
  """
  @spec create_session(client(), map(), keyword()) :: response()
  def create_session(client, params, opts \\ []) do
    Client.post(client, @sessions_path, params, request_opts(opts))
  end

  @doc """
  Accepts a Live session (`POST /live/sessions/{session_id}/accept`).

  `params` is passed through as the JSON body (the acceptance parameters
  the API defines); it defaults to an empty object.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, call} = ExOpenAI.Live.accept_session(client, session_id, %{})
  """
  @spec accept_session(client(), String.t(), map(), keyword()) :: response()
  def accept_session(client, session_id, params \\ %{}, opts \\ []) when is_binary(session_id) do
    Client.post(client, session_path(session_id) <> "/accept", params, request_opts(opts))
  end

  @doc """
  Forks a Live session (`POST /live/sessions/{session_id}/fork`); branches
  an in-progress session into a new one.

  `params` is passed through as the JSON body (the fork configuration the
  API defines).

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, forked} =
        ExOpenAI.Live.fork_session(client, session_id, %{"session" => %{}})
  """
  @spec fork_session(client(), String.t(), map(), keyword()) :: response()
  def fork_session(client, session_id, params \\ %{}, opts \\ []) when is_binary(session_id) do
    Client.post(client, session_path(session_id) <> "/fork", params, request_opts(opts))
  end

  @doc """
  Hangs up a Live session (`POST /live/sessions/{session_id}/hangup`).

  The endpoint takes no request body.

  ## Options

  Same per-request options as `accept_session/4`.

  ## Examples

      {:ok, session} = ExOpenAI.Live.hangup_session(client, session_id)
  """
  @spec hangup_session(client(), String.t(), keyword()) :: response()
  def hangup_session(client, session_id, opts \\ []) when is_binary(session_id) do
    client
    |> Req.post(Keyword.put(request_opts(opts), :url, session_path(session_id) <> "/hangup"))
    |> Client.handle_response()
  end

  @doc """
  Refers (transfers) a Live session (`POST /live/sessions/{session_id}/refer`);
  hands the call to another party or agent.

  `params` is passed through as the JSON body (the transfer target the API
  defines).

  ## Options

  Same per-request options as `accept_session/4`.

  ## Examples

      {:ok, session} =
        ExOpenAI.Live.refer_session(client, session_id, %{"sip" => %{"to" => "sip:..."}})
  """
  @spec refer_session(client(), String.t(), map(), keyword()) :: response()
  def refer_session(client, session_id, params \\ %{}, opts \\ []) when is_binary(session_id) do
    Client.post(client, session_path(session_id) <> "/refer", params, request_opts(opts))
  end

  @doc """
  Rejects a Live session (`POST /live/sessions/{session_id}/reject`).

  `params` is passed through as the JSON body (for example a rejection
  reason); it defaults to an empty object.

  ## Options

  Same per-request options as `accept_session/4`.

  ## Examples

      {:ok, session} = ExOpenAI.Live.reject_session(client, session_id, %{})
  """
  @spec reject_session(client(), String.t(), map(), keyword()) :: response()
  def reject_session(client, session_id, params \\ %{}, opts \\ []) when is_binary(session_id) do
    Client.post(client, session_path(session_id) <> "/reject", params, request_opts(opts))
  end

  @doc """
  Downloads a Live session's call recording as raw audio bytes
  (`GET /live/sessions/{session_id}/content`).

  The response is returned undecoded (`decoders: false`), so the recording
  comes back exactly as stored (WAV by default). Pair with `File.write/2`
  to save it:

      {:ok, bytes} = ExOpenAI.Live.content(client, session_id)
      :ok = File.write("recording.wav", bytes)

  ## Options

  Same per-request options as `accept_session/4`.
  """
  @spec content(client(), String.t(), keyword()) :: response()
  def content(client, session_id, opts \\ []) when is_binary(session_id) do
    Client.get(
      client,
      session_path(session_id) <> "/content",
      Keyword.merge(request_opts(opts), decoders: false)
    )
  end

  # ---------------------------------------------------------------------------

  defp session_path(session_id), do: @sessions_path <> "/" <> session_id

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

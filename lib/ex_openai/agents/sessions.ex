defmodule ExOpenAI.Agents.Sessions do
  @moduledoc """
  OpenAI Agents API — agent sessions (`/agents/sessions`).

  This module implements the twenty-four active `/agents/sessions`
  operations from `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `list/2` | `GET /agents/sessions` |
  | `create/3` | `POST /agents/sessions` |
  | `retrieve/3` | `GET /agents/sessions/{session_id}` |
  | `update/4` | `POST /agents/sessions/{session_id}` |
  | `delete/3` | `DELETE /agents/sessions/{session_id}` |
  | `list_artifacts/3` | `GET /agents/sessions/{session_id}/artifacts` |
  | `retrieve_artifact/4` | `GET /agents/sessions/{session_id}/artifacts/{artifact_id}` |
  | `delete_artifact/4` | `DELETE /agents/sessions/{session_id}/artifacts/{artifact_id}` |
  | `artifact_content/4` | `GET /agents/sessions/{session_id}/artifacts/{artifact_id}/content` (raw bytes) |
  | `list_events/3` | `GET /agents/sessions/{session_id}/events` (SSE) |
  | `create_events/4` | `POST /agents/sessions/{session_id}/events` (`Idempotency-Key` header) |
  | `list_items/3` | `GET /agents/sessions/{session_id}/items` |
  | `list_outcome_evaluations/4` | `GET /agents/sessions/{session_id}/outcomes/{outcome_id}/evaluations` |
  | `get_outcome_evaluation/5` | `GET .../outcomes/{outcome_id}/evaluations/{evaluation_id}` |
  | `list_traces/3` | `GET /agents/sessions/{session_id}/traces` |
  | `list_turns/3` | `GET /agents/sessions/{session_id}/turns` |
  | `retrieve_turn/4` | `GET /agents/sessions/{session_id}/turns/{turn_id}` |
  | `list_turn_items/4` | `GET /agents/sessions/{session_id}/turns/{turn_id}/items` |
  | `list_subagents/3` | `GET /agents/sessions/{session_id}/subagents` |
  | `retrieve_subagent/4` | `GET /agents/sessions/{session_id}/subagents/{subagent_id}` |
  | `list_subagent_items/4` | `GET /agents/sessions/{session_id}/subagents/{subagent_id}/items` |
  | `list_subagent_turns/4` | `GET /agents/sessions/{session_id}/subagents/{subagent_id}/turns` |
  | `retrieve_subagent_turn/5` | `GET .../subagents/{subagent_id}/turns/{turn_id}` |
  | `list_subagent_turn_items/5` | `GET .../subagents/{subagent_id}/turns/{turn_id}/items` |

  A session is one run of an agent against an input: it records turns and
  items, produces artifacts (downloadable raw files via
  `artifact_content/4`), spawns subagents, and is evaluated against
  outcomes. `list_events/3` streams the session's events over SSE —
  pass `callback:` to receive each decoded event as it arrives, or omit
  it to get the buffered event list. `create_events/4` posts input
  events into a running session; it accepts an optional `:idempotency_key`
  (only sent when provided).

  ## Usage

      {:ok, session} =
        ExOpenAI.Agents.Sessions.create(client, %{
          "agent" => "agent_abc123",
          "input" => "Summarize this chart note."
        })

      {:ok, %{"id" => session_id}} = session

      :ok =
        ExOpenAI.Agents.Sessions.list_events(client, session_id,
          callback: fn event -> IO.inspect(event["type"]) end
        end)

      {:ok, artifacts} = ExOpenAI.Agents.Sessions.list_artifacts(client, session_id)

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}` (or `:ok` / `{:ok, events}` for the SSE `list_events/3`).
  """

  alias ExOpenAI.{Client, Streaming}

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @sessions_path "/agents/sessions"

  @doc """
  Lists agent sessions (`GET /agents/sessions`).

  The API's query parameters pass through `opts`: `params: [after:
  "sess_...", limit: 20]`. List values expand into repeated query keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, sessions} = ExOpenAI.Agents.Sessions.list(client, params: [limit: 20])
  """
  @spec list(client(), keyword()) :: response()
  def list(client, opts \\ []) do
    Client.get(client, @sessions_path, request_opts(opts))
  end

  @doc """
  Creates an agent session (`POST /agents/sessions`).

  `params` is passed through as the JSON body (the agent to run and its
  input); the response describes the created session, including its
  `"id"`, which starts out running.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, session} =
        ExOpenAI.Agents.Sessions.create(client, %{
          "agent" => "agent_abc123",
          "input" => "Summarize this chart note."
        })
  """
  @spec create(client(), map(), keyword()) :: response()
  def create(client, params, opts \\ []) do
    Client.post(client, @sessions_path, params, request_opts(opts))
  end

  @doc """
  Retrieves an agent session
  (`GET /agents/sessions/{session_id}`).

  A session that is still running comes back with a non-terminal
  `"status"`.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, session} = ExOpenAI.Agents.Sessions.retrieve(client, "sess_abc123")
  """
  @spec retrieve(client(), String.t(), keyword()) :: response()
  def retrieve(client, session_id, opts \\ []) when is_binary(session_id) do
    Client.get(client, session_path(session_id), request_opts(opts))
  end

  @doc """
  Updates an agent session
  (`POST /agents/sessions/{session_id}`).

  `params` is passed through as the JSON body with the fields to change.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, session} =
        ExOpenAI.Agents.Sessions.update(client, "sess_abc123", %{"metadata" => %{"tag" => "x"}})
  """
  @spec update(client(), String.t(), map(), keyword()) :: response()
  def update(client, session_id, params, opts \\ []) when is_binary(session_id) do
    Client.post(client, session_path(session_id), params, request_opts(opts))
  end

  @doc """
  Deletes an agent session (`DELETE /agents/sessions/{session_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} = ExOpenAI.Agents.Sessions.delete(client, "sess_abc123")
  """
  @spec delete(client(), String.t(), keyword()) :: response()
  def delete(client, session_id, opts \\ []) when is_binary(session_id) do
    Client.delete(client, session_path(session_id), request_opts(opts))
  end

  @doc """
  Lists agent session artifacts
  (`GET /agents/sessions/{session_id}/artifacts`).

  The API's query parameters pass through `opts`: `params: [after:
  "artifact_...", limit: 20]`. List values expand into repeated query
  keys.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, artifacts} =
        ExOpenAI.Agents.Sessions.list_artifacts(client, "sess_abc123")
  """
  @spec list_artifacts(client(), String.t(), keyword()) :: response()
  def list_artifacts(client, session_id, opts \\ []) when is_binary(session_id) do
    Client.get(client, artifacts_path(session_id), request_opts(opts))
  end

  @doc """
  Retrieves an agent session artifact
  (`GET /agents/sessions/{session_id}/artifacts/{artifact_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, artifact} =
        ExOpenAI.Agents.Sessions.retrieve_artifact(client, "sess_abc123", "artifact_abc123")
  """
  @spec retrieve_artifact(client(), String.t(), String.t(), keyword()) :: response()
  def retrieve_artifact(client, session_id, artifact_id, opts \\ [])
      when is_binary(session_id) and is_binary(artifact_id) do
    Client.get(client, artifact_path(session_id, artifact_id), request_opts(opts))
  end

  @doc """
  Deletes an agent session artifact
  (`DELETE /agents/sessions/{session_id}/artifacts/{artifact_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Agents.Sessions.delete_artifact(client, "sess_abc123", "artifact_abc123")
  """
  @spec delete_artifact(client(), String.t(), String.t(), keyword()) :: response()
  def delete_artifact(client, session_id, artifact_id, opts \\ [])
      when is_binary(session_id) and is_binary(artifact_id) do
    Client.delete(client, artifact_path(session_id, artifact_id), request_opts(opts))
  end

  @doc """
  Retrieves an agent session artifact's content
  (`GET /agents/sessions/{session_id}/artifacts/{artifact_id}/content`).

  The endpoint may return raw bytes, so the response is returned
  undecoded (`decoders: false`), exactly like
  `ExOpenAI.Files.content/3`. Pair with `File.write/2` to save it:

      {:ok, bytes} =
        ExOpenAI.Agents.Sessions.artifact_content(client, "sess_abc123", "artifact_abc123")

      :ok = File.write("report.png", bytes)

  ## Options

  Same per-request options as `list/2`.
  """
  @spec artifact_content(client(), String.t(), String.t(), keyword()) :: response()
  def artifact_content(client, session_id, artifact_id, opts \\ [])
      when is_binary(session_id) and is_binary(artifact_id) do
    Client.get(
      client,
      artifact_content_path(session_id, artifact_id),
      Keyword.merge(request_opts(opts), decoders: false)
    )
  end

  @doc """
  Streams agent session events (`GET /agents/sessions/{session_id}/events`).

  Two modes, following the `ExOpenAI.Responses.retrieve/3` streaming
  convention:

    - With `callback:` (a function of arity 1), each decoded SSE event is
      delivered to the callback as it arrives and the function returns
      `:ok` when the stream ends (at the `[DONE]` sentinel).
    - Without `callback:`, the body is fetched in full and the SSE frames
      parsed into `{:ok, events}`.

  HTTP-level errors are returned as `{:error, %ExOpenAI.Error{}}`.

  ## Options

    - `:callback` — a function of arity 1, invoked per event
    - plus the shared request options (`:headers`, `:params`, ...)

  ## Examples

      :ok =
        ExOpenAI.Agents.Sessions.list_events(client, "sess_abc123",
          callback: fn event -> IO.inspect(event["type"]) end
        end)

      {:ok, [%{"type" => "session.created"} | _rest]} =
        ExOpenAI.Agents.Sessions.list_events(client, "sess_abc123")
  """
  @spec list_events(client(), String.t(), keyword()) ::
          {:ok, term()} | :ok | {:error, term()}
  def list_events(client, session_id, opts \\ []) when is_binary(session_id) do
    path = session_path(session_id) <> "/events"

    case Keyword.fetch(opts, :callback) do
      {:ok, callback} when is_function(callback, 1) ->
        client
        |> Req.get(
          Keyword.put(request_opts(opts), :url, path)
          |> Keyword.put(:into, sse_into(callback))
        )
        |> finish_stream()

      :error ->
        case Client.get(client, path, request_opts(opts)) do
          {:ok, body} when is_binary(body) -> {:ok, Streaming.parse_sse(body)}
          other -> other
        end

      {:ok, other} ->
        raise ArgumentError,
              ":callback must be a function of arity 1, got: #{inspect(other)}"
    end
  end

  @doc """
  Creates agent session input events
  (`POST /agents/sessions/{session_id}/events`).

  `params` is passed through as the JSON body (the input events to send
  into the running session).

  ## Options

    - `:idempotency_key` — value for the optional `Idempotency-Key`
      header; the header is only sent when this option is given
    - plus the shared request options (`:headers`, `:organization`,
      `:project`, `:params`, ...)

  ## Examples

      {:ok, result} =
        ExOpenAI.Agents.Sessions.create_events(
          client,
          "sess_abc123",
          %{"events" => [%{"type" => "message", "text" => "And a follow-up?"}]},
          idempotency_key: "sess-events-0001"
        )
  """
  @spec create_events(client(), String.t(), map(), keyword()) :: response()
  def create_events(client, session_id, params, opts \\ []) when is_binary(session_id) do
    Client.post(client, events_path(session_id), params, create_opts(opts))
  end

  @doc """
  Lists agent session items
  (`GET /agents/sessions/{session_id}/items`).

  The API's query parameters pass through `opts`: `params: [after:
  "item_...", limit: 20]`. List values expand into repeated query keys.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, items} = ExOpenAI.Agents.Sessions.list_items(client, "sess_abc123")
  """
  @spec list_items(client(), String.t(), keyword()) :: response()
  def list_items(client, session_id, opts \\ []) when is_binary(session_id) do
    Client.get(client, items_path(session_id), request_opts(opts))
  end

  @doc """
  Lists outcome evaluations
  (`GET /agents/sessions/{session_id}/outcomes/{outcome_id}/evaluations`).

  The API's query parameters pass through `opts`: `params: [after:
  "evaluation_...", limit: 20]`. List values expand into repeated query
  keys.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, evaluations} =
        ExOpenAI.Agents.Sessions.list_outcome_evaluations(
          client,
          "sess_abc123",
          "outcome_abc123"
        )
  """
  @spec list_outcome_evaluations(client(), String.t(), String.t(), keyword()) :: response()
  def list_outcome_evaluations(client, session_id, outcome_id, opts \\ [])
      when is_binary(session_id) and is_binary(outcome_id) do
    Client.get(
      client,
      evaluations_path(session_id, outcome_id),
      request_opts(opts)
    )
  end

  @doc """
  Gets an outcome evaluation
  (`GET /agents/sessions/{session_id}/outcomes/{outcome_id}/evaluations/{evaluation_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, evaluation} =
        ExOpenAI.Agents.Sessions.get_outcome_evaluation(
          client,
          "sess_abc123",
          "outcome_abc123",
          "evaluation_abc123"
        )
  """
  @spec get_outcome_evaluation(client(), String.t(), String.t(), String.t(), keyword()) ::
          response()
  def get_outcome_evaluation(client, session_id, outcome_id, evaluation_id, opts \\ [])
      when is_binary(session_id) and is_binary(outcome_id) and is_binary(evaluation_id) do
    Client.get(
      client,
      evaluation_path(session_id, outcome_id, evaluation_id),
      request_opts(opts)
    )
  end

  @doc """
  Lists agent session traces
  (`GET /agents/sessions/{session_id}/traces`).

  The API's query parameters pass through `opts`: `params: [after:
  "trace_...", limit: 20]`. List values expand into repeated query keys.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, traces} = ExOpenAI.Agents.Sessions.list_traces(client, "sess_abc123")
  """
  @spec list_traces(client(), String.t(), keyword()) :: response()
  def list_traces(client, session_id, opts \\ []) when is_binary(session_id) do
    Client.get(client, traces_path(session_id), request_opts(opts))
  end

  @doc """
  Lists agent session turns
  (`GET /agents/sessions/{session_id}/turns`).

  The API's query parameters pass through `opts`: `params: [after:
  "turn_...", limit: 20]`. List values expand into repeated query keys.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, turns} = ExOpenAI.Agents.Sessions.list_turns(client, "sess_abc123")
  """
  @spec list_turns(client(), String.t(), keyword()) :: response()
  def list_turns(client, session_id, opts \\ []) when is_binary(session_id) do
    Client.get(client, turns_path(session_id), request_opts(opts))
  end

  @doc """
  Retrieves an agent session turn
  (`GET /agents/sessions/{session_id}/turns/{turn_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, turn} =
        ExOpenAI.Agents.Sessions.retrieve_turn(client, "sess_abc123", "turn_abc123")
  """
  @spec retrieve_turn(client(), String.t(), String.t(), keyword()) :: response()
  def retrieve_turn(client, session_id, turn_id, opts \\ [])
      when is_binary(session_id) and is_binary(turn_id) do
    Client.get(client, turn_path(session_id, turn_id), request_opts(opts))
  end

  @doc """
  Lists agent session turn items
  (`GET /agents/sessions/{session_id}/turns/{turn_id}/items`).

  The API's query parameters pass through `opts`: `params: [after:
  "item_...", limit: 20]`. List values expand into repeated query keys.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, items} =
        ExOpenAI.Agents.Sessions.list_turn_items(client, "sess_abc123", "turn_abc123")
  """
  @spec list_turn_items(client(), String.t(), String.t(), keyword()) :: response()
  def list_turn_items(client, session_id, turn_id, opts \\ [])
      when is_binary(session_id) and is_binary(turn_id) do
    Client.get(client, turn_items_path(session_id, turn_id), request_opts(opts))
  end

  @doc """
  Lists session subagents
  (`GET /agents/sessions/{session_id}/subagents`).

  The API's query parameters pass through `opts`: `params: [after:
  "subagent_...", limit: 20]`. List values expand into repeated query
  keys.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, subagents} =
        ExOpenAI.Agents.Sessions.list_subagents(client, "sess_abc123")
  """
  @spec list_subagents(client(), String.t(), keyword()) :: response()
  def list_subagents(client, session_id, opts \\ []) when is_binary(session_id) do
    Client.get(client, subagents_path(session_id), request_opts(opts))
  end

  @doc """
  Retrieves a session subagent
  (`GET /agents/sessions/{session_id}/subagents/{subagent_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, subagent} =
        ExOpenAI.Agents.Sessions.retrieve_subagent(
          client,
          "sess_abc123",
          "subagent_abc123"
        )
  """
  @spec retrieve_subagent(client(), String.t(), String.t(), keyword()) :: response()
  def retrieve_subagent(client, session_id, subagent_id, opts \\ [])
      when is_binary(session_id) and is_binary(subagent_id) do
    Client.get(client, subagent_path(session_id, subagent_id), request_opts(opts))
  end

  @doc """
  Lists subagent items
  (`GET /agents/sessions/{session_id}/subagents/{subagent_id}/items`).

  The API's query parameters pass through `opts`: `params: [after:
  "item_...", limit: 20]`. List values expand into repeated query keys.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, items} =
        ExOpenAI.Agents.Sessions.list_subagent_items(client, "sess_abc123", "subagent_abc123")
  """
  @spec list_subagent_items(client(), String.t(), String.t(), keyword()) :: response()
  def list_subagent_items(client, session_id, subagent_id, opts \\ [])
      when is_binary(session_id) and is_binary(subagent_id) do
    Client.get(client, subagent_items_path(session_id, subagent_id), request_opts(opts))
  end

  @doc """
  Lists subagent turns
  (`GET /agents/sessions/{session_id}/subagents/{subagent_id}/turns`).

  The API's query parameters pass through `opts`: `params: [after:
  "turn_...", limit: 20]`. List values expand into repeated query keys.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, turns} =
        ExOpenAI.Agents.Sessions.list_subagent_turns(
          client,
          "sess_abc123",
          "subagent_abc123"
        )
  """
  @spec list_subagent_turns(client(), String.t(), String.t(), keyword()) :: response()
  def list_subagent_turns(client, session_id, subagent_id, opts \\ [])
      when is_binary(session_id) and is_binary(subagent_id) do
    Client.get(client, subagent_turns_path(session_id, subagent_id), request_opts(opts))
  end

  @doc """
  Retrieves a subagent turn
  (`GET /agents/sessions/{session_id}/subagents/{subagent_id}/turns/{turn_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, turn} =
        ExOpenAI.Agents.Sessions.retrieve_subagent_turn(
          client,
          "sess_abc123",
          "subagent_abc123",
          "turn_abc123"
        )
  """
  @spec retrieve_subagent_turn(client(), String.t(), String.t(), String.t(), keyword()) ::
          response()
  def retrieve_subagent_turn(client, session_id, subagent_id, turn_id, opts \\ [])
      when is_binary(session_id) and is_binary(subagent_id) and is_binary(turn_id) do
    Client.get(
      client,
      subagent_turn_path(session_id, subagent_id, turn_id),
      request_opts(opts)
    )
  end

  @doc """
  Lists subagent turn items
  (`GET /agents/sessions/{session_id}/subagents/{subagent_id}/turns/{turn_id}/items`).

  The API's query parameters pass through `opts`: `params: [after:
  "item_...", limit: 20]`. List values expand into repeated query keys.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, items} =
        ExOpenAI.Agents.Sessions.list_subagent_turn_items(
          client,
          "sess_abc123",
          "subagent_abc123",
          "turn_abc123"
        )
  """
  @spec list_subagent_turn_items(client(), String.t(), String.t(), String.t(), keyword()) ::
          response()
  def list_subagent_turn_items(client, session_id, subagent_id, turn_id, opts \\ [])
      when is_binary(session_id) and is_binary(subagent_id) and is_binary(turn_id) do
    Client.get(
      client,
      subagent_turn_items_path(session_id, subagent_id, turn_id),
      request_opts(opts)
    )
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp session_path(session_id), do: @sessions_path <> "/" <> session_id

  defp artifacts_path(session_id), do: session_path(session_id) <> "/artifacts"

  defp artifact_path(session_id, artifact_id),
    do: artifacts_path(session_id) <> "/" <> artifact_id

  defp artifact_content_path(session_id, artifact_id),
    do: artifact_path(session_id, artifact_id) <> "/content"

  defp events_path(session_id), do: session_path(session_id) <> "/events"

  defp items_path(session_id), do: session_path(session_id) <> "/items"

  defp evaluations_path(session_id, outcome_id),
    do: session_path(session_id) <> "/outcomes/#{outcome_id}/evaluations"

  defp evaluation_path(session_id, outcome_id, evaluation_id),
    do: evaluations_path(session_id, outcome_id) <> "/" <> evaluation_id

  defp traces_path(session_id), do: session_path(session_id) <> "/traces"

  defp turns_path(session_id), do: session_path(session_id) <> "/turns"

  defp turn_path(session_id, turn_id), do: turns_path(session_id) <> "/" <> turn_id

  defp turn_items_path(session_id, turn_id), do: turn_path(session_id, turn_id) <> "/items"

  defp subagents_path(session_id), do: session_path(session_id) <> "/subagents"

  defp subagent_path(session_id, subagent_id),
    do: subagents_path(session_id) <> "/" <> subagent_id

  defp subagent_items_path(session_id, subagent_id),
    do: subagent_path(session_id, subagent_id) <> "/items"

  defp subagent_turns_path(session_id, subagent_id),
    do: subagent_path(session_id, subagent_id) <> "/turns"

  defp subagent_turn_path(session_id, subagent_id, turn_id),
    do: subagent_turns_path(session_id, subagent_id) <> "/" <> turn_id

  defp subagent_turn_items_path(session_id, subagent_id, turn_id),
    do: subagent_turn_path(session_id, subagent_id, turn_id) <> "/items"

  # create_events/4 options: the shared request options plus the optional
  # Idempotency-Key, which is only added when the caller provides one.
  defp create_opts(opts) do
    opts
    |> request_opts()
    |> put_idempotency_key(Keyword.get(opts, :idempotency_key))
  end

  # The API exposes Idempotency-Key on POST /agents/sessions/{id}/events
  # (and on POST /agents/environments, see
  # ExOpenAI.Agents.Environments); it is only sent when the caller
  # provides it.
  defp put_idempotency_key(req_opts, nil), do: req_opts

  defp put_idempotency_key(req_opts, key) do
    Keyword.update(
      req_opts,
      :headers,
      [{"idempotency-key", key}],
      &[{"idempotency-key", key} | &1]
    )
  end

  # Delivers each parsed SSE event to `callback`, carrying a partial
  # trailing event across transport chunks and stopping at the `[DONE]`
  # sentinel (same as ExOpenAI.Responses' streaming internals).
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

defmodule ExOpenAI.ChatKit do
  @moduledoc """
  OpenAI ChatKit API (`/chatkit`) operations: hosted-chat sessions and
  their threads.

  This module implements the six active `/chatkit` operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `create_session/3` | `POST /chatkit/sessions` |
  | `cancel_session/3` | `POST /chatkit/sessions/{session_id}/cancel` |
  | `list_threads/2` | `GET /chatkit/threads` |
  | `retrieve_thread/3` | `GET /chatkit/threads/{thread_id}` |
  | `delete_thread/3` | `DELETE /chatkit/threads/{thread_id}` |
  | `list_thread_items/3` | `GET /chatkit/threads/{thread_id}/items` |

  ChatKit gives an app a hosted chat UI. `create_session/3` mints a
  session (with the client secret the frontend presents); each session
  holds *threads* — the conversations inside it — whose items are the
  individual messages. `cancel_session/3` ends a session that is still
  running.

  ## Usage

      client = ExOpenAI.new("sk-...")

      {:ok, session} =
        ExOpenAI.ChatKit.create_session(client, %{
          "workflow" => "chatkit_workflow_abc123"
        })

      {:ok, %{"id" => session_id}} = session

      {:ok, threads} =
        ExOpenAI.ChatKit.list_threads(client, params: [session: session_id])

      {:ok, %{"data" => [thread | _]}} = threads

      {:ok, items} = ExOpenAI.ChatKit.list_thread_items(client, thread["id"])

      {:ok, _cancelled} = ExOpenAI.ChatKit.cancel_session(client, session_id)

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`. Cancelling a session that already ended is a 400 from
  the API, returned as `{:error, %ExOpenAI.Error{}}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @sessions_path "/chatkit/sessions"
  @threads_path "/chatkit/threads"

  @doc """
  Creates a ChatKit session (`POST /chatkit/sessions`).

  `params` is passed through as the JSON body (the session
  configuration the API defines — for example `"workflow"`); the
  response carries the session's `"id"` and the client secret the
  frontend presents.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, session} =
        ExOpenAI.ChatKit.create_session(client, %{
          "workflow" => "chatkit_workflow_abc123"
        })
  """
  @spec create_session(client(), map(), keyword()) :: response()
  def create_session(client, params, opts \\ []) do
    Client.post(client, @sessions_path, params, request_opts(opts))
  end

  @doc """
  Cancels a ChatKit session
  (`POST /chatkit/sessions/{session_id}/cancel`).

  The request carries no body; the response describes the cancelled
  session. Cancelling a session that already ended is a 400 from the
  API, returned as `{:error, %ExOpenAI.Error{}}`.

  ## Options

  Same per-request options as `create_session/3`.

  ## Examples

      {:ok, cancelled} = ExOpenAI.ChatKit.cancel_session(client, "chatkit_sess_abc123")
  """
  @spec cancel_session(client(), String.t(), keyword()) :: response()
  def cancel_session(client, session_id, opts \\ []) when is_binary(session_id) do
    client
    |> Req.post(Keyword.put(request_opts(opts), :url, cancel_path(session_id)))
    |> Client.handle_response()
  end

  @doc """
  Lists ChatKit threads (`GET /chatkit/threads`).

  The API's query parameters pass through `opts`: `params: [session:
  "chatkit_sess_...", limit: 20, order: "desc"]`. List values expand
  into repeated query keys.

  ## Options

  Same per-request options as `create_session/3`.

  ## Examples

      {:ok, threads} =
        ExOpenAI.ChatKit.list_threads(client, params: [session: "chatkit_sess_1"])
  """
  @spec list_threads(client(), keyword()) :: response()
  def list_threads(client, opts \\ []) do
    Client.get(client, @threads_path, request_opts(opts))
  end

  @doc """
  Retrieves a ChatKit thread (`GET /chatkit/threads/{thread_id}`).

  ## Options

  Same per-request options as `create_session/3`.

  ## Examples

      {:ok, thread} = ExOpenAI.ChatKit.retrieve_thread(client, "chatkit_thread_abc123")
  """
  @spec retrieve_thread(client(), String.t(), keyword()) :: response()
  def retrieve_thread(client, thread_id, opts \\ []) when is_binary(thread_id) do
    Client.get(client, thread_path(thread_id), request_opts(opts))
  end

  @doc """
  Deletes a ChatKit thread (`DELETE /chatkit/threads/{thread_id}`).

  ## Options

  Same per-request options as `create_session/3`.

  ## Examples

      {:ok, deleted} = ExOpenAI.ChatKit.delete_thread(client, "chatkit_thread_abc123")
      # => %{"id" => "chatkit_thread_abc123", "object" => "chatkit.thread.deleted",
      #      "deleted" => true}
  """
  @spec delete_thread(client(), String.t(), keyword()) :: response()
  def delete_thread(client, thread_id, opts \\ []) when is_binary(thread_id) do
    Client.delete(client, thread_path(thread_id), request_opts(opts))
  end

  @doc """
  Lists a ChatKit thread's items
  (`GET /chatkit/threads/{thread_id}/items`).

  Query parameters (`:limit`, `:order`, `:after`, `:before`) pass
  through `params:`; list values expand into repeated query keys.

  ## Options

  Same per-request options as `create_session/3`.

  ## Examples

      {:ok, items} =
        ExOpenAI.ChatKit.list_thread_items(client, "chatkit_thread_abc123")
  """
  @spec list_thread_items(client(), String.t(), keyword()) :: response()
  def list_thread_items(client, thread_id, opts \\ []) when is_binary(thread_id) do
    Client.get(client, thread_items_path(thread_id), request_opts(opts))
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp session_path(session_id), do: @sessions_path <> "/" <> session_id

  defp cancel_path(session_id), do: session_path(session_id) <> "/cancel"

  defp thread_path(thread_id), do: @threads_path <> "/" <> thread_id

  defp thread_items_path(thread_id), do: thread_path(thread_id) <> "/items"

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
  # rejects raw lists (same handling as ExOpenAI.VectorStores).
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

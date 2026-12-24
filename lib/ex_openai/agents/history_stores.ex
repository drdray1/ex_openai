defmodule ExOpenAI.Agents.HistoryStores do
  @moduledoc """
  OpenAI Agents API — history stores (`/agents/history_stores`).

  This module implements the six active `/agents/history_stores`
  operations from `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `create/3` | `POST /agents/history_stores` |
  | `list/2` | `GET /agents/history_stores` |
  | `retrieve/3` | `GET /agents/history_stores/{store_id}` |
  | `update/4` | `POST /agents/history_stores/{store_id}` |
  | `delete/3` | `DELETE /agents/history_stores/{store_id}` |
  | `list_sessions/3` | `GET /agents/history_stores/{store_id}/sessions` |

  A history store persists the transcripts agent sessions produce;
  `list_sessions/3` lists the sessions recorded in one store.

  ## Usage

      {:ok, store} =
        ExOpenAI.Agents.HistoryStores.create(client, %{"name" => "support transcripts"})

      {:ok, %{"id" => store_id}} = store

      {:ok, sessions} = ExOpenAI.Agents.HistoryStores.list_sessions(client, store_id)

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @history_stores_path "/agents/history_stores"

  @doc """
  Creates a history store (`POST /agents/history_stores`).

  `params` is passed through as the JSON body (the store configuration
  the API defines — name, metadata, ...).

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, store} =
        ExOpenAI.Agents.HistoryStores.create(client, %{"name" => "support transcripts"})
  """
  @spec create(client(), map(), keyword()) :: response()
  def create(client, params, opts \\ []) do
    Client.post(client, @history_stores_path, params, request_opts(opts))
  end

  @doc """
  Lists history stores (`GET /agents/history_stores`).

  The API's query parameters pass through `opts`: `params: [after:
  "hstore_...", limit: 20]`. List values expand into repeated query keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, stores} = ExOpenAI.Agents.HistoryStores.list(client, params: [limit: 20])
  """
  @spec list(client(), keyword()) :: response()
  def list(client, opts \\ []) do
    Client.get(client, @history_stores_path, request_opts(opts))
  end

  @doc """
  Retrieves a history store
  (`GET /agents/history_stores/{store_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, store} = ExOpenAI.Agents.HistoryStores.retrieve(client, "hstore_abc123")
  """
  @spec retrieve(client(), String.t(), keyword()) :: response()
  def retrieve(client, store_id, opts \\ []) when is_binary(store_id) do
    Client.get(client, store_path(store_id), request_opts(opts))
  end

  @doc """
  Updates a history store (`POST /agents/history_stores/{store_id}`).

  `params` is passed through as the JSON body with the fields to change.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, store} =
        ExOpenAI.Agents.HistoryStores.update(client, "hstore_abc123", %{"name" => "renamed"})
  """
  @spec update(client(), String.t(), map(), keyword()) :: response()
  def update(client, store_id, params, opts \\ []) when is_binary(store_id) do
    Client.post(client, store_path(store_id), params, request_opts(opts))
  end

  @doc """
  Deletes a history store (`DELETE /agents/history_stores/{store_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} = ExOpenAI.Agents.HistoryStores.delete(client, "hstore_abc123")
  """
  @spec delete(client(), String.t(), keyword()) :: response()
  def delete(client, store_id, opts \\ []) when is_binary(store_id) do
    Client.delete(client, store_path(store_id), request_opts(opts))
  end

  @doc """
  Lists history store sessions
  (`GET /agents/history_stores/{store_id}/sessions`).

  The API's query parameters pass through `opts`: `params: [after:
  "sess_...", limit: 20]`. List values expand into repeated query keys.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, sessions} =
        ExOpenAI.Agents.HistoryStores.list_sessions(client, "hstore_abc123")
  """
  @spec list_sessions(client(), String.t(), keyword()) :: response()
  def list_sessions(client, store_id, opts \\ []) when is_binary(store_id) do
    Client.get(client, sessions_path(store_id), request_opts(opts))
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp store_path(store_id), do: @history_stores_path <> "/" <> store_id

  defp sessions_path(store_id), do: store_path(store_id) <> "/sessions"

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

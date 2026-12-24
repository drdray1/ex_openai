defmodule ExOpenAI.Agents.MemoryStores do
  @moduledoc """
  OpenAI Agents API — memory stores and notes (`/agents/memory_stores`).

  This module implements the nine active `/agents/memory_stores`
  operations from `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `create/3` | `POST /agents/memory_stores` |
  | `list/2` | `GET /agents/memory_stores` |
  | `retrieve/3` | `GET /agents/memory_stores/{store_id}` |
  | `update/4` | `POST /agents/memory_stores/{store_id}` |
  | `create_note/4` | `POST /agents/memory_stores/{store_id}/notes` |
  | `list_notes/3` | `GET /agents/memory_stores/{store_id}/notes` |
  | `retrieve_note/4` | `GET /agents/memory_stores/{store_id}/notes/{note_id}` |
  | `update_note/5` | `POST /agents/memory_stores/{store_id}/notes/{note_id}` |
  | `delete_note/4` | `DELETE /agents/memory_stores/{store_id}/notes/{note_id}` |

  A memory store persists facts an agent should remember across sessions;
  each *note* is one remembered fact.

  ## Usage

      {:ok, store} =
        ExOpenAI.Agents.MemoryStores.create(client, %{"name" => "customer facts"})

      {:ok, %{"id" => store_id}} = store

      {:ok, note} =
        ExOpenAI.Agents.MemoryStores.create_note(client, store_id, %{
          "content" => "The customer prefers email support."
        })

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @memory_stores_path "/agents/memory_stores"

  @doc """
  Creates a memory store (`POST /agents/memory_stores`).

  `params` is passed through as the JSON body (the store configuration
  the API defines — name, metadata, ...).

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, store} =
        ExOpenAI.Agents.MemoryStores.create(client, %{"name" => "customer facts"})
  """
  @spec create(client(), map(), keyword()) :: response()
  def create(client, params, opts \\ []) do
    Client.post(client, @memory_stores_path, params, request_opts(opts))
  end

  @doc """
  Lists memory stores (`GET /agents/memory_stores`).

  The API's query parameters pass through `opts`: `params: [after:
  "mstore_...", limit: 20]`. List values expand into repeated query keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, stores} = ExOpenAI.Agents.MemoryStores.list(client, params: [limit: 20])
  """
  @spec list(client(), keyword()) :: response()
  def list(client, opts \\ []) do
    Client.get(client, @memory_stores_path, request_opts(opts))
  end

  @doc """
  Retrieves a memory store
  (`GET /agents/memory_stores/{store_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, store} = ExOpenAI.Agents.MemoryStores.retrieve(client, "mstore_abc123")
  """
  @spec retrieve(client(), String.t(), keyword()) :: response()
  def retrieve(client, store_id, opts \\ []) when is_binary(store_id) do
    Client.get(client, store_path(store_id), request_opts(opts))
  end

  @doc """
  Updates a memory store (`POST /agents/memory_stores/{store_id}`).

  `params` is passed through as the JSON body with the fields to change.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, store} =
        ExOpenAI.Agents.MemoryStores.update(client, "mstore_abc123", %{"name" => "renamed"})
  """
  @spec update(client(), String.t(), map(), keyword()) :: response()
  def update(client, store_id, params, opts \\ []) when is_binary(store_id) do
    Client.post(client, store_path(store_id), params, request_opts(opts))
  end

  @doc """
  Creates a memory note
  (`POST /agents/memory_stores/{store_id}/notes`).

  `params` is passed through as the JSON body (the note's `"content"`
  and any metadata the API defines).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, note} =
        ExOpenAI.Agents.MemoryStores.create_note(client, "mstore_abc123", %{
          "content" => "The customer prefers email support."
        })
  """
  @spec create_note(client(), String.t(), map(), keyword()) :: response()
  def create_note(client, store_id, params, opts \\ []) when is_binary(store_id) do
    Client.post(client, notes_path(store_id), params, request_opts(opts))
  end

  @doc """
  Lists memory notes (`GET /agents/memory_stores/{store_id}/notes`).

  The API's query parameters pass through `opts`: `params: [after:
  "note_...", limit: 20]`. List values expand into repeated query keys.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, notes} = ExOpenAI.Agents.MemoryStores.list_notes(client, "mstore_abc123")
  """
  @spec list_notes(client(), String.t(), keyword()) :: response()
  def list_notes(client, store_id, opts \\ []) when is_binary(store_id) do
    Client.get(client, notes_path(store_id), request_opts(opts))
  end

  @doc """
  Retrieves a memory note
  (`GET /agents/memory_stores/{store_id}/notes/{note_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, note} =
        ExOpenAI.Agents.MemoryStores.retrieve_note(client, "mstore_abc123", "note_abc123")
  """
  @spec retrieve_note(client(), String.t(), String.t(), keyword()) :: response()
  def retrieve_note(client, store_id, note_id, opts \\ [])
      when is_binary(store_id) and is_binary(note_id) do
    Client.get(client, note_path(store_id, note_id), request_opts(opts))
  end

  @doc """
  Updates a memory note
  (`POST /agents/memory_stores/{store_id}/notes/{note_id}`).

  `params` is passed through as the JSON body with the fields to change.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, note} =
        ExOpenAI.Agents.MemoryStores.update_note(client, "mstore_abc123", "note_abc123", %{
          "content" => "Updated fact."
        })
  """
  @spec update_note(client(), String.t(), String.t(), map(), keyword()) :: response()
  def update_note(client, store_id, note_id, params, opts \\ [])
      when is_binary(store_id) and is_binary(note_id) do
    Client.post(client, note_path(store_id, note_id), params, request_opts(opts))
  end

  @doc """
  Deletes a memory note
  (`DELETE /agents/memory_stores/{store_id}/notes/{note_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Agents.MemoryStores.delete_note(client, "mstore_abc123", "note_abc123")
  """
  @spec delete_note(client(), String.t(), String.t(), keyword()) :: response()
  def delete_note(client, store_id, note_id, opts \\ [])
      when is_binary(store_id) and is_binary(note_id) do
    Client.delete(client, note_path(store_id, note_id), request_opts(opts))
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp store_path(store_id), do: @memory_stores_path <> "/" <> store_id

  defp notes_path(store_id), do: store_path(store_id) <> "/notes"

  defp note_path(store_id, note_id), do: notes_path(store_id) <> "/" <> note_id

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

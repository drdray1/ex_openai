defmodule ExOpenAI.VectorStores do
  @moduledoc """
  OpenAI Vector Stores API (`/vector_stores`) operations: store CRUD,
  files, file batches, and search.

  This module implements the sixteen active `/vector_stores` operations
  from `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `list/2` | `GET /vector_stores` |
  | `create/3` | `POST /vector_stores` |
  | `get/3` | `GET /vector_stores/{vector_store_id}` |
  | `update/4` | `POST /vector_stores/{vector_store_id}` |
  | `delete/3` | `DELETE /vector_stores/{vector_store_id}` |
  | `list_files/3` | `GET /vector_stores/{vector_store_id}/files` |
  | `create_file/4` | `POST /vector_stores/{vector_store_id}/files` |
  | `get_file/4` | `GET /vector_stores/{vector_store_id}/files/{file_id}` |
  | `update_file/5` | `POST /vector_stores/{vector_store_id}/files/{file_id}` |
  | `delete_file/4` | `DELETE /vector_stores/{vector_store_id}/files/{file_id}` |
  | `content/4` | `GET /vector_stores/{vector_store_id}/files/{file_id}/content` |
  | `create_file_batch/4` | `POST /vector_stores/{vector_store_id}/file_batches` |
  | `get_file_batch/4` | `GET /vector_stores/{vector_store_id}/file_batches/{batch_id}` |
  | `cancel_file_batch/4` | `POST /vector_stores/{vector_store_id}/file_batches/{batch_id}/cancel` |
  | `list_file_batch_files/4` | `GET /vector_stores/{vector_store_id}/file_batches/{batch_id}/files` |
  | `search/4` | `POST /vector_stores/{vector_store_id}/search` |

  plus the `extract_vector_stores/1` and `extract_vector_store_files/1`
  helpers, like `ExOpenAI.Files`.

  ## Workflow

      client = ExOpenAI.new("sk-...")

      {:ok, store} =
        ExOpenAI.VectorStores.create(client, %{"name" => "Support docs"})

      {:ok, %{"id" => store_id}} = store

      # Attach an already-uploaded file (see ExOpenAI.Files.upload/4).
      {:ok, vector_store_file} =
        ExOpenAI.VectorStores.create_file(client, store_id, %{
          "file_id" => "file-abc123",
          "chunking_strategy" => %{"type" => "auto"}
        })

      # Or batch-attach several files and poll the batch until it finishes.
      {:ok, batch} =
        ExOpenAI.VectorStores.create_file_batch(client, store_id, %{"file_ids" => ["file-abc123"]})

      {:ok, batch} = ExOpenAI.VectorStores.get_file_batch(client, store_id, batch["id"])

      # A file that is still processing has status "in_progress"; only
      # files that reached "completed" are searchable.

      {:ok, results} =
        ExOpenAI.VectorStores.search(client, store_id, %{
          "query" => "How do I reset my password?",
          "filters" => %{"type" => "equals", "key" => "department", "value" => "support"},
          "max_num_results" => 5
        })

  File attachments take `"file_id"` (the id from the Files API), an
  optional `"chunking_strategy"` (`%{"type" => "auto"}` or
  `%{"type" => "by_token", ...}`), and optional `"attributes"` used for
  search filtering; `update_file/5` replaces the attributes later.
  `create_file_batch/4` takes `"file_ids"`; a batch that is still running
  comes back with `"status" => "in_progress"` (or `"cancelled"`), and
  `cancel_file_batch/4` cancels a batch that has not finished yet —
  cancelling one that already did is a 400 from the API, returned as
  `{:error, %ExOpenAI.Error{}}`.

  `search/4` passes `"query"` and the optional `"filters"`,
  `"max_num_results"`, and `"ranking_options"` through unchanged.

  `content/4` returns the attached file's raw bytes (human-readable
  JSONL, binaries...) with `decoders: false`, exactly like
  `ExOpenAI.Files.content/3`.

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @vector_stores_path "/vector_stores"

  # =========================================================================
  # Stores.
  # =========================================================================

  @doc """
  Lists vector stores (`GET /vector_stores`).

  The API's query parameters pass through `opts`: `params:
  [limit: 20, order: "desc", after: "vs_...", before: "vs_...",
  filter: "..." ]`. List values expand into repeated query keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, stores} = ExOpenAI.VectorStores.list(client, params: [limit: 20])

      ExOpenAI.VectorStores.extract_vector_stores(stores)
  """
  @spec list(client(), keyword()) :: response()
  def list(client, opts \\ []) do
    Client.get(client, @vector_stores_path, request_opts(opts))
  end

  @doc """
  Creates a vector store (`POST /vector_stores`).

  `params` is passed through as the JSON body; the API accepts `"name"`
  and `"metadata"` (and `"expires_after"` on supported accounts).

  Returns the vector store object — `{"id" => "vs_...", ...}` — or
  `{:error, %ExOpenAI.Error{}}`.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, store} = ExOpenAI.VectorStores.create(client, %{"name" => "Support docs"})
  """
  @spec create(client(), map(), keyword()) :: response()
  def create(client, params, opts \\ []) do
    Client.post(client, @vector_stores_path, params, request_opts(opts))
  end

  @doc """
  Retrieves a vector store (`GET /vector_stores/{vector_store_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, store} = ExOpenAI.VectorStores.get(client, "vs_abc123")
  """
  @spec get(client(), String.t(), keyword()) :: response()
  def get(client, vector_store_id, opts \\ []) when is_binary(vector_store_id) do
    Client.get(client, store_path(vector_store_id), request_opts(opts))
  end

  @doc """
  Modifies a vector store (`POST /vector_stores/{vector_store_id}`).

  `params` is passed through as the JSON body (`"name"`, `"metadata"`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, store} =
        ExOpenAI.VectorStores.update(client, "vs_abc123", %{
          "name" => "Renamed docs"
        })
  """
  @spec update(client(), String.t(), map(), keyword()) :: response()
  def update(client, vector_store_id, params, opts \\ []) when is_binary(vector_store_id) do
    Client.post(client, store_path(vector_store_id), params, request_opts(opts))
  end

  @doc """
  Deletes a vector store (`DELETE /vector_stores/{vector_store_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} = ExOpenAI.VectorStores.delete(client, "vs_abc123")
      # => %{"id" => "vs_abc123", "object" => "vector_store.deleted", "deleted" => true}
  """
  @spec delete(client(), String.t(), keyword()) :: response()
  def delete(client, vector_store_id, opts \\ []) when is_binary(vector_store_id) do
    Client.delete(client, store_path(vector_store_id), request_opts(opts))
  end

  # =========================================================================
  # Files.
  # =========================================================================

  @doc """
  Lists the files attached to a vector store
  (`GET /vector_stores/{vector_store_id}/files`).

  Query parameters (`:limit`, `:order`, `:after`, `:before`, `:filter`)
  pass through `params:`; list values expand into repeated query keys.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, files} = ExOpenAI.VectorStores.list_files(client, "vs_abc123")

      ExOpenAI.VectorStores.extract_vector_store_files(files)
  """
  @spec list_files(client(), String.t(), keyword()) :: response()
  def list_files(client, vector_store_id, opts \\ []) when is_binary(vector_store_id) do
    Client.get(client, files_path(vector_store_id), request_opts(opts))
  end

  @doc """
  Attaches an existing file to a vector store
  (`POST /vector_stores/{vector_store_id}/files`).

  `params` is passed through as the JSON body: `"file_id"` (a file
  uploaded via the Files API — uploads themselves are
  `ExOpenAI.Files.upload/4`), an optional `"chunking_strategy"`
  (`%{"type" => "auto"}`, or `%{"type" => "by_token", ...}`), and
  optional `"attributes"` for search filters. The attached file starts
  with status `"in_progress"` until indexing finishes.

  Returns the vector store file object, or `{:error, %ExOpenAI.Error{}}`.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, vector_store_file} =
        ExOpenAI.VectorStores.create_file(client, "vs_abc123", %{
          "file_id" => "file-abc123",
          "chunking_strategy" => %{"type" => "auto"}
        })
  """
  @spec create_file(client(), String.t(), map(), keyword()) :: response()
  def create_file(client, vector_store_id, params, opts \\ []) when is_binary(vector_store_id) do
    Client.post(client, files_path(vector_store_id), params, request_opts(opts))
  end

  @doc """
  Retrieves a vector store file's metadata
  (`GET /vector_stores/{vector_store_id}/files/{file_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, vector_store_file} =
        ExOpenAI.VectorStores.get_file(client, "vs_abc123", "vsfile_abc123")
  """
  @spec get_file(client(), String.t(), String.t(), keyword()) :: response()
  def get_file(client, vector_store_id, file_id, opts \\ [])
      when is_binary(vector_store_id) and is_binary(file_id) do
    Client.get(client, file_path(vector_store_id, file_id), request_opts(opts))
  end

  @doc """
  Updates a vector store file's attributes
  (`POST /vector_stores/{vector_store_id}/files/{file_id}`).

  `params` is passed through as the JSON body
  (`%{"attributes" => %{...}}`); replaced attributes apply to subsequent
  searches.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, vector_store_file} =
        ExOpenAI.VectorStores.update_file(client, "vs_abc123", "vsfile_abc123", %{
          "attributes" => %{"department" => "support"}
        })
  """
  @spec update_file(client(), String.t(), String.t(), map(), keyword()) :: response()
  def update_file(client, vector_store_id, file_id, params, opts \\ [])
      when is_binary(vector_store_id) and is_binary(file_id) do
    Client.post(client, file_path(vector_store_id, file_id), params, request_opts(opts))
  end

  @doc """
  Removes a file from a vector store
  (`DELETE /vector_stores/{vector_store_id}/files/{file_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.VectorStores.delete_file(client, "vs_abc123", "vsfile_abc123")
      # => %{"id" => "vsfile_abc123", "object" => "vector_store.file.deleted",
      #      "deleted" => true}
  """
  @spec delete_file(client(), String.t(), String.t(), keyword()) :: response()
  def delete_file(client, vector_store_id, file_id, opts \\ [])
      when is_binary(vector_store_id) and is_binary(file_id) do
    Client.delete(client, file_path(vector_store_id, file_id), request_opts(opts))
  end

  @doc """
  Downloads a vector store file's content as raw bytes
  (`GET /vector_stores/{vector_store_id}/files/{file_id}/content`).

  The response is returned undecoded (`decoders: false`), so the file
  comes back exactly as stored, like `ExOpenAI.Files.content/3`. Pair
  with `File.write/2` to save it:

      {:ok, bytes} = ExOpenAI.VectorStores.content(client, "vs_1", "vsfile_1")
      :ok = File.write("downloaded.jsonl", bytes)

  ## Options

  Same per-request options as `list/2`.
  """
  @spec content(client(), String.t(), String.t(), keyword()) :: response()
  def content(client, vector_store_id, file_id, opts \\ [])
      when is_binary(vector_store_id) and is_binary(file_id) do
    Client.get(
      client,
      content_path(vector_store_id, file_id),
      Keyword.merge(request_opts(opts), decoders: false)
    )
  end

  # =========================================================================
  # File batches.
  # =========================================================================

  @doc """
  Attaches a batch of files to a vector store
  (`POST /vector_stores/{vector_store_id}/file_batches`).

  `params` is passed through as the JSON body — the API requires
  `"file_ids"` (a list of file ids from the Files API). The returned
  batch runs asynchronously: poll it with `get_file_batch/4` until its
  `"status"` is `"completed"` (files that failed show `"cancelled"` in
  their object statuses).

  Returns the batch object, or `{:error, %ExOpenAI.Error{}}`.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, batch} =
        ExOpenAI.VectorStores.create_file_batch(client, "vs_abc123", %{
          "file_ids" => ["file-abc123"]
        })
  """
  @spec create_file_batch(client(), String.t(), map(), keyword()) :: response()
  def create_file_batch(client, vector_store_id, params, opts \\ [])
      when is_binary(vector_store_id) do
    Client.post(client, batches_path(vector_store_id), params, request_opts(opts))
  end

  @doc """
  Retrieves a vector store file batch
  (`GET /vector_stores/{vector_store_id}/file_batches/{batch_id}`).

  A batch that is still running comes back with
  `"status" => "in_progress"`.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, batch} =
        ExOpenAI.VectorStores.get_file_batch(client, "vs_abc123", "vsfb_abc123")
  """
  @spec get_file_batch(client(), String.t(), String.t(), keyword()) :: response()
  def get_file_batch(client, vector_store_id, batch_id, opts \\ [])
      when is_binary(vector_store_id) and is_binary(batch_id) do
    Client.get(client, batch_path(vector_store_id, batch_id), request_opts(opts))
  end

  @doc """
  Cancels a vector store file batch
  (`POST /vector_stores/{vector_store_id}/file_batches/{batch_id}/cancel`).

  Only batches that have not finished yet can be cancelled; cancelling
  a completed or cancelled batch is a 400 from the API and maps to
  `{:error, %ExOpenAI.Error{}}`.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, batch} =
        ExOpenAI.VectorStores.cancel_file_batch(client, "vs_abc123", "vsfb_abc123")
  """
  @spec cancel_file_batch(client(), String.t(), String.t(), keyword()) :: response()
  def cancel_file_batch(client, vector_store_id, batch_id, opts \\ [])
      when is_binary(vector_store_id) and is_binary(batch_id) do
    client
    |> Req.post(Keyword.put(request_opts(opts), :url, cancel_path(vector_store_id, batch_id)))
    |> Client.handle_response()
  end

  @doc """
  Lists the files of a vector store file batch
  (`GET /vector_stores/{vector_store_id}/file_batches/{batch_id}/files`).

  While the batch is running, the listed files have
  `"status" => "in_progress"`. Query parameters (`:after`, `:before`,
  `:limit`, `:order`) pass through `params:`.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, files} =
        ExOpenAI.VectorStores.list_file_batch_files(client, "vs_abc123", "vsfb_abc123")
  """
  @spec list_file_batch_files(client(), String.t(), String.t(), keyword()) :: response()
  def list_file_batch_files(client, vector_store_id, batch_id, opts \\ [])
      when is_binary(vector_store_id) and is_binary(batch_id) do
    Client.get(client, batch_files_path(vector_store_id, batch_id), request_opts(opts))
  end

  # =========================================================================
  # Search.
  # =========================================================================

  @doc """
  Searches a vector store (`POST /vector_stores/{vector_store_id}/search`).

  `params` is passed through as the JSON body: `"query"` (the search
  text) and any of the optional `"filters"` (for example
  `%{"type" => "equals", "key" => "department", "value" => "support"}`
  matching the `"attributes"` set by `create_file/4` / `update_file/5`),
  `"max_num_results"`, and `"ranking_options"`. Only files whose
  indexing finished (`"status" => "completed"`) can appear in results.

  Returns the search results map (with `"results"`), or
  `{:error, %ExOpenAI.Error{}}`.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, results} =
        ExOpenAI.VectorStores.search(client, "vs_abc123", %{
          "query" => "How do I reset my password?",
          "filters" => %{
            "type" => "equals",
            "key" => "department",
            "value" => "support"
          },
          "max_num_results" => 5
        })
  """
  @spec search(client(), String.t(), map(), keyword()) :: response()
  def search(client, vector_store_id, params, opts \\ []) when is_binary(vector_store_id) do
    Client.post(client, search_path(vector_store_id), params, request_opts(opts))
  end

  # =========================================================================
  # Extraction helpers.
  # =========================================================================

  @doc """
  The list of vector store maps from a `list/2` response, or `[]`.

  ## Examples

      iex> ExOpenAI.VectorStores.extract_vector_stores(%{"data" => [%{"id" => "vs_1"}]})
      [%{"id" => "vs_1"}]

      iex> ExOpenAI.VectorStores.extract_vector_stores(%{})
      []
  """
  @spec extract_vector_stores(map()) :: [map()]
  def extract_vector_stores(%{"data" => data}) when is_list(data), do: data
  def extract_vector_stores(_), do: []

  @doc """
  The list of vector store file maps from a `list_files/3` or
  `list_file_batch_files/4` response, or `[]`.

  ## Examples

      iex> ExOpenAI.VectorStores.extract_vector_store_files(%{"data" => [%{"id" => "vsfile_1"}]})
      [%{"id" => "vsfile_1"}]

      iex> ExOpenAI.VectorStores.extract_vector_store_files(%{})
      []
  """
  @spec extract_vector_store_files(map()) :: [map()]
  def extract_vector_store_files(%{"data" => data}) when is_list(data), do: data
  def extract_vector_store_files(%{"files" => files}) when is_list(files), do: files
  def extract_vector_store_files(_), do: []

  # ---------------------------------------------------------------------------
  # Internals.

  defp store_path(vector_store_id), do: @vector_stores_path <> "/" <> vector_store_id

  defp files_path(vector_store_id), do: store_path(vector_store_id) <> "/files"

  defp file_path(vector_store_id, file_id), do: files_path(vector_store_id) <> "/" <> file_id

  defp content_path(vector_store_id, file_id),
    do: file_path(vector_store_id, file_id) <> "/content"

  defp batches_path(vector_store_id), do: store_path(vector_store_id) <> "/file_batches"

  defp batch_path(vector_store_id, batch_id),
    do: batches_path(vector_store_id) <> "/" <> batch_id

  defp cancel_path(vector_store_id, batch_id),
    do: batch_path(vector_store_id, batch_id) <> "/cancel"

  defp batch_files_path(vector_store_id, batch_id),
    do: batch_path(vector_store_id, batch_id) <> "/files"

  defp search_path(vector_store_id), do: store_path(vector_store_id) <> "/search"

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
  # rejects raw lists (same handling as ExOpenAI.Files).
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

defmodule ExOpenAI.Containers do
  @moduledoc """
  OpenAI Containers API (`/containers`) operations: container CRUD and
  the files stored inside a container.

  This module implements the nine active `/containers` operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `list/2` | `GET /containers` |
  | `create/3` | `POST /containers` |
  | `retrieve/3` | `GET /containers/{container_id}` |
  | `delete/3` | `DELETE /containers/{container_id}` |
  | `create_file/4` | `POST /containers/{container_id}/files` |
  | `list_files/3` | `GET /containers/{container_id}/files` |
  | `retrieve_file/4` | `GET /containers/{container_id}/files/{file_id}` |
  | `delete_file/4` | `DELETE /containers/{container_id}/files/{file_id}` |
  | `content/4` | `GET /containers/{container_id}/files/{file_id}/content` |

  A container is a writable execution environment for an agent session;
  `create_file/4` places files into it (as JSON references or as
  multipart uploads), and `content/4` downloads them back as raw bytes.

  ## Usage

      client = ExOpenAI.new("sk-...")

      {:ok, container} =
        ExOpenAI.Containers.create(client, %{"name" => "analysis sandbox"})

      {:ok, %{"id" => container_id}} = container

      # Upload a file into the container (multipart).
      {:ok, container_file} =
        ExOpenAI.Containers.create_file(client, container_id, %{
          "path" => "input.jsonl"
        }, file: {"input.jsonl", jsonl_bytes})

      # ... or reference one already uploaded via ExOpenAI.Files (JSON).
      {:ok, container_file} =
        ExOpenAI.Containers.create_file(client, container_id, %{
          "file_id" => "file-abc123",
          "path" => "input.jsonl"
        })

      {:ok, files} = ExOpenAI.Containers.list_files(client, container_id)

      {:ok, bytes} =
        ExOpenAI.Containers.content(client, container_id, container_file["id"])

      # => the raw file bytes, never JSON-decoded

  `create_file/4` accepts two shapes, chosen by how you call it:

    - **JSON** — pass `params` only: the file reference fields the API
      defines (for example `"file_id"` plus `"path"`), sent as an
      `application/json` body.
    - **Multipart** — pass the file source with the `:file` option (a
      path, `{:file, path}`, `{filename, contents}`, or
      `{:content, bytes, filename}`, like `ExOpenAI.Files.upload/4`):
      the request becomes `multipart/form-data` with a `"file"` part
      plus the `params` fields.

  `content/4` returns the stored file's raw bytes with `decoders: false`,
  exactly like `ExOpenAI.Files.content/3` and
  `ExOpenAI.VectorStores.content/4`.

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.{Client, Multipart}

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @type file_source ::
          Path.t()
          | {:file, Path.t()}
          | {String.t(), binary()}
          | {:content, binary(), String.t()}

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @containers_path "/containers"

  @doc """
  Lists containers (`GET /containers`).

  The API's query parameters pass through `opts`: `params: [limit: 20,
  order: "desc", after: "ctr_..."]`. List values expand into repeated
  query keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, containers} = ExOpenAI.Containers.list(client, params: [limit: 20])
  """
  @spec list(client(), keyword()) :: response()
  def list(client, opts \\ []) do
    Client.get(client, @containers_path, request_opts(opts))
  end

  @doc """
  Creates a container (`POST /containers`).

  `params` is passed through as the JSON body (the container
  configuration the API defines — "name", optional "template",
  "expires_after", ...); the response describes the created container,
  including its `"id"`.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, container} =
        ExOpenAI.Containers.create(client, %{"name" => "analysis sandbox"})
  """
  @spec create(client(), map(), keyword()) :: response()
  def create(client, params, opts \\ []) do
    Client.post(client, @containers_path, params, request_opts(opts))
  end

  @doc """
  Retrieves a container (`GET /containers/{container_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, container} = ExOpenAI.Containers.retrieve(client, "ctr_abc123")
  """
  @spec retrieve(client(), String.t(), keyword()) :: response()
  def retrieve(client, container_id, opts \\ []) when is_binary(container_id) do
    Client.get(client, container_path(container_id), request_opts(opts))
  end

  @doc """
  Deletes a container (`DELETE /containers/{container_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} = ExOpenAI.Containers.delete(client, "ctr_abc123")
      # => %{"id" => "ctr_abc123", "object" => "container.deleted",
      #      "deleted" => true}
  """
  @spec delete(client(), String.t(), keyword()) :: response()
  def delete(client, container_id, opts \\ []) when is_binary(container_id) do
    Client.delete(client, container_path(container_id), request_opts(opts))
  end

  @doc """
  Creates a container file (`POST /containers/{container_id}/files`).

  Two creation methods, selected by how you call it:

    - **JSON** — pass the file reference fields as `params` (for example
      `%{"file_id" => "file-abc123", "path" => "input.jsonl"}`); the
      request is `application/json`.
    - **Multipart upload** — pass the file source with the `:file`
      option (a path, `{:file, path}`, `{filename, contents}`, or
      `{:content, bytes, filename}`, like `ExOpenAI.Files.upload/4`);
      the request becomes `multipart/form-data` with a `"file"` part
      plus the `params` fields (a missing local file raises from
      `File.read!/1`, like `ExOpenAI.Files`).

  Returns the container file object, or `{:error, %ExOpenAI.Error{}}`.

  ## Options

  Same per-request options as `list/2`, plus `:file` — the upload source
  that switches the request to multipart.

  ## Examples

      {:ok, container_file} =
        ExOpenAI.Containers.create_file(client, "ctr_abc123", %{
          "path" => "input.jsonl"
        }, file: {"input.jsonl", jsonl})
  """
  @spec create_file(client(), String.t(), map(), keyword()) :: response()
  def create_file(client, container_id, params \\ %{}, opts \\ [])
      when is_binary(container_id) do
    req_opts = request_opts(opts)

    case Keyword.fetch(opts, :file) do
      {:ok, source} ->
        parts = field_parts(params) ++ [upload_part("file", source)]
        Client.post_multipart(client, files_path(container_id), parts, req_opts)

      :error ->
        Client.post(client, files_path(container_id), params, req_opts)
    end
  end

  @doc """
  Lists the files in a container
  (`GET /containers/{container_id}/files`).

  Query parameters (`:limit`, `:order`, `:after`, `:before`) pass
  through `params:`; list values expand into repeated query keys.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, files} = ExOpenAI.Containers.list_files(client, "ctr_abc123")
  """
  @spec list_files(client(), String.t(), keyword()) :: response()
  def list_files(client, container_id, opts \\ []) when is_binary(container_id) do
    Client.get(client, files_path(container_id), request_opts(opts))
  end

  @doc """
  Retrieves a container file's metadata
  (`GET /containers/{container_id}/files/{file_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, container_file} =
        ExOpenAI.Containers.retrieve_file(client, "ctr_abc123", "cfile_abc123")
  """
  @spec retrieve_file(client(), String.t(), String.t(), keyword()) :: response()
  def retrieve_file(client, container_id, file_id, opts \\ [])
      when is_binary(container_id) and is_binary(file_id) do
    Client.get(client, file_path(container_id, file_id), request_opts(opts))
  end

  @doc """
  Deletes a container file
  (`DELETE /containers/{container_id}/files/{file_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Containers.delete_file(client, "ctr_abc123", "cfile_abc123")
      # => %{"id" => "cfile_abc123", "object" => "container.file.deleted",
      #      "deleted" => true}
  """
  @spec delete_file(client(), String.t(), String.t(), keyword()) :: response()
  def delete_file(client, container_id, file_id, opts \\ [])
      when is_binary(container_id) and is_binary(file_id) do
    Client.delete(client, file_path(container_id, file_id), request_opts(opts))
  end

  @doc """
  Downloads a container file's content as raw bytes
  (`GET /containers/{container_id}/files/{file_id}/content`).

  The response is returned undecoded (`decoders: false`), so the file
  comes back exactly as stored — JSONL, binaries... Pair with
  `File.write/2` to save it:

      {:ok, bytes} = ExOpenAI.Containers.content(client, "ctr_1", "cfile_1")
      :ok = File.write("downloaded.jsonl", bytes)

  ## Options

  Same per-request options as `list/2`.
  """
  @spec content(client(), String.t(), String.t(), keyword()) :: response()
  def content(client, container_id, file_id, opts \\ [])
      when is_binary(container_id) and is_binary(file_id) do
    Client.get(
      client,
      content_path(container_id, file_id),
      Keyword.merge(request_opts(opts), decoders: false)
    )
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp container_path(container_id), do: @containers_path <> "/" <> container_id

  defp files_path(container_id), do: container_path(container_id) <> "/files"

  defp file_path(container_id, file_id), do: files_path(container_id) <> "/" <> file_id

  defp content_path(container_id, file_id), do: file_path(container_id, file_id) <> "/content"

  # Params as multipart fields (ExOpenAI.Files and ExOpenAI.Audio do the
  # same): nil values are dropped, and map/list values are stringified by
  # Multipart.field/2 (JSON-encoded).
  defp field_parts(params) do
    Enum.flat_map(params, fn
      {_key, nil} -> []
      {key, value} -> [Multipart.field(key, value)]
    end)
  end

  # Upload sources are the ones ExGrok uses: a path, `{:file, path}`,
  # `{filename, contents}`, or `{:content, bytes, filename}`. A missing
  # file raises from File.read!/1, like ExGrok.
  defp upload_part(name, path) when is_binary(path), do: Multipart.file(name, path)

  defp upload_part(name, {:file, path}) when is_binary(path), do: Multipart.file(name, path)

  defp upload_part(name, {:content, bytes, filename}) when is_binary(bytes),
    do: Multipart.file(name, {filename, bytes})

  defp upload_part(name, {filename, contents}) when is_binary(filename) and is_binary(contents),
    do: Multipart.file(name, {filename, contents})

  # ---------------------------------------------------------------------------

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

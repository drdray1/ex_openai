defmodule ExOpenAI.Files do
  @moduledoc """
  OpenAI Files API (`/files`) operations: upload, list, retrieve,
  download, and delete.

  This module implements the five active `/files` operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `list/2` | `GET /files` |
  | `upload/4` | `POST /files` (multipart) |
  | `get/3` | `GET /files/{file_id}` |
  | `content/3` | `GET /files/{file_id}/content` (raw bytes) |
  | `delete/3` | `DELETE /files/{file_id}` |

  plus `upload_large/4`, a convenience that splits a large binary into
  upload parts (`ExOpenAI.Uploads`), uploads them, and completes the
  upload, and the `extract_file_id/1` and `extract_files/1` helpers,
  like `ExGrok.Files`.

  ## Uploading a file

      client = ExOpenAI.new("sk-...")

      {:ok, file} =
        ExOpenAI.Files.upload(client, {:file, "examples.jsonl"}, %{
          "purpose" => "fine-tune"
        })

      file_id = ExOpenAI.Files.extract_file_id(file)

      {:ok, jsonl} = ExOpenAI.Files.content(client, file_id)
      # => the raw file bytes, never JSON-decoded

      {:ok, _deleted} = ExOpenAI.Files.delete(client, file_id)

  Sources are `path`, `{:file, path}`, `{filename, contents}`, or
  `{:content, bytes, filename}`. `params` carries the remaining
  multipart fields: `"purpose"` (required by the API) and any parameter
  the endpoint accepts, e.g. `"expires_after" => %{"minutes" => 60}`.
  Request parts pass through unchanged; list values become repeated
  `"key[]"` parts, the OpenAI multipart-array convention.

  `content/3` returns the file's raw bytes (human-readable JSONL, audio,
  binaries...) with `decoders: false`, so a file whose content is itself
  JSON — or JSONL — still comes back as bytes, exactly as stored.

  ## Large files (chunked uploads)

  `upload_large/4` creates an upload (`POST /uploads`), splits the
  binary into parts of `:chunk_size` bytes (default 1 MiB; every part
  except possibly the last must be at least 512 KB, like the API),
  uploads each part (`POST /uploads/{upload_id}/parts`), and completes
  the upload (`POST /uploads/{upload_id}/complete`). It returns the
  completed file object, like `upload/4`:

      {:ok, file} =
        ExOpenAI.Files.upload_large(client, {"big.jsonl", big_bytes}, %{
          "purpose" => "fine-tune"
        })

  ## Listing

  `list/2` passes the API's query parameters through (`:purpose`,
  `:limit`, `:order`, `:after`) via `params:`; list values expand into
  repeated query keys.

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}` — including an
  unsupported upload (e.g. a missing local file raises from
  `File.read!/1`, like `ExGrok`).
  """

  alias ExOpenAI.{Client, Multipart, Uploads}

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @type file_source ::
          Path.t()
          | {:file, Path.t()}
          | {String.t(), binary()}
          | {:content, binary(), String.t()}

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @files_path "/files"

  # The API requires upload parts of at least 512 KB (only the last part
  # may be smaller); the default keeps the part count low for
  # multi-MB files without holding much in memory. Override with
  # `:chunk_size`.
  @default_chunk_size 1024 * 1024

  @doc """
  Lists files (`GET /files`).

  The API's query parameters pass through `opts`: `params:
  [purpose: "fine-tune", limit: 20, order: "desc", after: "file_..."]`.
  List values (e.g. `after: ["file_a", "file_b"]`) expand into repeated
  query keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, files} = ExOpenAI.Files.list(client, params: [limit: 10_000])

      ExOpenAI.Files.extract_files(files)
  """
  @spec list(client(), keyword()) :: response()
  def list(client, opts \\ []) do
    Client.get(client, @files_path, request_opts(opts))
  end

  @doc """
  Uploads a file (`POST /files`, multipart).

  `source` is one of:

    - `path` — read and upload a local file
    - `{:file, path}` — read and upload a local file
    - `{filename, contents}` — upload in-memory bytes
    - `{:content, bytes, filename}` — upload in-memory bytes

  `params` is passed through as multipart fields: `"purpose"` (required
  by the API: `"fine-tune"`, `"assistant"`, `"batch"`, ...) and any
  other parameter the endpoint accepts, e.g. `"expires_after" =>
  %{"minutes" => 60}`. A missing local file raises from `File.read!/1`,
  like `ExGrok`.

  Returns the file object — `{"id" => "file-...", "filename" => ...,
  "purpose" => ..., ...}` — or `{:error, %ExOpenAI.Error{}}`.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, file} =
        ExOpenAI.Files.upload(client, {"examples.jsonl", jsonl}, %{
          "purpose" => "fine-tune"
        })

      file_id = ExOpenAI.Files.extract_file_id(file)
  """
  @spec upload(client(), file_source(), map(), keyword()) :: response()
  def upload(client, source, params \\ %{}, opts \\ []) do
    parts = field_parts(params) ++ [upload_part("file", source)]

    Client.post_multipart(client, @files_path, parts, request_opts(opts))
  end

  @doc """
  Retrieves a file's metadata (`GET /files/{file_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, file} = ExOpenAI.Files.get(client, "file-abc123")
  """
  @spec get(client(), String.t(), keyword()) :: response()
  def get(client, file_id, opts \\ []) when is_binary(file_id) do
    Client.get(client, file_path(file_id), request_opts(opts))
  end

  @doc """
  Downloads a file's content as raw bytes
  (`GET /files/{file_id}/content`).

  The response is returned undecoded (`decoders: false`), so the file
  comes back exactly as stored — JSONL fine-tuning files, audio, and
  other text/binary content all return as bytes, never as a decoded
  map. Pair with `File.write/2` to save it:

      {:ok, bytes} = ExOpenAI.Files.content(client, file_id)
      :ok = File.write("downloaded.jsonl", bytes)

  ## Options

  Same per-request options as `list/2`.
  """
  @spec content(client(), String.t(), keyword()) :: response()
  def content(client, file_id, opts \\ []) when is_binary(file_id) do
    Client.get(client, content_path(file_id), Keyword.merge(request_opts(opts), decoders: false))
  end

  @doc """
  Deletes a file (`DELETE /files/{file_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} = ExOpenAI.Files.delete(client, "file-abc123")
      # => %{"id" => "file-abc123", "deleted" => true}
  """
  @spec delete(client(), String.t(), keyword()) :: response()
  def delete(client, file_id, opts \\ []) when is_binary(file_id) do
    Client.delete(client, file_path(file_id), request_opts(opts))
  end

  @doc """
  Splits a large binary into upload parts, uploads them, and completes
  the upload (the `ExOpenAI.Uploads` flow), returning the completed
  file object like `upload/4`.

  Creates an upload (`POST /uploads`) with `"filename"` from `source`
  plus the `params` fields, uploads each chunk of `contents` as a part
  (`POST /uploads/{upload_id}/parts`), and completes the upload
  (`POST /uploads/{upload_id}/complete`) with the collected part ids.
  `"purpose"` is expected in `params`, like `upload/4`; a `"filename"`
  in `params` wins over the one derived from `source`.

  Chunks are `:chunk_size` bytes (default 1 MiB; every part except the
  last must be at least 512 KB, like the API). Any failing step
  (creating the upload, uploading a part, completing it) short-circuits
  to `{:error, %ExOpenAI.Error{}}`.

  ## Options

  Same per-request options as `list/2`, plus `:chunk_size` — the part
  size in bytes (default 1 MiB).

  ## Examples

      {:ok, file} =
        ExOpenAI.Files.upload_large(client, {"big.jsonl", big_bytes}, %{
          "purpose" => "fine-tune"
        })

      file_id = ExOpenAI.Files.extract_file_id(file)
  """
  @spec upload_large(client(), file_source(), map(), keyword()) :: response()
  def upload_large(client, source, params \\ %{}, opts \\ []) do
    {filename, contents} = read_source(source)
    chunk_size = Keyword.get(opts, :chunk_size, @default_chunk_size)
    params = Map.put_new(params, "filename", filename)

    case Uploads.create(client, params, opts) do
      {:ok, %{"id" => upload_id}} when is_binary(upload_id) ->
        with {:ok, part_ids} <- add_parts(client, upload_id, contents, chunk_size, opts) do
          Uploads.complete(client, upload_id, %{"part_ids" => part_ids}, opts)
        end

      {:ok, upload} ->
        raise ArgumentError,
              "expected an upload object with an \"id\", got: #{inspect(upload)}"

      {:error, error} ->
        {:error, error}
    end
  end

  @doc """
  The file id from an `upload/4`, `upload_large/4`, or `get/3` response,
  or `nil`.

  ## Examples

      iex> ExOpenAI.Files.extract_file_id(%{"id" => "file-abc123"})
      "file-abc123"

      iex> ExOpenAI.Files.extract_file_id(%{})
      nil
  """
  @spec extract_file_id(map()) :: String.t() | nil
  def extract_file_id(%{"id" => id}) when is_binary(id), do: id
  def extract_file_id(%{"file_id" => id}) when is_binary(id), do: id
  def extract_file_id(_), do: nil

  @doc """
  The list of file maps from a `list/2` response, or `[]`.

  ## Examples

      iex> ExOpenAI.Files.extract_files(%{"data" => [%{"id" => "file-1"}]})
      [%{"id" => "file-1"}]

      iex> ExOpenAI.Files.extract_files(%{})
      []
  """
  @spec extract_files(map()) :: [map()]
  def extract_files(%{"data" => data}) when is_list(data), do: data
  def extract_files(%{"files" => files}) when is_list(files), do: files
  def extract_files(_), do: []

  # ---------------------------------------------------------------------------
  # Internals.

  # Splits a binary into chunks of `chunk_size` bytes, keeping the final
  # partial chunk. (Enums cannot be used directly: BitString is not
  # Enumerable, and the last chunk may be smaller than the rest.)
  defp split_chunks(<<>>, _chunk_size, acc), do: Enum.reverse(acc)

  defp split_chunks(contents, chunk_size, acc) do
    case contents do
      <<chunk::binary-size(^chunk_size), rest::binary>> ->
        split_chunks(rest, chunk_size, [chunk | acc])

      last ->
        Enum.reverse([last | acc])
    end
  end

  # Uploads one part at a time, collecting the part ids the API returns
  # (the `"id"` of each part receipt), in order. The first failing step
  # short-circuits the whole upload.
  defp add_parts(client, upload_id, contents, chunk_size, opts) do
    contents
    |> split_chunks(chunk_size, [])
    |> Enum.reduce_while({:ok, []}, fn part, {:ok, part_ids} ->
      case Uploads.add_part(client, upload_id, part, opts) do
        {:ok, part} ->
          {:cont, {:ok, [fetch_id!(part) | part_ids]}}

        {:error, error} ->
          {:halt, {:error, error}}
      end
    end)
    |> case do
      {:ok, part_ids} -> {:ok, Enum.reverse(part_ids)}
      {:error, error} -> {:error, error}
    end
  end

  defp fetch_id!(%{"id" => id}) when is_binary(id), do: id

  defp fetch_id!(other) do
    raise ArgumentError, ~s|expected a response with an "id", got: #{inspect(other)}|
  end

  defp file_path(file_id), do: @files_path <> "/" <> file_id

  defp content_path(file_id), do: file_path(file_id) <> "/content"

  # Params as multipart fields (ExGrok and ExOpenAI.Audio do the same):
  # nil values are dropped, and map/list values are stringified by
  # Multipart.field/2 (JSON-encoded).
  defp field_parts(params) do
    Enum.flat_map(params, fn
      {_key, nil} -> []
      {key, value} -> [Multipart.field(key, value)]
    end)
  end

  # Read a file source into {filename, contents}. Upload sources are the
  # ones ExGrok uses: a path, `{:file, path}`, `{filename, contents}`,
  # or `{:content, bytes, filename}`. A missing file raises from
  # File.read!/1, like ExGrok.
  defp read_source(path) when is_binary(path), do: {Path.basename(path), File.read!(path)}

  defp read_source({:file, path}) when is_binary(path),
    do: {Path.basename(path), File.read!(path)}

  defp read_source({:content, bytes, filename}) when is_binary(bytes), do: {filename, bytes}

  defp read_source({filename, contents}) when is_binary(filename) and is_binary(contents),
    do: {filename, contents}

  defp upload_part(name, source) do
    {filename, contents} = read_source(source)
    Multipart.file(name, {filename, contents})
  end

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
  # rejects raw lists (same handling as ExOpenAI.Audio).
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

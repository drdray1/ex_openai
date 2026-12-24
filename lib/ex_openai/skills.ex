defmodule ExOpenAI.Skills do
  @moduledoc """
  OpenAI Skills API (`/skills`) operations: skill management and the
  versioned skill contents agents load.

  This module implements the eleven active `/skills` operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `create/3` | `POST /skills` |
  | `list/2` | `GET /skills` |
  | `retrieve/3` | `GET /skills/{skill_id}` |
  | `delete/3` | `DELETE /skills/{skill_id}` |
  | `update_default_version/4` | `POST /skills/{skill_id}` |
  | `content/3` | `GET /skills/{skill_id}/content` (raw bytes) |
  | `create_version/4` | `POST /skills/{skill_id}/versions` |
  | `list_versions/3` | `GET /skills/{skill_id}/versions` |
  | `retrieve_version/4` | `GET /skills/{skill_id}/versions/{version}` |
  | `delete_version/4` | `DELETE /skills/{skill_id}/versions/{version}` |
  | `version_content/4` | `GET /skills/{skill_id}/versions/{version}/content` (raw bytes) |

  A *skill* packages instructions and files an agent can load. Versions
  are immutable snapshots; `update_default_version/4` points the skill's
  default version at an existing one.

  ## Usage

      client = ExOpenAI.new("sk-...")

      {:ok, skill} =
        ExOpenAI.Skills.create(client, %{"name" => "invoice-parser"})

      {:ok, %{"id" => skill_id}} = skill

      # Add a version (JSON metadata, or multipart upload with :file).
      {:ok, version} =
        ExOpenAI.Skills.create_version(
          client,
          skill_id,
          %{"path" => "SKILL.md"},
          file: {"SKILL.md", "# Invoice parser\\n"}
        )

      {:ok, versions} = ExOpenAI.Skills.list_versions(client, skill_id)

      {:ok, bytes} = ExOpenAI.Skills.content(client, skill_id)
      # => the default version's content, raw bytes

  `create/3` and `create_version/4` each accept two shapes, chosen by
  how you call them:

    - **JSON** — pass `params` only; the request is `application/json`
      with the skill (or version) description fields.
    - **Multipart upload** — pass the file source with the `:file`
      option (a path, `{:file, path}`, `{filename, contents}`, or
      `{:content, bytes, filename}`, like `ExOpenAI.Files.upload/4`):
      the request becomes `multipart/form-data` with a `"file"` part
      plus the `params` fields.

  `content/3` and `version_content/4` return the stored content's raw
  bytes with `decoders: false`, exactly like `ExOpenAI.Files.content/3`.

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

  @skills_path "/skills"

  @doc """
  Creates a skill (`POST /skills`).

  Two creation methods, selected by how you call it:

    - **JSON** — pass the skill description fields as `params` (for
      example `%{"name" => "invoice-parser"}`); the request is
      `application/json`.
    - **Multipart upload** — pass the skill file source with the
      `:file` option (a path, `{:file, path}`, `{filename, contents}`,
      or `{:content, bytes, filename}`, like `ExOpenAI.Files.upload/4`);
      the request becomes `multipart/form-data` with a `"file"` part
      plus the `params` fields.

  Returns the skill object — `{"id" => "skill_...", ...}` — or
  `{:error, %ExOpenAI.Error{}}`.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - `:file` — the upload source that switches the request to multipart
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, skill} = ExOpenAI.Skills.create(client, %{"name" => "invoice-parser"})

      {:ok, skill} =
        ExOpenAI.Skills.create(client, %{"name" => "invoice-parser"},
          file: {"SKILL.md", "# Invoice parser"}
        )
  """
  @spec create(client(), map(), keyword()) :: response()
  def create(client, params \\ %{}, opts \\ []) do
    req_opts = request_opts(opts)

    case Keyword.fetch(opts, :file) do
      {:ok, source} ->
        parts = field_parts(params) ++ [upload_part("file", source)]
        Client.post_multipart(client, @skills_path, parts, req_opts)

      :error ->
        Client.post(client, @skills_path, params, req_opts)
    end
  end

  @doc """
  Lists skills (`GET /skills`).

  The API's query parameters pass through `opts`: `params: [limit: 20,
  order: "desc"]`. List values expand into repeated query keys.

  ## Options

  Same per-request options as `create/3`.

  ## Examples

      {:ok, skills} = ExOpenAI.Skills.list(client, params: [limit: 20])
  """
  @spec list(client(), keyword()) :: response()
  def list(client, opts \\ []) do
    Client.get(client, @skills_path, request_opts(opts))
  end

  @doc """
  Retrieves a skill (`GET /skills/{skill_id}`).

  ## Options

  Same per-request options as `create/3`.

  ## Examples

      {:ok, skill} = ExOpenAI.Skills.retrieve(client, "skill_abc123")
  """
  @spec retrieve(client(), String.t(), keyword()) :: response()
  def retrieve(client, skill_id, opts \\ []) when is_binary(skill_id) do
    Client.get(client, skill_path(skill_id), request_opts(opts))
  end

  @doc """
  Deletes a skill (`DELETE /skills/{skill_id}`).

  ## Options

  Same per-request options as `create/3`.

  ## Examples

      {:ok, deleted} = ExOpenAI.Skills.delete(client, "skill_abc123")
      # => %{"id" => "skill_abc123", "object" => "skill.deleted",
      #      "deleted" => true}
  """
  @spec delete(client(), String.t(), keyword()) :: response()
  def delete(client, skill_id, opts \\ []) when is_binary(skill_id) do
    Client.delete(client, skill_path(skill_id), request_opts(opts))
  end

  @doc """
  Updates a skill's default version (`POST /skills/{skill_id}`).

  `params` is passed through as the JSON body — the API takes
  `"default_version"` (an existing version of the skill).

  ## Options

  Same per-request options as `create/3`.

  ## Examples

      {:ok, skill} =
        ExOpenAI.Skills.update_default_version(client, "skill_abc123", %{
          "default_version" => "2"
        })
  """
  @spec update_default_version(client(), String.t(), map(), keyword()) :: response()
  def update_default_version(client, skill_id, params, opts \\ []) when is_binary(skill_id) do
    Client.post(client, skill_path(skill_id), params, request_opts(opts))
  end

  @doc """
  Downloads a skill's content as raw bytes
  (`GET /skills/{skill_id}/content`).

  Returns the default version's content undecoded (`decoders: false`),
  so the bytes come back exactly as stored. Pair with `File.write/2` to
  save it:

      {:ok, bytes} = ExOpenAI.Skills.content(client, "skill_1")
      :ok = File.write("SKILL.md", bytes)

  ## Options

  Same per-request options as `create/3`.
  """
  @spec content(client(), String.t(), keyword()) :: response()
  def content(client, skill_id, opts \\ []) when is_binary(skill_id) do
    Client.get(
      client,
      content_path(skill_id),
      Keyword.merge(request_opts(opts), decoders: false)
    )
  end

  @doc """
  Creates a skill version (`POST /skills/{skill_id}/versions`).

  Two creation methods, selected by how you call it — the same split
  `create/3` documents: pass `params` alone for a JSON version
  description, or pass the file source with the `:file` option to upload
  it as `multipart/form-data` with a `"file"` part plus the `params`
  fields.

  Returns the new version object, or `{:error, %ExOpenAI.Error{}}`.

  ## Options

  Same per-request options as `create/3`, including `:file`.

  ## Examples

      {:ok, version} =
        ExOpenAI.Skills.create_version(client, "skill_abc123", %{
          "path" => "SKILL.md"
        }, file: {"SKILL.md", "# Revised"})
  """
  @spec create_version(client(), String.t(), map(), keyword()) :: response()
  def create_version(client, skill_id, params \\ %{}, opts \\ []) when is_binary(skill_id) do
    req_opts = request_opts(opts)

    case Keyword.fetch(opts, :file) do
      {:ok, source} ->
        parts = field_parts(params) ++ [upload_part("file", source)]
        Client.post_multipart(client, versions_path(skill_id), parts, req_opts)

      :error ->
        Client.post(client, versions_path(skill_id), params, req_opts)
    end
  end

  @doc """
  Lists a skill's versions (`GET /skills/{skill_id}/versions`).

  Query parameters (`:limit`, `:order`, `:after`, `:before`) pass
  through `params:`; list values expand into repeated query keys.

  ## Options

  Same per-request options as `create/3`.

  ## Examples

      {:ok, versions} = ExOpenAI.Skills.list_versions(client, "skill_abc123")
  """
  @spec list_versions(client(), String.t(), keyword()) :: response()
  def list_versions(client, skill_id, opts \\ []) when is_binary(skill_id) do
    Client.get(client, versions_path(skill_id), request_opts(opts))
  end

  @doc """
  Retrieves a skill version
  (`GET /skills/{skill_id}/versions/{version}`).

  ## Options

  Same per-request options as `create/3`.

  ## Examples

      {:ok, version} =
        ExOpenAI.Skills.retrieve_version(client, "skill_abc123", "1")
  """
  @spec retrieve_version(client(), String.t(), String.t(), keyword()) :: response()
  def retrieve_version(client, skill_id, version, opts \\ [])
      when is_binary(skill_id) and is_binary(version) do
    Client.get(client, version_path(skill_id, version), request_opts(opts))
  end

  @doc """
  Deletes a skill version
  (`DELETE /skills/{skill_id}/versions/{version}`).

  ## Options

  Same per-request options as `create/3`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Skills.delete_version(client, "skill_abc123", "1")
      # => %{"object" => "skill.version.deleted", "deleted" => true}
  """
  @spec delete_version(client(), String.t(), String.t(), keyword()) :: response()
  def delete_version(client, skill_id, version, opts \\ [])
      when is_binary(skill_id) and is_binary(version) do
    Client.delete(client, version_path(skill_id, version), request_opts(opts))
  end

  @doc """
  Downloads a skill version's content as raw bytes
  (`GET /skills/{skill_id}/versions/{version}/content`).

  The response is returned undecoded (`decoders: false`), so the content
  comes back exactly as stored — markdown, JSON, binaries... Pair with
  `File.write/2` to save it:

      {:ok, bytes} = ExOpenAI.Skills.version_content(client, "skill_1", "2")
      :ok = File.write("SKILL.v2.md", bytes)

  ## Options

  Same per-request options as `create/3`.
  """
  @spec version_content(client(), String.t(), String.t(), keyword()) :: response()
  def version_content(client, skill_id, version, opts \\ [])
      when is_binary(skill_id) and is_binary(version) do
    Client.get(
      client,
      version_content_path(skill_id, version),
      Keyword.merge(request_opts(opts), decoders: false)
    )
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp skill_path(skill_id), do: @skills_path <> "/" <> skill_id

  defp content_path(skill_id), do: skill_path(skill_id) <> "/content"

  defp versions_path(skill_id), do: skill_path(skill_id) <> "/versions"

  defp version_path(skill_id, version), do: versions_path(skill_id) <> "/" <> version

  defp version_content_path(skill_id, version),
    do: version_path(skill_id, version) <> "/content"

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

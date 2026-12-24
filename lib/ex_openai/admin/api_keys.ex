defmodule ExOpenAI.Admin.ApiKeys do
  @moduledoc """
  OpenAI API key administration — the organization-level admin API keys
  (`/organization/admin_api_keys`) and the project API keys
  (`/organization/projects/{project_id}/api_keys`).

  This module implements the eight active key operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `list/2` | `GET /organization/admin_api_keys` |
  | `create/3` | `POST /organization/admin_api_keys` |
  | `retrieve/3` | `GET /organization/admin_api_keys/{key_id}` |
  | `delete/3` | `DELETE /organization/admin_api_keys/{key_id}` |
  | `list_project_api_keys/3` | `GET /organization/projects/{project_id}/api_keys` |
  | `retrieve_project_api_key/4` | `GET /organization/projects/{project_id}/api_keys/{api_key_id}` |
  | `update_project_api_key/5` | `POST /organization/projects/{project_id}/api_keys/{api_key_id}` |
  | `delete_project_api_key/4` | `DELETE /organization/projects/{project_id}/api_keys/{api_key_id}` |

  The endpoints are flagged `admin key`: build the client with
  `ExOpenAI.admin_client/2` (see `ExOpenAI.Admin`).

  ## Usage

      admin = ExOpenAI.admin_client("sk-admin-...")

      {:ok, keys} = ExOpenAI.Admin.ApiKeys.list(admin)

      {:ok, key} = ExOpenAI.Admin.ApiKeys.create(admin, %{"name" => "ci-admin-key"})

      {:ok, project_keys} =
        ExOpenAI.Admin.ApiKeys.list_project_api_keys(admin, "proj_abc123")

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @admin_api_keys_path "/organization/admin_api_keys"
  @project_api_keys_path "/organization/projects"

  @doc """
  Lists all organization and project API keys
  (`GET /organization/admin_api_keys`).

  The API's query parameters pass through `opts`: `params: [limit: 20,
  after: "key_..."]`. List values expand into repeated query keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, keys} = ExOpenAI.Admin.ApiKeys.list(admin)
  """
  @spec list(client(), keyword()) :: response()
  def list(client, opts \\ []) do
    Client.get(client, @admin_api_keys_path, request_opts(opts))
  end

  @doc """
  Creates an admin API key (`POST /organization/admin_api_keys`).

  `params` is passed through as the JSON body — the key the API defines
  (for example `"name"`). The response describes the created key.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, key} = ExOpenAI.Admin.ApiKeys.create(admin, %{"name" => "ci-admin-key"})
  """
  @spec create(client(), map(), keyword()) :: response()
  def create(client, params, opts \\ []) do
    Client.post(client, @admin_api_keys_path, params, request_opts(opts))
  end

  @doc """
  Retrieves an admin API key
  (`GET /organization/admin_api_keys/{key_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, key} = ExOpenAI.Admin.ApiKeys.retrieve(admin, "key_abc123")
  """
  @spec retrieve(client(), String.t(), keyword()) :: response()
  def retrieve(client, key_id, opts \\ []) when is_binary(key_id) do
    Client.get(client, admin_api_key_path(key_id), request_opts(opts))
  end

  @doc """
  Deletes an admin API key
  (`DELETE /organization/admin_api_keys/{key_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} = ExOpenAI.Admin.ApiKeys.delete(admin, "key_abc123")
      # => %{"id" => "key_abc123", "object" => "admin_api_key.deleted",
      #      "deleted" => true}
  """
  @spec delete(client(), String.t(), keyword()) :: response()
  def delete(client, key_id, opts \\ []) when is_binary(key_id) do
    Client.delete(client, admin_api_key_path(key_id), request_opts(opts))
  end

  @doc """
  Lists a project's API keys
  (`GET /organization/projects/{project_id}/api_keys`).

  The API's query parameters pass through `opts`. List values expand into
  repeated query keys.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, keys} = ExOpenAI.Admin.ApiKeys.list_project_api_keys(admin, "proj_abc123")
  """
  @spec list_project_api_keys(client(), String.t(), keyword()) :: response()
  def list_project_api_keys(client, project_id, opts \\ []) when is_binary(project_id) do
    Client.get(client, project_api_keys_path(project_id), request_opts(opts))
  end

  @doc """
  Retrieves a project API key
  (`GET /organization/projects/{project_id}/api_keys/{api_key_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, key} =
        ExOpenAI.Admin.ApiKeys.retrieve_project_api_key(admin, "proj_abc123", "key_xyz789")
  """
  @spec retrieve_project_api_key(client(), String.t(), String.t(), keyword()) :: response()
  def retrieve_project_api_key(client, project_id, api_key_id, opts \\ [])
      when is_binary(project_id) and is_binary(api_key_id) do
    Client.get(client, project_api_key_path(project_id, api_key_id), request_opts(opts))
  end

  @doc """
  Updates a project API key
  (`POST /organization/projects/{project_id}/api_keys/{api_key_id}`).

  `params` is passed through as the JSON body with the fields to change.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, key} =
        ExOpenAI.Admin.ApiKeys.update_project_api_key(admin, "proj_abc123", "key_xyz789", %{
          "name" => "renamed"
        })
  """
  @spec update_project_api_key(client(), String.t(), String.t(), map(), keyword()) :: response()
  def update_project_api_key(client, project_id, api_key_id, params, opts \\ [])
      when is_binary(project_id) and is_binary(api_key_id) do
    Client.post(
      client,
      project_api_key_path(project_id, api_key_id),
      params,
      request_opts(opts)
    )
  end

  @doc """
  Deletes a project API key
  (`DELETE /organization/projects/{project_id}/api_keys/{api_key_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Admin.ApiKeys.delete_project_api_key(admin, "proj_abc123", "key_xyz789")
  """
  @spec delete_project_api_key(client(), String.t(), String.t(), keyword()) :: response()
  def delete_project_api_key(client, project_id, api_key_id, opts \\ [])
      when is_binary(project_id) and is_binary(api_key_id) do
    Client.delete(client, project_api_key_path(project_id, api_key_id), request_opts(opts))
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp admin_api_key_path(key_id), do: @admin_api_keys_path <> "/" <> key_id

  defp project_api_keys_path(project_id),
    do: @project_api_keys_path <> "/" <> project_id <> "/api_keys"

  defp project_api_key_path(project_id, api_key_id),
    do: project_api_keys_path(project_id) <> "/" <> api_key_id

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

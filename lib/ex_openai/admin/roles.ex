defmodule ExOpenAI.Admin.Roles do
  @moduledoc """
  OpenAI role administration — organization roles
  (`/organization/roles`) and project roles
  (`/projects/{project_id}/roles`).

  This module implements the ten active role operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `list/2` | `GET /organization/roles` |
  | `create/3` | `POST /organization/roles` |
  | `retrieve/3` | `GET /organization/roles/{role_id}` |
  | `update/4` | `POST /organization/roles/{role_id}` |
  | `delete/3` | `DELETE /organization/roles/{role_id}` |
  | `list_project_roles/3` | `GET /projects/{project_id}/roles` |
  | `create_project_role/4` | `POST /projects/{project_id}/roles` |
  | `retrieve_project_role/4` | `GET /projects/{project_id}/roles/{role_id}` |
  | `update_project_role/5` | `POST /projects/{project_id}/roles/{role_id}` |
  | `delete_project_role/4` | `DELETE /projects/{project_id}/roles/{role_id}` |

  Roles define permission sets that users and groups are assigned (see
  `ExOpenAI.Admin.Users` and `ExOpenAI.Admin.Groups` for the
  assignment endpoints). The endpoints are flagged `admin key`: build
  the client with `ExOpenAI.admin_client/2` (see `ExOpenAI.Admin`).

  ## Usage

      admin = ExOpenAI.admin_client("sk-admin-...")

      {:ok, roles} = ExOpenAI.Admin.Roles.list(admin)

      {:ok, role} =
        ExOpenAI.Admin.Roles.create(admin, %{"name" => "deployer", "permissions" => [...]})

      {:ok, roles} = ExOpenAI.Admin.Roles.list_project_roles(admin, "proj_abc123")

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @roles_path "/organization/roles"
  @project_roles_path "/projects"

  @doc """
  Lists the organization's roles (`GET /organization/roles`).

  The API's query parameters pass through `opts`. List values expand into
  repeated query keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, roles} = ExOpenAI.Admin.Roles.list(admin)
  """
  @spec list(client(), keyword()) :: response()
  def list(client, opts \\ []) do
    Client.get(client, @roles_path, request_opts(opts))
  end

  @doc """
  Creates an organization role (`POST /organization/roles`).

  `params` is passed through as the JSON body the API defines (for
  example `"name"` and its permissions); the response describes the
  created role.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, role} =
        ExOpenAI.Admin.Roles.create(admin, %{"name" => "deployer", "permissions" => []})
  """
  @spec create(client(), map(), keyword()) :: response()
  def create(client, params, opts \\ []) do
    Client.post(client, @roles_path, params, request_opts(opts))
  end

  @doc """
  Retrieves an organization role
  (`GET /organization/roles/{role_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, role} = ExOpenAI.Admin.Roles.retrieve(admin, "role_abc123")
  """
  @spec retrieve(client(), String.t(), keyword()) :: response()
  def retrieve(client, role_id, opts \\ []) when is_binary(role_id) do
    Client.get(client, role_path(role_id), request_opts(opts))
  end

  @doc """
  Updates an organization role
  (`POST /organization/roles/{role_id}`).

  `params` is passed through as the JSON body with the fields to change.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, role} =
        ExOpenAI.Admin.Roles.update(admin, "role_abc123", %{"name" => "releaser"})
  """
  @spec update(client(), String.t(), map(), keyword()) :: response()
  def update(client, role_id, params, opts \\ []) when is_binary(role_id) do
    Client.post(client, role_path(role_id), params, request_opts(opts))
  end

  @doc """
  Deletes an organization role
  (`DELETE /organization/roles/{role_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} = ExOpenAI.Admin.Roles.delete(admin, "role_abc123")
  """
  @spec delete(client(), String.t(), keyword()) :: response()
  def delete(client, role_id, opts \\ []) when is_binary(role_id) do
    Client.delete(client, role_path(role_id), request_opts(opts))
  end

  @doc """
  Lists a project's roles (`GET /projects/{project_id}/roles`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, roles} = ExOpenAI.Admin.Roles.list_project_roles(admin, "proj_abc123")
  """
  @spec list_project_roles(client(), String.t(), keyword()) :: response()
  def list_project_roles(client, project_id, opts \\ []) when is_binary(project_id) do
    Client.get(client, project_roles_path(project_id), request_opts(opts))
  end

  @doc """
  Creates a project role (`POST /projects/{project_id}/roles`).

  `params` is passed through as the JSON body the API defines; the
  response describes the created role.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, role} =
        ExOpenAI.Admin.Roles.create_project_role(admin, "proj_abc123", %{"name" => "viewer"})
  """
  @spec create_project_role(client(), String.t(), map(), keyword()) :: response()
  def create_project_role(client, project_id, params, opts \\ []) when is_binary(project_id) do
    Client.post(client, project_roles_path(project_id), params, request_opts(opts))
  end

  @doc """
  Retrieves a project role (`GET /projects/{project_id}/roles/{role_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, role} =
        ExOpenAI.Admin.Roles.retrieve_project_role(admin, "proj_abc123", "role_xyz789")
  """
  @spec retrieve_project_role(client(), String.t(), String.t(), keyword()) :: response()
  def retrieve_project_role(client, project_id, role_id, opts \\ [])
      when is_binary(project_id) and is_binary(role_id) do
    Client.get(client, project_role_path(project_id, role_id), request_opts(opts))
  end

  @doc """
  Updates a project role (`POST /projects/{project_id}/roles/{role_id}`).

  `params` is passed through as the JSON body with the fields to change.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, role} =
        ExOpenAI.Admin.Roles.update_project_role(admin, "proj_abc123", "role_xyz789", %{
          "name" => "editor"
        })
  """
  @spec update_project_role(client(), String.t(), String.t(), map(), keyword()) :: response()
  def update_project_role(client, project_id, role_id, params, opts \\ [])
      when is_binary(project_id) and is_binary(role_id) do
    Client.post(
      client,
      project_role_path(project_id, role_id),
      params,
      request_opts(opts)
    )
  end

  @doc """
  Deletes a project role (`DELETE /projects/{project_id}/roles/{role_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Admin.Roles.delete_project_role(admin, "proj_abc123", "role_xyz789")
  """
  @spec delete_project_role(client(), String.t(), String.t(), keyword()) :: response()
  def delete_project_role(client, project_id, role_id, opts \\ [])
      when is_binary(project_id) and is_binary(role_id) do
    Client.delete(client, project_role_path(project_id, role_id), request_opts(opts))
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp role_path(role_id), do: @roles_path <> "/" <> role_id

  defp project_roles_path(project_id),
    do: @project_roles_path <> "/" <> project_id <> "/roles"

  defp project_role_path(project_id, role_id),
    do: project_roles_path(project_id) <> "/" <> role_id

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

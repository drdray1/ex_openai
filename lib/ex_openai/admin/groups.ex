defmodule ExOpenAI.Admin.Groups do
  @moduledoc """
  OpenAI group administration — organization groups, their role
  assignments and users, project groups, and project group role
  assignments.

  This module implements the twenty-one active group operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `list/2` | `GET /organization/groups` |
  | `create/3` | `POST /organization/groups` |
  | `retrieve/3` | `GET /organization/groups/{group_id}` |
  | `update/4` | `POST /organization/groups/{group_id}` |
  | `delete/3` | `DELETE /organization/groups/{group_id}` |
  | `list_role_assignments/3` | `GET /organization/groups/{group_id}/roles` |
  | `assign_role/4` | `POST /organization/groups/{group_id}/roles` |
  | `retrieve_role/4` | `GET /organization/groups/{group_id}/roles/{role_id}` |
  | `unassign_role/4` | `DELETE /organization/groups/{group_id}/roles/{role_id}` |
  | `list_users/3` | `GET /organization/groups/{group_id}/users` |
  | `add_user/4` | `POST /organization/groups/{group_id}/users` |
  | `retrieve_user/4` | `GET /organization/groups/{group_id}/users/{user_id}` |
  | `remove_user/4` | `DELETE /organization/groups/{group_id}/users/{user_id}` |
  | `list_project_groups/3` | `GET /organization/projects/{project_id}/groups` |
  | `add_project_group/4` | `POST /organization/projects/{project_id}/groups` |
  | `retrieve_project_group/4` | `GET /organization/projects/{project_id}/groups/{group_id}` |
  | `remove_project_group/4` | `DELETE /organization/projects/{project_id}/groups/{group_id}` |
  | `list_project_group_role_assignments/4` | `GET /projects/{project_id}/groups/{group_id}/roles` |
  | `assign_project_group_role/5` | `POST /projects/{project_id}/groups/{group_id}/roles` |
  | `retrieve_project_group_role/5` | `GET /projects/{project_id}/groups/{group_id}/roles/{role_id}` |
  | `unassign_project_group_role/5` | `DELETE /projects/{project_id}/groups/{group_id}/roles/{role_id}` |

  The endpoints are flagged `admin key`: build the client with
  `ExOpenAI.admin_client/2` (see `ExOpenAI.Admin`).

  ## Usage

      admin = ExOpenAI.admin_client("sk-admin-...")

      {:ok, groups} = ExOpenAI.Admin.Groups.list(admin)

      {:ok, group} = ExOpenAI.Admin.Groups.create(admin, %{"name" => "platform"})

      {:ok, _} =
        ExOpenAI.Admin.Groups.assign_role(admin, group["id"], %{"role_id" => "role_abc123"})

      {:ok, users} = ExOpenAI.Admin.Groups.list_users(admin, group["id"])

      {:ok, roles} =
        ExOpenAI.Admin.Groups.list_project_group_role_assignments(
          admin,
          "proj_abc123",
          group["id"]
        )

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @groups_path "/organization/groups"
  @projects_path "/organization/projects"
  @project_roles_path "/projects"

  @doc """
  Lists the organization's groups (`GET /organization/groups`).

  The API's query parameters pass through `opts`: `params: [limit: 20,
  after: "group_..."]`. List values expand into repeated query keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, groups} = ExOpenAI.Admin.Groups.list(admin)
  """
  @spec list(client(), keyword()) :: response()
  def list(client, opts \\ []) do
    Client.get(client, @groups_path, request_opts(opts))
  end

  @doc """
  Creates a group (`POST /organization/groups`).

  `params` is passed through as the JSON body — the group the API
  defines (for example `"name"`). The response describes the created
  group, including its `"id"`.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, group} = ExOpenAI.Admin.Groups.create(admin, %{"name" => "platform"})
  """
  @spec create(client(), map(), keyword()) :: response()
  def create(client, params, opts \\ []) do
    Client.post(client, @groups_path, params, request_opts(opts))
  end

  @doc """
  Retrieves a group (`GET /organization/groups/{group_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, group} = ExOpenAI.Admin.Groups.retrieve(admin, "group_abc123")
  """
  @spec retrieve(client(), String.t(), keyword()) :: response()
  def retrieve(client, group_id, opts \\ []) when is_binary(group_id) do
    Client.get(client, group_path(group_id), request_opts(opts))
  end

  @doc """
  Updates a group (`POST /organization/groups/{group_id}`).

  `params` is passed through as the JSON body with the fields to change.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, group} = ExOpenAI.Admin.Groups.update(admin, "group_abc123", %{"name" => "renamed"})
  """
  @spec update(client(), String.t(), map(), keyword()) :: response()
  def update(client, group_id, params, opts \\ []) when is_binary(group_id) do
    Client.post(client, group_path(group_id), params, request_opts(opts))
  end

  @doc """
  Deletes a group (`DELETE /organization/groups/{group_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} = ExOpenAI.Admin.Groups.delete(admin, "group_abc123")
      # => %{"id" => "group_abc123", "object" => "group.deleted", "deleted" => true}
  """
  @spec delete(client(), String.t(), keyword()) :: response()
  def delete(client, group_id, opts \\ []) when is_binary(group_id) do
    Client.delete(client, group_path(group_id), request_opts(opts))
  end

  @doc """
  Lists a group's organization role assignments
  (`GET /organization/groups/{group_id}/roles`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, assignments} = ExOpenAI.Admin.Groups.list_role_assignments(admin, "group_abc123")
  """
  @spec list_role_assignments(client(), String.t(), keyword()) :: response()
  def list_role_assignments(client, group_id, opts \\ []) when is_binary(group_id) do
    Client.get(client, group_roles_path(group_id), request_opts(opts))
  end

  @doc """
  Assigns an organization role to a group
  (`POST /organization/groups/{group_id}/roles`).

  `params` is passed through as the JSON body (for example
  `"role_id"`); the response describes the assignment.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, assignment} =
        ExOpenAI.Admin.Groups.assign_role(admin, "group_abc123", %{"role_id" => "role_xyz789"})
  """
  @spec assign_role(client(), String.t(), map(), keyword()) :: response()
  def assign_role(client, group_id, params, opts \\ []) when is_binary(group_id) do
    Client.post(client, group_roles_path(group_id), params, request_opts(opts))
  end

  @doc """
  Retrieves a group's organization role
  (`GET /organization/groups/{group_id}/roles/{role_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, role} =
        ExOpenAI.Admin.Groups.retrieve_role(admin, "group_abc123", "role_xyz789")
  """
  @spec retrieve_role(client(), String.t(), String.t(), keyword()) :: response()
  def retrieve_role(client, group_id, role_id, opts \\ [])
      when is_binary(group_id) and is_binary(role_id) do
    Client.get(client, group_role_path(group_id, role_id), request_opts(opts))
  end

  @doc """
  Unassigns an organization role from a group
  (`DELETE /organization/groups/{group_id}/roles/{role_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Admin.Groups.unassign_role(admin, "group_abc123", "role_xyz789")
  """
  @spec unassign_role(client(), String.t(), String.t(), keyword()) :: response()
  def unassign_role(client, group_id, role_id, opts \\ [])
      when is_binary(group_id) and is_binary(role_id) do
    Client.delete(client, group_role_path(group_id, role_id), request_opts(opts))
  end

  @doc """
  Lists a group's users (`GET /organization/groups/{group_id}/users`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, users} = ExOpenAI.Admin.Groups.list_users(admin, "group_abc123")
  """
  @spec list_users(client(), String.t(), keyword()) :: response()
  def list_users(client, group_id, opts \\ []) when is_binary(group_id) do
    Client.get(client, group_users_path(group_id), request_opts(opts))
  end

  @doc """
  Adds a user to a group (`POST /organization/groups/{group_id}/users`).

  `params` is passed through as the JSON body (for example
  `"user_id"`); the response describes the membership.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, membership} =
        ExOpenAI.Admin.Groups.add_user(admin, "group_abc123", %{"user_id" => "user_xyz789"})
  """
  @spec add_user(client(), String.t(), map(), keyword()) :: response()
  def add_user(client, group_id, params, opts \\ []) when is_binary(group_id) do
    Client.post(client, group_users_path(group_id), params, request_opts(opts))
  end

  @doc """
  Retrieves a group's user
  (`GET /organization/groups/{group_id}/users/{user_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, user} =
        ExOpenAI.Admin.Groups.retrieve_user(admin, "group_abc123", "user_xyz789")
  """
  @spec retrieve_user(client(), String.t(), String.t(), keyword()) :: response()
  def retrieve_user(client, group_id, user_id, opts \\ [])
      when is_binary(group_id) and is_binary(user_id) do
    Client.get(client, group_user_path(group_id, user_id), request_opts(opts))
  end

  @doc """
  Removes a user from a group
  (`DELETE /organization/groups/{group_id}/users/{user_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Admin.Groups.remove_user(admin, "group_abc123", "user_xyz789")
  """
  @spec remove_user(client(), String.t(), String.t(), keyword()) :: response()
  def remove_user(client, group_id, user_id, opts \\ [])
      when is_binary(group_id) and is_binary(user_id) do
    Client.delete(client, group_user_path(group_id, user_id), request_opts(opts))
  end

  @doc """
  Lists a project's groups
  (`GET /organization/projects/{project_id}/groups`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, groups} =
        ExOpenAI.Admin.Groups.list_project_groups(admin, "proj_abc123")
  """
  @spec list_project_groups(client(), String.t(), keyword()) :: response()
  def list_project_groups(client, project_id, opts \\ []) when is_binary(project_id) do
    Client.get(client, project_groups_path(project_id), request_opts(opts))
  end

  @doc """
  Adds a group to a project
  (`POST /organization/projects/{project_id}/groups`).

  `params` is passed through as the JSON body (for example
  `"group_id"`); the response describes the association.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, association} =
        ExOpenAI.Admin.Groups.add_project_group(admin, "proj_abc123", %{"group_id" => "grp_1"})
  """
  @spec add_project_group(client(), String.t(), map(), keyword()) :: response()
  def add_project_group(client, project_id, params, opts \\ []) when is_binary(project_id) do
    Client.post(client, project_groups_path(project_id), params, request_opts(opts))
  end

  @doc """
  Retrieves a project group
  (`GET /organization/projects/{project_id}/groups/{group_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, group} =
        ExOpenAI.Admin.Groups.retrieve_project_group(admin, "proj_abc123", "grp_1")
  """
  @spec retrieve_project_group(client(), String.t(), String.t(), keyword()) :: response()
  def retrieve_project_group(client, project_id, group_id, opts \\ [])
      when is_binary(project_id) and is_binary(group_id) do
    Client.get(client, project_group_path(project_id, group_id), request_opts(opts))
  end

  @doc """
  Removes a group from a project
  (`DELETE /organization/projects/{project_id}/groups/{group_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Admin.Groups.remove_project_group(admin, "proj_abc123", "grp_1")
  """
  @spec remove_project_group(client(), String.t(), String.t(), keyword()) :: response()
  def remove_project_group(client, project_id, group_id, opts \\ [])
      when is_binary(project_id) and is_binary(group_id) do
    Client.delete(client, project_group_path(project_id, group_id), request_opts(opts))
  end

  @doc """
  Lists a project group's role assignments
  (`GET /projects/{project_id}/groups/{group_id}/roles`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, assignments} =
        ExOpenAI.Admin.Groups.list_project_group_role_assignments(
          admin,
          "proj_abc123",
          "grp_1"
        )
  """
  @spec list_project_group_role_assignments(client(), String.t(), String.t(), keyword()) ::
          response()
  def list_project_group_role_assignments(client, project_id, group_id, opts \\ [])
      when is_binary(project_id) and is_binary(group_id) do
    Client.get(client, project_group_roles_path(project_id, group_id), request_opts(opts))
  end

  @doc """
  Assigns a project role to a group
  (`POST /projects/{project_id}/groups/{group_id}/roles`).

  `params` is passed through as the JSON body (for example `"role_id"`);
  the response describes the assignment.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, assignment} =
        ExOpenAI.Admin.Groups.assign_project_group_role(admin, "proj_abc123", "grp_1", %{
          "role_id" => "role_xyz789"
        })
  """
  @spec assign_project_group_role(client(), String.t(), String.t(), map(), keyword()) ::
          response()
  def assign_project_group_role(client, project_id, group_id, params, opts \\ [])
      when is_binary(project_id) and is_binary(group_id) do
    Client.post(
      client,
      project_group_roles_path(project_id, group_id),
      params,
      request_opts(opts)
    )
  end

  @doc """
  Retrieves a project group role
  (`GET /projects/{project_id}/groups/{group_id}/roles/{role_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, role} =
        ExOpenAI.Admin.Groups.retrieve_project_group_role(admin, "proj_abc123", "grp_1", "role_1")
  """
  @spec retrieve_project_group_role(client(), String.t(), String.t(), String.t(), keyword()) ::
          response()
  def retrieve_project_group_role(client, project_id, group_id, role_id, opts \\ [])
      when is_binary(project_id) and is_binary(group_id) and is_binary(role_id) do
    Client.get(client, project_group_role_path(project_id, group_id, role_id), request_opts(opts))
  end

  @doc """
  Unassigns a project role from a group
  (`DELETE /projects/{project_id}/groups/{group_id}/roles/{role_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Admin.Groups.unassign_project_group_role(
          admin,
          "proj_abc123",
          "grp_1",
          "role_1"
        )
  """
  @spec unassign_project_group_role(
          client(),
          String.t(),
          String.t(),
          String.t(),
          keyword()
        ) :: response()
  def unassign_project_group_role(client, project_id, group_id, role_id, opts \\ [])
      when is_binary(project_id) and is_binary(group_id) and is_binary(role_id) do
    Client.delete(
      client,
      project_group_role_path(project_id, group_id, role_id),
      request_opts(opts)
    )
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp group_path(group_id), do: @groups_path <> "/" <> group_id

  defp group_roles_path(group_id), do: group_path(group_id) <> "/roles"

  defp group_role_path(group_id, role_id), do: group_roles_path(group_id) <> "/" <> role_id

  defp group_users_path(group_id), do: group_path(group_id) <> "/users"

  defp group_user_path(group_id, user_id), do: group_users_path(group_id) <> "/" <> user_id

  defp project_groups_path(project_id),
    do: @projects_path <> "/" <> project_id <> "/groups"

  defp project_group_path(project_id, group_id),
    do: project_groups_path(project_id) <> "/" <> group_id

  defp project_group_roles_path(project_id, group_id),
    do: @project_roles_path <> "/" <> project_id <> "/groups/" <> group_id <> "/roles"

  defp project_group_role_path(project_id, group_id, role_id),
    do: project_group_roles_path(project_id, group_id) <> "/" <> role_id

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

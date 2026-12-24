defmodule ExOpenAI.Admin.Users do
  @moduledoc """
  OpenAI user administration — organization users, their role
  assignments, and the project users + their role assignments.

  This module implements the seventeen active user operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `list/2` | `GET /organization/users` |
  | `retrieve/3` | `GET /organization/users/{user_id}` |
  | `update/4` | `POST /organization/users/{user_id}` |
  | `delete/3` | `DELETE /organization/users/{user_id}` |
  | `list_user_roles/3` | `GET /organization/users/{user_id}/roles` |
  | `assign_user_role/4` | `POST /organization/users/{user_id}/roles` |
  | `retrieve_user_role/4` | `GET /organization/users/{user_id}/roles/{role_id}` |
  | `unassign_user_role/4` | `DELETE /organization/users/{user_id}/roles/{role_id}` |
  | `list_project_users/3` | `GET /organization/projects/{project_id}/users` |
  | `create_project_user/4` | `POST /organization/projects/{project_id}/users` |
  | `retrieve_project_user/4` | `GET /organization/projects/{project_id}/users/{user_id}` |
  | `update_project_user/5` | `POST /organization/projects/{project_id}/users/{user_id}` |
  | `delete_project_user/4` | `DELETE /organization/projects/{project_id}/users/{user_id}` |
  | `list_project_user_roles/4` | `GET /projects/{project_id}/users/{user_id}/roles` |
  | `assign_project_user_role/5` | `POST /projects/{project_id}/users/{user_id}/roles` |
  | `retrieve_project_user_role/5` | `GET /projects/{project_id}/users/{user_id}/roles/{role_id}` |
  | `unassign_project_user_role/5` | `DELETE /projects/{project_id}/users/{user_id}/roles/{role_id}` |

  The endpoints are flagged `admin key`: build the client with
  `ExOpenAI.admin_client/2` (see `ExOpenAI.Admin`).

  ## Usage

      admin = ExOpenAI.admin_client("sk-admin-...")

      {:ok, users} = ExOpenAI.Admin.Users.list(admin)

      {:ok, user} = ExOpenAI.Admin.Users.update(admin, "user_abc123", %{"role" => "member"})

      {:ok, roles} = ExOpenAI.Admin.Users.list_user_roles(admin, "user_abc123")

      {:ok, users} = ExOpenAI.Admin.Users.list_project_users(admin, "proj_abc123")

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @users_path "/organization/users"
  @projects_path "/organization/projects"
  @project_users_path "/projects"

  @doc """
  Lists the organization's users (`GET /organization/users`).

  The API's query parameters pass through `opts`: `params: [limit: 20,
  after: "user_..."]`. List values expand into repeated query keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, users} = ExOpenAI.Admin.Users.list(admin)
  """
  @spec list(client(), keyword()) :: response()
  def list(client, opts \\ []) do
    Client.get(client, @users_path, request_opts(opts))
  end

  @doc """
  Retrieves a user (`GET /organization/users/{user_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, user} = ExOpenAI.Admin.Users.retrieve(admin, "user_abc123")
  """
  @spec retrieve(client(), String.t(), keyword()) :: response()
  def retrieve(client, user_id, opts \\ []) when is_binary(user_id) do
    Client.get(client, user_path(user_id), request_opts(opts))
  end

  @doc """
  Modifies a user (`POST /organization/users/{user_id}`).

  `params` is passed through as the JSON body with the fields to change
  (for example `"role"`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, user} =
        ExOpenAI.Admin.Users.update(admin, "user_abc123", %{"role" => "member"})
  """
  @spec update(client(), String.t(), map(), keyword()) :: response()
  def update(client, user_id, params, opts \\ []) when is_binary(user_id) do
    Client.post(client, user_path(user_id), params, request_opts(opts))
  end

  @doc """
  Deletes a user (`DELETE /organization/users/{user_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} = ExOpenAI.Admin.Users.delete(admin, "user_abc123")
      # => %{"id" => "user_abc123", "object" => "user.deleted", "deleted" => true}
  """
  @spec delete(client(), String.t(), keyword()) :: response()
  def delete(client, user_id, opts \\ []) when is_binary(user_id) do
    Client.delete(client, user_path(user_id), request_opts(opts))
  end

  @doc """
  Lists a user's organization role assignments
  (`GET /organization/users/{user_id}/roles`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, assignments} = ExOpenAI.Admin.Users.list_user_roles(admin, "user_abc123")
  """
  @spec list_user_roles(client(), String.t(), keyword()) :: response()
  def list_user_roles(client, user_id, opts \\ []) when is_binary(user_id) do
    Client.get(client, user_roles_path(user_id), request_opts(opts))
  end

  @doc """
  Assigns an organization role to a user
  (`POST /organization/users/{user_id}/roles`).

  `params` is passed through as the JSON body (for example `"role_id"`);
  the response describes the assignment.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, assignment} =
        ExOpenAI.Admin.Users.assign_user_role(admin, "user_abc123", %{"role_id" => "role_xyz789"})
  """
  @spec assign_user_role(client(), String.t(), map(), keyword()) :: response()
  def assign_user_role(client, user_id, params, opts \\ []) when is_binary(user_id) do
    Client.post(client, user_roles_path(user_id), params, request_opts(opts))
  end

  @doc """
  Retrieves a user's organization role
  (`GET /organization/users/{user_id}/roles/{role_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, role} =
        ExOpenAI.Admin.Users.retrieve_user_role(admin, "user_abc123", "role_xyz789")
  """
  @spec retrieve_user_role(client(), String.t(), String.t(), keyword()) :: response()
  def retrieve_user_role(client, user_id, role_id, opts \\ [])
      when is_binary(user_id) and is_binary(role_id) do
    Client.get(client, user_role_path(user_id, role_id), request_opts(opts))
  end

  @doc """
  Unassigns an organization role from a user
  (`DELETE /organization/users/{user_id}/roles/{role_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Admin.Users.unassign_user_role(admin, "user_abc123", "role_xyz789")
  """
  @spec unassign_user_role(client(), String.t(), String.t(), keyword()) :: response()
  def unassign_user_role(client, user_id, role_id, opts \\ [])
      when is_binary(user_id) and is_binary(role_id) do
    Client.delete(client, user_role_path(user_id, role_id), request_opts(opts))
  end

  @doc """
  Lists a project's users
  (`GET /organization/projects/{project_id}/users`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, users} = ExOpenAI.Admin.Users.list_project_users(admin, "proj_abc123")
  """
  @spec list_project_users(client(), String.t(), keyword()) :: response()
  def list_project_users(client, project_id, opts \\ []) when is_binary(project_id) do
    Client.get(client, project_users_path(project_id), request_opts(opts))
  end

  @doc """
  Creates a project user
  (`POST /organization/projects/{project_id}/users`).

  `params` is passed through as the JSON body the API defines (for
  example `"user_id"` or `"email"`); the response describes the created
  project user.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, user} =
        ExOpenAI.Admin.Users.create_project_user(admin, "proj_abc123", %{"user_id" => "usr_1"})
  """
  @spec create_project_user(client(), String.t(), map(), keyword()) :: response()
  def create_project_user(client, project_id, params, opts \\ []) when is_binary(project_id) do
    Client.post(client, project_users_path(project_id), params, request_opts(opts))
  end

  @doc """
  Retrieves a project user
  (`GET /organization/projects/{project_id}/users/{user_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, user} =
        ExOpenAI.Admin.Users.retrieve_project_user(admin, "proj_abc123", "usr_1")
  """
  @spec retrieve_project_user(client(), String.t(), String.t(), keyword()) :: response()
  def retrieve_project_user(client, project_id, user_id, opts \\ [])
      when is_binary(project_id) and is_binary(user_id) do
    Client.get(client, project_user_path(project_id, user_id), request_opts(opts))
  end

  @doc """
  Modifies a project user
  (`POST /organization/projects/{project_id}/users/{user_id}`).

  `params` is passed through as the JSON body with the fields to change.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, user} =
        ExOpenAI.Admin.Users.update_project_user(admin, "proj_abc123", "usr_1", %{
          "role" => "viewer"
        })
  """
  @spec update_project_user(client(), String.t(), String.t(), map(), keyword()) :: response()
  def update_project_user(client, project_id, user_id, params, opts \\ [])
      when is_binary(project_id) and is_binary(user_id) do
    Client.post(
      client,
      project_user_path(project_id, user_id),
      params,
      request_opts(opts)
    )
  end

  @doc """
  Deletes a project user
  (`DELETE /organization/projects/{project_id}/users/{user_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Admin.Users.delete_project_user(admin, "proj_abc123", "usr_1")
  """
  @spec delete_project_user(client(), String.t(), String.t(), keyword()) :: response()
  def delete_project_user(client, project_id, user_id, opts \\ [])
      when is_binary(project_id) and is_binary(user_id) do
    Client.delete(client, project_user_path(project_id, user_id), request_opts(opts))
  end

  @doc """
  Lists a project user's role assignments
  (`GET /projects/{project_id}/users/{user_id}/roles`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, assignments} =
        ExOpenAI.Admin.Users.list_project_user_roles(admin, "proj_abc123", "usr_1")
  """
  @spec list_project_user_roles(client(), String.t(), String.t(), keyword()) :: response()
  def list_project_user_roles(client, project_id, user_id, opts \\ [])
      when is_binary(project_id) and is_binary(user_id) do
    Client.get(client, project_user_roles_path(project_id, user_id), request_opts(opts))
  end

  @doc """
  Assigns a project role to a user
  (`POST /projects/{project_id}/users/{user_id}/roles`).

  `params` is passed through as the JSON body (for example `"role_id"`);
  the response describes the assignment.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, assignment} =
        ExOpenAI.Admin.Users.assign_project_user_role(admin, "proj_abc123", "usr_1", %{
          "role_id" => "role_xyz789"
        })
  """
  @spec assign_project_user_role(client(), String.t(), String.t(), map(), keyword()) ::
          response()
  def assign_project_user_role(client, project_id, user_id, params, opts \\ [])
      when is_binary(project_id) and is_binary(user_id) do
    Client.post(
      client,
      project_user_roles_path(project_id, user_id),
      params,
      request_opts(opts)
    )
  end

  @doc """
  Retrieves a project user role
  (`GET /projects/{project_id}/users/{user_id}/roles/{role_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, role} =
        ExOpenAI.Admin.Users.retrieve_project_user_role(
          admin,
          "proj_abc123",
          "usr_1",
          "role_1"
        )
  """
  @spec retrieve_project_user_role(client(), String.t(), String.t(), String.t(), keyword()) ::
          response()
  def retrieve_project_user_role(client, project_id, user_id, role_id, opts \\ [])
      when is_binary(project_id) and is_binary(user_id) and is_binary(role_id) do
    Client.get(client, project_user_role_path(project_id, user_id, role_id), request_opts(opts))
  end

  @doc """
  Unassigns a project role from a user
  (`DELETE /projects/{project_id}/users/{user_id}/roles/{role_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Admin.Users.unassign_project_user_role(
          admin,
          "proj_abc123",
          "usr_1",
          "role_1"
        )
  """
  @spec unassign_project_user_role(
          client(),
          String.t(),
          String.t(),
          String.t(),
          keyword()
        ) :: response()
  def unassign_project_user_role(client, project_id, user_id, role_id, opts \\ [])
      when is_binary(project_id) and is_binary(user_id) and is_binary(role_id) do
    Client.delete(
      client,
      project_user_role_path(project_id, user_id, role_id),
      request_opts(opts)
    )
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp user_path(user_id), do: @users_path <> "/" <> user_id

  defp user_roles_path(user_id), do: user_path(user_id) <> "/roles"

  defp user_role_path(user_id, role_id), do: user_roles_path(user_id) <> "/" <> role_id

  defp project_users_path(project_id),
    do: @projects_path <> "/" <> project_id <> "/users"

  defp project_user_path(project_id, user_id),
    do: project_users_path(project_id) <> "/" <> user_id

  defp project_user_roles_path(project_id, user_id),
    do: @project_users_path <> "/" <> project_id <> "/users/" <> user_id <> "/roles"

  defp project_user_role_path(project_id, user_id, role_id),
    do: project_user_roles_path(project_id, user_id) <> "/" <> role_id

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

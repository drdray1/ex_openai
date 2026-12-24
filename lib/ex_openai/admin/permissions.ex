defmodule ExOpenAI.Admin.Permissions do
  @moduledoc """
  OpenAI project permission administration — hosted tool permissions,
  model permissions, and rate limits.

  This module implements the seven active permission operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `get_project_hosted_tool_permissions/3` | `GET /organization/projects/{project_id}/hosted_tool_permissions` |
  | `update_project_hosted_tool_permissions/4` | `POST /organization/projects/{project_id}/hosted_tool_permissions` |
  | `get_project_model_permissions/3` | `GET /organization/projects/{project_id}/model_permissions` |
  | `update_project_model_permissions/4` | `POST /organization/projects/{project_id}/model_permissions` |
  | `delete_project_model_permissions/3` | `DELETE /organization/projects/{project_id}/model_permissions` |
  | `list_project_rate_limits/3` | `GET /organization/projects/{project_id}/rate_limits` |
  | `update_project_rate_limit/4` | `POST /organization/projects/{project_id}/rate_limits/{rate_limit_id}` |

  Hosted tool and model permissions are single documents per project
  (retrieve and replace; model permissions can also be deleted to
  remove the override). The endpoints are flagged `admin key`: build
  the client with `ExOpenAI.admin_client/2` (see `ExOpenAI.Admin`).

  ## Usage

      admin = ExOpenAI.admin_client("sk-admin-...")

      {:ok, perms} =
        ExOpenAI.Admin.Permissions.get_project_model_permissions(admin, "proj_abc123")

      {:ok, updated} =
        ExOpenAI.Admin.Permissions.update_project_model_permissions(
          admin,
          "proj_abc123",
          %{"allow" => ["gpt-4.1"]}
        )

      {:ok, limits} = ExOpenAI.Admin.Permissions.list_project_rate_limits(admin, "proj_abc123")

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @project_permissions_path "/organization/projects"

  @doc """
  Retrieves a project's hosted tool permissions
  (`GET /organization/projects/{project_id}/hosted_tool_permissions`).

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, perms} =
        ExOpenAI.Admin.Permissions.get_project_hosted_tool_permissions(admin, "proj_abc123")
  """
  @spec get_project_hosted_tool_permissions(client(), String.t(), keyword()) :: response()
  def get_project_hosted_tool_permissions(client, project_id, opts \\ [])
      when is_binary(project_id) do
    Client.get(
      client,
      hosted_tool_permissions_path(project_id),
      request_opts(opts)
    )
  end

  @doc """
  Modifies a project's hosted tool permissions
  (`POST /organization/projects/{project_id}/hosted_tool_permissions`).

  `params` is passed through as the JSON body with the permissions to
  set; the response describes the updated document.

  ## Options

  Same per-request options as `get_project_hosted_tool_permissions/3`.

  ## Examples

      {:ok, perms} =
        ExOpenAI.Admin.Permissions.update_project_hosted_tool_permissions(
          admin,
          "proj_abc123",
          %{"web_search" => true}
        )
  """
  @spec update_project_hosted_tool_permissions(client(), String.t(), map(), keyword()) ::
          response()
  def update_project_hosted_tool_permissions(client, project_id, params, opts \\ [])
      when is_binary(project_id) do
    Client.post(
      client,
      hosted_tool_permissions_path(project_id),
      params,
      request_opts(opts)
    )
  end

  @doc """
  Retrieves a project's model permissions
  (`GET /organization/projects/{project_id}/model_permissions`).

  ## Options

  Same per-request options as `get_project_hosted_tool_permissions/3`.

  ## Examples

      {:ok, perms} =
        ExOpenAI.Admin.Permissions.get_project_model_permissions(admin, "proj_abc123")
  """
  @spec get_project_model_permissions(client(), String.t(), keyword()) :: response()
  def get_project_model_permissions(client, project_id, opts \\ []) when is_binary(project_id) do
    Client.get(client, model_permissions_path(project_id), request_opts(opts))
  end

  @doc """
  Modifies a project's model permissions
  (`POST /organization/projects/{project_id}/model_permissions`).

  `params` is passed through as the JSON body with the permissions to
  set; the response describes the updated document.

  ## Options

  Same per-request options as `get_project_hosted_tool_permissions/3`.

  ## Examples

      {:ok, perms} =
        ExOpenAI.Admin.Permissions.update_project_model_permissions(
          admin,
          "proj_abc123",
          %{"allow" => ["gpt-4.1"]}
        )
  """
  @spec update_project_model_permissions(client(), String.t(), map(), keyword()) :: response()
  def update_project_model_permissions(client, project_id, params, opts \\ [])
      when is_binary(project_id) do
    Client.post(client, model_permissions_path(project_id), params, request_opts(opts))
  end

  @doc """
  Deletes a project's model permissions
  (`DELETE /organization/projects/{project_id}/model_permissions`).

  Removes the project's model permission override, returning to the
  default permissions.

  ## Options

  Same per-request options as `get_project_hosted_tool_permissions/3`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Admin.Permissions.delete_project_model_permissions(admin, "proj_abc123")
  """
  @spec delete_project_model_permissions(client(), String.t(), keyword()) :: response()
  def delete_project_model_permissions(client, project_id, opts \\ [])
      when is_binary(project_id) do
    Client.delete(client, model_permissions_path(project_id), request_opts(opts))
  end

  @doc """
  Lists a project's rate limits
  (`GET /organization/projects/{project_id}/rate_limits`).

  ## Options

  Same per-request options as `get_project_hosted_tool_permissions/3`.

  ## Examples

      {:ok, limits} =
        ExOpenAI.Admin.Permissions.list_project_rate_limits(admin, "proj_abc123")
  """
  @spec list_project_rate_limits(client(), String.t(), keyword()) :: response()
  def list_project_rate_limits(client, project_id, opts \\ []) when is_binary(project_id) do
    Client.get(client, rate_limits_path(project_id), request_opts(opts))
  end

  @doc """
  Modifies a project rate limit
  (`POST /organization/projects/{project_id}/rate_limits/{rate_limit_id}`).

  `params` is passed through as the JSON body with the fields to change
  (for example the rate limit values); the response describes the
  updated rate limit.

  ## Options

  Same per-request options as `get_project_hosted_tool_permissions/3`.

  ## Examples

      {:ok, limit} =
        ExOpenAI.Admin.Permissions.update_project_rate_limit(
          admin,
          "proj_abc123",
          "rl_abc123",
          %{"max_requests_per_minute" => 1000}
        )
  """
  @spec update_project_rate_limit(client(), String.t(), String.t(), map(), keyword()) ::
          response()
  def update_project_rate_limit(client, project_id, rate_limit_id, params, opts \\ [])
      when is_binary(project_id) and is_binary(rate_limit_id) do
    Client.post(
      client,
      rate_limit_path(project_id, rate_limit_id),
      params,
      request_opts(opts)
    )
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp project_permissions_path(project_id),
    do: @project_permissions_path <> "/" <> project_id

  defp hosted_tool_permissions_path(project_id),
    do: project_permissions_path(project_id) <> "/hosted_tool_permissions"

  defp model_permissions_path(project_id),
    do: project_permissions_path(project_id) <> "/model_permissions"

  defp rate_limits_path(project_id), do: project_permissions_path(project_id) <> "/rate_limits"

  defp rate_limit_path(project_id, rate_limit_id),
    do: rate_limits_path(project_id) <> "/" <> rate_limit_id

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

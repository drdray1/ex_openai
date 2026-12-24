defmodule ExOpenAI.Admin.SpendLimits do
  @moduledoc """
  OpenAI spend limit administration — the organization and project
  spend limits (single documents, not collections).

  This module implements the six active spend limit operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `get_organization_spend_limit/2` | `GET /organization/spend_limit` |
  | `update_organization_spend_limit/3` | `POST /organization/spend_limit` |
  | `delete_organization_spend_limit/2` | `DELETE /organization/spend_limit` |
  | `get_project_spend_limit/3` | `GET /organization/projects/{project_id}/spend_limit` |
  | `update_project_spend_limit/4` | `POST /organization/projects/{project_id}/spend_limit` |
  | `delete_project_spend_limit/3` | `DELETE /organization/projects/{project_id}/spend_limit` |

  The endpoints are flagged `admin key`: build the client with
  `ExOpenAI.admin_client/2` (see `ExOpenAI.Admin`).

  ## Usage

      admin = ExOpenAI.admin_client("sk-admin-...")

      {:ok, limit} = ExOpenAI.Admin.SpendLimits.get_organization_spend_limit(admin)

      {:ok, limit} =
        ExOpenAI.Admin.SpendLimits.update_organization_spend_limit(admin, %{
          "hard_limit" => 10_000.0
        })

      {:ok, _} = ExOpenAI.Admin.SpendLimits.delete_organization_spend_limit(admin)

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @spend_limit_path "/organization/spend_limit"
  @projects_path "/organization/projects"

  @doc """
  Gets the organization spend limit
  (`GET /organization/spend_limit`).

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, limit} = ExOpenAI.Admin.SpendLimits.get_organization_spend_limit(admin)
  """
  @spec get_organization_spend_limit(client(), keyword()) :: response()
  def get_organization_spend_limit(client, opts \\ []) do
    Client.get(client, @spend_limit_path, request_opts(opts))
  end

  @doc """
  Updates the organization spend limit
  (`POST /organization/spend_limit`).

  `params` is passed through as the JSON body with the fields to set
  (for example `"hard_limit"`); the response describes the updated
  limit.

  ## Options

  Same per-request options as `get_organization_spend_limit/2`.

  ## Examples

      {:ok, limit} =
        ExOpenAI.Admin.SpendLimits.update_organization_spend_limit(admin, %{
          "hard_limit" => 10_000.0
        })
  """
  @spec update_organization_spend_limit(client(), map(), keyword()) :: response()
  def update_organization_spend_limit(client, params, opts \\ []) do
    Client.post(client, @spend_limit_path, params, request_opts(opts))
  end

  @doc """
  Deletes the organization spend limit
  (`DELETE /organization/spend_limit`).

  ## Options

  Same per-request options as `get_organization_spend_limit/2`.

  ## Examples

      {:ok, deleted} = ExOpenAI.Admin.SpendLimits.delete_organization_spend_limit(admin)
  """
  @spec delete_organization_spend_limit(client(), keyword()) :: response()
  def delete_organization_spend_limit(client, opts \\ []) do
    Client.delete(client, @spend_limit_path, request_opts(opts))
  end

  @doc """
  Gets a project's spend limit
  (`GET /organization/projects/{project_id}/spend_limit`).

  ## Options

  Same per-request options as `get_organization_spend_limit/2`.

  ## Examples

      {:ok, limit} = ExOpenAI.Admin.SpendLimits.get_project_spend_limit(admin, "proj_abc123")
  """
  @spec get_project_spend_limit(client(), String.t(), keyword()) :: response()
  def get_project_spend_limit(client, project_id, opts \\ []) when is_binary(project_id) do
    Client.get(client, project_spend_limit_path(project_id), request_opts(opts))
  end

  @doc """
  Updates a project's spend limit
  (`POST /organization/projects/{project_id}/spend_limit`).

  `params` is passed through as the JSON body with the fields to set;
  the response describes the updated limit.

  ## Options

  Same per-request options as `get_organization_spend_limit/2`.

  ## Examples

      {:ok, limit} =
        ExOpenAI.Admin.SpendLimits.update_project_spend_limit(admin, "proj_abc123", %{
          "hard_limit" => 500.0
        })
  """
  @spec update_project_spend_limit(client(), String.t(), map(), keyword()) :: response()
  def update_project_spend_limit(client, project_id, params, opts \\ [])
      when is_binary(project_id) do
    Client.post(client, project_spend_limit_path(project_id), params, request_opts(opts))
  end

  @doc """
  Deletes a project's spend limit
  (`DELETE /organization/projects/{project_id}/spend_limit`).

  ## Options

  Same per-request options as `get_organization_spend_limit/2`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Admin.SpendLimits.delete_project_spend_limit(admin, "proj_abc123")
  """
  @spec delete_project_spend_limit(client(), String.t(), keyword()) :: response()
  def delete_project_spend_limit(client, project_id, opts \\ []) when is_binary(project_id) do
    Client.delete(client, project_spend_limit_path(project_id), request_opts(opts))
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp project_spend_limit_path(project_id),
    do: @projects_path <> "/" <> project_id <> "/spend_limit"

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

defmodule ExOpenAI.Admin.DataRetention do
  @moduledoc """
  OpenAI data retention settings — organization-level
  (`/organization/data_retention`) and project-level
  (`/organization/projects/{project_id}/data_retention`).

  This module implements the four active data-retention operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `get/2` | `GET /organization/data_retention` |
  | `update/3` | `POST /organization/data_retention` |
  | `get_project/3` | `GET /organization/projects/{project_id}/data_retention` |
  | `update_project/4` | `POST /organization/projects/{project_id}/data_retention` |

  Data retention controls how long the API keeps request/response data
  before deleting it (the HIPAA / Zero Data Retention knob on the
  server side). The endpoints are flagged `admin key`: build the client
  with `ExOpenAI.admin_client/2` (see `ExOpenAI.Admin`).

  ## Usage

      admin = ExOpenAI.admin_client("sk-admin-...")

      {:ok, retention} = ExOpenAI.Admin.DataRetention.get(admin)

      {:ok, retention} =
        ExOpenAI.Admin.DataRetention.update(admin, %{"retention_days" => 30})

      {:ok, retention} =
        ExOpenAI.Admin.DataRetention.get_project(admin, "proj_abc123")

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @data_retention_path "/organization/data_retention"
  @projects_path "/organization/projects"

  @doc """
  Retrieves the organization's data retention settings
  (`GET /organization/data_retention`).

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, retention} = ExOpenAI.Admin.DataRetention.get(admin)
  """
  @spec get(client(), keyword()) :: response()
  def get(client, opts \\ []) do
    Client.get(client, @data_retention_path, request_opts(opts))
  end

  @doc """
  Updates the organization's data retention settings
  (`POST /organization/data_retention`).

  `params` is passed through as the JSON body with the new retention
  settings; the response describes the updated settings.

  ## Options

  Same per-request options as `get/2`.

  ## Examples

      {:ok, retention} =
        ExOpenAI.Admin.DataRetention.update(admin, %{"retention_days" => 30})
  """
  @spec update(client(), map(), keyword()) :: response()
  def update(client, params, opts \\ []) do
    Client.post(client, @data_retention_path, params, request_opts(opts))
  end

  @doc """
  Retrieves a project's data retention settings
  (`GET /organization/projects/{project_id}/data_retention`).

  ## Options

  Same per-request options as `get/2`.

  ## Examples

      {:ok, retention} =
        ExOpenAI.Admin.DataRetention.get_project(admin, "proj_abc123")
  """
  @spec get_project(client(), String.t(), keyword()) :: response()
  def get_project(client, project_id, opts \\ []) when is_binary(project_id) do
    Client.get(client, project_data_retention_path(project_id), request_opts(opts))
  end

  @doc """
  Updates a project's data retention settings
  (`POST /organization/projects/{project_id}/data_retention`).

  `params` is passed through as the JSON body with the new retention
  settings.

  ## Options

  Same per-request options as `get/2`.

  ## Examples

      {:ok, retention} =
        ExOpenAI.Admin.DataRetention.update_project(admin, "proj_abc123", %{
          "retention_days" => 7
        })
  """
  @spec update_project(client(), String.t(), map(), keyword()) :: response()
  def update_project(client, project_id, params, opts \\ []) when is_binary(project_id) do
    Client.post(
      client,
      project_data_retention_path(project_id),
      params,
      request_opts(opts)
    )
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp project_data_retention_path(project_id),
    do: @projects_path <> "/" <> project_id <> "/data_retention"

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

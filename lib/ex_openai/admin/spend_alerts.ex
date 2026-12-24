defmodule ExOpenAI.Admin.SpendAlerts do
  @moduledoc """
  OpenAI spend alert administration — organization and project spend
  alerts.

  This module implements the ten active spend alert operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `list_organization_spend_alerts/2` | `GET /organization/spend_alerts` |
  | `create_organization_spend_alert/3` | `POST /organization/spend_alerts` |
  | `retrieve_organization_spend_alert/3` | `GET /organization/spend_alerts/{alert_id}` |
  | `update_organization_spend_alert/4` | `POST /organization/spend_alerts/{alert_id}` |
  | `delete_organization_spend_alert/3` | `DELETE /organization/spend_alerts/{alert_id}` |
  | `list_project_spend_alerts/3` | `GET /organization/projects/{project_id}/spend_alerts` |
  | `create_project_spend_alert/4` | `POST /organization/projects/{project_id}/spend_alerts` |
  | `retrieve_project_spend_alert/4` | `GET /organization/projects/{project_id}/spend_alerts/{alert_id}` |
  | `update_project_spend_alert/5` | `POST /organization/projects/{project_id}/spend_alerts/{alert_id}` |
  | `delete_project_spend_alert/4` | `DELETE /organization/projects/{project_id}/spend_alerts/{alert_id}` |

  Spend alerts notify when usage spend crosses a threshold (see
  `ExOpenAI.Admin.SpendLimits` for the limits themselves). The
  endpoints are flagged `admin key`: build the client with
  `ExOpenAI.admin_client/2` (see `ExOpenAI.Admin`).

  ## Usage

      admin = ExOpenAI.admin_client("sk-admin-...")

      {:ok, alerts} = ExOpenAI.Admin.SpendAlerts.list_organization_spend_alerts(admin)

      {:ok, alert} =
        ExOpenAI.Admin.SpendAlerts.create_organization_spend_alert(admin, %{
          "threshold" => 1000.0
        })

      {:ok, alerts} = ExOpenAI.Admin.SpendAlerts.list_project_spend_alerts(admin, "proj_abc123")

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @spend_alerts_path "/organization/spend_alerts"
  @projects_path "/organization/projects"

  @doc """
  Lists the organization's spend alerts
  (`GET /organization/spend_alerts`).

  The API's query parameters pass through `opts`: `params: [limit: 20,
  after: "alert_..."]`. List values expand into repeated query keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, alerts} = ExOpenAI.Admin.SpendAlerts.list_organization_spend_alerts(admin)
  """
  @spec list_organization_spend_alerts(client(), keyword()) :: response()
  def list_organization_spend_alerts(client, opts \\ []) do
    Client.get(client, @spend_alerts_path, request_opts(opts))
  end

  @doc """
  Creates an organization spend alert
  (`POST /organization/spend_alerts`).

  `params` is passed through as the JSON body the API defines (for
  example `"threshold"` and its actions); the response describes the
  created alert, including its `"id"`.

  ## Options

  Same per-request options as `list_organization_spend_alerts/2`.

  ## Examples

      {:ok, alert} =
        ExOpenAI.Admin.SpendAlerts.create_organization_spend_alert(admin, %{
          "threshold" => 1000.0
        })
  """
  @spec create_organization_spend_alert(client(), map(), keyword()) :: response()
  def create_organization_spend_alert(client, params, opts \\ []) do
    Client.post(client, @spend_alerts_path, params, request_opts(opts))
  end

  @doc """
  Retrieves an organization spend alert
  (`GET /organization/spend_alerts/{alert_id}`).

  ## Options

  Same per-request options as `list_organization_spend_alerts/2`.

  ## Examples

      {:ok, alert} = ExOpenAI.Admin.SpendAlerts.retrieve_organization_spend_alert(admin, "alrt_1")
  """
  @spec retrieve_organization_spend_alert(client(), String.t(), keyword()) :: response()
  def retrieve_organization_spend_alert(client, alert_id, opts \\ []) when is_binary(alert_id) do
    Client.get(client, spend_alert_path(alert_id), request_opts(opts))
  end

  @doc """
  Updates an organization spend alert
  (`POST /organization/spend_alerts/{alert_id}`).

  `params` is passed through as the JSON body with the fields to change.

  ## Options

  Same per-request options as `list_organization_spend_alerts/2`.

  ## Examples

      {:ok, alert} =
        ExOpenAI.Admin.SpendAlerts.update_organization_spend_alert(admin, "alrt_1", %{
          "threshold" => 2000.0
        })
  """
  @spec update_organization_spend_alert(client(), String.t(), map(), keyword()) :: response()
  def update_organization_spend_alert(client, alert_id, params, opts \\ [])
      when is_binary(alert_id) do
    Client.post(client, spend_alert_path(alert_id), params, request_opts(opts))
  end

  @doc """
  Deletes an organization spend alert
  (`DELETE /organization/spend_alerts/{alert_id}`).

  ## Options

  Same per-request options as `list_organization_spend_alerts/2`.

  ## Examples

      {:ok, deleted} = ExOpenAI.Admin.SpendAlerts.delete_organization_spend_alert(admin, "alrt_1")
  """
  @spec delete_organization_spend_alert(client(), String.t(), keyword()) :: response()
  def delete_organization_spend_alert(client, alert_id, opts \\ []) when is_binary(alert_id) do
    Client.delete(client, spend_alert_path(alert_id), request_opts(opts))
  end

  @doc """
  Lists a project's spend alerts
  (`GET /organization/projects/{project_id}/spend_alerts`).

  ## Options

  Same per-request options as `list_organization_spend_alerts/2`.

  ## Examples

      {:ok, alerts} =
        ExOpenAI.Admin.SpendAlerts.list_project_spend_alerts(admin, "proj_abc123")
  """
  @spec list_project_spend_alerts(client(), String.t(), keyword()) :: response()
  def list_project_spend_alerts(client, project_id, opts \\ []) when is_binary(project_id) do
    Client.get(client, project_spend_alerts_path(project_id), request_opts(opts))
  end

  @doc """
  Creates a project spend alert
  (`POST /organization/projects/{project_id}/spend_alerts`).

  `params` is passed through as the JSON body the API defines; the
  response describes the created alert.

  ## Options

  Same per-request options as `list_organization_spend_alerts/2`.

  ## Examples

      {:ok, alert} =
        ExOpenAI.Admin.SpendAlerts.create_project_spend_alert(admin, "proj_abc123", %{
          "threshold" => 500.0
        })
  """
  @spec create_project_spend_alert(client(), String.t(), map(), keyword()) :: response()
  def create_project_spend_alert(client, project_id, params, opts \\ [])
      when is_binary(project_id) do
    Client.post(client, project_spend_alerts_path(project_id), params, request_opts(opts))
  end

  @doc """
  Retrieves a project spend alert
  (`GET /organization/projects/{project_id}/spend_alerts/{alert_id}`).

  ## Options

  Same per-request options as `list_organization_spend_alerts/2`.

  ## Examples

      {:ok, alert} =
        ExOpenAI.Admin.SpendAlerts.retrieve_project_spend_alert(admin, "proj_abc123", "alrt_1")
  """
  @spec retrieve_project_spend_alert(client(), String.t(), String.t(), keyword()) :: response()
  def retrieve_project_spend_alert(client, project_id, alert_id, opts \\ [])
      when is_binary(project_id) and is_binary(alert_id) do
    Client.get(client, project_spend_alert_path(project_id, alert_id), request_opts(opts))
  end

  @doc """
  Updates a project spend alert
  (`POST /organization/projects/{project_id}/spend_alerts/{alert_id}`).

  `params` is passed through as the JSON body with the fields to change.

  ## Options

  Same per-request options as `list_organization_spend_alerts/2`.

  ## Examples

      {:ok, alert} =
        ExOpenAI.Admin.SpendAlerts.update_project_spend_alert(
          admin,
          "proj_abc123",
          "alrt_1",
          %{"threshold" => 750.0}
        )
  """
  @spec update_project_spend_alert(client(), String.t(), String.t(), map(), keyword()) ::
          response()
  def update_project_spend_alert(client, project_id, alert_id, params, opts \\ [])
      when is_binary(project_id) and is_binary(alert_id) do
    Client.post(
      client,
      project_spend_alert_path(project_id, alert_id),
      params,
      request_opts(opts)
    )
  end

  @doc """
  Deletes a project spend alert
  (`DELETE /organization/projects/{project_id}/spend_alerts/{alert_id}`).

  ## Options

  Same per-request options as `list_organization_spend_alerts/2`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Admin.SpendAlerts.delete_project_spend_alert(admin, "proj_abc123", "alrt_1")
  """
  @spec delete_project_spend_alert(client(), String.t(), String.t(), keyword()) :: response()
  def delete_project_spend_alert(client, project_id, alert_id, opts \\ [])
      when is_binary(project_id) and is_binary(alert_id) do
    Client.delete(client, project_spend_alert_path(project_id, alert_id), request_opts(opts))
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp spend_alert_path(alert_id), do: @spend_alerts_path <> "/" <> alert_id

  defp project_spend_alerts_path(project_id),
    do: @projects_path <> "/" <> project_id <> "/spend_alerts"

  defp project_spend_alert_path(project_id, alert_id),
    do: project_spend_alerts_path(project_id) <> "/" <> alert_id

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

defmodule ExOpenAI.Admin.HealthAlerts do
  @moduledoc """
  OpenAI health alerting administration — organization and project
  health alerts and their alert rules.

  This module implements the twelve active health alert operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `retrieve_health_alert/3` | `GET /organization/health/alerts/{alert_id}` |
  | `list_health_alert_rules/2` | `GET /organization/health/alert_rules` |
  | `create_health_alert_rule/3` | `POST /organization/health/alert_rules` |
  | `retrieve_health_alert_rule/3` | `GET /organization/health/alert_rules/{alert_rule_id}` |
  | `update_health_alert_rule/4` | `POST /organization/health/alert_rules/{alert_rule_id}` |
  | `delete_health_alert_rule/3` | `DELETE /organization/health/alert_rules/{alert_rule_id}` |
  | `retrieve_project_health_alert/4` | `GET /organization/projects/{project_id}/health/alerts/{alert_id}` |
  | `list_project_health_alert_rules/3` | `GET /organization/projects/{project_id}/health/alert_rules` |
  | `create_project_health_alert_rule/4` | `POST /organization/projects/{project_id}/health/alert_rules` |
  | `retrieve_project_health_alert_rule/4` | `GET /organization/projects/{project_id}/health/alert_rules/{alert_rule_id}` |
  | `update_project_health_alert_rule/5` | `POST /organization/projects/{project_id}/health/alert_rules/{alert_rule_id}` |
  | `delete_project_health_alert_rule/4` | `DELETE /organization/projects/{project_id}/health/alert_rules/{alert_rule_id}` |

  A health alert rule defines the condition that triggers a health
  alert; individual alerts are read by id. The endpoints are flagged
  `admin key`: build the client with `ExOpenAI.admin_client/2` (see
  `ExOpenAI.Admin`).

  ## Usage

      admin = ExOpenAI.admin_client("sk-admin-...")

      {:ok, rules} = ExOpenAI.Admin.HealthAlerts.list_health_alert_rules(admin)

      {:ok, rule} =
        ExOpenAI.Admin.HealthAlerts.create_health_alert_rule(admin, %{
          "metric" => "error_rate",
          "threshold" => 0.05
        })

      {:ok, alert} =
        ExOpenAI.Admin.HealthAlerts.retrieve_health_alert(admin, "alert_abc123")

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @alert_rules_path "/organization/health/alert_rules"
  @alerts_path "/organization/health/alerts"
  @projects_path "/organization/projects"

  @doc """
  Retrieves a health alert
  (`GET /organization/health/alerts/{alert_id}`).

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, alert} = ExOpenAI.Admin.HealthAlerts.retrieve_health_alert(admin, "alert_abc123")
  """
  @spec retrieve_health_alert(client(), String.t(), keyword()) :: response()
  def retrieve_health_alert(client, alert_id, opts \\ []) when is_binary(alert_id) do
    Client.get(client, alert_path(alert_id), request_opts(opts))
  end

  @doc """
  Lists the organization's health alert rules
  (`GET /organization/health/alert_rules`).

  The API's query parameters pass through `opts`: `params: [limit: 20,
  after: "rule_..."]`. List values expand into repeated query keys.

  ## Options

  Same per-request options as `retrieve_health_alert/3`.

  ## Examples

      {:ok, rules} = ExOpenAI.Admin.HealthAlerts.list_health_alert_rules(admin)
  """
  @spec list_health_alert_rules(client(), keyword()) :: response()
  def list_health_alert_rules(client, opts \\ []) do
    Client.get(client, @alert_rules_path, request_opts(opts))
  end

  @doc """
  Creates a health alert rule
  (`POST /organization/health/alert_rules`).

  `params` is passed through as the JSON body the API defines (for
  example `"metric"` and its threshold); the response describes the
  created rule, including its `"id"`.

  ## Options

  Same per-request options as `retrieve_health_alert/3`.

  ## Examples

      {:ok, rule} =
        ExOpenAI.Admin.HealthAlerts.create_health_alert_rule(admin, %{
          "metric" => "error_rate",
          "threshold" => 0.05
        })
  """
  @spec create_health_alert_rule(client(), map(), keyword()) :: response()
  def create_health_alert_rule(client, params, opts \\ []) do
    Client.post(client, @alert_rules_path, params, request_opts(opts))
  end

  @doc """
  Retrieves a health alert rule
  (`GET /organization/health/alert_rules/{alert_rule_id}`).

  ## Options

  Same per-request options as `retrieve_health_alert/3`.

  ## Examples

      {:ok, rule} =
        ExOpenAI.Admin.HealthAlerts.retrieve_health_alert_rule(admin, "rule_abc123")
  """
  @spec retrieve_health_alert_rule(client(), String.t(), keyword()) :: response()
  def retrieve_health_alert_rule(client, alert_rule_id, opts \\ [])
      when is_binary(alert_rule_id) do
    Client.get(client, alert_rule_path(alert_rule_id), request_opts(opts))
  end

  @doc """
  Updates a health alert rule
  (`POST /organization/health/alert_rules/{alert_rule_id}`).

  `params` is passed through as the JSON body with the fields to change.

  ## Options

  Same per-request options as `retrieve_health_alert/3`.

  ## Examples

      {:ok, rule} =
        ExOpenAI.Admin.HealthAlerts.update_health_alert_rule(admin, "rule_abc123", %{
          "threshold" => 0.1
        })
  """
  @spec update_health_alert_rule(client(), String.t(), map(), keyword()) :: response()
  def update_health_alert_rule(client, alert_rule_id, params, opts \\ [])
      when is_binary(alert_rule_id) do
    Client.post(client, alert_rule_path(alert_rule_id), params, request_opts(opts))
  end

  @doc """
  Deletes a health alert rule
  (`DELETE /organization/health/alert_rules/{alert_rule_id}`).

  ## Options

  Same per-request options as `retrieve_health_alert/3`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Admin.HealthAlerts.delete_health_alert_rule(admin, "rule_abc123")
  """
  @spec delete_health_alert_rule(client(), String.t(), keyword()) :: response()
  def delete_health_alert_rule(client, alert_rule_id, opts \\ [])
      when is_binary(alert_rule_id) do
    Client.delete(client, alert_rule_path(alert_rule_id), request_opts(opts))
  end

  @doc """
  Retrieves a project health alert
  (`GET /organization/projects/{project_id}/health/alerts/{alert_id}`).

  ## Options

  Same per-request options as `retrieve_health_alert/3`.

  ## Examples

      {:ok, alert} =
        ExOpenAI.Admin.HealthAlerts.retrieve_project_health_alert(
          admin,
          "proj_abc123",
          "alert_xyz789"
        )
  """
  @spec retrieve_project_health_alert(client(), String.t(), String.t(), keyword()) :: response()
  def retrieve_project_health_alert(client, project_id, alert_id, opts \\ [])
      when is_binary(project_id) and is_binary(alert_id) do
    Client.get(
      client,
      project_alert_path(project_id, alert_id),
      request_opts(opts)
    )
  end

  @doc """
  Lists a project's health alert rules
  (`GET /organization/projects/{project_id}/health/alert_rules`).

  ## Options

  Same per-request options as `retrieve_health_alert/3`.

  ## Examples

      {:ok, rules} =
        ExOpenAI.Admin.HealthAlerts.list_project_health_alert_rules(admin, "proj_abc123")
  """
  @spec list_project_health_alert_rules(client(), String.t(), keyword()) :: response()
  def list_project_health_alert_rules(client, project_id, opts \\ [])
      when is_binary(project_id) do
    Client.get(client, project_alert_rules_path(project_id), request_opts(opts))
  end

  @doc """
  Creates a project health alert rule
  (`POST /organization/projects/{project_id}/health/alert_rules`).

  `params` is passed through as the JSON body the API defines; the
  response describes the created rule.

  ## Options

  Same per-request options as `retrieve_health_alert/3`.

  ## Examples

      {:ok, rule} =
        ExOpenAI.Admin.HealthAlerts.create_project_health_alert_rule(admin, "proj_abc123", %{
          "metric" => "latency",
          "threshold" => 500
        })
  """
  @spec create_project_health_alert_rule(client(), String.t(), map(), keyword()) :: response()
  def create_project_health_alert_rule(client, project_id, params, opts \\ [])
      when is_binary(project_id) do
    Client.post(client, project_alert_rules_path(project_id), params, request_opts(opts))
  end

  @doc """
  Retrieves a project health alert rule
  (`GET /organization/projects/{project_id}/health/alert_rules/{alert_rule_id}`).

  ## Options

  Same per-request options as `retrieve_health_alert/3`.

  ## Examples

      {:ok, rule} =
        ExOpenAI.Admin.HealthAlerts.retrieve_project_health_alert_rule(
          admin,
          "proj_abc123",
          "rule_abc123"
        )
  """
  @spec retrieve_project_health_alert_rule(client(), String.t(), String.t(), keyword()) ::
          response()
  def retrieve_project_health_alert_rule(client, project_id, alert_rule_id, opts \\ [])
      when is_binary(project_id) and is_binary(alert_rule_id) do
    Client.get(
      client,
      project_alert_rule_path(project_id, alert_rule_id),
      request_opts(opts)
    )
  end

  @doc """
  Updates a project health alert rule
  (`POST /organization/projects/{project_id}/health/alert_rules/{alert_rule_id}`).

  `params` is passed through as the JSON body with the fields to change.

  ## Options

  Same per-request options as `retrieve_health_alert/3`.

  ## Examples

      {:ok, rule} =
        ExOpenAI.Admin.HealthAlerts.update_project_health_alert_rule(
          admin,
          "proj_abc123",
          "rule_abc123",
          %{"enabled" => false}
        )
  """
  @spec update_project_health_alert_rule(
          client(),
          String.t(),
          String.t(),
          map(),
          keyword()
        ) :: response()
  def update_project_health_alert_rule(client, project_id, alert_rule_id, params, opts \\ [])
      when is_binary(project_id) and is_binary(alert_rule_id) do
    Client.post(
      client,
      project_alert_rule_path(project_id, alert_rule_id),
      params,
      request_opts(opts)
    )
  end

  @doc """
  Deletes a project health alert rule
  (`DELETE /organization/projects/{project_id}/health/alert_rules/{alert_rule_id}`).

  ## Options

  Same per-request options as `retrieve_health_alert/3`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Admin.HealthAlerts.delete_project_health_alert_rule(
          admin,
          "proj_abc123",
          "rule_abc123"
        )
  """
  @spec delete_project_health_alert_rule(client(), String.t(), String.t(), keyword()) ::
          response()
  def delete_project_health_alert_rule(client, project_id, alert_rule_id, opts \\ [])
      when is_binary(project_id) and is_binary(alert_rule_id) do
    Client.delete(
      client,
      project_alert_rule_path(project_id, alert_rule_id),
      request_opts(opts)
    )
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp alert_path(alert_id), do: @alerts_path <> "/" <> alert_id

  defp alert_rule_path(alert_rule_id), do: @alert_rules_path <> "/" <> alert_rule_id

  defp project_health_path(project_id),
    do: @projects_path <> "/" <> project_id <> "/health"

  defp project_alert_path(project_id, alert_id),
    do: project_health_path(project_id) <> "/alerts/" <> alert_id

  defp project_alert_rules_path(project_id),
    do: project_health_path(project_id) <> "/alert_rules"

  defp project_alert_rule_path(project_id, alert_rule_id),
    do: project_alert_rules_path(project_id) <> "/" <> alert_rule_id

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

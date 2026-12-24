defmodule ExOpenAI.Admin.WorkloadIdentity do
  @moduledoc """
  OpenAI workload identity administration — the organization's
  workload identity providers and their federation rules.

  This module implements the ten active workload identity operations
  from `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `list_workload_identity_providers/2` | `GET /organization/workload_identity_providers` |
  | `create_workload_identity_provider/3` | `POST /organization/workload_identity_providers` |
  | `retrieve_workload_identity_provider/3` | `GET /organization/workload_identity_providers/{workload_identity_provider_id}` |
  | `update_workload_identity_provider/4` | `POST /organization/workload_identity_providers/{workload_identity_provider_id}` |
  | `delete_workload_identity_provider/3` | `DELETE /organization/workload_identity_providers/{workload_identity_provider_id}` |
  | `list_workload_identity_federation_rules/3` | `GET /organization/workload_identity_providers/{workload_identity_provider_id}/federation_rules` |
  | `create_workload_identity_federation_rule/4` | `POST /organization/workload_identity_providers/{workload_identity_provider_id}/federation_rules` |
  | `retrieve_workload_identity_federation_rule/4` | `GET /organization/workload_identity_providers/{workload_identity_provider_id}/federation_rules/{workload_identity_federation_rule_id}` |
  | `update_workload_identity_federation_rule/5` | `POST /organization/workload_identity_providers/{workload_identity_provider_id}/federation_rules/{workload_identity_federation_rule_id}` |
  | `delete_workload_identity_federation_rule/4` | `DELETE /organization/workload_identity_providers/{workload_identity_provider_id}/federation_rules/{workload_identity_federation_rule_id}` |

  Workload identity providers establish trust with an external identity
  provider; federation rules map its principals to roles (see
  `ExOpenAI.Admin.Roles`). The endpoints are flagged `admin key`:
  build the client with `ExOpenAI.admin_client/2` (see `ExOpenAI.Admin`).

  ## Usage

      admin = ExOpenAI.admin_client("sk-admin-...")

      {:ok, providers} =
        ExOpenAI.Admin.WorkloadIdentity.list_workload_identity_providers(admin)

      {:ok, provider} =
        ExOpenAI.Admin.WorkloadIdentity.create_workload_identity_provider(admin, %{
          "display_name" => "GitHub Actions",
          "issuer" => "https://token.actions.githubusercontent.com"
        })

      {:ok, rules} =
        ExOpenAI.Admin.WorkloadIdentity.list_workload_identity_federation_rules(
          admin,
          provider["id"]
        )

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @workload_identity_providers_path "/organization/workload_identity_providers"

  @doc """
  Lists the organization's workload identity providers
  (`GET /organization/workload_identity_providers`).

  The API's query parameters pass through `opts`: `params: [limit: 20,
  after: "wip_..."]`. List values expand into repeated query keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, providers} =
        ExOpenAI.Admin.WorkloadIdentity.list_workload_identity_providers(admin)
  """
  @spec list_workload_identity_providers(client(), keyword()) :: response()
  def list_workload_identity_providers(client, opts \\ []) do
    Client.get(client, @workload_identity_providers_path, request_opts(opts))
  end

  @doc """
  Creates a workload identity provider
  (`POST /organization/workload_identity_providers`).

  `params` is passed through as the JSON body the API defines (for
  example `"display_name"` and `"issuer"`); the response describes the
  created provider, including its `"id"`.

  ## Options

  Same per-request options as `list_workload_identity_providers/2`.

  ## Examples

      {:ok, provider} =
        ExOpenAI.Admin.WorkloadIdentity.create_workload_identity_provider(admin, %{
          "display_name" => "GitHub Actions"
        })
  """
  @spec create_workload_identity_provider(client(), map(), keyword()) :: response()
  def create_workload_identity_provider(client, params, opts \\ []) do
    Client.post(client, @workload_identity_providers_path, params, request_opts(opts))
  end

  @doc """
  Retrieves a workload identity provider
  (`GET /organization/workload_identity_providers/{workload_identity_provider_id}`).

  ## Options

  Same per-request options as `list_workload_identity_providers/2`.

  ## Examples

      {:ok, provider} =
        ExOpenAI.Admin.WorkloadIdentity.retrieve_workload_identity_provider(admin, "wip_abc123")
  """
  @spec retrieve_workload_identity_provider(client(), String.t(), keyword()) :: response()
  def retrieve_workload_identity_provider(client, workload_identity_provider_id, opts \\ [])
      when is_binary(workload_identity_provider_id) do
    Client.get(
      client,
      workload_identity_provider_path(workload_identity_provider_id),
      request_opts(opts)
    )
  end

  @doc """
  Updates a workload identity provider
  (`POST /organization/workload_identity_providers/{workload_identity_provider_id}`).

  `params` is passed through as the JSON body with the fields to change.

  ## Options

  Same per-request options as `list_workload_identity_providers/2`.

  ## Examples

      {:ok, provider} =
        ExOpenAI.Admin.WorkloadIdentity.update_workload_identity_provider(
          admin,
          "wip_abc123",
          %{"display_name" => "renamed"}
        )
  """
  @spec update_workload_identity_provider(client(), String.t(), map(), keyword()) :: response()
  def update_workload_identity_provider(client, workload_identity_provider_id, params, opts \\ [])
      when is_binary(workload_identity_provider_id) do
    Client.post(
      client,
      workload_identity_provider_path(workload_identity_provider_id),
      params,
      request_opts(opts)
    )
  end

  @doc """
  Deletes a workload identity provider
  (`DELETE /organization/workload_identity_providers/{workload_identity_provider_id}`).

  ## Options

  Same per-request options as `list_workload_identity_providers/2`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Admin.WorkloadIdentity.delete_workload_identity_provider(admin, "wip_abc123")
  """
  @spec delete_workload_identity_provider(client(), String.t(), keyword()) :: response()
  def delete_workload_identity_provider(client, workload_identity_provider_id, opts \\ [])
      when is_binary(workload_identity_provider_id) do
    Client.delete(
      client,
      workload_identity_provider_path(workload_identity_provider_id),
      request_opts(opts)
    )
  end

  @doc """
  Lists a workload identity provider's federation rules
  (`GET /organization/workload_identity_providers/{workload_identity_provider_id}/federation_rules`).

  ## Options

  Same per-request options as `list_workload_identity_providers/2`.

  ## Examples

      {:ok, rules} =
        ExOpenAI.Admin.WorkloadIdentity.list_workload_identity_federation_rules(
          admin,
          "wip_abc123"
        )
  """
  @spec list_workload_identity_federation_rules(client(), String.t(), keyword()) :: response()
  def list_workload_identity_federation_rules(client, workload_identity_provider_id, opts \\ [])
      when is_binary(workload_identity_provider_id) do
    Client.get(
      client,
      federation_rules_path(workload_identity_provider_id),
      request_opts(opts)
    )
  end

  @doc """
  Creates a workload identity provider's federation rule
  (`POST /organization/workload_identity_providers/{workload_identity_provider_id}/federation_rules`).

  `params` is passed through as the JSON body the API defines (for
  example `"name"` and the claim conditions); the response describes
  the created rule.

  ## Options

  Same per-request options as `list_workload_identity_providers/2`.

  ## Examples

      {:ok, rule} =
        ExOpenAI.Admin.WorkloadIdentity.create_workload_identity_federation_rule(
          admin,
          "wip_abc123",
          %{"name" => "deploy"}
        )
  """
  @spec create_workload_identity_federation_rule(client(), String.t(), map(), keyword()) ::
          response()
  def create_workload_identity_federation_rule(
        client,
        workload_identity_provider_id,
        params,
        opts \\ []
      )
      when is_binary(workload_identity_provider_id) do
    Client.post(
      client,
      federation_rules_path(workload_identity_provider_id),
      params,
      request_opts(opts)
    )
  end

  @doc """
  Retrieves a workload identity provider's federation rule
  (`GET /organization/workload_identity_providers/{workload_identity_provider_id}/federation_rules/{workload_identity_federation_rule_id}`).

  ## Options

  Same per-request options as `list_workload_identity_providers/2`.

  ## Examples

      {:ok, rule} =
        ExOpenAI.Admin.WorkloadIdentity.retrieve_workload_identity_federation_rule(
          admin,
          "wip_abc123",
          "wir_abc123"
        )
  """
  @spec retrieve_workload_identity_federation_rule(
          client(),
          String.t(),
          String.t(),
          keyword()
        ) :: response()
  def retrieve_workload_identity_federation_rule(
        client,
        workload_identity_provider_id,
        workload_identity_federation_rule_id,
        opts \\ []
      )
      when is_binary(workload_identity_provider_id) and
             is_binary(workload_identity_federation_rule_id) do
    Client.get(
      client,
      federation_rule_path(workload_identity_provider_id, workload_identity_federation_rule_id),
      request_opts(opts)
    )
  end

  @doc """
  Updates a workload identity provider's federation rule
  (`POST /organization/workload_identity_providers/{workload_identity_provider_id}/federation_rules/{workload_identity_federation_rule_id}`).

  `params` is passed through as the JSON body with the fields to change.

  ## Options

  Same per-request options as `list_workload_identity_providers/2`.

  ## Examples

      {:ok, rule} =
        ExOpenAI.Admin.WorkloadIdentity.update_workload_identity_federation_rule(
          admin,
          "wip_abc123",
          "wir_abc123",
          %{"enabled" => false}
        )
  """
  @spec update_workload_identity_federation_rule(
          client(),
          String.t(),
          String.t(),
          map(),
          keyword()
        ) :: response()
  def update_workload_identity_federation_rule(
        client,
        workload_identity_provider_id,
        workload_identity_federation_rule_id,
        params,
        opts \\ []
      )
      when is_binary(workload_identity_provider_id) and
             is_binary(workload_identity_federation_rule_id) do
    Client.post(
      client,
      federation_rule_path(workload_identity_provider_id, workload_identity_federation_rule_id),
      params,
      request_opts(opts)
    )
  end

  @doc """
  Deletes a workload identity provider's federation rule
  (`DELETE /organization/workload_identity_providers/{workload_identity_provider_id}/federation_rules/{workload_identity_federation_rule_id}`).

  ## Options

  Same per-request options as `list_workload_identity_providers/2`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Admin.WorkloadIdentity.delete_workload_identity_federation_rule(
          admin,
          "wip_abc123",
          "wir_abc123"
        )
  """
  @spec delete_workload_identity_federation_rule(
          client(),
          String.t(),
          String.t(),
          keyword()
        ) :: response()
  def delete_workload_identity_federation_rule(
        client,
        workload_identity_provider_id,
        workload_identity_federation_rule_id,
        opts \\ []
      )
      when is_binary(workload_identity_provider_id) and
             is_binary(workload_identity_federation_rule_id) do
    Client.delete(
      client,
      federation_rule_path(workload_identity_provider_id, workload_identity_federation_rule_id),
      request_opts(opts)
    )
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp workload_identity_provider_path(workload_identity_provider_id),
    do: @workload_identity_providers_path <> "/" <> workload_identity_provider_id

  defp federation_rules_path(workload_identity_provider_id),
    do: workload_identity_provider_path(workload_identity_provider_id) <> "/federation_rules"

  defp federation_rule_path(workload_identity_provider_id, workload_identity_federation_rule_id),
    do:
      federation_rules_path(workload_identity_provider_id) <>
        "/" <> workload_identity_federation_rule_id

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

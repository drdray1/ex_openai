defmodule ExOpenAI.Admin do
  @moduledoc """
  OpenAI organization & project administration API — the active
  `/organization` and `/projects` endpoints from `docs/openapi-surface.md`.

  Almost every operation in this namespace is flagged `admin key`: it
  needs an organization **Admin API key** as the bearer token and rejects
  regular API keys. Build the client with `ExOpenAI.admin_client/2` (see
  `ExOpenAI.Client.admin_client/2`) and pass it to these functions:

      admin = ExOpenAI.admin_client("sk-admin-...")

      {:ok, org} = ExOpenAI.Admin.get_organization(admin)

  A client's optional `OpenAI-Organization` / `OpenAI-Project` headers can
  be overridden per request with the `:organization` / `:project` options.

  The organization profile itself lives here; every other area is split
  into a sub-module so each file stays manageable:

  | Module | Surface | Operations |
  |---|---|---|
  | `ExOpenAI.Admin.ApiKeys` | admin API keys, project API keys | 8 |
  | `ExOpenAI.Admin.AuditLogs` | `/organization/audit_logs` | 1 |
  | `ExOpenAI.Admin.Certificates` | certificates (org + project) | 10 |
  | `ExOpenAI.Admin.DataRetention` | data retention (org + project) | 4 |
  | `ExOpenAI.Admin.ExternalKeys` | `/organization/external_keys` | 5 |
  | `ExOpenAI.Admin.ExternalStorage` | `/organization/external_storage` | 5 |
  | `ExOpenAI.Admin.Groups` | groups, group roles and users (org + project) | 21 |
  | `ExOpenAI.Admin.HealthAlerts` | health alerts and alert rules (org + project) | 12 |
  | `ExOpenAI.Admin.Invites` | `/organization/invites` | 4 |
  | `ExOpenAI.Admin.Permissions` | project hosted-tool/model permissions, rate limits | 7 |
  | `ExOpenAI.Admin.Projects` | `/organization/projects` CRUD and archiving | 5 |
  | `ExOpenAI.Admin.Roles` | organization and project roles | 10 |
  | `ExOpenAI.Admin.ServiceAccounts` | project service accounts | 6 |
  | `ExOpenAI.Admin.Settings` | service tier and API key settings, expiry policies | 8 |
  | `ExOpenAI.Admin.SpendAlerts` | spend alerts (org + project) | 10 |
  | `ExOpenAI.Admin.SpendLimits` | spend limits (org + project) | 6 |
  | `ExOpenAI.Admin.TextWatermarking` | text watermarking (org + project) | 4 |
  | `ExOpenAI.Admin.Usage` | `/organization/usage/*` and costs | 12 |
  | `ExOpenAI.Admin.Users` | users and user roles (org + project) | 17 |
  | `ExOpenAI.Admin.WebhookEndpoints` | organization webhook endpoints and event types | 8 |
  | `ExOpenAI.Admin.WorkloadIdentity` | workload identity providers and federation rules | 10 |

  `ExOpenAI.Safety` covers the four non-admin safety endpoints
  (`/safety/cases`, `/safety/alerts`, `/decisions`,
  `/content_provenance_checks`), which do not require an admin key.

  ## Usage

      admin = ExOpenAI.admin_client("sk-admin-...")

      {:ok, org} = ExOpenAI.Admin.update_organization(admin, %{"title" => "Acme"})

      {:ok, projects} = ExOpenAI.Admin.Projects.list(admin)

  Matching `ExOpenAI` facade delegates cover every function (for example
  `ExOpenAI.get_organization/2` and `ExOpenAI.update_organization/3`).

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @organization_path "/organization"

  @doc """
  Gets the organization profile (`GET /organization`).

  The organization behind the client's API key: its id, title, and
  settings summary.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, org} = ExOpenAI.Admin.get_organization(admin)
  """
  @spec get_organization(client(), keyword()) :: response()
  def get_organization(client, opts \\ []) do
    Client.get(client, @organization_path, request_opts(opts))
  end

  @doc """
  Updates the organization profile (`POST /organization`).

  `params` is passed through as the JSON body with the fields to change
  (for example `"title"`).

  ## Options

  Same per-request options as `get_organization/2`.

  ## Examples

      {:ok, org} = ExOpenAI.Admin.update_organization(admin, %{"title" => "Acme"})
  """
  @spec update_organization(client(), map(), keyword()) :: response()
  def update_organization(client, params, opts \\ []) do
    Client.post(client, @organization_path, params, request_opts(opts))
  end

  # ---------------------------------------------------------------------------
  # Internals.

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

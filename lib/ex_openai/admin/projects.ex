defmodule ExOpenAI.Admin.Projects do
  @moduledoc """
  OpenAI project administration — the `/organization/projects` CRUD
  surface.

  This module implements the five active project operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `list/2` | `GET /organization/projects` |
  | `create/3` | `POST /organization/projects` |
  | `retrieve/3` | `GET /organization/projects/{project_id}` |
  | `update/4` | `POST /organization/projects/{project_id}` |
  | `archive/3` | `POST /organization/projects/{project_id}/archive` |

  The project sub-resource endpoints live in more specific modules:
  `ExOpenAI.Admin.ApiKeys` (API keys), `ExOpenAI.Admin.Certificates`
  (certificates), `ExOpenAI.Admin.DataRetention` (retention),
  `ExOpenAI.Admin.Groups` (groups), `ExOpenAI.Admin.HealthAlerts`
  (health), `ExOpenAI.Admin.Permissions` (hosted tool / model
  permissions, rate limits), `ExOpenAI.Admin.ServiceAccounts`,
  `ExOpenAI.Admin.Settings` (service tier settings, expiry policies,
  text watermarking), `ExOpenAI.Admin.SpendAlerts`,
  `ExOpenAI.Admin.SpendLimits`, and `ExOpenAI.Admin.Users`.

  The endpoints are flagged `admin key`: build the client with
  `ExOpenAI.admin_client/2` (see `ExOpenAI.Admin`).

  ## Usage

      admin = ExOpenAI.admin_client("sk-admin-...")

      {:ok, projects} = ExOpenAI.Admin.Projects.list(admin)

      {:ok, project} =
        ExOpenAI.Admin.Projects.create(admin, %{"name" => "staging", "description" => "..."})

      {:ok, archived} =
        ExOpenAI.Admin.Projects.archive(admin, project["id"])

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @projects_path "/organization/projects"

  @doc """
  Lists the organization's projects (`GET /organization/projects`).

  The API's query parameters pass through `opts`: `params: [limit: 20,
  after: "proj_..."]`. List values expand into repeated query keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, projects} = ExOpenAI.Admin.Projects.list(admin)
  """
  @spec list(client(), keyword()) :: response()
  def list(client, opts \\ []) do
    Client.get(client, @projects_path, request_opts(opts))
  end

  @doc """
  Creates a project (`POST /organization/projects`).

  `params` is passed through as the JSON body — the project the API
  defines (for example `"name"` and `"description"`). The response
  describes the created project, including its `"id"`.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, project} =
        ExOpenAI.Admin.Projects.create(admin, %{"name" => "staging"})
  """
  @spec create(client(), map(), keyword()) :: response()
  def create(client, params, opts \\ []) do
    Client.post(client, @projects_path, params, request_opts(opts))
  end

  @doc """
  Retrieves a project (`GET /organization/projects/{project_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, project} = ExOpenAI.Admin.Projects.retrieve(admin, "proj_abc123")
  """
  @spec retrieve(client(), String.t(), keyword()) :: response()
  def retrieve(client, project_id, opts \\ []) when is_binary(project_id) do
    Client.get(client, project_path(project_id), request_opts(opts))
  end

  @doc """
  Modifies a project (`POST /organization/projects/{project_id}`).

  `params` is passed through as the JSON body with the fields to change
  (for example `"name"`, `"description"`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, project} =
        ExOpenAI.Admin.Projects.update(admin, "proj_abc123", %{"name" => "production"})
  """
  @spec update(client(), String.t(), map(), keyword()) :: response()
  def update(client, project_id, params, opts \\ []) when is_binary(project_id) do
    Client.post(client, project_path(project_id), params, request_opts(opts))
  end

  @doc """
  Archives a project (`POST /organization/projects/{project_id}/archive`).

  A body-less `POST`; the response describes the archived project.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, project} = ExOpenAI.Admin.Projects.archive(admin, "proj_abc123")
  """
  @spec archive(client(), String.t(), keyword()) :: response()
  def archive(client, project_id, opts \\ []) when is_binary(project_id) do
    post_no_body(client, project_path(project_id) <> "/archive", request_opts(opts))
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp project_path(project_id), do: @projects_path <> "/" <> project_id

  # Body-less POST; same shape as ExOpenAI.Batches.cancel/3.
  defp post_no_body(client, path, req_opts) do
    client
    |> Req.post(Keyword.put(req_opts, :url, path))
    |> Client.handle_response()
  end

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

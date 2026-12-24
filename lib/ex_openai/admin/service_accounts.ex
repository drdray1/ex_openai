defmodule ExOpenAI.Admin.ServiceAccounts do
  @moduledoc """
  OpenAI project service account administration — the
  `/organization/projects/{project_id}/service_accounts` CRUD surface
  and service account API keys.

  This module implements the six active service account operations
  from `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `list_project_service_accounts/3` | `GET /organization/projects/{project_id}/service_accounts` |
  | `create_project_service_account/4` | `POST /organization/projects/{project_id}/service_accounts` |
  | `retrieve_project_service_account/4` | `GET /organization/projects/{project_id}/service_accounts/{service_account_id}` |
  | `update_project_service_account/5` | `POST /organization/projects/{project_id}/service_accounts/{service_account_id}` |
  | `delete_project_service_account/4` | `DELETE /organization/projects/{project_id}/service_accounts/{service_account_id}` |
  | `create_service_account_api_key/5` | `POST /organization/projects/{project_id}/service_accounts/{service_account_id}/api_keys` |

  The endpoints are flagged `admin key`: build the client with
  `ExOpenAI.admin_client/2` (see `ExOpenAI.Admin`).

  ## Usage

      admin = ExOpenAI.admin_client("sk-admin-...")

      {:ok, accounts} =
        ExOpenAI.Admin.ServiceAccounts.list_project_service_accounts(admin, "proj_abc123")

      {:ok, account} =
        ExOpenAI.Admin.ServiceAccounts.create_project_service_account(
          admin,
          "proj_abc123",
          %{"name" => "batch-runner"}
        )

      {:ok, api_key} =
        ExOpenAI.Admin.ServiceAccounts.create_service_account_api_key(
          admin,
          "proj_abc123",
          account["id"],
          %{"name" => "key"}
        )

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @service_accounts_path "/organization/projects"

  @doc """
  Lists a project's service accounts
  (`GET /organization/projects/{project_id}/service_accounts`).

  The API's query parameters pass through `opts`: `params: [limit: 20,
  after: "sa_..."]`. List values expand into repeated query keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, accounts} =
        ExOpenAI.Admin.ServiceAccounts.list_project_service_accounts(admin, "proj_abc123")
  """
  @spec list_project_service_accounts(client(), String.t(), keyword()) :: response()
  def list_project_service_accounts(client, project_id, opts \\ []) when is_binary(project_id) do
    Client.get(client, service_accounts_path(project_id), request_opts(opts))
  end

  @doc """
  Creates a project service account
  (`POST /organization/projects/{project_id}/service_accounts`).

  `params` is passed through as the JSON body the API defines (for
  example `"name"`); the response describes the created service
  account, including its `"id"`.

  ## Options

  Same per-request options as `list_project_service_accounts/3`.

  ## Examples

      {:ok, account} =
        ExOpenAI.Admin.ServiceAccounts.create_project_service_account(
          admin,
          "proj_abc123",
          %{"name" => "batch-runner"}
        )
  """
  @spec create_project_service_account(client(), String.t(), map(), keyword()) :: response()
  def create_project_service_account(client, project_id, params, opts \\ [])
      when is_binary(project_id) do
    Client.post(client, service_accounts_path(project_id), params, request_opts(opts))
  end

  @doc """
  Retrieves a project service account
  (`GET /organization/projects/{project_id}/service_accounts/{service_account_id}`).

  ## Options

  Same per-request options as `list_project_service_accounts/3`.

  ## Examples

      {:ok, account} =
        ExOpenAI.Admin.ServiceAccounts.retrieve_project_service_account(
          admin,
          "proj_abc123",
          "sa_abc123"
        )
  """
  @spec retrieve_project_service_account(client(), String.t(), String.t(), keyword()) ::
          response()
  def retrieve_project_service_account(client, project_id, service_account_id, opts \\ [])
      when is_binary(project_id) and is_binary(service_account_id) do
    Client.get(
      client,
      service_account_path(project_id, service_account_id),
      request_opts(opts)
    )
  end

  @doc """
  Updates a project service account
  (`POST /organization/projects/{project_id}/service_accounts/{service_account_id}`).

  `params` is passed through as the JSON body with the fields to change.

  ## Options

  Same per-request options as `list_project_service_accounts/3`.

  ## Examples

      {:ok, account} =
        ExOpenAI.Admin.ServiceAccounts.update_project_service_account(
          admin,
          "proj_abc123",
          "sa_abc123",
          %{"name" => "renamed"}
        )
  """
  @spec update_project_service_account(
          client(),
          String.t(),
          String.t(),
          map(),
          keyword()
        ) :: response()
  def update_project_service_account(client, project_id, service_account_id, params, opts \\ [])
      when is_binary(project_id) and is_binary(service_account_id) do
    Client.post(
      client,
      service_account_path(project_id, service_account_id),
      params,
      request_opts(opts)
    )
  end

  @doc """
  Deletes a project service account
  (`DELETE /organization/projects/{project_id}/service_accounts/{service_account_id}`).

  ## Options

  Same per-request options as `list_project_service_accounts/3`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Admin.ServiceAccounts.delete_project_service_account(
          admin,
          "proj_abc123",
          "sa_abc123"
        )
  """
  @spec delete_project_service_account(client(), String.t(), String.t(), keyword()) ::
          response()
  def delete_project_service_account(client, project_id, service_account_id, opts \\ [])
      when is_binary(project_id) and is_binary(service_account_id) do
    Client.delete(
      client,
      service_account_path(project_id, service_account_id),
      request_opts(opts)
    )
  end

  @doc """
  Creates an API key for a project service account
  (`POST /organization/projects/{project_id}/service_accounts/{service_account_id}/api_keys`).

  `params` is passed through as the JSON body the API defines (for
  example `"name"` and an expiry); the response describes the created
  API key.

  ## Options

  Same per-request options as `list_project_service_accounts/3`.

  ## Examples

      {:ok, api_key} =
        ExOpenAI.Admin.ServiceAccounts.create_service_account_api_key(
          admin,
          "proj_abc123",
          "sa_abc123",
          %{"name" => "key"}
        )
  """
  @spec create_service_account_api_key(client(), String.t(), String.t(), map(), keyword()) ::
          response()
  def create_service_account_api_key(client, project_id, service_account_id, params, opts \\ [])
      when is_binary(project_id) and is_binary(service_account_id) do
    Client.post(
      client,
      service_account_api_keys_path(project_id, service_account_id),
      params,
      request_opts(opts)
    )
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp service_accounts_path(project_id),
    do: @service_accounts_path <> "/" <> project_id <> "/service_accounts"

  defp service_account_path(project_id, service_account_id),
    do: service_accounts_path(project_id) <> "/" <> service_account_id

  defp service_account_api_keys_path(project_id, service_account_id),
    do: service_account_path(project_id, service_account_id) <> "/api_keys"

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

defmodule ExOpenAI.Admin.Settings do
  @moduledoc """
  OpenAI organization & project settings administration — service
  tier settings, API key settings, and API key expiry policies.

  This module implements the eight active settings operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `get_service_tier_settings/2` | `GET /organization/service_tier_settings` |
  | `update_service_tier_settings/3` | `POST /organization/service_tier_settings` |
  | `get_api_key_settings/2` | `GET /organization/api_key_settings` |
  | `update_api_key_settings/3` | `POST /organization/api_key_settings` |
  | `get_api_key_expiry_policy/2` | `GET /organization/api_key_expiry_policy` |
  | `get_project_service_tier_settings/3` | `GET /organization/projects/{project_id}/service_tier_settings` |
  | `update_project_service_tier_settings/4` | `POST /organization/projects/{project_id}/service_tier_settings` |
  | `get_project_api_key_expiry_policy/3` | `GET /organization/projects/{project_id}/api_key_expiry_policy` |

  The endpoints are flagged `admin key`: build the client with
  `ExOpenAI.admin_client/2` (see `ExOpenAI.Admin`).

  ## Usage

      admin = ExOpenAI.admin_client("sk-admin-...")

      {:ok, settings} = ExOpenAI.Admin.Settings.get_service_tier_settings(admin)

      {:ok, updated} =
        ExOpenAI.Admin.Settings.update_service_tier_settings(admin, %{
          "default_service_tier" => "scale"
        })

      {:ok, policy} = ExOpenAI.Admin.Settings.get_api_key_expiry_policy(admin)

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @service_tier_settings_path "/organization/service_tier_settings"
  @api_key_settings_path "/organization/api_key_settings"
  @api_key_expiry_policy_path "/organization/api_key_expiry_policy"
  @projects_path "/organization/projects"

  @doc """
  Retrieves the organization service tier settings
  (`GET /organization/service_tier_settings`).

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, settings} = ExOpenAI.Admin.Settings.get_service_tier_settings(admin)
  """
  @spec get_service_tier_settings(client(), keyword()) :: response()
  def get_service_tier_settings(client, opts \\ []) do
    Client.get(client, @service_tier_settings_path, request_opts(opts))
  end

  @doc """
  Updates the organization service tier settings
  (`POST /organization/service_tier_settings`).

  `params` is passed through as the JSON body with the fields to change;
  the response describes the updated settings.

  ## Options

  Same per-request options as `get_service_tier_settings/2`.

  ## Examples

      {:ok, settings} =
        ExOpenAI.Admin.Settings.update_service_tier_settings(admin, %{
          "default_service_tier" => "scale"
        })
  """
  @spec update_service_tier_settings(client(), map(), keyword()) :: response()
  def update_service_tier_settings(client, params, opts \\ []) do
    Client.post(client, @service_tier_settings_path, params, request_opts(opts))
  end

  @doc """
  Retrieves the organization API key settings
  (`GET /organization/api_key_settings`).

  ## Options

  Same per-request options as `get_service_tier_settings/2`.

  ## Examples

      {:ok, settings} = ExOpenAI.Admin.Settings.get_api_key_settings(admin)
  """
  @spec get_api_key_settings(client(), keyword()) :: response()
  def get_api_key_settings(client, opts \\ []) do
    Client.get(client, @api_key_settings_path, request_opts(opts))
  end

  @doc """
  Updates the organization API key settings
  (`POST /organization/api_key_settings`).

  `params` is passed through as the JSON body with the fields to change;
  the response describes the updated settings.

  ## Options

  Same per-request options as `get_service_tier_settings/2`.

  ## Examples

      {:ok, settings} =
        ExOpenAI.Admin.Settings.update_api_key_settings(admin, %{"autorotate" => false})
  """
  @spec update_api_key_settings(client(), map(), keyword()) :: response()
  def update_api_key_settings(client, params, opts \\ []) do
    Client.post(client, @api_key_settings_path, params, request_opts(opts))
  end

  @doc """
  Retrieves the organization API key expiry policy
  (`GET /organization/api_key_expiry_policy`).

  ## Options

  Same per-request options as `get_service_tier_settings/2`.

  ## Examples

      {:ok, policy} = ExOpenAI.Admin.Settings.get_api_key_expiry_policy(admin)
  """
  @spec get_api_key_expiry_policy(client(), keyword()) :: response()
  def get_api_key_expiry_policy(client, opts \\ []) do
    Client.get(client, @api_key_expiry_policy_path, request_opts(opts))
  end

  @doc """
  Retrieves a project's service tier settings
  (`GET /organization/projects/{project_id}/service_tier_settings`).

  ## Options

  Same per-request options as `get_service_tier_settings/2`.

  ## Examples

      {:ok, settings} =
        ExOpenAI.Admin.Settings.get_project_service_tier_settings(admin, "proj_abc123")
  """
  @spec get_project_service_tier_settings(client(), String.t(), keyword()) :: response()
  def get_project_service_tier_settings(client, project_id, opts \\ [])
      when is_binary(project_id) do
    Client.get(client, project_service_tier_settings_path(project_id), request_opts(opts))
  end

  @doc """
  Updates a project's service tier settings
  (`POST /organization/projects/{project_id}/service_tier_settings`).

  `params` is passed through as the JSON body with the fields to change;
  the response describes the updated settings.

  ## Options

  Same per-request options as `get_service_tier_settings/2`.

  ## Examples

      {:ok, settings} =
        ExOpenAI.Admin.Settings.update_project_service_tier_settings(
          admin,
          "proj_abc123",
          %{"default_service_tier" => "default"}
        )
  """
  @spec update_project_service_tier_settings(client(), String.t(), map(), keyword()) ::
          response()
  def update_project_service_tier_settings(client, project_id, params, opts \\ [])
      when is_binary(project_id) do
    Client.post(
      client,
      project_service_tier_settings_path(project_id),
      params,
      request_opts(opts)
    )
  end

  @doc """
  Retrieves a project's API key expiry policy
  (`GET /organization/projects/{project_id}/api_key_expiry_policy`).

  ## Options

  Same per-request options as `get_service_tier_settings/2`.

  ## Examples

      {:ok, policy} =
        ExOpenAI.Admin.Settings.get_project_api_key_expiry_policy(admin, "proj_abc123")
  """
  @spec get_project_api_key_expiry_policy(client(), String.t(), keyword()) :: response()
  def get_project_api_key_expiry_policy(client, project_id, opts \\ [])
      when is_binary(project_id) do
    Client.get(client, project_api_key_expiry_policy_path(project_id), request_opts(opts))
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp project_path(project_id), do: @projects_path <> "/" <> project_id

  defp project_service_tier_settings_path(project_id),
    do: project_path(project_id) <> "/service_tier_settings"

  defp project_api_key_expiry_policy_path(project_id),
    do: project_path(project_id) <> "/api_key_expiry_policy"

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

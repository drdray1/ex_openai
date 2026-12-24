defmodule ExOpenAI.Admin.TextWatermarking do
  @moduledoc """
  OpenAI text watermarking administration — organization and project
  text watermarking settings.

  This module implements the four active text watermarking operations
  from `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `get_text_watermarking_settings/2` | `GET /organization/text_watermarking` |
  | `update_text_watermarking_settings/3` | `POST /organization/text_watermarking` |
  | `get_project_text_watermarking_settings/3` | `GET /organization/projects/{project_id}/text_watermarking` |
  | `update_project_text_watermarking_settings/4` | `POST /organization/projects/{project_id}/text_watermarking` |

  The endpoints are flagged `admin key`: build the client with
  `ExOpenAI.admin_client/2` (see `ExOpenAI.Admin`).

  ## Usage

      admin = ExOpenAI.admin_client("sk-admin-...")

      {:ok, settings} = ExOpenAI.Admin.TextWatermarking.get_text_watermarking_settings(admin)

      {:ok, updated} =
        ExOpenAI.Admin.TextWatermarking.update_text_watermarking_settings(admin, %{
          "enabled" => true
        })

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @text_watermarking_path "/organization/text_watermarking"
  @projects_path "/organization/projects"

  @doc """
  Gets the organization text watermarking settings
  (`GET /organization/text_watermarking`).

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, settings} = ExOpenAI.Admin.TextWatermarking.get_text_watermarking_settings(admin)
  """
  @spec get_text_watermarking_settings(client(), keyword()) :: response()
  def get_text_watermarking_settings(client, opts \\ []) do
    Client.get(client, @text_watermarking_path, request_opts(opts))
  end

  @doc """
  Updates the organization text watermarking settings
  (`POST /organization/text_watermarking`).

  `params` is passed through as the JSON body with the fields to change;
  the response describes the updated settings.

  ## Options

  Same per-request options as `get_text_watermarking_settings/2`.

  ## Examples

      {:ok, settings} =
        ExOpenAI.Admin.TextWatermarking.update_text_watermarking_settings(admin, %{
          "enabled" => true
        })
  """
  @spec update_text_watermarking_settings(client(), map(), keyword()) :: response()
  def update_text_watermarking_settings(client, params, opts \\ []) do
    Client.post(client, @text_watermarking_path, params, request_opts(opts))
  end

  @doc """
  Gets a project's text watermarking settings
  (`GET /organization/projects/{project_id}/text_watermarking`).

  ## Options

  Same per-request options as `get_text_watermarking_settings/2`.

  ## Examples

      {:ok, settings} =
        ExOpenAI.Admin.TextWatermarking.get_project_text_watermarking_settings(admin, "proj_1")
  """
  @spec get_project_text_watermarking_settings(client(), String.t(), keyword()) :: response()
  def get_project_text_watermarking_settings(client, project_id, opts \\ [])
      when is_binary(project_id) do
    Client.get(client, project_text_watermarking_path(project_id), request_opts(opts))
  end

  @doc """
  Updates a project's text watermarking settings
  (`POST /organization/projects/{project_id}/text_watermarking`).

  `params` is passed through as the JSON body with the fields to change;
  the response describes the updated settings.

  ## Options

  Same per-request options as `get_text_watermarking_settings/2`.

  ## Examples

      {:ok, settings} =
        ExOpenAI.Admin.TextWatermarking.update_project_text_watermarking_settings(
          admin,
          "proj_abc123",
          %{"enabled" => true}
        )
  """
  @spec update_project_text_watermarking_settings(client(), String.t(), map(), keyword()) ::
          response()
  def update_project_text_watermarking_settings(client, project_id, params, opts \\ [])
      when is_binary(project_id) do
    Client.post(
      client,
      project_text_watermarking_path(project_id),
      params,
      request_opts(opts)
    )
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp project_text_watermarking_path(project_id),
    do: @projects_path <> "/" <> project_id <> "/text_watermarking"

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

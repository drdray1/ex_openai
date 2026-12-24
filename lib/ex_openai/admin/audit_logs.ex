defmodule ExOpenAI.Admin.AuditLogs do
  @moduledoc """
  OpenAI organization audit logs (`GET /organization/audit_logs`).

  This module implements the active audit-log operation from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `list/2` | `GET /organization/audit_logs` |

  The endpoint is flagged `admin key`: build the client with
  `ExOpenAI.admin_client/2` (see `ExOpenAI.Admin`).

  ## Usage

      admin = ExOpenAI.admin_client("sk-admin-...")

      {:ok, logs} = ExOpenAI.Admin.AuditLogs.list(admin)

      # Pagination and filtering through query parameters:
      {:ok, logs} = ExOpenAI.Admin.AuditLogs.list(admin, params: [limit: 20])

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @audit_logs_path "/organization/audit_logs"

  @doc """
  Lists the organization's audit logs (`GET /organization/audit_logs`).

  The API's query parameters pass through `opts`: `params: [limit: 20,
  after: "event_..."]`. List values expand into repeated query keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, logs} = ExOpenAI.Admin.AuditLogs.list(admin)
  """
  @spec list(client(), keyword()) :: response()
  def list(client, opts \\ []) do
    Client.get(client, @audit_logs_path, request_opts(opts))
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

defmodule ExOpenAI.Admin.WebhookEndpoints do
  @moduledoc """
  OpenAI organization webhook administration — organization-level
  webhook endpoints and their signing secrets, plus the organization
  webhook event types.

  This module implements the eight active organization webhook
  operations from `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `list_organization_webhook_endpoints/2` | `GET /organization/webhook_endpoints` |
  | `create_organization_webhook_endpoint/3` | `POST /organization/webhook_endpoints` |
  | `retrieve_organization_webhook_endpoint/3` | `GET /organization/webhook_endpoints/{webhook_endpoint_id}` |
  | `update_organization_webhook_endpoint/4` | `POST /organization/webhook_endpoints/{webhook_endpoint_id}` |
  | `delete_organization_webhook_endpoint/3` | `DELETE /organization/webhook_endpoints/{webhook_endpoint_id}` |
  | `rotate_organization_webhook_endpoint_secret/4` | `POST /organization/webhook_endpoints/{webhook_endpoint_id}/rotate_secret` |
  | `test_organization_webhook_endpoint/4` | `POST /organization/webhook_endpoints/{webhook_endpoint_id}/test` |
  | `list_organization_webhook_event_types/2` | `GET /organization/webhook_event_types` |

  These are the organization-wide webhook endpoints; the project-level
  webhook endpoints (`/project/webhook_endpoints`) live in
  `ExOpenAI.Webhooks`. The endpoints are flagged `admin key`: build
  the client with `ExOpenAI.admin_client/2` (see `ExOpenAI.Admin`).

  ## Usage

      admin = ExOpenAI.admin_client("sk-admin-...")

      {:ok, endpoints} =
        ExOpenAI.Admin.WebhookEndpoints.list_organization_webhook_endpoints(admin)

      {:ok, endpoint} =
        ExOpenAI.Admin.WebhookEndpoints.create_organization_webhook_endpoint(admin, %{
          "url" => "https://example.com/webhook",
          "events" => ["response.completed"]
        })

      {:ok, rotated} =
        ExOpenAI.Admin.WebhookEndpoints.rotate_organization_webhook_endpoint_secret(
          admin,
          endpoint["id"]
        )

      {:ok, event_types} =
        ExOpenAI.Admin.WebhookEndpoints.list_organization_webhook_event_types(admin)

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @webhook_endpoints_path "/organization/webhook_endpoints"
  @webhook_event_types_path "/organization/webhook_event_types"

  @doc """
  Lists the organization's webhook endpoints
  (`GET /organization/webhook_endpoints`).

  The API's query parameters pass through `opts`: `params: [limit: 20,
  after: "whce_..."]`. List values expand into repeated query keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, endpoints} =
        ExOpenAI.Admin.WebhookEndpoints.list_organization_webhook_endpoints(admin)
  """
  @spec list_organization_webhook_endpoints(client(), keyword()) :: response()
  def list_organization_webhook_endpoints(client, opts \\ []) do
    Client.get(client, @webhook_endpoints_path, request_opts(opts))
  end

  @doc """
  Creates an organization webhook endpoint
  (`POST /organization/webhook_endpoints`).

  `params` is passed through as the JSON body the API defines (for
  example `"url"` and `"events"`); the response describes the created
  endpoint, including its `"id"` and signing `"secret"`.

  ## Options

  Same per-request options as `list_organization_webhook_endpoints/2`.

  ## Examples

      {:ok, endpoint} =
        ExOpenAI.Admin.WebhookEndpoints.create_organization_webhook_endpoint(admin, %{
          "url" => "https://example.com/webhook",
          "events" => ["response.completed"]
        })
  """
  @spec create_organization_webhook_endpoint(client(), map(), keyword()) :: response()
  def create_organization_webhook_endpoint(client, params, opts \\ []) do
    Client.post(client, @webhook_endpoints_path, params, request_opts(opts))
  end

  @doc """
  Retrieves an organization webhook endpoint
  (`GET /organization/webhook_endpoints/{webhook_endpoint_id}`).

  ## Options

  Same per-request options as `list_organization_webhook_endpoints/2`.

  ## Examples

      {:ok, endpoint} =
        ExOpenAI.Admin.WebhookEndpoints.retrieve_organization_webhook_endpoint(
          admin,
          "whce_abc123"
        )
  """
  @spec retrieve_organization_webhook_endpoint(client(), String.t(), keyword()) :: response()
  def retrieve_organization_webhook_endpoint(client, webhook_endpoint_id, opts \\ [])
      when is_binary(webhook_endpoint_id) do
    Client.get(client, webhook_endpoint_path(webhook_endpoint_id), request_opts(opts))
  end

  @doc """
  Updates an organization webhook endpoint
  (`POST /organization/webhook_endpoints/{webhook_endpoint_id}`).

  `params` is passed through as the JSON body with the fields to change
  (for example `"url"` or `"events"`).

  ## Options

  Same per-request options as `list_organization_webhook_endpoints/2`.

  ## Examples

      {:ok, endpoint} =
        ExOpenAI.Admin.WebhookEndpoints.update_organization_webhook_endpoint(
          admin,
          "whce_abc123",
          %{"url" => "https://example.com/new-webhook"}
        )
  """
  @spec update_organization_webhook_endpoint(client(), String.t(), map(), keyword()) ::
          response()
  def update_organization_webhook_endpoint(client, webhook_endpoint_id, params, opts \\ [])
      when is_binary(webhook_endpoint_id) do
    Client.post(
      client,
      webhook_endpoint_path(webhook_endpoint_id),
      params,
      request_opts(opts)
    )
  end

  @doc """
  Deletes an organization webhook endpoint
  (`DELETE /organization/webhook_endpoints/{webhook_endpoint_id}`).

  ## Options

  Same per-request options as `list_organization_webhook_endpoints/2`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Admin.WebhookEndpoints.delete_organization_webhook_endpoint(
          admin,
          "whce_abc123"
        )
  """
  @spec delete_organization_webhook_endpoint(client(), String.t(), keyword()) :: response()
  def delete_organization_webhook_endpoint(client, webhook_endpoint_id, opts \\ [])
      when is_binary(webhook_endpoint_id) do
    Client.delete(client, webhook_endpoint_path(webhook_endpoint_id), request_opts(opts))
  end

  @doc """
  Rotates an organization webhook endpoint's signing secret
  (`POST /organization/webhook_endpoints/{webhook_endpoint_id}/rotate_secret`).

  The optional `params` are passed through as the JSON body (an empty
  body by default); the response describes the endpoint with the new
  secret.

  ## Options

  Same per-request options as `list_organization_webhook_endpoints/2`.

  ## Examples

      {:ok, endpoint} =
        ExOpenAI.Admin.WebhookEndpoints.rotate_organization_webhook_endpoint_secret(
          admin,
          "whce_abc123"
        )
  """
  @spec rotate_organization_webhook_endpoint_secret(client(), String.t(), map(), keyword()) ::
          response()
  def rotate_organization_webhook_endpoint_secret(
        client,
        webhook_endpoint_id,
        params \\ %{},
        opts \\ []
      )
      when is_binary(webhook_endpoint_id) do
    Client.post(
      client,
      webhook_endpoint_path(webhook_endpoint_id) <> "/rotate_secret",
      params,
      request_opts(opts)
    )
  end

  @doc """
  Tests an organization webhook endpoint
  (`POST /organization/webhook_endpoints/{webhook_endpoint_id}/test`).

  The optional `params` are passed through as the JSON body (an empty
  body by default); the response describes the delivery test.

  ## Options

  Same per-request options as `list_organization_webhook_endpoints/2`.

  ## Examples

      {:ok, result} =
        ExOpenAI.Admin.WebhookEndpoints.test_organization_webhook_endpoint(
          admin,
          "whce_abc123"
        )
  """
  @spec test_organization_webhook_endpoint(client(), String.t(), map(), keyword()) :: response()
  def test_organization_webhook_endpoint(client, webhook_endpoint_id, params \\ %{}, opts \\ [])
      when is_binary(webhook_endpoint_id) do
    Client.post(
      client,
      webhook_endpoint_path(webhook_endpoint_id) <> "/test",
      params,
      request_opts(opts)
    )
  end

  @doc """
  Lists the organization's webhook event types
  (`GET /organization/webhook_event_types`).

  ## Options

  Same per-request options as `list_organization_webhook_endpoints/2`.

  ## Examples

      {:ok, event_types} =
        ExOpenAI.Admin.WebhookEndpoints.list_organization_webhook_event_types(admin)
  """
  @spec list_organization_webhook_event_types(client(), keyword()) :: response()
  def list_organization_webhook_event_types(client, opts \\ []) do
    Client.get(client, @webhook_event_types_path, request_opts(opts))
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp webhook_endpoint_path(webhook_endpoint_id),
    do: @webhook_endpoints_path <> "/" <> webhook_endpoint_id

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

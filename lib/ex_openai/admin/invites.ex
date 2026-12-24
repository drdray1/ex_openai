defmodule ExOpenAI.Admin.Invites do
  @moduledoc """
  OpenAI organization invites (`/organization/invites`).

  This module implements the four active invite operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `list/2` | `GET /organization/invites` |
  | `create/3` | `POST /organization/invites` |
  | `retrieve/3` | `GET /organization/invites/{invite_id}` |
  | `delete/3` | `DELETE /organization/invites/{invite_id}` |

  The endpoints are flagged `admin key`: build the client with
  `ExOpenAI.admin_client/2` (see `ExOpenAI.Admin`).

  ## Usage

      admin = ExOpenAI.admin_client("sk-admin-...")

      {:ok, invites} = ExOpenAI.Admin.Invites.list(admin)

      {:ok, invite} = ExOpenAI.Admin.Invites.create(admin, %{"email" => "dev@example.com"})

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @invites_path "/organization/invites"

  @doc """
  Lists the organization's invites (`GET /organization/invites`).

  The API's query parameters pass through `opts`: `params: [limit: 20]`.
  List values expand into repeated query keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, invites} = ExOpenAI.Admin.Invites.list(admin)
  """
  @spec list(client(), keyword()) :: response()
  def list(client, opts \\ []) do
    Client.get(client, @invites_path, request_opts(opts))
  end

  @doc """
  Creates an invite (`POST /organization/invites`).

  `params` is passed through as the JSON body — the invite the API
  defines (for example `"email"` and `"role"`). The response describes
  the created invite, including its `"id"`.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, invite} =
        ExOpenAI.Admin.Invites.create(admin, %{"email" => "dev@example.com"})
  """
  @spec create(client(), map(), keyword()) :: response()
  def create(client, params, opts \\ []) do
    Client.post(client, @invites_path, params, request_opts(opts))
  end

  @doc """
  Retrieves an invite (`GET /organization/invites/{invite_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, invite} = ExOpenAI.Admin.Invites.retrieve(admin, "invite_abc123")
  """
  @spec retrieve(client(), String.t(), keyword()) :: response()
  def retrieve(client, invite_id, opts \\ []) when is_binary(invite_id) do
    Client.get(client, invite_path(invite_id), request_opts(opts))
  end

  @doc """
  Deletes an invite (`DELETE /organization/invites/{invite_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} = ExOpenAI.Admin.Invites.delete(admin, "invite_abc123")
      # => %{"id" => "invite_abc123", "object" => "invite.deleted", "deleted" => true}
  """
  @spec delete(client(), String.t(), keyword()) :: response()
  def delete(client, invite_id, opts \\ []) when is_binary(invite_id) do
    Client.delete(client, invite_path(invite_id), request_opts(opts))
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp invite_path(invite_id), do: @invites_path <> "/" <> invite_id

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

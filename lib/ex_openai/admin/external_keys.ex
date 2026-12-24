defmodule ExOpenAI.Admin.ExternalKeys do
  @moduledoc """
  OpenAI external key configurations
  (`/organization/external_keys`).

  This module implements the five active external-key operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `create/3` | `POST /organization/external_keys` |
  | `list/2` | `GET /organization/external_keys` |
  | `retrieve/3` | `GET /organization/external_keys/{external_key_id}` |
  | `delete/3` | `DELETE /organization/external_keys/{external_key_id}` |
  | `validate/3` | `POST /organization/external_keys/{external_key_id}/validate` |

  An *external key config* registers a key the organization's users can
  bring from an external identity provider; `validate/3` re-checks a
  registration against the provider. The endpoints are flagged `admin
  key`: build the client with `ExOpenAI.admin_client/2` (see
  `ExOpenAI.Admin`).

  ## Usage

      admin = ExOpenAI.admin_client("sk-admin-...")

      {:ok, config} = ExOpenAI.Admin.ExternalKeys.list(admin)

      {:ok, config} =
        ExOpenAI.Admin.ExternalKeys.create(admin, %{"provider" => "okta", "name" => "corp"})

      {:ok, result} =
        ExOpenAI.Admin.ExternalKeys.validate(admin, "extkey_abc123")

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @external_keys_path "/organization/external_keys"

  @doc """
  Adds an external key config for the organization
  (`POST /organization/external_keys`).

  `params` is passed through as the JSON body the API defines; the
  response describes the registered config.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, config} =
        ExOpenAI.Admin.ExternalKeys.create(admin, %{"provider" => "okta", "name" => "corp"})
  """
  @spec create(client(), map(), keyword()) :: response()
  def create(client, params, opts \\ []) do
    Client.post(client, @external_keys_path, params, request_opts(opts))
  end

  @doc """
  Lists the external key configs registered on the organization
  (`GET /organization/external_keys`).

  The API's query parameters pass through `opts`. List values expand into
  repeated query keys.

  ## Options

  Same per-request options as `create/3`.

  ## Examples

      {:ok, configs} = ExOpenAI.Admin.ExternalKeys.list(admin)
  """
  @spec list(client(), keyword()) :: response()
  def list(client, opts \\ []) do
    Client.get(client, @external_keys_path, request_opts(opts))
  end

  @doc """
  Retrieves an external key registration
  (`GET /organization/external_keys/{external_key_id}`).

  ## Options

  Same per-request options as `create/3`.

  ## Examples

      {:ok, config} = ExOpenAI.Admin.ExternalKeys.retrieve(admin, "extkey_abc123")
  """
  @spec retrieve(client(), String.t(), keyword()) :: response()
  def retrieve(client, external_key_id, opts \\ []) when is_binary(external_key_id) do
    Client.get(client, external_key_path(external_key_id), request_opts(opts))
  end

  @doc """
  Deletes an external key config for the organization
  (`DELETE /organization/external_keys/{external_key_id}`).

  ## Options

  Same per-request options as `create/3`.

  ## Examples

      {:ok, deleted} = ExOpenAI.Admin.ExternalKeys.delete(admin, "extkey_abc123")
  """
  @spec delete(client(), String.t(), keyword()) :: response()
  def delete(client, external_key_id, opts \\ []) when is_binary(external_key_id) do
    Client.delete(client, external_key_path(external_key_id), request_opts(opts))
  end

  @doc """
  Validates an external key config for the organization
  (`POST /organization/external_keys/{external_key_id}/validate`).

  A body-less `POST`; the response reports whether the registration is
  valid against the external provider.

  ## Options

  Same per-request options as `create/3`.

  ## Examples

      {:ok, result} = ExOpenAI.Admin.ExternalKeys.validate(admin, "extkey_abc123")
  """
  @spec validate(client(), String.t(), keyword()) :: response()
  def validate(client, external_key_id, opts \\ []) when is_binary(external_key_id) do
    post_no_body(client, external_key_path(external_key_id) <> "/validate", request_opts(opts))
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp external_key_path(external_key_id),
    do: @external_keys_path <> "/" <> external_key_id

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

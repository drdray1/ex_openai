defmodule ExOpenAI.Vaults do
  @moduledoc """
  OpenAI Vaults API (`/vaults`) operations: vault CRUD and the
  credentials stored inside them.

  This module implements the ten active `/vaults` operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `list/2` | `GET /vaults` |
  | `create/3` | `POST /vaults` |
  | `retrieve/3` | `GET /vaults/{vault_id}` |
  | `update/4` | `POST /vaults/{vault_id}` |
  | `delete/3` | `DELETE /vaults/{vault_id}` |
  | `list_credentials/3` | `GET /vaults/{vault_id}/credentials` |
  | `create_credential/4` | `POST /vaults/{vault_id}/credentials` |
  | `retrieve_credential/4` | `GET /vaults/{vault_id}/credentials/{credential_id}` |
  | `rotate_credential/5` | `POST /vaults/{vault_id}/credentials/{credential_id}` |
  | `delete_credential/4` | `DELETE /vaults/{vault_id}/credentials/{credential_id}` |

  A *vault* groups the credentials (API keys, OAuth bindings...) agents
  and automations may use. `rotate_credential/5` replaces a credential's
  secret in place with a new one.

  ## Usage

      client = ExOpenAI.new("sk-...")

      {:ok, vault} = ExOpenAI.Vaults.create(client, %{"name" => "prod integrations"})

      {:ok, %{"id" => vault_id}} = vault

      {:ok, credential} =
        ExOpenAI.Vaults.create_credential(client, vault_id, %{
          "name" => "github-token",
          "value" => "ghp_..."
        })

      # Rotate the credential's secret in place.
      {:ok, rotated} =
        ExOpenAI.Vaults.rotate_credential(client, vault_id, credential["id"], %{
          "value" => "ghp_new_..."
        })

      {:ok, credentials} = ExOpenAI.Vaults.list_credentials(client, vault_id)

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @vaults_path "/vaults"

  @doc """
  Lists vaults (`GET /vaults`).

  The API's query parameters pass through `opts`: `params: [limit: 20,
  order: "desc"]`. List values expand into repeated query keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, vaults} = ExOpenAI.Vaults.list(client, params: [limit: 20])
  """
  @spec list(client(), keyword()) :: response()
  def list(client, opts \\ []) do
    Client.get(client, @vaults_path, request_opts(opts))
  end

  @doc """
  Creates a vault (`POST /vaults`).

  `params` is passed through as the JSON body (the vault fields the API
  defines — for example `"name"`); the response describes the created
  vault, including its `"id"`.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, vault} = ExOpenAI.Vaults.create(client, %{"name" => "prod integrations"})
  """
  @spec create(client(), map(), keyword()) :: response()
  def create(client, params, opts \\ []) do
    Client.post(client, @vaults_path, params, request_opts(opts))
  end

  @doc """
  Retrieves a vault (`GET /vaults/{vault_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, vault} = ExOpenAI.Vaults.retrieve(client, "vault_abc123")
  """
  @spec retrieve(client(), String.t(), keyword()) :: response()
  def retrieve(client, vault_id, opts \\ []) when is_binary(vault_id) do
    Client.get(client, vault_path(vault_id), request_opts(opts))
  end

  @doc """
  Updates a vault (`POST /vaults/{vault_id}`).

  `params` is passed through as the JSON body with the fields to change.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, vault} = ExOpenAI.Vaults.update(client, "vault_abc123", %{"name" => "renamed"})
  """
  @spec update(client(), String.t(), map(), keyword()) :: response()
  def update(client, vault_id, params, opts \\ []) when is_binary(vault_id) do
    Client.post(client, vault_path(vault_id), params, request_opts(opts))
  end

  @doc """
  Deletes a vault (`DELETE /vaults/{vault_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} = ExOpenAI.Vaults.delete(client, "vault_abc123")
      # => %{"id" => "vault_abc123", "object" => "vault.deleted", "deleted" => true}
  """
  @spec delete(client(), String.t(), keyword()) :: response()
  def delete(client, vault_id, opts \\ []) when is_binary(vault_id) do
    Client.delete(client, vault_path(vault_id), request_opts(opts))
  end

  @doc """
  Lists a vault's credentials
  (`GET /vaults/{vault_id}/credentials`).

  Query parameters (`:limit`, `:order`, `:after`, `:before`) pass
  through `params:`; list values expand into repeated query keys.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, credentials} = ExOpenAI.Vaults.list_credentials(client, "vault_abc123")
  """
  @spec list_credentials(client(), String.t(), keyword()) :: response()
  def list_credentials(client, vault_id, opts \\ []) when is_binary(vault_id) do
    Client.get(client, credentials_path(vault_id), request_opts(opts))
  end

  @doc """
  Creates a vault credential
  (`POST /vaults/{vault_id}/credentials`).

  `params` is passed through as the JSON body — the credential the API
  defines (for example `"name"` and `"value"`). The response describes
  the stored credential.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, credential} =
        ExOpenAI.Vaults.create_credential(client, "vault_abc123", %{
          "name" => "github-token",
          "value" => "ghp_..."
        })
  """
  @spec create_credential(client(), String.t(), map(), keyword()) :: response()
  def create_credential(client, vault_id, params, opts \\ []) when is_binary(vault_id) do
    Client.post(client, credentials_path(vault_id), params, request_opts(opts))
  end

  @doc """
  Retrieves a vault credential
  (`GET /vaults/{vault_id}/credentials/{credential_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, credential} =
        ExOpenAI.Vaults.retrieve_credential(client, "vault_abc123", "vcred_abc123")
  """
  @spec retrieve_credential(client(), String.t(), String.t(), keyword()) :: response()
  def retrieve_credential(client, vault_id, credential_id, opts \\ [])
      when is_binary(vault_id) and is_binary(credential_id) do
    Client.get(client, credential_path(vault_id, credential_id), request_opts(opts))
  end

  @doc """
  Updates (rotates) a vault credential
  (`POST /vaults/{vault_id}/credentials/{credential_id}`).

  `params` is passed through as the JSON body with the new credential
  fields — rotating means sending the credential's replacement `"value"`
  (and optionally a new `"name"`); the response describes the updated
  credential.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, rotated} =
        ExOpenAI.Vaults.rotate_credential(client, "vault_abc123", "vcred_abc123", %{
          "value" => "ghp_new_..."
        })
  """
  @spec rotate_credential(client(), String.t(), String.t(), map(), keyword()) :: response()
  def rotate_credential(client, vault_id, credential_id, params, opts \\ [])
      when is_binary(vault_id) and is_binary(credential_id) do
    Client.post(client, credential_path(vault_id, credential_id), params, request_opts(opts))
  end

  @doc """
  Deletes a vault credential
  (`DELETE /vaults/{vault_id}/credentials/{credential_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Vaults.delete_credential(client, "vault_abc123", "vcred_abc123")
      # => %{"id" => "vcred_abc123", "object" => "vault.credential.deleted",
      #      "deleted" => true}
  """
  @spec delete_credential(client(), String.t(), String.t(), keyword()) :: response()
  def delete_credential(client, vault_id, credential_id, opts \\ [])
      when is_binary(vault_id) and is_binary(credential_id) do
    Client.delete(client, credential_path(vault_id, credential_id), request_opts(opts))
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp vault_path(vault_id), do: @vaults_path <> "/" <> vault_id

  defp credentials_path(vault_id), do: vault_path(vault_id) <> "/credentials"

  defp credential_path(vault_id, credential_id),
    do: credentials_path(vault_id) <> "/" <> credential_id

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

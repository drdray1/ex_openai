defmodule ExOpenAI.Admin.ExternalStorage do
  @moduledoc """
  OpenAI external storage configurations
  (`/organization/external_storage`).

  This module implements the five active external-storage operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `list/2` | `GET /organization/external_storage` |
  | `create/3` | `POST /organization/external_storage` |
  | `retrieve/3` | `GET /organization/external_storage/{external_storage_id}` |
  | `delete/3` | `DELETE /organization/external_storage/{external_storage_id}` |
  | `validate/3` | `POST /organization/external_storage/{external_storage_id}/validate` |

  An *external storage configuration* tells the API where to persist
  data outside the OpenAI-managed storage; `validate/3` checks a
  configuration's connectivity. The endpoints are flagged `admin key`:
  build the client with `ExOpenAI.admin_client/2` (see `ExOpenAI.Admin`).

  ## Usage

      admin = ExOpenAI.admin_client("sk-admin-...")

      {:ok, configs} = ExOpenAI.Admin.ExternalStorage.list(admin)

      {:ok, config} =
        ExOpenAI.Admin.ExternalStorage.create(admin, %{"type" => "s3", "bucket" => "openai-data"})

      {:ok, result} =
        ExOpenAI.Admin.ExternalStorage.validate(admin, "extstore_abc123")

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @external_storage_path "/organization/external_storage"

  @doc """
  Lists the external storage configurations
  (`GET /organization/external_storage`).

  The API's query parameters pass through `opts`. List values expand into
  repeated query keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, configs} = ExOpenAI.Admin.ExternalStorage.list(admin)
  """
  @spec list(client(), keyword()) :: response()
  def list(client, opts \\ []) do
    Client.get(client, @external_storage_path, request_opts(opts))
  end

  @doc """
  Creates an external storage configuration
  (`POST /organization/external_storage`).

  `params` is passed through as the JSON body the API defines; the
  response describes the created configuration.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, config} =
        ExOpenAI.Admin.ExternalStorage.create(admin, %{"type" => "s3", "bucket" => "openai-data"})
  """
  @spec create(client(), map(), keyword()) :: response()
  def create(client, params, opts \\ []) do
    Client.post(client, @external_storage_path, params, request_opts(opts))
  end

  @doc """
  Retrieves an external storage configuration
  (`GET /organization/external_storage/{external_storage_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, config} =
        ExOpenAI.Admin.ExternalStorage.retrieve(admin, "extstore_abc123")
  """
  @spec retrieve(client(), String.t(), keyword()) :: response()
  def retrieve(client, external_storage_id, opts \\ []) when is_binary(external_storage_id) do
    Client.get(client, external_storage_path(external_storage_id), request_opts(opts))
  end

  @doc """
  Deletes an external storage configuration
  (`DELETE /organization/external_storage/{external_storage_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Admin.ExternalStorage.delete(admin, "extstore_abc123")
  """
  @spec delete(client(), String.t(), keyword()) :: response()
  def delete(client, external_storage_id, opts \\ []) when is_binary(external_storage_id) do
    Client.delete(client, external_storage_path(external_storage_id), request_opts(opts))
  end

  @doc """
  Validates an external storage configuration
  (`POST /organization/external_storage/{external_storage_id}/validate`).

  A body-less `POST`; the response reports whether the configuration is
  reachable and correctly set up.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, result} = ExOpenAI.Admin.ExternalStorage.validate(admin, "extstore_abc123")
  """
  @spec validate(client(), String.t(), keyword()) :: response()
  def validate(client, external_storage_id, opts \\ []) when is_binary(external_storage_id) do
    post_no_body(
      client,
      external_storage_path(external_storage_id) <> "/validate",
      request_opts(opts)
    )
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp external_storage_path(external_storage_id),
    do: @external_storage_path <> "/" <> external_storage_id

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

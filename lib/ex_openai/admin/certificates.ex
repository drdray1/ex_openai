defmodule ExOpenAI.Admin.Certificates do
  @moduledoc """
  OpenAI certificate administration — the organization certificates
  (`/organization/certificates`) and the project certificates
  (`/organization/projects/{project_id}/certificates`).

  This module implements the ten active certificate operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `list/2` | `GET /organization/certificates` |
  | `upload/3` | `POST /organization/certificates` |
  | `activate/3` | `POST /organization/certificates/activate` |
  | `deactivate/3` | `POST /organization/certificates/deactivate` |
  | `retrieve/3` | `GET /organization/certificates/{certificate_id}` |
  | `update/4` | `POST /organization/certificates/{certificate_id}` |
  | `delete/3` | `DELETE /organization/certificates/{certificate_id}` |
  | `list_project_certificates/3` | `GET /organization/projects/{project_id}/certificates` |
  | `activate_project_certificates/4` | `POST /organization/projects/{project_id}/certificates/activate` |
  | `deactivate_project_certificates/4` | `POST /organization/projects/{project_id}/certificates/deactivate` |

  The endpoints are flagged `admin key`: build the client with
  `ExOpenAI.admin_client/2` (see `ExOpenAI.Admin`).

  ## Usage

      admin = ExOpenAI.admin_client("sk-admin-...")

      {:ok, certificates} = ExOpenAI.Admin.Certificates.list(admin)

      {:ok, certificate} =
        ExOpenAI.Admin.Certificates.upload(admin, %{"certificate" => pem, "key" => key_pem})

      {:ok, _} =
        ExOpenAI.Admin.Certificates.activate(admin, %{"certificate_ids" => ["cert_abc123"]})

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @certificates_path "/organization/certificates"
  @projects_path "/organization/projects"

  @doc """
  Lists the organization's certificates
  (`GET /organization/certificates`).

  The API's query parameters pass through `opts`. List values expand into
  repeated query keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, certificates} = ExOpenAI.Admin.Certificates.list(admin)
  """
  @spec list(client(), keyword()) :: response()
  def list(client, opts \\ []) do
    Client.get(client, @certificates_path, request_opts(opts))
  end

  @doc """
  Uploads a certificate (`POST /organization/certificates`).

  `params` is passed through as the JSON body the API defines (for
  example the certificate and matching key material). The response
  describes the uploaded certificate, including its `"id"`.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, certificate} =
        ExOpenAI.Admin.Certificates.upload(admin, %{"certificate" => pem})
  """
  @spec upload(client(), map(), keyword()) :: response()
  def upload(client, params, opts \\ []) do
    Client.post(client, @certificates_path, params, request_opts(opts))
  end

  @doc """
  Activates the organization's certificates
  (`POST /organization/certificates/activate`).

  `params` is passed through as the JSON body (for example
  `"certificate_ids"`); the response describes the activation.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, result} =
        ExOpenAI.Admin.Certificates.activate(admin, %{"certificate_ids" => ["cert_abc123"]})
  """
  @spec activate(client(), map(), keyword()) :: response()
  def activate(client, params, opts \\ []) do
    Client.post(client, @certificates_path <> "/activate", params, request_opts(opts))
  end

  @doc """
  Deactivates the organization's certificates
  (`POST /organization/certificates/deactivate`).

  `params` is passed through as the JSON body (for example
  `"certificate_ids"`); the response describes the deactivation.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, result} =
        ExOpenAI.Admin.Certificates.deactivate(admin, %{"certificate_ids" => ["cert_abc123"]})
  """
  @spec deactivate(client(), map(), keyword()) :: response()
  def deactivate(client, params, opts \\ []) do
    Client.post(client, @certificates_path <> "/deactivate", params, request_opts(opts))
  end

  @doc """
  Retrieves a certificate
  (`GET /organization/certificates/{certificate_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, certificate} = ExOpenAI.Admin.Certificates.retrieve(admin, "cert_abc123")
  """
  @spec retrieve(client(), String.t(), keyword()) :: response()
  def retrieve(client, certificate_id, opts \\ []) when is_binary(certificate_id) do
    Client.get(client, certificate_path(certificate_id), request_opts(opts))
  end

  @doc """
  Modifies a certificate
  (`POST /organization/certificates/{certificate_id}`).

  `params` is passed through as the JSON body with the fields to change.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, certificate} =
        ExOpenAI.Admin.Certificates.update(admin, "cert_abc123", %{"name" => "renamed"})
  """
  @spec update(client(), String.t(), map(), keyword()) :: response()
  def update(client, certificate_id, params, opts \\ []) when is_binary(certificate_id) do
    Client.post(client, certificate_path(certificate_id), params, request_opts(opts))
  end

  @doc """
  Deletes a certificate
  (`DELETE /organization/certificates/{certificate_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} = ExOpenAI.Admin.Certificates.delete(admin, "cert_abc123")
  """
  @spec delete(client(), String.t(), keyword()) :: response()
  def delete(client, certificate_id, opts \\ []) when is_binary(certificate_id) do
    Client.delete(client, certificate_path(certificate_id), request_opts(opts))
  end

  @doc """
  Lists a project's certificates
  (`GET /organization/projects/{project_id}/certificates`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, certificates} =
        ExOpenAI.Admin.Certificates.list_project_certificates(admin, "proj_abc123")
  """
  @spec list_project_certificates(client(), String.t(), keyword()) :: response()
  def list_project_certificates(client, project_id, opts \\ []) when is_binary(project_id) do
    Client.get(client, project_certificates_path(project_id), request_opts(opts))
  end

  @doc """
  Activates the project's certificates
  (`POST /organization/projects/{project_id}/certificates/activate`).

  `params` is passed through as the JSON body (for example
  `"certificate_ids"`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, result} =
        ExOpenAI.Admin.Certificates.activate_project_certificates(admin, "proj_abc123", %{
          "certificate_ids" => ["cert_abc123"]
        })
  """
  @spec activate_project_certificates(client(), String.t(), map(), keyword()) :: response()
  def activate_project_certificates(client, project_id, params, opts \\ [])
      when is_binary(project_id) do
    Client.post(
      client,
      project_certificates_path(project_id) <> "/activate",
      params,
      request_opts(opts)
    )
  end

  @doc """
  Deactivates the project's certificates
  (`POST /organization/projects/{project_id}/certificates/deactivate`).

  `params` is passed through as the JSON body (for example
  `"certificate_ids"`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, result} =
        ExOpenAI.Admin.Certificates.deactivate_project_certificates(admin, "proj_abc123", %{
          "certificate_ids" => ["cert_abc123"]
        })
  """
  @spec deactivate_project_certificates(client(), String.t(), map(), keyword()) :: response()
  def deactivate_project_certificates(client, project_id, params, opts \\ [])
      when is_binary(project_id) do
    Client.post(
      client,
      project_certificates_path(project_id) <> "/deactivate",
      params,
      request_opts(opts)
    )
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp certificate_path(certificate_id), do: @certificates_path <> "/" <> certificate_id

  defp project_certificates_path(project_id),
    do: @projects_path <> "/" <> project_id <> "/certificates"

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

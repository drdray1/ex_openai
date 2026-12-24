defmodule ExOpenAI.Agents.Environments do
  @moduledoc """
  OpenAI Agents API — environments and environment templates
  (`/agents/environments`).

  This module implements the ten active `/agents/environments` operations
  from `docs/openapi-surface.md` — five environment operations and five
  environment-template operations:

  | Function | Operation |
  |---|---|
  | `list/2` | `GET /agents/environments` |
  | `create/3` | `POST /agents/environments` (`Idempotency-Key` header) |
  | `retrieve/3` | `GET /agents/environments/{environment_id}` |
  | `list_files/3` | `GET /agents/environments/{environment_id}/files` |
  | `create_file/4` | `POST /agents/environments/{environment_id}/files` |
  | `list_templates/2` | `GET /agents/environments/templates` |
  | `create_template/3` | `POST /agents/environments/templates` |
  | `retrieve_template/3` | `GET /agents/environments/templates/{environment_template_id}` |
  | `update_template/4` | `POST /agents/environments/templates/{environment_template_id}` |
  | `delete_template/3` | `DELETE /agents/environments/templates/{environment_template_id}` |

  An environment is the sandbox an agent session executes in; files can
  be listed and written into it. A *template* is a reusable environment
  definition: `/agents/environments/templates` is a static path segment
  that must not be confused with `/agents/environments/{environment_id}`,
  and the template functions here hard-code it.

  `create/3` sends an `Idempotency-Key` header when the caller passes
  `idempotency_key:` (the API exposes it for exactly-once creation); no
  header is added otherwise, so retries of unrelated calls are unaffected.

  ## Usage

      {:ok, environment} =
        ExOpenAI.Agents.Environments.create(client, %{
          "name" => "research-sandbox"
        }, idempotency_key: "create-env-0001")

      {:ok, %{"id" => environment_id}} = environment

      {:ok, files} = ExOpenAI.Agents.Environments.list_files(client, environment_id)

      {:ok, written} =
        ExOpenAI.Agents.Environments.create_file(client, environment_id, %{
          "path" => "notes.txt",
          "content" => "hello"
        })

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @environments_path "/agents/environments"
  @templates_path "/agents/environments/templates"

  @doc """
  Lists agent environments (`GET /agents/environments`).

  The API's query parameters pass through `opts`: `params: [after:
  "env_...", limit: 20]`. List values expand into repeated query keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, environments} =
        ExOpenAI.Agents.Environments.list(client, params: [limit: 20])
  """
  @spec list(client(), keyword()) :: response()
  def list(client, opts \\ []) do
    Client.get(client, @environments_path, request_opts(opts))
  end

  @doc """
  Creates an agent environment (`POST /agents/environments`).

  `params` is passed through as the JSON body (the environment
  configuration the API defines).

  ## Options

    - `:idempotency_key` — value for the optional `Idempotency-Key`
      header; the header is only sent when this option is given
    - plus the shared request options (`:headers`, `:organization`,
      `:project`, `:params`, ...)

  ## Examples

      {:ok, environment} =
        ExOpenAI.Agents.Environments.create(client, %{
          "name" => "research-sandbox"
        }, idempotency_key: "create-env-0001")
  """
  @spec create(client(), map(), keyword()) :: response()
  def create(client, params, opts \\ []) do
    Client.post(client, @environments_path, params, create_opts(opts))
  end

  @doc """
  Retrieves an agent environment
  (`GET /agents/environments/{environment_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, environment} = ExOpenAI.Agents.Environments.retrieve(client, "env_abc123")
  """
  @spec retrieve(client(), String.t(), keyword()) :: response()
  def retrieve(client, environment_id, opts \\ []) when is_binary(environment_id) do
    Client.get(client, environment_path(environment_id), request_opts(opts))
  end

  @doc """
  Lists agent environment files
  (`GET /agents/environments/{environment_id}/files`).

  The API's query parameters pass through `opts`: `params: [after:
  "env_file_...", limit: 20]`. List values expand into repeated query
  keys.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, files} = ExOpenAI.Agents.Environments.list_files(client, "env_abc123")
  """
  @spec list_files(client(), String.t(), keyword()) :: response()
  def list_files(client, environment_id, opts \\ []) when is_binary(environment_id) do
    Client.get(client, files_path(environment_id), request_opts(opts))
  end

  @doc """
  Writes an agent environment file
  (`POST /agents/environments/{environment_id}/files`).

  `params` is passed through as the JSON body (the file to write — its
  path and contents).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, file} =
        ExOpenAI.Agents.Environments.create_file(client, "env_abc123", %{
          "path" => "notes.txt",
          "content" => "hello"
        })
  """
  @spec create_file(client(), String.t(), map(), keyword()) :: response()
  def create_file(client, environment_id, params, opts \\ []) when is_binary(environment_id) do
    Client.post(client, files_path(environment_id), params, request_opts(opts))
  end

  @doc """
  Lists agent environment templates (`GET /agents/environments/templates`).

  The static `templates` segment is part of this path, not an
  `{environment_id}`.

  The API's query parameters pass through `opts`: `params: [after:
  "env_tpl_...", limit: 20]`. List values expand into repeated query
  keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, templates} = ExOpenAI.Agents.Environments.list_templates(client)
  """
  @spec list_templates(client(), keyword()) :: response()
  def list_templates(client, opts \\ []) do
    Client.get(client, @templates_path, request_opts(opts))
  end

  @doc """
  Creates an agent environment template
  (`POST /agents/environments/templates`).

  `params` is passed through as the JSON body (the environment
  definition the template captures).

  ## Options

  Same per-request options as `list_templates/2`.

  ## Examples

      {:ok, template} =
        ExOpenAI.Agents.Environments.create_template(client, %{
          "name" => "python-sandbox",
          "runtime" => %{"image" => "python:3.12"}
        })
  """
  @spec create_template(client(), map(), keyword()) :: response()
  def create_template(client, params, opts \\ []) do
    Client.post(client, @templates_path, params, request_opts(opts))
  end

  @doc """
  Retrieves an agent environment template
  (`GET /agents/environments/templates/{environment_template_id}`).

  ## Options

  Same per-request options as `list_templates/2`.

  ## Examples

      {:ok, template} =
        ExOpenAI.Agents.Environments.retrieve_template(client, "env_tpl_abc123")
  """
  @spec retrieve_template(client(), String.t(), keyword()) :: response()
  def retrieve_template(client, environment_template_id, opts \\ [])
      when is_binary(environment_template_id) do
    Client.get(client, template_path(environment_template_id), request_opts(opts))
  end

  @doc """
  Updates an agent environment template
  (`POST /agents/environments/templates/{environment_template_id}`).

  `params` is passed through as the JSON body with the fields to change.

  ## Options

  Same per-request options as `list_templates/2`.

  ## Examples

      {:ok, template} =
        ExOpenAI.Agents.Environments.update_template(client, "env_tpl_abc123", %{
          "name" => "python-sandbox-2"
        })
  """
  @spec update_template(client(), String.t(), map(), keyword()) :: response()
  def update_template(client, environment_template_id, params, opts \\ [])
      when is_binary(environment_template_id) do
    Client.post(client, template_path(environment_template_id), params, request_opts(opts))
  end

  @doc """
  Deletes an agent environment template
  (`DELETE /agents/environments/templates/{environment_template_id}`).

  ## Options

  Same per-request options as `list_templates/2`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Agents.Environments.delete_template(client, "env_tpl_abc123")
  """
  @spec delete_template(client(), String.t(), keyword()) :: response()
  def delete_template(client, environment_template_id, opts \\ [])
      when is_binary(environment_template_id) do
    Client.delete(client, template_path(environment_template_id), request_opts(opts))
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp environment_path(environment_id), do: @environments_path <> "/" <> environment_id

  defp files_path(environment_id), do: environment_path(environment_id) <> "/files"

  defp template_path(environment_template_id),
    do: @templates_path <> "/" <> environment_template_id

  # create/3 options: the shared request options plus the optional
  # Idempotency-Key, which is only added when the caller provides one.
  defp create_opts(opts) do
    opts
    |> request_opts()
    |> put_idempotency_key(Keyword.get(opts, :idempotency_key))
  end

  # The API exposes Idempotency-Key on POST /agents/environments (and on
  # POST /agents/sessions/{session_id}/events, see ExOpenAI.Agents.Sessions);
  # it is only sent when the caller provides it.
  defp put_idempotency_key(req_opts, nil), do: req_opts

  defp put_idempotency_key(req_opts, key) do
    Keyword.update(
      req_opts,
      :headers,
      [{"idempotency-key", key}],
      &[{"idempotency-key", key} | &1]
    )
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
  # rejects raw lists (same handling as ExOpenAI.Batches).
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

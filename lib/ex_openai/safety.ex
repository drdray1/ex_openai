defmodule ExOpenAI.Safety do
  @moduledoc """
  OpenAI Safety API — the active `/safety`, `/decisions`, and
  `/content_provenance_checks` operations from
  `docs/openapi-surface.md`.

  | Function | Operation |
  |---|---|
  | `get_safety_case/3` | `GET /safety/cases/{id}` |
  | `get_project_safety_alert/3` | `GET /safety/alerts/{id}` |
  | `create_decision/3` | `POST /decisions` |
  | `create_content_provenance_check/3` | `POST /content_provenance_checks` |

  Unlike the `/organization` and `/projects` administration endpoints
  (see `ExOpenAI.Admin`), none of these four operations is flagged
  `admin key`: a regular client works for all of them.

  `POST /content_provenance_checks` accepts `multipart/form-data`: pass
  a `:file` option (a path or a `{filename, contents}` tuple) to upload,
  optionally together with JSON-encoded `params` form fields, exactly
  like `ExOpenAI.Containers.create_file/4`. Without `:file`, `params` is
  sent as a JSON body.

  ## Usage

      client = ExOpenAI.new("sk-...")

      {:ok, safety_case} = ExOpenAI.Safety.get_safety_case(client, "case_abc123")

      {:ok, alert} = ExOpenAI.Safety.get_project_safety_alert(client, "alert_abc123")

      {:ok, decision} =
        ExOpenAI.Safety.create_decision(client, %{"decision_id" => "dec_abc123"})

      {:ok, check} =
        ExOpenAI.Safety.create_content_provenance_check(client, %{"note" => "reviewed"},
          file: {"evidence.png", png_bytes}
        )

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.{Client, Multipart}

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @safety_cases_path "/safety/cases"
  @safety_alerts_path "/safety/alerts"
  @decisions_path "/decisions"
  @content_provenance_checks_path "/content_provenance_checks"

  @doc """
  Gets a safety case (`GET /safety/cases/{id}`).

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, safety_case} = ExOpenAI.Safety.get_safety_case(client, "case_abc123")
  """
  @spec get_safety_case(client(), String.t(), keyword()) :: response()
  def get_safety_case(client, case_id, opts \\ []) when is_binary(case_id) do
    Client.get(client, safety_case_path(case_id), request_opts(opts))
  end

  @doc """
  Gets a project safety alert (`GET /safety/alerts/{id}`).

  ## Options

  Same per-request options as `get_safety_case/3`.

  ## Examples

      {:ok, alert} = ExOpenAI.Safety.get_project_safety_alert(client, "alert_abc123")
  """
  @spec get_project_safety_alert(client(), String.t(), keyword()) :: response()
  def get_project_safety_alert(client, alert_id, opts \\ []) when is_binary(alert_id) do
    Client.get(client, safety_alert_path(alert_id), request_opts(opts))
  end

  @doc """
  Creates a decision (`POST /decisions`).

  `params` is passed through as the JSON body exactly as the API defines
  it; the response describes the created decision.

  ## Options

  Same per-request options as `get_safety_case/3`.

  ## Examples

      {:ok, decision} =
        ExOpenAI.Safety.create_decision(client, %{"decision_id" => "dec_abc123"})
  """
  @spec create_decision(client(), map(), keyword()) :: response()
  def create_decision(client, params, opts \\ []) do
    Client.post(client, @decisions_path, params, request_opts(opts))
  end

  @doc """
  Creates a content provenance check
  (`POST /content_provenance_checks`).

  The endpoint accepts `multipart/form-data`. With the `:file` option (a
  path or a `{filename, contents}` tuple, like
  `ExOpenAI.Containers.create_file/4`) the `params` map is sent as
  JSON-encoded form fields plus the file part; without it, `params` is
  sent as a plain JSON body.

  ## Options

    - `:headers` — extra request headers
    - `:file` — upload source: a path or a `{filename, contents}` tuple
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, check} =
        ExOpenAI.Safety.create_content_provenance_check(client, %{"note" => "reviewed"},
          file: {"evidence.png", png_bytes}
        )
  """
  @spec create_content_provenance_check(client(), map(), keyword()) :: response()
  def create_content_provenance_check(client, params \\ %{}, opts \\ []) do
    req_opts = request_opts(opts)

    case Keyword.fetch(opts, :file) do
      {:ok, source} ->
        parts = field_parts(params) ++ [upload_part("file", source)]
        Client.post_multipart(client, @content_provenance_checks_path, parts, req_opts)

      :error ->
        Client.post(client, @content_provenance_checks_path, params, req_opts)
    end
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp safety_case_path(case_id), do: @safety_cases_path <> "/" <> case_id

  defp safety_alert_path(alert_id), do: @safety_alerts_path <> "/" <> alert_id

  defp field_parts(params) do
    Enum.flat_map(params, fn
      {_key, nil} -> []
      {key, value} -> [Multipart.field(key, value)]
    end)
  end

  defp upload_part(name, path) when is_binary(path), do: Multipart.file(name, path)

  defp upload_part(name, {filename, contents}) when is_binary(filename) and is_binary(contents),
    do: Multipart.file(name, {filename, contents})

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

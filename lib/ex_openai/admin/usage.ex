defmodule ExOpenAI.Admin.Usage do
  @moduledoc """
  OpenAI usage and cost reporting (`/organization/usage/*`,
  `/organization/costs`).

  This module implements the twelve active reporting operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `get_costs/2` | `GET /organization/costs` |
  | `audio_speeches/2` | `GET /organization/usage/audio_speeches` |
  | `audio_transcriptions/2` | `GET /organization/usage/audio_transcriptions` |
  | `code_interpreter_sessions/2` | `GET /organization/usage/code_interpreter_sessions` |
  | `completions/2` | `GET /organization/usage/completions` |
  | `embeddings/2` | `GET /organization/usage/embeddings` |
  | `file_search_calls/2` | `GET /organization/usage/file_search_calls` |
  | `images/2` | `GET /organization/usage/images` |
  | `moderations/2` | `GET /organization/usage/moderations` |
  | `vector_stores/2` | `GET /organization/usage/vector_stores` |
  | `web_search_calls/2` | `GET /organization/usage/web_search_calls` |
  | `decisions/2` | `GET /organization/usage/decisions` |

  The endpoints are flagged `admin key`: build the client with
  `ExOpenAI.admin_client/2` (see `ExOpenAI.Admin`).

  Usage endpoints accept `start_time` (and, optionally, grouping/bucketing
  and pagination query parameters); everything passes through `params:`:

      {:ok, usage} =
        ExOpenAI.Admin.Usage.completions(admin,
          params: [start_time: 1_700_000_000, bucket_width: "1d", page: "page_c_123"]
        )

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @costs_path "/organization/costs"
  @usage_path "/organization/usage"

  @doc """
  Gets the organization's costs (`GET /organization/costs`).

  Query parameters (`start_time`, `project_ids`, ...) pass through
  `params:`.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, costs} = ExOpenAI.Admin.Usage.get_costs(admin, params: [start_time: 0])
  """
  @spec get_costs(client(), keyword()) :: response()
  def get_costs(client, opts \\ []) do
    Client.get(client, @costs_path, request_opts(opts))
  end

  @doc """
  Lists audio speech usage (`GET /organization/usage/audio_speeches`).

  Pass `start_time` and the optional grouping/bucketing and pagination
  (`page` cursor) query parameters through `params:`.

  ## Options

  Same per-request options as `get_costs/2`.

  ## Examples

      {:ok, usage} = ExOpenAI.Admin.Usage.audio_speeches(admin, params: [start_time: 0])
  """
  @spec audio_speeches(client(), keyword()) :: response()
  def audio_speeches(client, opts \\ []) do
    Client.get(client, usage_path("audio_speeches"), request_opts(opts))
  end

  @doc """
  Lists audio transcription usage
  (`GET /organization/usage/audio_transcriptions`).

  Pass `start_time` and the optional grouping/bucketing and pagination
  (`page` cursor) query parameters through `params:`.

  ## Options

  Same per-request options as `get_costs/2`.

  ## Examples

      {:ok, usage} = ExOpenAI.Admin.Usage.audio_transcriptions(admin, params: [start_time: 0])
  """
  @spec audio_transcriptions(client(), keyword()) :: response()
  def audio_transcriptions(client, opts \\ []) do
    Client.get(client, usage_path("audio_transcriptions"), request_opts(opts))
  end

  @doc """
  Lists code interpreter session usage
  (`GET /organization/usage/code_interpreter_sessions`).

  Pass `start_time` and the optional grouping/bucketing and pagination
  (`page` cursor) query parameters through `params:`.

  ## Options

  Same per-request options as `get_costs/2`.

  ## Examples

      {:ok, usage} =
        ExOpenAI.Admin.Usage.code_interpreter_sessions(admin, params: [start_time: 0])
  """
  @spec code_interpreter_sessions(client(), keyword()) :: response()
  def code_interpreter_sessions(client, opts \\ []) do
    Client.get(client, usage_path("code_interpreter_sessions"), request_opts(opts))
  end

  @doc """
  Lists completion usage (`GET /organization/usage/completions`).

  Pass `start_time` and the optional grouping/bucketing and pagination
  (`page` cursor) query parameters through `params:`.

  ## Options

  Same per-request options as `get_costs/2`.

  ## Examples

      {:ok, usage} =
        ExOpenAI.Admin.Usage.completions(admin, params: [start_time: 0, bucket_width: "1d"])
  """
  @spec completions(client(), keyword()) :: response()
  def completions(client, opts \\ []) do
    Client.get(client, usage_path("completions"), request_opts(opts))
  end

  @doc """
  Lists embedding usage (`GET /organization/usage/embeddings`).

  Pass `start_time` and the optional grouping/bucketing and pagination
  (`page` cursor) query parameters through `params:`.

  ## Options

  Same per-request options as `get_costs/2`.

  ## Examples

      {:ok, usage} = ExOpenAI.Admin.Usage.embeddings(admin, params: [start_time: 0])
  """
  @spec embeddings(client(), keyword()) :: response()
  def embeddings(client, opts \\ []) do
    Client.get(client, usage_path("embeddings"), request_opts(opts))
  end

  @doc """
  Lists file search call usage (`GET /organization/usage/file_search_calls`).

  Pass `start_time` and the optional grouping/bucketing and pagination
  (`page` cursor) query parameters through `params:`.

  ## Options

  Same per-request options as `get_costs/2`.

  ## Examples

      {:ok, usage} = ExOpenAI.Admin.Usage.file_search_calls(admin, params: [start_time: 0])
  """
  @spec file_search_calls(client(), keyword()) :: response()
  def file_search_calls(client, opts \\ []) do
    Client.get(client, usage_path("file_search_calls"), request_opts(opts))
  end

  @doc """
  Lists image usage (`GET /organization/usage/images`).

  Pass `start_time` and the optional grouping/bucketing and pagination
  (`page` cursor) query parameters through `params:`.

  ## Options

  Same per-request options as `get_costs/2`.

  ## Examples

      {:ok, usage} = ExOpenAI.Admin.Usage.images(admin, params: [start_time: 0])
  """
  @spec images(client(), keyword()) :: response()
  def images(client, opts \\ []) do
    Client.get(client, usage_path("images"), request_opts(opts))
  end

  @doc """
  Lists moderation usage (`GET /organization/usage/moderations`).

  Pass `start_time` and the optional grouping/bucketing and pagination
  (`page` cursor) query parameters through `params:`.

  ## Options

  Same per-request options as `get_costs/2`.

  ## Examples

      {:ok, usage} = ExOpenAI.Admin.Usage.moderations(admin, params: [start_time: 0])
  """
  @spec moderations(client(), keyword()) :: response()
  def moderations(client, opts \\ []) do
    Client.get(client, usage_path("moderations"), request_opts(opts))
  end

  @doc """
  Lists vector store usage (`GET /organization/usage/vector_stores`).

  Pass `start_time` and the optional grouping/bucketing and pagination
  (`page` cursor) query parameters through `params:`.

  ## Options

  Same per-request options as `get_costs/2`.

  ## Examples

      {:ok, usage} = ExOpenAI.Admin.Usage.vector_stores(admin, params: [start_time: 0])
  """
  @spec vector_stores(client(), keyword()) :: response()
  def vector_stores(client, opts \\ []) do
    Client.get(client, usage_path("vector_stores"), request_opts(opts))
  end

  @doc """
  Lists web search call usage (`GET /organization/usage/web_search_calls`).

  Pass `start_time` and the optional grouping/bucketing and pagination
  (`page` cursor) query parameters through `params:`.

  ## Options

  Same per-request options as `get_costs/2`.

  ## Examples

      {:ok, usage} = ExOpenAI.Admin.Usage.web_search_calls(admin, params: [start_time: 0])
  """
  @spec web_search_calls(client(), keyword()) :: response()
  def web_search_calls(client, opts \\ []) do
    Client.get(client, usage_path("web_search_calls"), request_opts(opts))
  end

  @doc """
  Lists decision usage (`GET /organization/usage/decisions`).

  Pass `start_time` and the optional grouping/bucketing and pagination
  (`page` cursor) query parameters through `params:`.

  ## Options

  Same per-request options as `get_costs/2`.

  ## Examples

      {:ok, usage} = ExOpenAI.Admin.Usage.decisions(admin, params: [start_time: 0])
  """
  @spec decisions(client(), keyword()) :: response()
  def decisions(client, opts \\ []) do
    Client.get(client, usage_path("decisions"), request_opts(opts))
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp usage_path(segment), do: @usage_path <> "/" <> segment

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

defmodule ExOpenAI.Agents.Automations do
  @moduledoc """
  OpenAI Agents API — automations (`/agents/automations`).

  This module implements the ten active `/agents/automations` operations
  from `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `create/3` | `POST /agents/automations` |
  | `list/2` | `GET /agents/automations` |
  | `get/3` | `GET /agents/automations/{automation_id}` |
  | `update/4` | `POST /agents/automations/{automation_id}` |
  | `delete/3` | `DELETE /agents/automations/{automation_id}` |
  | `pause/3` | `POST /agents/automations/{automation_id}/pause` |
  | `resume/3` | `POST /agents/automations/{automation_id}/resume` |
  | `create_invocation/3` | `POST /agents/automations/{automation_id}/invocations` |
  | `list_invocations/3` | `GET /agents/automations/{automation_id}/invocations` |
  | `get_invocation/4` | `GET /agents/automations/{automation_id}/invocations/{invocation_id}` |

  An automation runs an agent on a schedule or in response to events.
  `pause/3` and `resume/3` toggle it; an *invocation* is one run of the
  automation — `create_invocation/3` triggers one now (the endpoint takes
  no request body), and `list_invocations/3` / `get_invocation/4` read
  past and current runs.

  ## Usage

      {:ok, automation} =
        ExOpenAI.Agents.Automations.create(client, %{
          "agent" => "agent_abc123",
          "schedule" => %{"cron" => "0 9 * * *"},
          "input" => %{"prompt" => "Summarize overnight tickets."}
        })

      {:ok, %{"id" => automation_id}} = automation

      {:ok, paused} = ExOpenAI.Agents.Automations.pause(client, automation_id)
      {:ok, resumed} = ExOpenAI.Agents.Automations.resume(client, automation_id)

      {:ok, invocation} =
        ExOpenAI.Agents.Automations.create_invocation(client, automation_id)

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @automations_path "/agents/automations"

  @doc """
  Creates an automation (`POST /agents/automations`).

  `params` is passed through as the JSON body (the automation
  configuration the API defines — the agent to run, its trigger
  ("schedule", event), and input).

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, automation} =
        ExOpenAI.Agents.Automations.create(client, %{"agent" => "agent_abc123"})
  """
  @spec create(client(), map(), keyword()) :: response()
  def create(client, params, opts \\ []) do
    Client.post(client, @automations_path, params, request_opts(opts))
  end

  @doc """
  Lists automations (`GET /agents/automations`).

  The API's query parameters pass through `opts`: `params: [after:
  "automation_...", limit: 20]`. List values expand into repeated query
  keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, automations} =
        ExOpenAI.Agents.Automations.list(client, params: [limit: 20])
  """
  @spec list(client(), keyword()) :: response()
  def list(client, opts \\ []) do
    Client.get(client, @automations_path, request_opts(opts))
  end

  @doc """
  Gets an automation (`GET /agents/automations/{automation_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, automation} =
        ExOpenAI.Agents.Automations.get(client, "automation_abc123")
  """
  @spec get(client(), String.t(), keyword()) :: response()
  def get(client, automation_id, opts \\ []) when is_binary(automation_id) do
    Client.get(client, automation_path(automation_id), request_opts(opts))
  end

  @doc """
  Updates an automation (`POST /agents/automations/{automation_id}`).

  `params` is passed through as the JSON body with the fields to change.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, automation} =
        ExOpenAI.Agents.Automations.update(client, "automation_abc123", %{"paused" => true})
  """
  @spec update(client(), String.t(), map(), keyword()) :: response()
  def update(client, automation_id, params, opts \\ []) when is_binary(automation_id) do
    Client.post(client, automation_path(automation_id), params, request_opts(opts))
  end

  @doc """
  Deletes an automation (`DELETE /agents/automations/{automation_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} =
        ExOpenAI.Agents.Automations.delete(client, "automation_abc123")
  """
  @spec delete(client(), String.t(), keyword()) :: response()
  def delete(client, automation_id, opts \\ []) when is_binary(automation_id) do
    Client.delete(client, automation_path(automation_id), request_opts(opts))
  end

  @doc """
  Pauses an automation (`POST /agents/automations/{automation_id}/pause`).

  The endpoint takes no request body. Pausing an automation that is already
  paused is a 400 from the API, returned as `{:error, %ExOpenAI.Error{}}`.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, paused} = ExOpenAI.Agents.Automations.pause(client, "automation_abc123")
  """
  @spec pause(client(), String.t(), keyword()) :: response()
  def pause(client, automation_id, opts \\ []) when is_binary(automation_id) do
    post_no_body(client, automation_path(automation_id) <> "/pause", request_opts(opts))
  end

  @doc """
  Resumes an automation (`POST /agents/automations/{automation_id}/resume`).

  The endpoint takes no request body. Resuming an automation that is not
  paused is a 400 from the API, returned as `{:error, %ExOpenAI.Error{}}`.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, resumed} = ExOpenAI.Agents.Automations.resume(client, "automation_abc123")
  """
  @spec resume(client(), String.t(), keyword()) :: response()
  def resume(client, automation_id, opts \\ []) when is_binary(automation_id) do
    post_no_body(client, automation_path(automation_id) <> "/resume", request_opts(opts))
  end

  @doc """
  Invokes an automation (`POST /agents/automations/{automation_id}/invocations`).

  Triggers one run of the automation now; the endpoint takes no request
  body. Returns the invocation object — `{"id" => "invocation_...",
  "status" => "queued", ...}` — which runs asynchronously: poll it with
  `get_invocation/4`.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, invocation} =
        ExOpenAI.Agents.Automations.create_invocation(client, "automation_abc123")
  """
  @spec create_invocation(client(), String.t(), keyword()) :: response()
  def create_invocation(client, automation_id, opts \\ []) when is_binary(automation_id) do
    post_no_body(client, invocations_path(automation_id), request_opts(opts))
  end

  @doc """
  Lists automation invocations
  (`GET /agents/automations/{automation_id}/invocations`).

  The API's query parameters pass through `opts`: `params: [after:
  "invocation_...", limit: 20]`. List values expand into repeated query
  keys.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, invocations} =
        ExOpenAI.Agents.Automations.list_invocations(client, "automation_abc123")
  """
  @spec list_invocations(client(), String.t(), keyword()) :: response()
  def list_invocations(client, automation_id, opts \\ []) when is_binary(automation_id) do
    Client.get(client, invocations_path(automation_id), request_opts(opts))
  end

  @doc """
  Gets an automation invocation
  (`GET /agents/automations/{automation_id}/invocations/{invocation_id}`).

  An invocation that is still running comes back with `"status" =>
  "in_progress"`; finish with `"succeeded"` / `"failed"` / `"cancelled"`.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, invocation} =
        ExOpenAI.Agents.Automations.get_invocation(
          client,
          "automation_abc123",
          "invocation_abc123"
        )
  """
  @spec get_invocation(client(), String.t(), String.t(), keyword()) :: response()
  def get_invocation(client, automation_id, invocation_id, opts \\ [])
      when is_binary(automation_id) and is_binary(invocation_id) do
    Client.get(
      client,
      invocation_path(automation_id, invocation_id),
      request_opts(opts)
    )
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp automation_path(automation_id), do: @automations_path <> "/" <> automation_id

  defp invocations_path(automation_id), do: automation_path(automation_id) <> "/invocations"

  defp invocation_path(automation_id, invocation_id),
    do: invocations_path(automation_id) <> "/" <> invocation_id

  # Body-less POST (pause, resume, create_invocation); same shape as
  # ExOpenAI.Batches.cancel/3.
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

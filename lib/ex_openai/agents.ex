defmodule ExOpenAI.Agents do
  @moduledoc """
  OpenAI Agents API (`/agents`) — the agent CRUD surface.

  This module implements the five top-level `/agents` operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `list/2` | `GET /agents` |
  | `create/3` | `POST /agents` |
  | `retrieve/3` | `GET /agents/{agent_id}` |
  | `update/4` | `POST /agents/{agent_id}` |
  | `delete/3` | `DELETE /agents/{agent_id}` |

  The remaining 59 active `/agents` operations live in sub-modules:

  | Module | Surface | Operations |
  |---|---|---|
  | `ExOpenAI.Agents.Automations` | `/agents/automations` | 10 |
  | `ExOpenAI.Agents.Environments` | `/agents/environments` (+ templates) | 10 |
  | `ExOpenAI.Agents.HistoryStores` | `/agents/history_stores` | 6 |
  | `ExOpenAI.Agents.MemoryStores` | `/agents/memory_stores` | 9 |
  | `ExOpenAI.Agents.Sessions` | `/agents/sessions` (runs, turns, artifacts, subagents, …) | 24 |

  An *agent* is a reusable configuration: model, instructions, tools,
  prompts. *Sessions* run an agent, *automations* trigger agents on a
  schedule or event, *environments* execute them, and *history stores* and
  *memory stores* persist what they produce.

  ## Usage

      client = ExOpenAI.new("sk-...")

      {:ok, agent} =
        ExOpenAI.Agents.create(client, %{
          "name" => "Support triage",
          "model" => "gpt-6-luna",
          "instructions" => "Triage incoming support tickets."
        })

      {:ok, %{"id" => agent_id}} = agent

      {:ok, sessions} = ExOpenAI.Agents.Sessions.list(client, agent_id: agent_id)

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @agents_path "/agents"

  @doc """
  Lists agents (`GET /agents`).

  The API's query parameters pass through `opts`: `params: [after:
  "agent_...", limit: 20]`. List values expand into repeated query keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, agents} = ExOpenAI.Agents.list(client, params: [limit: 20])
  """
  @spec list(client(), keyword()) :: response()
  def list(client, opts \\ []) do
    Client.get(client, @agents_path, request_opts(opts))
  end

  @doc """
  Creates an agent (`POST /agents`).

  `params` is passed through as the JSON body (the agent configuration
  the API defines — "name", "model", "instructions", "tools", ...); the
  response describes the created agent, including its `"id"`.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, agent} =
        ExOpenAI.Agents.create(client, %{"name" => "support triage"})
  """
  @spec create(client(), map(), keyword()) :: response()
  def create(client, params, opts \\ []) do
    Client.post(client, @agents_path, params, request_opts(opts))
  end

  @doc """
  Retrieves an agent (`GET /agents/{agent_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, agent} = ExOpenAI.Agents.retrieve(client, "agent_abc123")
  """
  @spec retrieve(client(), String.t(), keyword()) :: response()
  def retrieve(client, agent_id, opts \\ []) when is_binary(agent_id) do
    Client.get(client, agent_path(agent_id), request_opts(opts))
  end

  @doc """
  Updates an agent (`POST /agents/{agent_id}`).

  `params` is passed through as the JSON body with the fields to change.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, agent} =
        ExOpenAI.Agents.update(client, "agent_abc123", %{"instructions" => "Be terse."})
  """
  @spec update(client(), String.t(), map(), keyword()) :: response()
  def update(client, agent_id, params, opts \\ []) when is_binary(agent_id) do
    Client.post(client, agent_path(agent_id), params, request_opts(opts))
  end

  @doc """
  Deletes an agent (`DELETE /agents/{agent_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} = ExOpenAI.Agents.delete(client, "agent_abc123")
      # => %{"id" => "agent_abc123", "object" => "agent.deleted", "deleted" => true}
  """
  @spec delete(client(), String.t(), keyword()) :: response()
  def delete(client, agent_id, opts \\ []) when is_binary(agent_id) do
    Client.delete(client, agent_path(agent_id), request_opts(opts))
  end

  # ---------------------------------------------------------------------------
  # Internals.

  defp agent_path(agent_id), do: @agents_path <> "/" <> agent_id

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

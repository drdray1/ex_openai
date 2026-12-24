defmodule ExOpenAI.AgentsTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.{Agents, Error, Fixtures}

  @stub_name :agents_test_stub

  doctest Agents

  @agent_id "agent_test_123"

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp client(opts \\ []), do: Fixtures.test_client(@stub_name, opts)

  defp assert_stubbed_request(method, path) do
    assert_received {:stubbed_request, conn}
    assert conn.method == method
    # The client's base URL carries the /v1 prefix.
    assert String.ends_with?(conn.request_path, path)
    conn
  end

  defp read_json_body(conn) do
    {:ok, body, _conn} = Plug.Conn.read_body(conn)
    Jason.decode!(body)
  end

  defp read_body(conn) do
    {:ok, body, _conn} = Plug.Conn.read_body(conn)
    body
  end

  defp stub_json(status, term) do
    Req.Test.stub(@stub_name, fn conn ->
      send(self(), {:stubbed_request, conn})

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.send_resp(status, Jason.encode!(term))
    end)
  end

  # ---------------------------------------------------------------------------
  # list/2 — GET /agents
  # ---------------------------------------------------------------------------

  describe "list/2 (GET /agents)" do
    test "lists agents" do
      stub_json(200, Fixtures.sample_agents_list())

      assert {:ok, result} = Agents.list(client())
      assert result["object"] == "list"
      assert [%{"id" => @agent_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/agents")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert conn.query_string == ""
    end

    test "forwards after and limit pagination params" do
      stub_json(200, Fixtures.sample_agents_page())

      assert {:ok, result} = Agents.list(client(), params: [after: "agent_before", limit: 20])

      assert [%{"id" => "agent_test_456"}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/agents")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert conn.query_string =~ "after=agent_before"
      assert conn.query_string =~ "limit=20"
    end

    test "expands list-valued params into repeated query keys" do
      stub_json(200, Fixtures.sample_agents_list())

      assert {:ok, _result} = Agents.list(client(), params: [after: ["agent_a", "agent_b"]])

      conn = assert_stubbed_request("GET", "/v1/agents")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert conn.query_string =~ "after=agent_a"
      assert conn.query_string =~ "after=agent_b"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} = Agents.list(client())

      _conn = assert_stubbed_request("GET", "/v1/agents")
    end
  end

  # ---------------------------------------------------------------------------
  # create/3 — POST /agents
  # ---------------------------------------------------------------------------

  describe "create/3 (POST /agents)" do
    test "creates an agent" do
      stub_json(200, Fixtures.sample_agent())

      params = %{
        "name" => "Support triage",
        "model" => "gpt-6-luna",
        "instructions" => "Triage incoming support tickets."
      }

      assert {:ok, agent} = Agents.create(client(), params)

      assert agent["id"] == @agent_id
      assert agent["object"] == "agent"

      conn = assert_stubbed_request("POST", "/v1/agents")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 400 for an invalid body to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_agent_create_error())

      assert {:error, %Error{status: 400, reason: :api_error} = error} =
               Agents.create(client(), %{"name" => "No model"})

      assert error.message == "Missing required parameter: model"

      conn = assert_stubbed_request("POST", "/v1/agents")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve/3 — GET /agents/{agent_id}
  # ---------------------------------------------------------------------------

  describe "retrieve/3 (GET /agents/{agent_id})" do
    test "retrieves an agent" do
      stub_json(200, Fixtures.sample_agent())

      assert {:ok, agent} = Agents.retrieve(client(), @agent_id)
      assert agent["id"] == @agent_id
      assert agent["model"] == "gpt-6-luna"

      conn = assert_stubbed_request("GET", "/v1/agents/agent_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Agents.retrieve(client(), "agent_0")

      conn = assert_stubbed_request("GET", "/v1/agents/agent_0")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # update/4 — POST /agents/{agent_id}
  # ---------------------------------------------------------------------------

  describe "update/4 (POST /agents/{agent_id})" do
    test "updates an agent" do
      stub_json(200, Fixtures.sample_agent())

      params = %{"instructions" => "Triage support tickets politely."}

      assert {:ok, agent} = Agents.update(client(), @agent_id, params)
      assert agent["id"] == @agent_id

      conn = assert_stubbed_request("POST", "/v1/agents/agent_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Agents.update(client(), "agent_0", %{"name" => "x"})

      conn = assert_stubbed_request("POST", "/v1/agents/agent_0")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # delete/3 — DELETE /agents/{agent_id}
  # ---------------------------------------------------------------------------

  describe "delete/3 (DELETE /agents/{agent_id})" do
    test "deletes an agent" do
      stub_json(200, Fixtures.sample_deleted_agent())

      assert {:ok, deleted} = Agents.delete(client(), @agent_id)
      assert deleted["object"] == "agent.deleted"
      assert deleted["deleted"] == true

      conn = assert_stubbed_request("DELETE", "/v1/agents/agent_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_body(conn) == ""
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = Agents.delete(client(), "agent_0")

      conn = assert_stubbed_request("DELETE", "/v1/agents/agent_0")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # Per-request options
  # ---------------------------------------------------------------------------

  describe "per-request options" do
    test "forwards :headers plus organization and project overrides" do
      stub_json(200, Fixtures.sample_agents_list())

      opts = [
        headers: [{"x-trace", "1"}],
        organization: "org_per_request",
        project: "proj_per_request"
      ]

      assert {:ok, _agents} = Agents.list(client(), opts)

      conn = assert_stubbed_request("GET", "/v1/agents")

      assert {"x-trace", "1"} in conn.req_headers
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
    end

    test "client-level organization and project headers are set per client" do
      stub_json(200, Fixtures.sample_agents_list())

      client = client(organization: "org_client", project: "proj_client")

      assert {:ok, _agents} = Agents.list(client)

      conn = assert_stubbed_request("GET", "/v1/agents")

      assert {"openai-organization", "org_client"} in conn.req_headers
      assert {"openai-project", "proj_client"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # ExOpenAI facade delegates — one call per endpoint, exact paths
  # ---------------------------------------------------------------------------

  describe "path shapes" do
    test "every ExOpenAI agents delegate hits its exact path" do
      client = client()

      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.send_resp(200, Jason.encode!(Fixtures.sample_agent()))
      end)

      calls = [
        {ExOpenAI, :list_agents, [client]},
        {ExOpenAI, :create_agent, [client, %{}]},
        {ExOpenAI, :retrieve_agent, [client, "agent_x"]},
        {ExOpenAI, :update_agent, [client, "agent_x", %{}]},
        {ExOpenAI, :delete_agent, [client, "agent_x"]},
        {ExOpenAI, :create_agent_automation, [client, %{}]},
        {ExOpenAI, :list_agent_automations, [client]},
        {ExOpenAI, :get_agent_automation, [client, "automation_x"]},
        {ExOpenAI, :update_agent_automation, [client, "automation_x", %{}]},
        {ExOpenAI, :delete_agent_automation, [client, "automation_x"]},
        {ExOpenAI, :pause_agent_automation, [client, "automation_x"]},
        {ExOpenAI, :resume_agent_automation, [client, "automation_x"]},
        {ExOpenAI, :create_agent_automation_invocation, [client, "automation_x"]},
        {ExOpenAI, :list_agent_automation_invocations, [client, "automation_x"]},
        {ExOpenAI, :get_agent_automation_invocation, [client, "automation_x", "invocation_x"]},
        {ExOpenAI, :list_agent_environments, [client]},
        {ExOpenAI, :create_agent_environment, [client, %{}]},
        {ExOpenAI, :retrieve_agent_environment, [client, "env_x"]},
        {ExOpenAI, :list_agent_environment_files, [client, "env_x"]},
        {ExOpenAI, :create_agent_environment_file, [client, "env_x", %{}]},
        {ExOpenAI, :list_agent_environment_templates, [client]},
        {ExOpenAI, :create_agent_environment_template, [client, %{}]},
        {ExOpenAI, :retrieve_agent_environment_template, [client, "tpl_x"]},
        {ExOpenAI, :update_agent_environment_template, [client, "tpl_x", %{}]},
        {ExOpenAI, :delete_agent_environment_template, [client, "tpl_x"]},
        {ExOpenAI, :create_history_store, [client, %{}]},
        {ExOpenAI, :list_history_stores, [client]},
        {ExOpenAI, :retrieve_history_store, [client, "hstore_x"]},
        {ExOpenAI, :update_history_store, [client, "hstore_x", %{}]},
        {ExOpenAI, :delete_history_store, [client, "hstore_x"]},
        {ExOpenAI, :list_history_store_sessions, [client, "hstore_x"]},
        {ExOpenAI, :create_memory_store, [client, %{}]},
        {ExOpenAI, :list_memory_stores, [client]},
        {ExOpenAI, :retrieve_memory_store, [client, "mstore_x"]},
        {ExOpenAI, :update_memory_store, [client, "mstore_x", %{}]},
        {ExOpenAI, :create_memory_note, [client, "mstore_x", %{}]},
        {ExOpenAI, :list_memory_notes, [client, "mstore_x"]},
        {ExOpenAI, :retrieve_memory_note, [client, "mstore_x", "note_x"]},
        {ExOpenAI, :update_memory_note, [client, "mstore_x", "note_x", %{}]},
        {ExOpenAI, :delete_memory_note, [client, "mstore_x", "note_x"]},
        {ExOpenAI, :list_agent_sessions, [client]},
        {ExOpenAI, :create_agent_session, [client, %{}]},
        {ExOpenAI, :retrieve_agent_session, [client, "sess_x"]},
        {ExOpenAI, :update_agent_session, [client, "sess_x", %{}]},
        {ExOpenAI, :delete_agent_session, [client, "sess_x"]},
        {ExOpenAI, :list_agent_session_artifacts, [client, "sess_x"]},
        {ExOpenAI, :retrieve_agent_session_artifact, [client, "sess_x", "artifact_x"]},
        {ExOpenAI, :delete_agent_session_artifact, [client, "sess_x", "artifact_x"]},
        {ExOpenAI, :retrieve_agent_session_artifact_content, [client, "sess_x", "artifact_x"]},
        {ExOpenAI, :list_agent_session_events, [client, "sess_x"]},
        {ExOpenAI, :create_agent_session_events, [client, "sess_x", %{}]},
        {ExOpenAI, :list_agent_session_items, [client, "sess_x"]},
        {ExOpenAI, :list_agent_session_outcome_evaluations, [client, "sess_x", "outcome_x"]},
        {ExOpenAI, :get_agent_session_outcome_evaluation,
         [client, "sess_x", "outcome_x", "evaluation_x"]},
        {ExOpenAI, :list_agent_session_traces, [client, "sess_x"]},
        {ExOpenAI, :list_agent_session_turns, [client, "sess_x"]},
        {ExOpenAI, :retrieve_agent_session_turn, [client, "sess_x", "turn_x"]},
        {ExOpenAI, :list_agent_session_turn_items, [client, "sess_x", "turn_x"]},
        {ExOpenAI, :list_agent_session_subagents, [client, "sess_x"]},
        {ExOpenAI, :retrieve_agent_session_subagent, [client, "sess_x", "subagent_x"]},
        {ExOpenAI, :list_agent_session_subagent_items, [client, "sess_x", "subagent_x"]},
        {ExOpenAI, :list_agent_session_subagent_turns, [client, "sess_x", "subagent_x"]},
        {ExOpenAI, :retrieve_agent_session_subagent_turn,
         [client, "sess_x", "subagent_x", "turn_x"]},
        {ExOpenAI, :list_agent_session_subagent_turn_items,
         [client, "sess_x", "subagent_x", "turn_x"]}
      ]

      for {module, function, args} <- calls do
        assert {:ok, _body} = apply(module, function, args)
      end

      paths =
        for _ <- calls do
          assert_received {:stubbed_request, conn}
          "#{conn.method} #{conn.request_path}"
        end

      assert paths == [
               "GET /v1/agents",
               "POST /v1/agents",
               "GET /v1/agents/agent_x",
               "POST /v1/agents/agent_x",
               "DELETE /v1/agents/agent_x",
               "POST /v1/agents/automations",
               "GET /v1/agents/automations",
               "GET /v1/agents/automations/automation_x",
               "POST /v1/agents/automations/automation_x",
               "DELETE /v1/agents/automations/automation_x",
               "POST /v1/agents/automations/automation_x/pause",
               "POST /v1/agents/automations/automation_x/resume",
               "POST /v1/agents/automations/automation_x/invocations",
               "GET /v1/agents/automations/automation_x/invocations",
               "GET /v1/agents/automations/automation_x/invocations/invocation_x",
               "GET /v1/agents/environments",
               "POST /v1/agents/environments",
               "GET /v1/agents/environments/env_x",
               "GET /v1/agents/environments/env_x/files",
               "POST /v1/agents/environments/env_x/files",
               "GET /v1/agents/environments/templates",
               "POST /v1/agents/environments/templates",
               "GET /v1/agents/environments/templates/tpl_x",
               "POST /v1/agents/environments/templates/tpl_x",
               "DELETE /v1/agents/environments/templates/tpl_x",
               "POST /v1/agents/history_stores",
               "GET /v1/agents/history_stores",
               "GET /v1/agents/history_stores/hstore_x",
               "POST /v1/agents/history_stores/hstore_x",
               "DELETE /v1/agents/history_stores/hstore_x",
               "GET /v1/agents/history_stores/hstore_x/sessions",
               "POST /v1/agents/memory_stores",
               "GET /v1/agents/memory_stores",
               "GET /v1/agents/memory_stores/mstore_x",
               "POST /v1/agents/memory_stores/mstore_x",
               "POST /v1/agents/memory_stores/mstore_x/notes",
               "GET /v1/agents/memory_stores/mstore_x/notes",
               "GET /v1/agents/memory_stores/mstore_x/notes/note_x",
               "POST /v1/agents/memory_stores/mstore_x/notes/note_x",
               "DELETE /v1/agents/memory_stores/mstore_x/notes/note_x",
               "GET /v1/agents/sessions",
               "POST /v1/agents/sessions",
               "GET /v1/agents/sessions/sess_x",
               "POST /v1/agents/sessions/sess_x",
               "DELETE /v1/agents/sessions/sess_x",
               "GET /v1/agents/sessions/sess_x/artifacts",
               "GET /v1/agents/sessions/sess_x/artifacts/artifact_x",
               "DELETE /v1/agents/sessions/sess_x/artifacts/artifact_x",
               "GET /v1/agents/sessions/sess_x/artifacts/artifact_x/content",
               "GET /v1/agents/sessions/sess_x/events",
               "POST /v1/agents/sessions/sess_x/events",
               "GET /v1/agents/sessions/sess_x/items",
               "GET /v1/agents/sessions/sess_x/outcomes/outcome_x/evaluations",
               "GET /v1/agents/sessions/sess_x/outcomes/outcome_x/evaluations/evaluation_x",
               "GET /v1/agents/sessions/sess_x/traces",
               "GET /v1/agents/sessions/sess_x/turns",
               "GET /v1/agents/sessions/sess_x/turns/turn_x",
               "GET /v1/agents/sessions/sess_x/turns/turn_x/items",
               "GET /v1/agents/sessions/sess_x/subagents",
               "GET /v1/agents/sessions/sess_x/subagents/subagent_x",
               "GET /v1/agents/sessions/sess_x/subagents/subagent_x/items",
               "GET /v1/agents/sessions/sess_x/subagents/subagent_x/turns",
               "GET /v1/agents/sessions/sess_x/subagents/subagent_x/turns/turn_x",
               "GET /v1/agents/sessions/sess_x/subagents/subagent_x/turns/turn_x/items"
             ]

      refute_received {:stubbed_request, _}
    end
  end
end

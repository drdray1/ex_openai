defmodule ExOpenAI.Agents.AutomationsTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Agents.Automations
  alias ExOpenAI.{Error, Fixtures}

  @stub_name :agents_automations_test_stub

  doctest Automations

  @automation_id "automation_test_123"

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
  # create/3 — POST /agents/automations
  # ---------------------------------------------------------------------------

  describe "create/3 (POST /agents/automations)" do
    test "creates an automation" do
      stub_json(200, Fixtures.sample_automation())

      params = %{
        "agent" => "agent_test_123",
        "trigger" => %{"type" => "schedule", "cron" => "0 9 * * *"}
      }

      assert {:ok, automation} = Automations.create(client(), params)

      # A fresh automation is active until paused.
      assert automation["status"] == "active"

      conn = assert_stubbed_request("POST", "/v1/agents/automations")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{reason: :unauthorized}} =
               Automations.create(client(), %{"agent" => "agent_x"})
    end
  end

  # ---------------------------------------------------------------------------
  # list/2 — GET /agents/automations
  # ---------------------------------------------------------------------------

  describe "list/2 (GET /agents/automations)" do
    test "lists automations" do
      stub_json(200, Fixtures.sample_automations_list())

      assert {:ok, result} = Automations.list(client())
      assert result["object"] == "list"
      assert [%{"id" => @automation_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/agents/automations")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "forwards pagination params and list values" do
      stub_json(200, Fixtures.sample_automations_list())

      assert {:ok, _result} =
               Automations.list(client(),
                 params: [after: ["automation_before_x", "automation_before_y"], limit: 20]
               )

      conn = assert_stubbed_request("GET", "/v1/agents/automations")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert conn.query_string =~ "after=automation_before_x"
      assert conn.query_string =~ "after=automation_before_y"
      assert conn.query_string =~ "limit=20"
    end

    test "maps a 404 error to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = Automations.list(client())
    end
  end

  # ---------------------------------------------------------------------------
  # get/3 — GET /agents/automations/{automation_id}
  # ---------------------------------------------------------------------------

  describe "get/3 (GET /agents/automations/{automation_id})" do
    test "gets an automation" do
      stub_json(200, Fixtures.sample_automation())

      assert {:ok, automation} = Automations.get(client(), @automation_id)
      assert automation["id"] == @automation_id
      assert automation["status"] == "active"

      conn = assert_stubbed_request("GET", "/v1/agents/automations/automation_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Automations.get(client(), "automation_0")

      _conn = assert_stubbed_request("GET", "/v1/agents/automations/automation_0")
    end
  end

  # ---------------------------------------------------------------------------
  # update/4 — POST /agents/automations/{automation_id}
  # ---------------------------------------------------------------------------

  describe "update/4 (POST /agents/automations/{automation_id})" do
    test "updates an automation" do
      stub_json(200, Fixtures.sample_automation())

      params = %{"trigger" => %{"type" => "schedule", "cron" => "0 8 * * 1"}}

      assert {:ok, automation} = Automations.update(client(), @automation_id, params)
      assert automation["id"] == @automation_id

      conn = assert_stubbed_request("POST", "/v1/agents/automations/automation_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Automations.update(client(), "automation_0", %{"status" => "archived"})
    end
  end

  # ---------------------------------------------------------------------------
  # delete/3 — DELETE /agents/automations/{automation_id}
  # ---------------------------------------------------------------------------

  describe "delete/3 (DELETE /agents/automations/{automation_id})" do
    test "deletes an automation" do
      stub_json(200, Fixtures.sample_deleted_automation())

      assert {:ok, deleted} = Automations.delete(client(), @automation_id)
      assert deleted["object"] == "agent.automation.deleted"
      assert deleted["deleted"] == true

      conn = assert_stubbed_request("DELETE", "/v1/agents/automations/automation_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = Automations.delete(client(), "automation_0")
    end
  end

  # ---------------------------------------------------------------------------
  # pause/3 — POST /agents/automations/{automation_id}/pause
  # ---------------------------------------------------------------------------

  describe "pause/3 (POST /agents/automations/{automation_id}/pause)" do
    test "pauses an automation" do
      stub_json(200, Fixtures.sample_paused_automation())

      assert {:ok, automation} = Automations.pause(client(), @automation_id)
      assert automation["status"] == "paused"

      conn = assert_stubbed_request("POST", "/v1/agents/automations/automation_test_123/pause")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      # The pause endpoint takes no body.
      assert read_body(conn) == ""
    end

    test "maps a 400 when the automation is already paused" do
      stub_json(400, Fixtures.sample_automation_state_error())

      assert {:error, %Error{status: 400, reason: :api_error} = error} =
               Automations.pause(client(), @automation_id)

      assert error.message =~ "already paused"

      conn = assert_stubbed_request("POST", "/v1/agents/automations/automation_test_123/pause")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = Automations.pause(client(), "automation_0")
    end
  end

  # ---------------------------------------------------------------------------
  # resume/3 — POST /agents/automations/{automation_id}/resume
  # ---------------------------------------------------------------------------

  describe "resume/3 (POST /agents/automations/{automation_id}/resume)" do
    test "resumes a paused automation" do
      stub_json(200, Fixtures.sample_automation())

      assert {:ok, automation} = Automations.resume(client(), @automation_id)
      assert automation["status"] == "active"

      conn = assert_stubbed_request("POST", "/v1/agents/automations/automation_test_123/resume")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      # The resume endpoint takes no body.
      assert read_body(conn) == ""
    end

    test "maps a 400 for an automation that is not paused" do
      stub_json(400, Fixtures.sample_automation_state_error())

      assert {:error, %Error{reason: :api_error}} = Automations.resume(client(), @automation_id)
    end
  end

  # ---------------------------------------------------------------------------
  # create_invocation/3 — POST /agents/automations/{automation_id}/invocations
  # ---------------------------------------------------------------------------

  describe "create_invocation/3 (POST /agents/automations/{automation_id}/invocations)" do
    test "invokes an automation and returns the queued invocation" do
      stub_json(200, Fixtures.sample_automation_invocation())

      assert {:ok, invocation} = Automations.create_invocation(client(), @automation_id)

      # Invocations run asynchronously: a fresh one is queued.
      assert invocation["status"] == "queued"
      assert invocation["automation"] == @automation_id

      conn =
        assert_stubbed_request("POST", "/v1/agents/automations/automation_test_123/invocations")

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      # The invoke endpoint takes no body.
      assert read_body(conn) == ""
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Automations.create_invocation(client(), "automation_0")
    end
  end

  # ---------------------------------------------------------------------------
  # list_invocations/3 — GET /agents/automations/{automation_id}/invocations
  # ---------------------------------------------------------------------------

  describe "list_invocations/3 (GET /agents/automations/{automation_id}/invocations)" do
    test "lists invocations" do
      stub_json(200, Fixtures.sample_automation_invocations_list())

      assert {:ok, result} = Automations.list_invocations(client(), @automation_id)
      assert [%{"id" => "invocation_test_123"}] = result["data"]

      conn =
        assert_stubbed_request("GET", "/v1/agents/automations/automation_test_123/invocations")

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "forwards pagination params" do
      stub_json(200, Fixtures.sample_automation_invocations_list())

      assert {:ok, _result} =
               Automations.list_invocations(client(), @automation_id,
                 params: [after: "invocation_before", limit: 20]
               )

      conn =
        assert_stubbed_request("GET", "/v1/agents/automations/automation_test_123/invocations")

      assert conn.query_string =~ "after=invocation_before"
      assert conn.query_string =~ "limit=20"
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Automations.list_invocations(client(), "automation_0")
    end
  end

  # ---------------------------------------------------------------------------
  # get_invocation/4 — GET .../invocations/{invocation_id}
  # ---------------------------------------------------------------------------

  describe "get_invocation/4 (GET /agents/automations/{automation_id}/invocations/{invocation_id})" do
    test "gets an invocation" do
      stub_json(200, Fixtures.sample_automation_invocation("succeeded"))

      assert {:ok, invocation} =
               Automations.get_invocation(client(), @automation_id, "invocation_test_123")

      assert invocation["status"] == "succeeded"

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/agents/automations/automation_test_123/invocations/invocation_test_123"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Automations.get_invocation(client(), "automation_0", "invocation_0")
    end
  end

  # ---------------------------------------------------------------------------
  # Per-request options
  # ---------------------------------------------------------------------------

  describe "per-request options" do
    test "forwards :headers plus organization and project overrides" do
      stub_json(200, Fixtures.sample_automations_list())

      opts = [
        headers: [{"x-trace", "1"}],
        organization: "org_per_request",
        project: "proj_per_request"
      ]

      assert {:ok, _automations} = Automations.list(client(), opts)

      conn = assert_stubbed_request("GET", "/v1/agents/automations")

      assert {"x-trace", "1"} in conn.req_headers
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
    end
  end
end

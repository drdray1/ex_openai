defmodule ExOpenAI.Admin.HealthAlertsTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Admin.HealthAlerts
  alias ExOpenAI.{Error, Fixtures}

  doctest ExOpenAI.Admin.HealthAlerts

  @stub_name :admin_health_alerts_test_stub

  @alert_id "halert_test_123"
  @rule_id "hrule_test_123"
  @project_id "proj_test_123"

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp client(opts \\ []), do: Fixtures.test_admin_client(@stub_name, opts)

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

  defp stub_json(status, term) do
    Req.Test.stub(@stub_name, fn conn ->
      send(self(), {:stubbed_request, conn})

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.send_resp(status, Jason.encode!(term))
    end)
  end

  # ---------------------------------------------------------------------------
  # retrieve_health_alert/3 — GET /organization/health/alerts/{alert_id}
  # ---------------------------------------------------------------------------

  describe "retrieve_health_alert/3 (GET /organization/health/alerts/{alert_id})" do
    test "retrieves a health alert" do
      stub_json(200, Fixtures.sample_health_alert())

      assert {:ok, alert} = ExOpenAI.retrieve_health_alert(client(), @alert_id)
      assert alert["id"] == @alert_id

      conn = assert_stubbed_request("GET", "/v1/organization/health/alerts/halert_test_123")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               HealthAlerts.retrieve_health_alert(client(), "halert_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # list_health_alert_rules/2 — GET /organization/health/alert_rules
  # ---------------------------------------------------------------------------

  describe "list_health_alert_rules/2 (GET /organization/health/alert_rules)" do
    test "lists the organization's health alert rules" do
      stub_json(200, Fixtures.sample_health_alert_rules_list())

      assert {:ok, result} = ExOpenAI.list_health_alert_rules(client())
      assert [%{"id" => @rule_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/organization/health/alert_rules")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "forwards query params" do
      stub_json(200, Fixtures.sample_health_alert_rules_list())

      assert {:ok, _result} =
               ExOpenAI.list_health_alert_rules(client(), params: [limit: 10, after: [@rule_id]])

      conn = assert_stubbed_request("GET", "/v1/organization/health/alert_rules")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert conn.query_string =~ "limit=10"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} =
               HealthAlerts.list_health_alert_rules(client())
    end

    test "overrides the organization and project headers per request" do
      stub_json(200, Fixtures.sample_health_alert_rules_list())

      assert {:ok, _result} =
               HealthAlerts.list_health_alert_rules(client(),
                 organization: "org_per_request",
                 project: "proj_per_request"
               )

      conn = assert_stubbed_request("GET", "/v1/organization/health/alert_rules")
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # create_health_alert_rule/3 — POST /organization/health/alert_rules
  # ---------------------------------------------------------------------------

  describe "create_health_alert_rule/3 (POST /organization/health/alert_rules)" do
    test "creates a health alert rule" do
      stub_json(200, Fixtures.sample_health_alert_rule())

      params = %{"metric" => "error_rate", "threshold" => 0.05}

      assert {:ok, rule} = ExOpenAI.create_health_alert_rule(client(), params)
      assert rule["id"] == @rule_id

      conn = assert_stubbed_request("POST", "/v1/organization/health/alert_rules")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               HealthAlerts.create_health_alert_rule(client(), %{})
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_health_alert_rule/3 — GET /organization/health/alert_rules/{id}
  # ---------------------------------------------------------------------------

  describe "retrieve_health_alert_rule/3 (GET /organization/health/alert_rules/{alert_rule_id})" do
    test "retrieves a health alert rule" do
      stub_json(200, Fixtures.sample_health_alert_rule())

      assert {:ok, rule} = ExOpenAI.retrieve_health_alert_rule(client(), @rule_id)
      assert rule["id"] == @rule_id

      conn = assert_stubbed_request("GET", "/v1/organization/health/alert_rules/hrule_test_123")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               HealthAlerts.retrieve_health_alert_rule(client(), "hrule_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # update_health_alert_rule/4 — POST .../alert_rules/{alert_rule_id}
  # ---------------------------------------------------------------------------

  describe "update_health_alert_rule/4 (POST /organization/health/alert_rules/{alert_rule_id})" do
    test "updates a health alert rule" do
      stub_json(200, Fixtures.sample_health_alert_rule())

      params = %{"threshold" => 0.1}

      assert {:ok, rule} = ExOpenAI.update_health_alert_rule(client(), @rule_id, params)
      assert rule["id"] == @rule_id

      conn = assert_stubbed_request("POST", "/v1/organization/health/alert_rules/hrule_test_123")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               HealthAlerts.update_health_alert_rule(client(), "hrule_missing", %{})
    end
  end

  # ---------------------------------------------------------------------------
  # delete_health_alert_rule/3 — DELETE .../alert_rules/{alert_rule_id}
  # ---------------------------------------------------------------------------

  describe "delete_health_alert_rule/3 (DELETE /organization/health/alert_rules/{alert_rule_id})" do
    test "deletes a health alert rule" do
      stub_json(200, Fixtures.sample_deleted_health_alert_rule())

      assert {:ok, deleted} = ExOpenAI.delete_health_alert_rule(client(), @rule_id)
      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request("DELETE", "/v1/organization/health/alert_rules/hrule_test_123")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               HealthAlerts.delete_health_alert_rule(client(), "hrule_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_project_health_alert/4
  # ---------------------------------------------------------------------------

  describe "retrieve_project_health_alert/4 (GET /organization/projects/{project_id}/health/alerts/{alert_id})" do
    test "retrieves a project health alert" do
      stub_json(200, Fixtures.sample_health_alert())

      assert {:ok, alert} =
               ExOpenAI.retrieve_project_health_alert(client(), @project_id, @alert_id)

      assert alert["id"] == @alert_id

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/organization/projects/proj_test_123/health/alerts/halert_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               HealthAlerts.retrieve_project_health_alert(client(), @project_id, "halert_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # list_project_health_alert_rules/3
  # ---------------------------------------------------------------------------

  describe "list_project_health_alert_rules/3 (GET /organization/projects/{project_id}/health/alert_rules)" do
    test "lists a project's health alert rules" do
      stub_json(200, Fixtures.sample_health_alert_rules_list())

      assert {:ok, result} = ExOpenAI.list_project_health_alert_rules(client(), @project_id)
      assert [%{"id" => @rule_id}] = result["data"]

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/organization/projects/proj_test_123/health/alert_rules"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               HealthAlerts.list_project_health_alert_rules(client(), "proj_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # create_project_health_alert_rule/4
  # ---------------------------------------------------------------------------

  describe "create_project_health_alert_rule/4 (POST /organization/projects/{project_id}/health/alert_rules)" do
    test "creates a project health alert rule" do
      stub_json(200, Fixtures.sample_health_alert_rule())

      params = %{"metric" => "latency", "threshold" => 500}

      assert {:ok, rule} =
               ExOpenAI.create_project_health_alert_rule(client(), @project_id, params)

      assert rule["id"] == @rule_id

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/organization/projects/proj_test_123/health/alert_rules"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               HealthAlerts.create_project_health_alert_rule(client(), @project_id, %{})
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_project_health_alert_rule/4
  # ---------------------------------------------------------------------------

  describe "retrieve_project_health_alert_rule/4 (GET /organization/projects/{project_id}/health/alert_rules/{alert_rule_id})" do
    test "retrieves a project health alert rule" do
      stub_json(200, Fixtures.sample_health_alert_rule())

      assert {:ok, rule} =
               ExOpenAI.retrieve_project_health_alert_rule(client(), @project_id, @rule_id)

      assert rule["id"] == @rule_id

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/organization/projects/proj_test_123/health/alert_rules/hrule_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               HealthAlerts.retrieve_project_health_alert_rule(
                 client(),
                 @project_id,
                 "hrule_missing"
               )
    end
  end

  # ---------------------------------------------------------------------------
  # update_project_health_alert_rule/5
  # ---------------------------------------------------------------------------

  describe "update_project_health_alert_rule/5 (POST /organization/projects/{project_id}/health/alert_rules/{alert_rule_id})" do
    test "updates a project health alert rule" do
      stub_json(200, Fixtures.sample_health_alert_rule())

      params = %{"metric" => "latency"}

      assert {:ok, rule} =
               ExOpenAI.update_project_health_alert_rule(client(), @project_id, @rule_id, params)

      assert rule["id"] == @rule_id

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/organization/projects/proj_test_123/health/alert_rules/hrule_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               HealthAlerts.update_project_health_alert_rule(
                 client(),
                 @project_id,
                 "hrule_missing",
                 %{}
               )
    end
  end

  # ---------------------------------------------------------------------------
  # delete_project_health_alert_rule/4
  # ---------------------------------------------------------------------------

  describe "delete_project_health_alert_rule/4 (DELETE /organization/projects/{project_id}/health/alert_rules/{alert_rule_id})" do
    test "deletes a project health alert rule" do
      stub_json(200, Fixtures.sample_deleted_health_alert_rule())

      assert {:ok, deleted} =
               ExOpenAI.delete_project_health_alert_rule(client(), @project_id, @rule_id)

      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request(
          "DELETE",
          "/v1/organization/projects/proj_test_123/health/alert_rules/hrule_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               HealthAlerts.delete_project_health_alert_rule(
                 client(),
                 @project_id,
                 "hrule_missing"
               )
    end
  end
end

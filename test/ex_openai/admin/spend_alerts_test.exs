defmodule ExOpenAI.Admin.SpendAlertsTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Admin.SpendAlerts
  alias ExOpenAI.{Error, Fixtures}

  doctest ExOpenAI.Admin.SpendAlerts

  @stub_name :admin_spend_alerts_test_stub

  @alert_id "spalert_test_123"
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
  # list_organization_spend_alerts/2 — GET /organization/spend_alerts
  # ---------------------------------------------------------------------------

  describe "list_organization_spend_alerts/2 (GET /organization/spend_alerts)" do
    test "lists the organization's spend alerts" do
      stub_json(200, Fixtures.sample_spend_alerts_list())

      assert {:ok, result} = ExOpenAI.list_organization_spend_alerts(client())
      assert [%{"id" => @alert_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/organization/spend_alerts")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} =
               SpendAlerts.list_organization_spend_alerts(client())
    end

    test "expands list query params and overrides the org/project headers per request" do
      stub_json(200, Fixtures.sample_spend_alerts_list())

      assert {:ok, _result} =
               SpendAlerts.list_organization_spend_alerts(client(),
                 organization: "org_per_request",
                 project: "proj_per_request",
                 params: [limit: 25, after: ["spalert_a", "spalert_b"]]
               )

      conn = assert_stubbed_request("GET", "/v1/organization/spend_alerts")
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
      assert conn.query_string =~ "limit=25"
      assert conn.query_string =~ "after=spalert_a"
      assert conn.query_string =~ "after=spalert_b"
    end
  end

  # ---------------------------------------------------------------------------
  # create_organization_spend_alert/3 — POST /organization/spend_alerts
  # ---------------------------------------------------------------------------

  describe "create_organization_spend_alert/3 (POST /organization/spend_alerts)" do
    test "creates an organization spend alert" do
      stub_json(200, Fixtures.sample_spend_alert())

      params = %{"threshold" => 1000.0}

      assert {:ok, alert} = ExOpenAI.create_organization_spend_alert(client(), params)
      assert alert["id"] == @alert_id

      conn = assert_stubbed_request("POST", "/v1/organization/spend_alerts")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               SpendAlerts.create_organization_spend_alert(client(), %{})
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_organization_spend_alert/3
  # ---------------------------------------------------------------------------

  describe "retrieve_organization_spend_alert/3 (GET /organization/spend_alerts/{alert_id})" do
    test "retrieves an organization spend alert" do
      stub_json(200, Fixtures.sample_spend_alert())

      assert {:ok, alert} = ExOpenAI.retrieve_organization_spend_alert(client(), @alert_id)
      assert alert["id"] == @alert_id

      conn = assert_stubbed_request("GET", "/v1/organization/spend_alerts/spalert_test_123")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               SpendAlerts.retrieve_organization_spend_alert(client(), "spalert_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # update_organization_spend_alert/4
  # ---------------------------------------------------------------------------

  describe "update_organization_spend_alert/4 (POST /organization/spend_alerts/{alert_id})" do
    test "updates an organization spend alert" do
      stub_json(200, Fixtures.sample_spend_alert())

      params = %{"threshold" => 2500.0}

      assert {:ok, alert} = ExOpenAI.update_organization_spend_alert(client(), @alert_id, params)
      assert alert["id"] == @alert_id

      conn = assert_stubbed_request("POST", "/v1/organization/spend_alerts/spalert_test_123")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               SpendAlerts.update_organization_spend_alert(client(), "spalert_missing", %{})
    end
  end

  # ---------------------------------------------------------------------------
  # delete_organization_spend_alert/3
  # ---------------------------------------------------------------------------

  describe "delete_organization_spend_alert/3 (DELETE /organization/spend_alerts/{alert_id})" do
    test "deletes an organization spend alert" do
      stub_json(200, Fixtures.sample_deleted_spend_alert())

      assert {:ok, deleted} = ExOpenAI.delete_organization_spend_alert(client(), @alert_id)
      assert deleted["deleted"] == true

      conn = assert_stubbed_request("DELETE", "/v1/organization/spend_alerts/spalert_test_123")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               SpendAlerts.delete_organization_spend_alert(client(), "spalert_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # list_project_spend_alerts/3
  # ---------------------------------------------------------------------------

  describe "list_project_spend_alerts/3 (GET /organization/projects/{project_id}/spend_alerts)" do
    test "lists a project's spend alerts" do
      stub_json(200, Fixtures.sample_spend_alerts_list())

      assert {:ok, result} = ExOpenAI.list_project_spend_alerts(client(), @project_id)
      assert [%{"id" => @alert_id}] = result["data"]

      conn =
        assert_stubbed_request("GET", "/v1/organization/projects/proj_test_123/spend_alerts")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               SpendAlerts.list_project_spend_alerts(client(), "proj_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # create_project_spend_alert/4
  # ---------------------------------------------------------------------------

  describe "create_project_spend_alert/4 (POST /organization/projects/{project_id}/spend_alerts)" do
    test "creates a project spend alert" do
      stub_json(200, Fixtures.sample_spend_alert())

      params = %{"threshold" => 500.0}

      assert {:ok, alert} = ExOpenAI.create_project_spend_alert(client(), @project_id, params)
      assert alert["id"] == @alert_id

      conn =
        assert_stubbed_request("POST", "/v1/organization/projects/proj_test_123/spend_alerts")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               SpendAlerts.create_project_spend_alert(client(), @project_id, %{})
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_project_spend_alert/4
  # ---------------------------------------------------------------------------

  describe "retrieve_project_spend_alert/4 (GET /organization/projects/{project_id}/spend_alerts/{alert_id})" do
    test "retrieves a project spend alert" do
      stub_json(200, Fixtures.sample_spend_alert())

      assert {:ok, alert} =
               ExOpenAI.retrieve_project_spend_alert(client(), @project_id, @alert_id)

      assert alert["id"] == @alert_id

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/organization/projects/proj_test_123/spend_alerts/spalert_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               SpendAlerts.retrieve_project_spend_alert(client(), @project_id, "spalert_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # update_project_spend_alert/5
  # ---------------------------------------------------------------------------

  describe "update_project_spend_alert/5 (POST /organization/projects/{project_id}/spend_alerts/{alert_id})" do
    test "updates a project spend alert" do
      stub_json(200, Fixtures.sample_spend_alert())

      params = %{"threshold" => 750.0}

      assert {:ok, alert} =
               ExOpenAI.update_project_spend_alert(client(), @project_id, @alert_id, params)

      assert alert["id"] == @alert_id

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/organization/projects/proj_test_123/spend_alerts/spalert_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               SpendAlerts.update_project_spend_alert(
                 client(),
                 @project_id,
                 "spalert_missing",
                 %{}
               )
    end
  end

  # ---------------------------------------------------------------------------
  # delete_project_spend_alert/4
  # ---------------------------------------------------------------------------

  describe "delete_project_spend_alert/4 (DELETE /organization/projects/{project_id}/spend_alerts/{alert_id})" do
    test "deletes a project spend alert" do
      stub_json(200, Fixtures.sample_deleted_spend_alert())

      assert {:ok, deleted} =
               ExOpenAI.delete_project_spend_alert(client(), @project_id, @alert_id)

      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request(
          "DELETE",
          "/v1/organization/projects/proj_test_123/spend_alerts/spalert_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               SpendAlerts.delete_project_spend_alert(client(), @project_id, "spalert_missing")
    end
  end
end

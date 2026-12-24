defmodule ExOpenAI.Admin.AuditLogsTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Admin.AuditLogs
  alias ExOpenAI.{Error, Fixtures}

  doctest ExOpenAI.Admin.AuditLogs

  @stub_name :admin_audit_logs_test_stub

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

  defp stub_json(status, term) do
    Req.Test.stub(@stub_name, fn conn ->
      send(self(), {:stubbed_request, conn})

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.send_resp(status, Jason.encode!(term))
    end)
  end

  # ---------------------------------------------------------------------------
  # list/2 — GET /organization/audit_logs
  # ---------------------------------------------------------------------------

  describe "list/2 (GET /organization/audit_logs)" do
    test "lists audit logs" do
      stub_json(200, Fixtures.sample_audit_logs_list())

      assert {:ok, result} = AuditLogs.list(client())
      assert result["object"] == "list"
      assert [%{"id" => "auditlog_test_123"}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/organization/audit_logs")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert conn.query_string == ""
    end

    test "forwards query params, expanding list values into repeated keys" do
      stub_json(200, Fixtures.sample_audit_logs_list())

      assert {:ok, _result} =
               ExOpenAI.list_audit_logs(client(),
                 params: [limit: 25, after: ["auditlog_a", "auditlog_b"]]
               )

      conn = assert_stubbed_request("GET", "/v1/organization/audit_logs")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert conn.query_string =~ "limit=25"
      assert conn.query_string =~ "after=auditlog_a"
      assert conn.query_string =~ "after=auditlog_b"
    end

    test "overrides the organization and project headers per request" do
      stub_json(200, Fixtures.sample_audit_logs_list())

      assert {:ok, _result} =
               AuditLogs.list(client(),
                 organization: "org_per_request",
                 project: "proj_per_request"
               )

      conn = assert_stubbed_request("GET", "/v1/organization/audit_logs")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} =
               ExOpenAI.list_audit_logs(client())
    end
  end
end

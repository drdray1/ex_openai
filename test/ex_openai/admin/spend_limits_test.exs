defmodule ExOpenAI.Admin.SpendLimitsTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Admin.SpendLimits
  alias ExOpenAI.{Error, Fixtures}

  doctest ExOpenAI.Admin.SpendLimits

  @stub_name :admin_spend_limits_test_stub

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
  # get_organization_spend_limit/2 — GET /organization/spend_limit
  # ---------------------------------------------------------------------------

  describe "get_organization_spend_limit/2 (GET /organization/spend_limit)" do
    test "gets the organization spend limit" do
      stub_json(200, Fixtures.sample_spend_limit())

      assert {:ok, limit} = ExOpenAI.get_organization_spend_limit(client())
      assert limit["object"] == "spend_limit"
      assert limit["hard_limit"] == 1000.0

      conn = assert_stubbed_request("GET", "/v1/organization/spend_limit")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "expands list query params and overrides the org/project headers per request" do
      stub_json(200, Fixtures.sample_spend_limit())

      assert {:ok, _limit} =
               SpendLimits.get_organization_spend_limit(client(),
                 organization: "org_per_request",
                 project: "proj_per_request",
                 params: [limit: 25, after: ["sl_a", "sl_b"]]
               )

      conn = assert_stubbed_request("GET", "/v1/organization/spend_limit")
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
      assert conn.query_string =~ "limit=25"
      assert conn.query_string =~ "after=sl_a"
      assert conn.query_string =~ "after=sl_b"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} =
               SpendLimits.get_organization_spend_limit(client())
    end
  end

  # ---------------------------------------------------------------------------
  # update_organization_spend_limit/3 — POST /organization/spend_limit
  # ---------------------------------------------------------------------------

  describe "update_organization_spend_limit/3 (POST /organization/spend_limit)" do
    test "updates the organization spend limit" do
      stub_json(200, Fixtures.sample_spend_limit())

      params = %{"hard_limit" => 5000.0, "soft_limit" => 4000.0}

      assert {:ok, limit} = ExOpenAI.update_organization_spend_limit(client(), params)
      assert limit["object"] == "spend_limit"

      conn = assert_stubbed_request("POST", "/v1/organization/spend_limit")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               SpendLimits.update_organization_spend_limit(client(), %{})
    end
  end

  # ---------------------------------------------------------------------------
  # delete_organization_spend_limit/2 — DELETE /organization/spend_limit
  # ---------------------------------------------------------------------------

  describe "delete_organization_spend_limit/2 (DELETE /organization/spend_limit)" do
    test "deletes the organization spend limit" do
      stub_json(200, Fixtures.sample_deleted_spend_limit())

      assert {:ok, deleted} = ExOpenAI.delete_organization_spend_limit(client())
      assert deleted["deleted"] == true

      conn = assert_stubbed_request("DELETE", "/v1/organization/spend_limit")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 when no limit is set" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               SpendLimits.delete_organization_spend_limit(client())
    end
  end

  # ---------------------------------------------------------------------------
  # get_project_spend_limit/3 — GET .../projects/{project_id}/spend_limit
  # ---------------------------------------------------------------------------

  describe "get_project_spend_limit/3 (GET /organization/projects/{project_id}/spend_limit)" do
    test "gets a project's spend limit" do
      stub_json(200, Fixtures.sample_spend_limit())

      assert {:ok, limit} = ExOpenAI.get_project_spend_limit(client(), @project_id)
      assert limit["object"] == "spend_limit"

      conn =
        assert_stubbed_request("GET", "/v1/organization/projects/proj_test_123/spend_limit")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               SpendLimits.get_project_spend_limit(client(), "proj_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # update_project_spend_limit/4 — POST .../spend_limit
  # ---------------------------------------------------------------------------

  describe "update_project_spend_limit/4 (POST /organization/projects/{project_id}/spend_limit)" do
    test "updates a project's spend limit" do
      stub_json(200, Fixtures.sample_spend_limit())

      params = %{"hard_limit" => 250.0}

      assert {:ok, limit} = ExOpenAI.update_project_spend_limit(client(), @project_id, params)
      assert limit["object"] == "spend_limit"

      conn =
        assert_stubbed_request("POST", "/v1/organization/projects/proj_test_123/spend_limit")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               SpendLimits.update_project_spend_limit(client(), @project_id, %{})
    end
  end

  # ---------------------------------------------------------------------------
  # delete_project_spend_limit/3 — DELETE .../spend_limit
  # ---------------------------------------------------------------------------

  describe "delete_project_spend_limit/3 (DELETE /organization/projects/{project_id}/spend_limit)" do
    test "deletes a project's spend limit" do
      stub_json(200, Fixtures.sample_deleted_spend_limit())

      assert {:ok, deleted} = ExOpenAI.delete_project_spend_limit(client(), @project_id)
      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request("DELETE", "/v1/organization/projects/proj_test_123/spend_limit")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               SpendLimits.delete_project_spend_limit(client(), "proj_missing")
    end
  end
end

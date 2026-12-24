defmodule ExOpenAI.Admin.PermissionsTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Admin.Permissions
  alias ExOpenAI.{Error, Fixtures}

  doctest ExOpenAI.Admin.Permissions

  @stub_name :admin_permissions_test_stub

  @project_id "proj_test_123"
  @rate_limit_id "rlimit_test_123"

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
  # get_project_hosted_tool_permissions/3
  # ---------------------------------------------------------------------------

  describe "get_project_hosted_tool_permissions/3 (GET /organization/projects/{project_id}/hosted_tool_permissions)" do
    test "retrieves a project's hosted tool permissions" do
      stub_json(200, Fixtures.sample_hosted_tool_permissions())

      assert {:ok, perms} = ExOpenAI.get_project_hosted_tool_permissions(client(), @project_id)
      assert perms["object"] == "project.hosted_tool_permissions"

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/organization/projects/proj_test_123/hosted_tool_permissions"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Permissions.get_project_hosted_tool_permissions(client(), "proj_missing")
    end

    test "expands list query params and overrides the org/project headers per request" do
      stub_json(200, Fixtures.sample_hosted_tool_permissions())

      assert {:ok, _perms} =
               Permissions.get_project_hosted_tool_permissions(client(), @project_id,
                 organization: "org_per_request",
                 project: "proj_per_request",
                 params: [limit: 25, after: ["p_a", "p_b"]]
               )

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/organization/projects/proj_test_123/hosted_tool_permissions"
        )

      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
      assert conn.query_string =~ "limit=25"
      assert conn.query_string =~ "after=p_a"
      assert conn.query_string =~ "after=p_b"
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Permissions.get_project_hosted_tool_permissions(client(), "proj_bad")
    end
  end

  # ---------------------------------------------------------------------------
  # update_project_hosted_tool_permissions/4
  # ---------------------------------------------------------------------------

  describe "update_project_hosted_tool_permissions/4 (POST /organization/projects/{project_id}/hosted_tool_permissions)" do
    test "updates a project's hosted tool permissions" do
      stub_json(200, Fixtures.sample_hosted_tool_permissions())

      params = %{"web_search" => true}

      assert {:ok, perms} =
               ExOpenAI.update_project_hosted_tool_permissions(client(), @project_id, params)

      assert perms["project_id"] == @project_id

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/organization/projects/proj_test_123/hosted_tool_permissions"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Permissions.update_project_hosted_tool_permissions(client(), @project_id, %{})
    end
  end

  # ---------------------------------------------------------------------------
  # get_project_model_permissions/3
  # ---------------------------------------------------------------------------

  describe "get_project_model_permissions/3 (GET /organization/projects/{project_id}/model_permissions)" do
    test "retrieves a project's model permissions" do
      stub_json(200, Fixtures.sample_model_permissions())

      assert {:ok, perms} = ExOpenAI.get_project_model_permissions(client(), @project_id)
      assert perms["object"] == "project.model_permissions"

      conn =
        assert_stubbed_request("GET", "/v1/organization/projects/proj_test_123/model_permissions")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Permissions.get_project_model_permissions(client(), "proj_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # update_project_model_permissions/4
  # ---------------------------------------------------------------------------

  describe "update_project_model_permissions/4 (POST /organization/projects/{project_id}/model_permissions)" do
    test "updates a project's model permissions" do
      stub_json(200, Fixtures.sample_model_permissions())

      params = %{"allow" => ["gpt-4.1"]}

      assert {:ok, perms} =
               ExOpenAI.update_project_model_permissions(client(), @project_id, params)

      assert perms["project_id"] == @project_id

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/organization/projects/proj_test_123/model_permissions"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Permissions.update_project_model_permissions(client(), @project_id, %{})
    end
  end

  # ---------------------------------------------------------------------------
  # delete_project_model_permissions/3
  # ---------------------------------------------------------------------------

  describe "delete_project_model_permissions/3 (DELETE /organization/projects/{project_id}/model_permissions)" do
    test "deletes a project's model permission override" do
      stub_json(200, Fixtures.sample_deleted_model_permissions())

      assert {:ok, deleted} = ExOpenAI.delete_project_model_permissions(client(), @project_id)
      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request(
          "DELETE",
          "/v1/organization/projects/proj_test_123/model_permissions"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Permissions.delete_project_model_permissions(client(), "proj_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # list_project_rate_limits/3
  # ---------------------------------------------------------------------------

  describe "list_project_rate_limits/3 (GET /organization/projects/{project_id}/rate_limits)" do
    test "lists a project's rate limits" do
      stub_json(200, Fixtures.sample_project_rate_limits_list())

      assert {:ok, result} = ExOpenAI.list_project_rate_limits(client(), @project_id)
      assert [%{"id" => @rate_limit_id}] = result["data"]

      conn =
        assert_stubbed_request("GET", "/v1/organization/projects/proj_test_123/rate_limits")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Permissions.list_project_rate_limits(client(), "proj_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # update_project_rate_limit/5
  # ---------------------------------------------------------------------------

  describe "update_project_rate_limit/5 (POST /organization/projects/{project_id}/rate_limits/{rate_limit_id})" do
    test "updates a project rate limit" do
      stub_json(200, Fixtures.sample_rate_limit())

      params = %{"max_requests_per_minute" => 1000}

      assert {:ok, limit} =
               ExOpenAI.update_project_rate_limit(client(), @project_id, @rate_limit_id, params)

      assert limit["id"] == @rate_limit_id

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/organization/projects/proj_test_123/rate_limits/rlimit_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Permissions.update_project_rate_limit(client(), @project_id, "rlimit_missing", %{})
    end
  end
end

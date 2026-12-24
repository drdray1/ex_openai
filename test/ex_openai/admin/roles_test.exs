defmodule ExOpenAI.Admin.RolesTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Admin.Roles
  alias ExOpenAI.{Error, Fixtures}

  doctest ExOpenAI.Admin.Roles

  @stub_name :admin_roles_test_stub

  @role_id "role_test_123"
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
  # list/2 — GET /organization/roles
  # ---------------------------------------------------------------------------

  describe "list/2 (GET /organization/roles)" do
    test "lists the organization's roles" do
      stub_json(200, Fixtures.sample_roles_list())

      assert {:ok, result} = ExOpenAI.list_roles(client())
      assert [%{"id" => @role_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/organization/roles")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "forwards query params" do
      stub_json(200, Fixtures.sample_roles_list())

      assert {:ok, _result} =
               ExOpenAI.list_roles(client(), params: [limit: 20, after: [@role_id]])

      conn = assert_stubbed_request("GET", "/v1/organization/roles")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert conn.query_string =~ "limit=20"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} = Roles.list(client())
    end

    test "expands list query params and overrides the org/project headers per request" do
      stub_json(200, Fixtures.sample_roles_list())

      assert {:ok, _result} =
               Roles.list(client(),
                 organization: "org_per_request",
                 project: "proj_per_request",
                 params: [limit: 25, after: ["role_a", "role_b"]]
               )

      conn = assert_stubbed_request("GET", "/v1/organization/roles")
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
      assert conn.query_string =~ "limit=25"
      assert conn.query_string =~ "after=role_a"
      assert conn.query_string =~ "after=role_b"
    end
  end

  # ---------------------------------------------------------------------------
  # create/3 — POST /organization/roles
  # ---------------------------------------------------------------------------

  describe "create/3 (POST /organization/roles)" do
    test "creates a role" do
      stub_json(200, Fixtures.sample_role())

      params = %{"name" => "deployer"}

      assert {:ok, role} = ExOpenAI.create_role(client(), params)
      assert role["id"] == @role_id

      conn = assert_stubbed_request("POST", "/v1/organization/roles")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Roles.create(client(), %{})
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve/3 — GET /organization/roles/{role_id}
  # ---------------------------------------------------------------------------

  describe "retrieve/3 (GET /organization/roles/{role_id})" do
    test "retrieves a role" do
      stub_json(200, Fixtures.sample_role())

      assert {:ok, role} = ExOpenAI.retrieve_role(client(), @role_id)
      assert role["id"] == @role_id

      conn = assert_stubbed_request("GET", "/v1/organization/roles/role_test_123")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Roles.retrieve(client(), "role_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # update/4 — POST /organization/roles/{role_id}
  # ---------------------------------------------------------------------------

  describe "update/4 (POST /organization/roles/{role_id})" do
    test "updates a role" do
      stub_json(200, Fixtures.sample_role())

      params = %{"name" => "release-manager"}

      assert {:ok, role} = ExOpenAI.update_role(client(), @role_id, params)
      assert role["id"] == @role_id

      conn = assert_stubbed_request("POST", "/v1/organization/roles/role_test_123")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Roles.update(client(), "role_missing", %{})
    end
  end

  # ---------------------------------------------------------------------------
  # delete/3 — DELETE /organization/roles/{role_id}
  # ---------------------------------------------------------------------------

  describe "delete/3 (DELETE /organization/roles/{role_id})" do
    test "deletes a role" do
      stub_json(200, Fixtures.sample_deleted_role())

      assert {:ok, deleted} = ExOpenAI.delete_role(client(), @role_id)
      assert deleted["deleted"] == true

      conn = assert_stubbed_request("DELETE", "/v1/organization/roles/role_test_123")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = Roles.delete(client(), "role_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # list_project_roles/3 — GET /projects/{project_id}/roles
  # ---------------------------------------------------------------------------

  describe "list_project_roles/3 (GET /projects/{project_id}/roles)" do
    test "lists a project's roles" do
      stub_json(200, Fixtures.sample_roles_list())

      assert {:ok, result} = ExOpenAI.list_project_roles(client(), @project_id)
      assert [%{"id" => @role_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/projects/proj_test_123/roles")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Roles.list_project_roles(client(), "proj_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # create_project_role/4 — POST /projects/{project_id}/roles
  # ---------------------------------------------------------------------------

  describe "create_project_role/4 (POST /projects/{project_id}/roles)" do
    test "creates a project role" do
      stub_json(200, Fixtures.sample_role())

      params = %{"name" => "deployer"}

      assert {:ok, role} = ExOpenAI.create_project_role(client(), @project_id, params)
      assert role["id"] == @role_id

      conn = assert_stubbed_request("POST", "/v1/projects/proj_test_123/roles")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Roles.create_project_role(client(), @project_id, %{})
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_project_role/4
  # ---------------------------------------------------------------------------

  describe "retrieve_project_role/4 (GET /projects/{project_id}/roles/{role_id})" do
    test "retrieves a project role" do
      stub_json(200, Fixtures.sample_role())

      assert {:ok, role} = ExOpenAI.retrieve_project_role(client(), @project_id, @role_id)
      assert role["id"] == @role_id

      conn =
        assert_stubbed_request("GET", "/v1/projects/proj_test_123/roles/role_test_123")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Roles.retrieve_project_role(client(), "proj_missing", @role_id)
    end
  end

  # ---------------------------------------------------------------------------
  # update_project_role/5
  # ---------------------------------------------------------------------------

  describe "update_project_role/5 (POST /projects/{project_id}/roles/{role_id})" do
    test "updates a project role" do
      stub_json(200, Fixtures.sample_role())

      params = %{"name" => "release-manager"}

      assert {:ok, role} =
               ExOpenAI.update_project_role(client(), @project_id, @role_id, params)

      assert role["id"] == @role_id

      conn =
        assert_stubbed_request("POST", "/v1/projects/proj_test_123/roles/role_test_123")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Roles.update_project_role(client(), "proj_missing", @role_id, %{})
    end
  end

  # ---------------------------------------------------------------------------
  # delete_project_role/4
  # ---------------------------------------------------------------------------

  describe "delete_project_role/4 (DELETE /projects/{project_id}/roles/{role_id})" do
    test "deletes a project role" do
      stub_json(200, Fixtures.sample_deleted_role())

      assert {:ok, deleted} = ExOpenAI.delete_project_role(client(), @project_id, @role_id)
      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request("DELETE", "/v1/projects/proj_test_123/roles/role_test_123")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Roles.delete_project_role(client(), "proj_missing", @role_id)
    end
  end
end

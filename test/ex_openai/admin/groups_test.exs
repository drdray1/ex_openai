defmodule ExOpenAI.Admin.GroupsTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Admin.Groups
  alias ExOpenAI.{Error, Fixtures}

  doctest ExOpenAI.Admin.Groups

  @stub_name :admin_groups_test_stub

  @group_id "group_test_123"
  @role_id "role_test_123"
  @user_id "user_test_123"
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
  # list/2 — GET /organization/groups
  # ---------------------------------------------------------------------------

  describe "list/2 (GET /organization/groups)" do
    test "lists the organization's groups" do
      stub_json(200, Fixtures.sample_groups_list())

      assert {:ok, result} = ExOpenAI.list_groups(client())
      assert [%{"id" => @group_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/organization/groups")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "forwards query params" do
      stub_json(200, Fixtures.sample_groups_list())

      assert {:ok, _result} =
               ExOpenAI.list_groups(client(), params: [limit: 20, after: [@group_id]])

      conn = assert_stubbed_request("GET", "/v1/organization/groups")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert conn.query_string =~ "limit=20"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} = Groups.list(client())
    end

    test "overrides the organization and project headers per request" do
      stub_json(200, Fixtures.sample_groups_list())

      assert {:ok, _result} =
               Groups.list(client(),
                 organization: "org_per_request",
                 project: "proj_per_request"
               )

      conn = assert_stubbed_request("GET", "/v1/organization/groups")
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # create/3 — POST /organization/groups
  # ---------------------------------------------------------------------------

  describe "create/3 (POST /organization/groups)" do
    test "creates a group" do
      stub_json(200, Fixtures.sample_group())

      params = %{"name" => "platform"}

      assert {:ok, group} = ExOpenAI.create_group(client(), params)
      assert group["id"] == @group_id

      conn = assert_stubbed_request("POST", "/v1/organization/groups")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Groups.create(client(), %{})
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve/3 — GET /organization/groups/{group_id}
  # ---------------------------------------------------------------------------

  describe "retrieve/3 (GET /organization/groups/{group_id})" do
    test "retrieves a group" do
      stub_json(200, Fixtures.sample_group())

      assert {:ok, group} = ExOpenAI.retrieve_group(client(), @group_id)
      assert group["id"] == @group_id

      conn = assert_stubbed_request("GET", "/v1/organization/groups/group_test_123")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Groups.retrieve(client(), "group_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # update/4 — POST /organization/groups/{group_id}
  # ---------------------------------------------------------------------------

  describe "update/4 (POST /organization/groups/{group_id})" do
    test "updates a group" do
      stub_json(200, Fixtures.sample_group())

      params = %{"name" => "platform-core"}

      assert {:ok, group} = ExOpenAI.update_group(client(), @group_id, params)
      assert group["id"] == @group_id

      conn = assert_stubbed_request("POST", "/v1/organization/groups/group_test_123")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Groups.update(client(), "group_missing", %{})
    end
  end

  # ---------------------------------------------------------------------------
  # delete/3 — DELETE /organization/groups/{group_id}
  # ---------------------------------------------------------------------------

  describe "delete/3 (DELETE /organization/groups/{group_id})" do
    test "deletes a group" do
      stub_json(200, Fixtures.sample_deleted_group())

      assert {:ok, deleted} = ExOpenAI.delete_group(client(), @group_id)
      assert deleted["deleted"] == true

      conn = assert_stubbed_request("DELETE", "/v1/organization/groups/group_test_123")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Groups.delete(client(), "group_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # list_role_assignments/3 — GET /organization/groups/{group_id}/roles
  # ---------------------------------------------------------------------------

  describe "list_role_assignments/3 (GET /organization/groups/{group_id}/roles)" do
    test "lists a group's role assignments" do
      stub_json(200, Fixtures.sample_group_role_assignments_list())

      assert {:ok, result} = ExOpenAI.list_group_role_assignments(client(), @group_id)
      assert [%{"id" => "grasgn_test_123"}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/organization/groups/group_test_123/roles")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Groups.list_role_assignments(client(), "group_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # assign_role/4 — POST /organization/groups/{group_id}/roles
  # ---------------------------------------------------------------------------

  describe "assign_role/4 (POST /organization/groups/{group_id}/roles)" do
    test "assigns an organization role to a group" do
      stub_json(200, Fixtures.sample_group_role_assignment())

      params = %{"role_id" => @role_id}

      assert {:ok, assignment} = ExOpenAI.assign_group_role(client(), @group_id, params)
      assert assignment["group_id"] == @group_id
      assert assignment["role_id"] == @role_id

      conn = assert_stubbed_request("POST", "/v1/organization/groups/group_test_123/roles")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Groups.assign_role(client(), "group_missing", %{"role_id" => @role_id})
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_role/4 — GET /organization/groups/{group_id}/roles/{role_id}
  # ---------------------------------------------------------------------------

  describe "retrieve_role/4 (GET /organization/groups/{group_id}/roles/{role_id})" do
    test "retrieves a group's organization role" do
      stub_json(200, Fixtures.sample_group_role_assignment())

      assert {:ok, assignment} = ExOpenAI.retrieve_group_role(client(), @group_id, @role_id)
      assert assignment["role_id"] == @role_id

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/organization/groups/group_test_123/roles/role_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Groups.retrieve_role(client(), @group_id, "role_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # unassign_role/4 — DELETE /organization/groups/{group_id}/roles/{role_id}
  # ---------------------------------------------------------------------------

  describe "unassign_role/4 (DELETE /organization/groups/{group_id}/roles/{role_id})" do
    test "unassigns an organization role from a group" do
      stub_json(200, Fixtures.sample_deleted_group_role_assignment())

      assert {:ok, deleted} = ExOpenAI.unassign_group_role(client(), @group_id, @role_id)
      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request(
          "DELETE",
          "/v1/organization/groups/group_test_123/roles/role_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Groups.unassign_role(client(), @group_id, "role_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # list_users/3 — GET /organization/groups/{group_id}/users
  # ---------------------------------------------------------------------------

  describe "list_users/3 (GET /organization/groups/{group_id}/users)" do
    test "lists a group's users" do
      stub_json(200, Fixtures.sample_group_users_list())

      assert {:ok, result} = ExOpenAI.list_group_users(client(), @group_id)
      assert [%{"id" => "grpusr_test_123"}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/organization/groups/group_test_123/users")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Groups.list_users(client(), "group_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # add_user/4 — POST /organization/groups/{group_id}/users
  # ---------------------------------------------------------------------------

  describe "add_user/4 (POST /organization/groups/{group_id}/users)" do
    test "adds a user to a group" do
      stub_json(200, Fixtures.sample_group_member())

      params = %{"user_id" => @user_id}

      assert {:ok, member} = ExOpenAI.add_group_user(client(), @group_id, params)
      assert member["group_id"] == @group_id
      assert member["user_id"] == @user_id

      conn = assert_stubbed_request("POST", "/v1/organization/groups/group_test_123/users")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Groups.add_user(client(), "group_missing", %{"user_id" => @user_id})
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_user/4 — GET /organization/groups/{group_id}/users/{user_id}
  # ---------------------------------------------------------------------------

  describe "retrieve_user/4 (GET /organization/groups/{group_id}/users/{user_id})" do
    test "retrieves a group's user" do
      stub_json(200, Fixtures.sample_group_member())

      assert {:ok, member} = ExOpenAI.retrieve_group_user(client(), @group_id, @user_id)
      assert member["user_id"] == @user_id

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/organization/groups/group_test_123/users/user_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Groups.retrieve_user(client(), @group_id, "user_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # remove_user/4 — DELETE /organization/groups/{group_id}/users/{user_id}
  # ---------------------------------------------------------------------------

  describe "remove_user/4 (DELETE /organization/groups/{group_id}/users/{user_id})" do
    test "removes a user from a group" do
      stub_json(200, Fixtures.sample_deleted_group_member())

      assert {:ok, deleted} = ExOpenAI.remove_group_user(client(), @group_id, @user_id)
      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request(
          "DELETE",
          "/v1/organization/groups/group_test_123/users/user_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Groups.remove_user(client(), @group_id, "user_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # list_project_groups/3 — GET /organization/projects/{project_id}/groups
  # ---------------------------------------------------------------------------

  describe "list_project_groups/3 (GET /organization/projects/{project_id}/groups)" do
    test "lists a project's groups" do
      stub_json(200, Fixtures.sample_groups_list())

      assert {:ok, result} = ExOpenAI.list_project_groups(client(), @project_id)
      assert [%{"id" => @group_id}] = result["data"]

      conn =
        assert_stubbed_request("GET", "/v1/organization/projects/proj_test_123/groups")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Groups.list_project_groups(client(), "proj_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # add_project_group/4 — POST /organization/projects/{project_id}/groups
  # ---------------------------------------------------------------------------

  describe "add_project_group/4 (POST /organization/projects/{project_id}/groups)" do
    test "adds a group to a project" do
      stub_json(200, Fixtures.sample_group())

      params = %{"group_id" => @group_id}

      assert {:ok, group} = ExOpenAI.add_project_group(client(), @project_id, params)
      assert group["id"] == @group_id

      conn =
        assert_stubbed_request("POST", "/v1/organization/projects/proj_test_123/groups")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Groups.add_project_group(client(), "proj_missing", %{"group_id" => @group_id})
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_project_group/4
  # ---------------------------------------------------------------------------

  describe "retrieve_project_group/4 (GET /organization/projects/{project_id}/groups/{group_id})" do
    test "retrieves a project group" do
      stub_json(200, Fixtures.sample_group())

      assert {:ok, group} = ExOpenAI.retrieve_project_group(client(), @project_id, @group_id)
      assert group["id"] == @group_id

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/organization/projects/proj_test_123/groups/group_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Groups.retrieve_project_group(client(), "proj_missing", @group_id)
    end
  end

  # ---------------------------------------------------------------------------
  # remove_project_group/4
  # ---------------------------------------------------------------------------

  describe "remove_project_group/4 (DELETE /organization/projects/{project_id}/groups/{group_id})" do
    test "removes a group from a project" do
      stub_json(200, Fixtures.sample_deleted_group())

      assert {:ok, deleted} = ExOpenAI.remove_project_group(client(), @project_id, @group_id)
      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request(
          "DELETE",
          "/v1/organization/projects/proj_test_123/groups/group_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Groups.remove_project_group(client(), "proj_missing", @group_id)
    end
  end

  # ---------------------------------------------------------------------------
  # list_project_group_role_assignments/4
  # ---------------------------------------------------------------------------

  describe "list_project_group_role_assignments/4 (GET /projects/{project_id}/groups/{group_id}/roles)" do
    test "lists a project group's role assignments" do
      stub_json(200, Fixtures.sample_group_role_assignments_list())

      assert {:ok, result} =
               ExOpenAI.list_project_group_role_assignments(client(), @project_id, @group_id)

      assert [%{"id" => "grasgn_test_123"}] = result["data"]

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/projects/proj_test_123/groups/group_test_123/roles"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Groups.list_project_group_role_assignments(
                 client(),
                 "proj_missing",
                 @group_id
               )
    end
  end

  # ---------------------------------------------------------------------------
  # assign_project_group_role/5
  # ---------------------------------------------------------------------------

  describe "assign_project_group_role/5 (POST /projects/{project_id}/groups/{group_id}/roles)" do
    test "assigns a project role to a group" do
      stub_json(200, Fixtures.sample_group_role_assignment())

      params = %{"role_id" => @role_id}

      assert {:ok, assignment} =
               ExOpenAI.assign_project_group_role(client(), @project_id, @group_id, params)

      assert assignment["role_id"] == @role_id

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/projects/proj_test_123/groups/group_test_123/roles"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Groups.assign_project_group_role(
                 client(),
                 "proj_missing",
                 @group_id,
                 %{"role_id" => @role_id}
               )
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_project_group_role/5
  # ---------------------------------------------------------------------------

  describe "retrieve_project_group_role/5 (GET /projects/{project_id}/groups/{group_id}/roles/{role_id})" do
    test "retrieves a project group role" do
      stub_json(200, Fixtures.sample_group_role_assignment())

      assert {:ok, assignment} =
               ExOpenAI.retrieve_project_group_role(
                 client(),
                 @project_id,
                 @group_id,
                 @role_id
               )

      assert assignment["role_id"] == @role_id

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/projects/proj_test_123/groups/group_test_123/roles/role_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Groups.retrieve_project_group_role(
                 client(),
                 "proj_missing",
                 @group_id,
                 @role_id
               )
    end
  end

  # ---------------------------------------------------------------------------
  # unassign_project_group_role/5
  # ---------------------------------------------------------------------------

  describe "unassign_project_group_role/5 (DELETE /projects/{project_id}/groups/{group_id}/roles/{role_id})" do
    test "unassigns a project role from a group" do
      stub_json(200, Fixtures.sample_deleted_group_role_assignment())

      assert {:ok, deleted} =
               ExOpenAI.unassign_project_group_role(client(), @project_id, @group_id, @role_id)

      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request(
          "DELETE",
          "/v1/projects/proj_test_123/groups/group_test_123/roles/role_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Groups.unassign_project_group_role(
                 client(),
                 "proj_missing",
                 @group_id,
                 @role_id
               )
    end
  end
end

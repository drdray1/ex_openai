defmodule ExOpenAI.Admin.UsersTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Admin.Users
  alias ExOpenAI.{Error, Fixtures}

  doctest ExOpenAI.Admin.Users

  @stub_name :admin_users_test_stub

  @user_id "user_test_123"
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
  # list/2 — GET /organization/users
  # ---------------------------------------------------------------------------

  describe "list/2 (GET /organization/users)" do
    test "lists the organization's users" do
      stub_json(200, Fixtures.sample_users_list())

      assert {:ok, result} = ExOpenAI.list_users(client())
      assert [%{"id" => @user_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/organization/users")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "forwards query params" do
      stub_json(200, Fixtures.sample_users_list())

      assert {:ok, _result} =
               ExOpenAI.list_users(client(), params: [limit: 20, after: [@user_id]])

      conn = assert_stubbed_request("GET", "/v1/organization/users")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert conn.query_string =~ "limit=20"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} = Users.list(client())
    end

    test "overrides the organization and project headers per request" do
      stub_json(200, Fixtures.sample_users_list())

      assert {:ok, _result} =
               Users.list(client(),
                 organization: "org_per_request",
                 project: "proj_per_request"
               )

      conn = assert_stubbed_request("GET", "/v1/organization/users")
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve/3 — GET /organization/users/{user_id}
  # ---------------------------------------------------------------------------

  describe "retrieve/3 (GET /organization/users/{user_id})" do
    test "retrieves a user" do
      stub_json(200, Fixtures.sample_user())

      assert {:ok, user} = ExOpenAI.retrieve_user(client(), @user_id)
      assert user["id"] == @user_id

      conn = assert_stubbed_request("GET", "/v1/organization/users/user_test_123")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Users.retrieve(client(), "user_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # update/4 — POST /organization/users/{user_id}
  # ---------------------------------------------------------------------------

  describe "update/4 (POST /organization/users/{user_id})" do
    test "modifies a user" do
      stub_json(200, Fixtures.sample_user())

      params = %{"role" => "admin"}

      assert {:ok, user} = ExOpenAI.update_user(client(), @user_id, params)
      assert user["id"] == @user_id

      conn = assert_stubbed_request("POST", "/v1/organization/users/user_test_123")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Users.update(client(), "user_missing", %{})
    end
  end

  # ---------------------------------------------------------------------------
  # delete/3 — DELETE /organization/users/{user_id}
  # ---------------------------------------------------------------------------

  describe "delete/3 (DELETE /organization/users/{user_id})" do
    test "deletes a user" do
      stub_json(200, Fixtures.sample_deleted_user())

      assert {:ok, deleted} = ExOpenAI.delete_user(client(), @user_id)
      assert deleted["deleted"] == true

      conn = assert_stubbed_request("DELETE", "/v1/organization/users/user_test_123")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = Users.delete(client(), "user_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # list_user_roles/3 — GET /organization/users/{user_id}/roles
  # ---------------------------------------------------------------------------

  describe "list_user_roles/3 (GET /organization/users/{user_id}/roles)" do
    test "lists a user's role assignments" do
      stub_json(200, Fixtures.sample_user_role_assignments_list())

      assert {:ok, result} = ExOpenAI.list_user_roles(client(), @user_id)
      assert [%{"id" => "urole_test_123"}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/organization/users/user_test_123/roles")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Users.list_user_roles(client(), "user_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # assign_user_role/4 — POST /organization/users/{user_id}/roles
  # ---------------------------------------------------------------------------

  describe "assign_user_role/4 (POST /organization/users/{user_id}/roles)" do
    test "assigns an organization role to a user" do
      stub_json(200, Fixtures.sample_user_role_assignment())

      params = %{"role_id" => @role_id}

      assert {:ok, assignment} = ExOpenAI.assign_user_role(client(), @user_id, params)
      assert assignment["user_id"] == @user_id
      assert assignment["role_id"] == @role_id

      conn = assert_stubbed_request("POST", "/v1/organization/users/user_test_123/roles")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Users.assign_user_role(client(), "user_missing", %{"role_id" => @role_id})
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_user_role/4
  # ---------------------------------------------------------------------------

  describe "retrieve_user_role/4 (GET /organization/users/{user_id}/roles/{role_id})" do
    test "retrieves a user's organization role" do
      stub_json(200, Fixtures.sample_user_role_assignment())

      assert {:ok, assignment} = ExOpenAI.retrieve_user_role(client(), @user_id, @role_id)
      assert assignment["role_id"] == @role_id

      conn =
        assert_stubbed_request("GET", "/v1/organization/users/user_test_123/roles/role_test_123")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Users.retrieve_user_role(client(), @user_id, "role_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # unassign_user_role/4
  # ---------------------------------------------------------------------------

  describe "unassign_user_role/4 (DELETE /organization/users/{user_id}/roles/{role_id})" do
    test "unassigns an organization role from a user" do
      stub_json(200, Fixtures.sample_deleted_user_role_assignment())

      assert {:ok, deleted} = ExOpenAI.unassign_user_role(client(), @user_id, @role_id)
      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request(
          "DELETE",
          "/v1/organization/users/user_test_123/roles/role_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Users.unassign_user_role(client(), @user_id, "role_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # list_project_users/3
  # ---------------------------------------------------------------------------

  describe "list_project_users/3 (GET /organization/projects/{project_id}/users)" do
    test "lists a project's users" do
      stub_json(200, Fixtures.sample_users_list())

      assert {:ok, result} = ExOpenAI.list_project_users(client(), @project_id)
      assert [%{"id" => @user_id}] = result["data"]

      conn =
        assert_stubbed_request("GET", "/v1/organization/projects/proj_test_123/users")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Users.list_project_users(client(), "proj_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # create_project_user/4
  # ---------------------------------------------------------------------------

  describe "create_project_user/4 (POST /organization/projects/{project_id}/users)" do
    test "creates a project user" do
      stub_json(200, Fixtures.sample_user())

      params = %{"email" => "member@example.com"}

      assert {:ok, user} = ExOpenAI.create_project_user(client(), @project_id, params)
      assert user["id"] == @user_id

      conn =
        assert_stubbed_request("POST", "/v1/organization/projects/proj_test_123/users")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Users.create_project_user(client(), @project_id, %{})
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_project_user/4
  # ---------------------------------------------------------------------------

  describe "retrieve_project_user/4 (GET /organization/projects/{project_id}/users/{user_id})" do
    test "retrieves a project user" do
      stub_json(200, Fixtures.sample_user())

      assert {:ok, user} = ExOpenAI.retrieve_project_user(client(), @project_id, @user_id)
      assert user["id"] == @user_id

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/organization/projects/proj_test_123/users/user_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Users.retrieve_project_user(client(), "proj_missing", @user_id)
    end
  end

  # ---------------------------------------------------------------------------
  # update_project_user/5
  # ---------------------------------------------------------------------------

  describe "update_project_user/5 (POST /organization/projects/{project_id}/users/{user_id})" do
    test "modifies a project user" do
      stub_json(200, Fixtures.sample_user())

      params = %{"role" => "viewer"}

      assert {:ok, user} = ExOpenAI.update_project_user(client(), @project_id, @user_id, params)
      assert user["id"] == @user_id

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/organization/projects/proj_test_123/users/user_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Users.update_project_user(client(), "proj_missing", @user_id, %{})
    end
  end

  # ---------------------------------------------------------------------------
  # delete_project_user/4
  # ---------------------------------------------------------------------------

  describe "delete_project_user/4 (DELETE /organization/projects/{project_id}/users/{user_id})" do
    test "deletes a project user" do
      stub_json(200, Fixtures.sample_deleted_user())

      assert {:ok, deleted} = ExOpenAI.delete_project_user(client(), @project_id, @user_id)
      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request(
          "DELETE",
          "/v1/organization/projects/proj_test_123/users/user_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Users.delete_project_user(client(), "proj_missing", @user_id)
    end
  end

  # ---------------------------------------------------------------------------
  # list_project_user_roles/4
  # ---------------------------------------------------------------------------

  describe "list_project_user_roles/4 (GET /projects/{project_id}/users/{user_id}/roles)" do
    test "lists a project user's role assignments" do
      stub_json(200, Fixtures.sample_user_role_assignments_list())

      assert {:ok, result} = ExOpenAI.list_project_user_roles(client(), @project_id, @user_id)
      assert [%{"id" => "urole_test_123"}] = result["data"]

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/projects/proj_test_123/users/user_test_123/roles"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Users.list_project_user_roles(client(), "proj_missing", @user_id)
    end
  end

  # ---------------------------------------------------------------------------
  # assign_project_user_role/5
  # ---------------------------------------------------------------------------

  describe "assign_project_user_role/5 (POST /projects/{project_id}/users/{user_id}/roles)" do
    test "assigns a project role to a user" do
      stub_json(200, Fixtures.sample_user_role_assignment())

      params = %{"role_id" => @role_id}

      assert {:ok, assignment} =
               ExOpenAI.assign_project_user_role(client(), @project_id, @user_id, params)

      assert assignment["role_id"] == @role_id

      conn =
        assert_stubbed_request("POST", "/v1/projects/proj_test_123/users/user_test_123/roles")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Users.assign_project_user_role(
                 client(),
                 "proj_missing",
                 @user_id,
                 %{"role_id" => @role_id}
               )
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_project_user_role/5
  # ---------------------------------------------------------------------------

  describe "retrieve_project_user_role/5 (GET /projects/{project_id}/users/{user_id}/roles/{role_id})" do
    test "retrieves a project user role" do
      stub_json(200, Fixtures.sample_user_role_assignment())

      assert {:ok, assignment} =
               ExOpenAI.retrieve_project_user_role(
                 client(),
                 @project_id,
                 @user_id,
                 @role_id
               )

      assert assignment["role_id"] == @role_id

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/projects/proj_test_123/users/user_test_123/roles/role_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Users.retrieve_project_user_role(client(), "proj_missing", @user_id, @role_id)
    end
  end

  # ---------------------------------------------------------------------------
  # unassign_project_user_role/5
  # ---------------------------------------------------------------------------

  describe "unassign_project_user_role/5 (DELETE /projects/{project_id}/users/{user_id}/roles/{role_id})" do
    test "unassigns a project role from a user" do
      stub_json(200, Fixtures.sample_deleted_user_role_assignment())

      assert {:ok, deleted} =
               ExOpenAI.unassign_project_user_role(client(), @project_id, @user_id, @role_id)

      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request(
          "DELETE",
          "/v1/projects/proj_test_123/users/user_test_123/roles/role_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Users.unassign_project_user_role(
                 client(),
                 "proj_missing",
                 @user_id,
                 @role_id
               )
    end
  end
end

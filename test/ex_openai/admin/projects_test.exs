defmodule ExOpenAI.Admin.ProjectsTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Admin.Projects
  alias ExOpenAI.{Error, Fixtures}

  doctest ExOpenAI.Admin.Projects

  @stub_name :admin_projects_test_stub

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
  # list/2 — GET /organization/projects
  # ---------------------------------------------------------------------------

  describe "list/2 (GET /organization/projects)" do
    test "lists the organization's projects" do
      stub_json(200, Fixtures.sample_projects_list())

      assert {:ok, result} = ExOpenAI.list_projects(client())
      assert [%{"id" => @project_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/organization/projects")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "forwards query params" do
      stub_json(200, Fixtures.sample_projects_list())

      assert {:ok, _result} =
               ExOpenAI.list_projects(client(), params: [limit: 20, after: [@project_id]])

      conn = assert_stubbed_request("GET", "/v1/organization/projects")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert conn.query_string =~ "limit=20"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} =
               Projects.list(client())
    end

    test "overrides the organization and project headers per request" do
      stub_json(200, Fixtures.sample_projects_list())

      assert {:ok, _result} =
               Projects.list(client(),
                 organization: "org_per_request",
                 project: "proj_per_request"
               )

      conn = assert_stubbed_request("GET", "/v1/organization/projects")
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # create/3 — POST /organization/projects
  # ---------------------------------------------------------------------------

  describe "create/3 (POST /organization/projects)" do
    test "creates a project" do
      stub_json(200, Fixtures.sample_project())

      params = %{"name" => "staging", "description" => "Staging project"}

      assert {:ok, project} = ExOpenAI.create_project(client(), params)
      assert project["id"] == @project_id

      conn = assert_stubbed_request("POST", "/v1/organization/projects")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Projects.create(client(), %{})
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve/3 — GET /organization/projects/{project_id}
  # ---------------------------------------------------------------------------

  describe "retrieve/3 (GET /organization/projects/{project_id})" do
    test "retrieves a project" do
      stub_json(200, Fixtures.sample_project())

      assert {:ok, project} = ExOpenAI.retrieve_project(client(), @project_id)
      assert project["id"] == @project_id

      conn = assert_stubbed_request("GET", "/v1/organization/projects/proj_test_123")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Projects.retrieve(client(), "proj_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # update/4 — POST /organization/projects/{project_id}
  # ---------------------------------------------------------------------------

  describe "update/4 (POST /organization/projects/{project_id})" do
    test "updates a project" do
      stub_json(200, Fixtures.sample_project())

      params = %{"name" => "production"}

      assert {:ok, project} = ExOpenAI.update_project(client(), @project_id, params)
      assert project["id"] == @project_id

      conn = assert_stubbed_request("POST", "/v1/organization/projects/proj_test_123")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Projects.update(client(), "proj_missing", %{})
    end
  end

  # ---------------------------------------------------------------------------
  # archive/3 — POST /organization/projects/{project_id}/archive
  # ---------------------------------------------------------------------------

  describe "archive/3 (POST /organization/projects/{project_id}/archive)" do
    test "archives a project" do
      stub_json(200, Fixtures.sample_archived_project())

      assert {:ok, project} = ExOpenAI.archive_project(client(), @project_id)
      assert project["status"] == "archived"

      conn = assert_stubbed_request("POST", "/v1/organization/projects/proj_test_123/archive")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      # The archive endpoint takes no body.
      assert read_body(conn) == ""
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Projects.archive(client(), "proj_missing")
    end
  end
end

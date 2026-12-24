defmodule ExOpenAI.Admin.DataRetentionTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Admin.DataRetention
  alias ExOpenAI.{Error, Fixtures}

  doctest ExOpenAI.Admin.DataRetention

  @stub_name :admin_data_retention_test_stub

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
  # get/2 — GET /organization/data_retention
  # ---------------------------------------------------------------------------

  describe "get/2 (GET /organization/data_retention)" do
    test "retrieves the organization data retention settings" do
      stub_json(200, Fixtures.sample_data_retention())

      assert {:ok, retention} = ExOpenAI.get_organization_data_retention(client())
      assert retention["object"] == "data_retention"
      assert retention["retention_days"] == 30

      conn = assert_stubbed_request("GET", "/v1/organization/data_retention")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "expands list query params and overrides the org/project headers per request" do
      stub_json(200, Fixtures.sample_data_retention())

      assert {:ok, _retention} =
               DataRetention.get(client(),
                 organization: "org_per_request",
                 project: "proj_per_request",
                 params: [limit: 25, after: ["dr_a", "dr_b"]]
               )

      conn = assert_stubbed_request("GET", "/v1/organization/data_retention")
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
      assert conn.query_string =~ "limit=25"
      assert conn.query_string =~ "after=dr_a"
      assert conn.query_string =~ "after=dr_b"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} =
               DataRetention.get(client())
    end
  end

  # ---------------------------------------------------------------------------
  # update/3 — POST /organization/data_retention
  # ---------------------------------------------------------------------------

  describe "update/3 (POST /organization/data_retention)" do
    test "updates the organization data retention settings" do
      stub_json(200, Fixtures.sample_data_retention())

      params = %{"retention_days" => 90, "zero_data_retention" => true}

      assert {:ok, retention} = ExOpenAI.update_organization_data_retention(client(), params)
      assert retention["object"] == "data_retention"

      conn = assert_stubbed_request("POST", "/v1/organization/data_retention")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               DataRetention.update(client(), %{"retention_days" => -1})
    end
  end

  # ---------------------------------------------------------------------------
  # get_project/3 — GET /organization/projects/{project_id}/data_retention
  # ---------------------------------------------------------------------------

  describe "get_project/3 (GET /organization/projects/{project_id}/data_retention)" do
    test "retrieves a project's data retention settings" do
      stub_json(200, Fixtures.sample_data_retention())

      assert {:ok, retention} = ExOpenAI.get_project_data_retention(client(), @project_id)
      assert retention["object"] == "data_retention"

      conn =
        assert_stubbed_request("GET", "/v1/organization/projects/proj_test_123/data_retention")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               DataRetention.get_project(client(), "proj_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # update_project/4 — POST .../data_retention
  # ---------------------------------------------------------------------------

  describe "update_project/4 (POST /organization/projects/{project_id}/data_retention)" do
    test "updates a project's data retention settings" do
      stub_json(200, Fixtures.sample_data_retention())

      params = %{"retention_days" => 60, "zero_data_retention" => false}

      assert {:ok, retention} =
               ExOpenAI.update_project_data_retention(client(), @project_id, params)

      assert retention["object"] == "data_retention"

      conn =
        assert_stubbed_request("POST", "/v1/organization/projects/proj_test_123/data_retention")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               DataRetention.update_project(client(), "proj_missing", %{})
    end
  end
end

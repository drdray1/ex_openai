defmodule ExOpenAI.Admin.ApiKeysTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Admin.ApiKeys
  alias ExOpenAI.{Error, Fixtures}

  doctest ExOpenAI.Admin.ApiKeys

  @stub_name :admin_api_keys_test_stub

  @project_id "proj_test_123"
  @key_id "ak_test_123"
  @project_key_id "pak_test_123"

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
  # list/2 — GET /organization/admin_api_keys
  # ---------------------------------------------------------------------------

  describe "list/2 (GET /organization/admin_api_keys)" do
    test "lists all organization and project API keys" do
      stub_json(200, Fixtures.sample_admin_api_keys_list())

      assert {:ok, result} = ExOpenAI.list_admin_api_keys(client())
      assert result["object"] == "list"
      assert [%{"id" => @key_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/organization/admin_api_keys")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert conn.query_string == ""
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} =
               ApiKeys.list(client())
    end

    test "expands list query params and overrides the org/project headers per request" do
      stub_json(200, Fixtures.sample_admin_api_keys_list())

      assert {:ok, _result} =
               ApiKeys.list(client(),
                 organization: "org_per_request",
                 project: "proj_per_request",
                 params: [limit: 25, after: ["ak_a", "ak_b"]]
               )

      conn = assert_stubbed_request("GET", "/v1/organization/admin_api_keys")
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
      assert conn.query_string =~ "limit=25"
      assert conn.query_string =~ "after=ak_a"
      assert conn.query_string =~ "after=ak_b"
    end
  end

  # ---------------------------------------------------------------------------
  # create/3 — POST /organization/admin_api_keys
  # ---------------------------------------------------------------------------

  describe "create/3 (POST /organization/admin_api_keys)" do
    test "creates an admin API key" do
      stub_json(200, Fixtures.sample_admin_api_key_record())

      params = %{"name" => "New admin key"}

      assert {:ok, key} = ExOpenAI.create_admin_api_key(client(), params)
      assert key["id"] == @key_id

      conn = assert_stubbed_request("POST", "/v1/organization/admin_api_keys")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               ApiKeys.create(client(), %{})
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve/3 — GET /organization/admin_api_keys/{key_id}
  # ---------------------------------------------------------------------------

  describe "retrieve/3 (GET /organization/admin_api_keys/{key_id})" do
    test "retrieves an admin API key" do
      stub_json(200, Fixtures.sample_admin_api_key_record())

      assert {:ok, key} = ExOpenAI.retrieve_admin_api_key(client(), @key_id)
      assert key["id"] == @key_id

      conn = assert_stubbed_request("GET", "/v1/organization/admin_api_keys/ak_test_123")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               ApiKeys.retrieve(client(), "ak_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # delete/3 — DELETE /organization/admin_api_keys/{key_id}
  # ---------------------------------------------------------------------------

  describe "delete/3 (DELETE /organization/admin_api_keys/{key_id})" do
    test "deletes an admin API key" do
      stub_json(200, Fixtures.sample_deleted_admin_api_key())

      assert {:ok, deleted} = ExOpenAI.delete_admin_api_key(client(), @key_id)
      assert deleted["deleted"] == true

      conn = assert_stubbed_request("DELETE", "/v1/organization/admin_api_keys/ak_test_123")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               ApiKeys.delete(client(), "ak_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # list_project_api_keys/3 — GET /organization/projects/{project_id}/api_keys
  # ---------------------------------------------------------------------------

  describe "list_project_api_keys/3 (GET /organization/projects/{project_id}/api_keys)" do
    test "lists a project's API keys" do
      stub_json(200, Fixtures.sample_project_api_keys_list())

      assert {:ok, result} = ExOpenAI.list_project_api_keys(client(), @project_id)
      assert [%{"id" => @project_key_id}] = result["data"]

      conn =
        assert_stubbed_request("GET", "/v1/organization/projects/proj_test_123/api_keys")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               ApiKeys.list_project_api_keys(client(), "proj_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_project_api_key/4 — GET .../api_keys/{api_key_id}
  # ---------------------------------------------------------------------------

  describe "retrieve_project_api_key/4 (GET /organization/projects/{project_id}/api_keys/{api_key_id})" do
    test "retrieves a project API key" do
      stub_json(200, Fixtures.sample_project_api_key_record())

      assert {:ok, key} =
               ExOpenAI.retrieve_project_api_key(client(), @project_id, @project_key_id)

      assert key["id"] == @project_key_id

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/organization/projects/proj_test_123/api_keys/pak_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               ApiKeys.retrieve_project_api_key(client(), @project_id, "pak_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # update_project_api_key/5 — POST .../api_keys/{api_key_id}
  # ---------------------------------------------------------------------------

  describe "update_project_api_key/5 (POST /organization/projects/{project_id}/api_keys/{api_key_id})" do
    test "updates a project API key" do
      stub_json(200, Fixtures.sample_project_api_key_record())

      params = %{"name" => "Renamed project key"}

      assert {:ok, key} =
               ExOpenAI.update_project_api_key(client(), @project_id, @project_key_id, params)

      assert key["id"] == @project_key_id

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/organization/projects/proj_test_123/api_keys/pak_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               ApiKeys.update_project_api_key(client(), @project_id, "pak_missing", %{})
    end
  end

  # ---------------------------------------------------------------------------
  # delete_project_api_key/4 — DELETE .../api_keys/{api_key_id}
  # ---------------------------------------------------------------------------

  describe "delete_project_api_key/4 (DELETE /organization/projects/{project_id}/api_keys/{api_key_id})" do
    test "deletes a project API key" do
      stub_json(200, Fixtures.sample_deleted_project_api_key())

      assert {:ok, deleted} =
               ExOpenAI.delete_project_api_key(client(), @project_id, @project_key_id)

      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request(
          "DELETE",
          "/v1/organization/projects/proj_test_123/api_keys/pak_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               ApiKeys.delete_project_api_key(client(), @project_id, "pak_missing")
    end
  end
end

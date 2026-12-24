defmodule ExOpenAI.Admin.ServiceAccountsTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Admin.ServiceAccounts
  alias ExOpenAI.{Error, Fixtures}

  doctest ExOpenAI.Admin.ServiceAccounts

  @stub_name :admin_service_accounts_test_stub

  @project_id "proj_test_123"
  @service_account_id "sa_test_123"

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
  # list_project_service_accounts/3
  # ---------------------------------------------------------------------------

  describe "list_project_service_accounts/3 (GET /organization/projects/{project_id}/service_accounts)" do
    test "lists a project's service accounts" do
      stub_json(200, Fixtures.sample_project_service_accounts_list())

      assert {:ok, result} = ExOpenAI.list_project_service_accounts(client(), @project_id)
      assert [%{"id" => @service_account_id}] = result["data"]

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/organization/projects/proj_test_123/service_accounts"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               ServiceAccounts.list_project_service_accounts(client(), "proj_missing")
    end

    test "expands list query params and overrides the org/project headers per request" do
      stub_json(200, Fixtures.sample_project_service_accounts_list())

      assert {:ok, _result} =
               ServiceAccounts.list_project_service_accounts(client(), @project_id,
                 organization: "org_per_request",
                 project: "proj_per_request",
                 params: [limit: 25, after: ["sa_a", "sa_b"]]
               )

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/organization/projects/proj_test_123/service_accounts"
        )

      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
      assert conn.query_string =~ "limit=25"
      assert conn.query_string =~ "after=sa_a"
      assert conn.query_string =~ "after=sa_b"
    end
  end

  # ---------------------------------------------------------------------------
  # create_project_service_account/4
  # ---------------------------------------------------------------------------

  describe "create_project_service_account/4 (POST /organization/projects/{project_id}/service_accounts)" do
    test "creates a project service account" do
      stub_json(200, Fixtures.sample_service_account())

      params = %{"name" => "batch-runner"}

      assert {:ok, account} =
               ExOpenAI.create_project_service_account(client(), @project_id, params)

      assert account["id"] == @service_account_id

      conn =
        assert_stubbed_request("POST", "/v1/organization/projects/proj_test_123/service_accounts")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               ServiceAccounts.create_project_service_account(client(), @project_id, %{})
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_project_service_account/4
  # ---------------------------------------------------------------------------

  describe "retrieve_project_service_account/4 (GET /organization/projects/{project_id}/service_accounts/{service_account_id})" do
    test "retrieves a project service account" do
      stub_json(200, Fixtures.sample_service_account())

      assert {:ok, account} =
               ExOpenAI.retrieve_project_service_account(
                 client(),
                 @project_id,
                 @service_account_id
               )

      assert account["id"] == @service_account_id

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/organization/projects/proj_test_123/service_accounts/sa_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               ServiceAccounts.retrieve_project_service_account(
                 client(),
                 @project_id,
                 "sa_missing"
               )
    end
  end

  # ---------------------------------------------------------------------------
  # update_project_service_account/5
  # ---------------------------------------------------------------------------

  describe "update_project_service_account/5 (POST /organization/projects/{project_id}/service_accounts/{service_account_id})" do
    test "updates a project service account" do
      stub_json(200, Fixtures.sample_service_account())

      params = %{"name" => "batch-runner-2"}

      assert {:ok, account} =
               ExOpenAI.update_project_service_account(
                 client(),
                 @project_id,
                 @service_account_id,
                 params
               )

      assert account["id"] == @service_account_id

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/organization/projects/proj_test_123/service_accounts/sa_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               ServiceAccounts.update_project_service_account(
                 client(),
                 @project_id,
                 "sa_missing",
                 %{}
               )
    end
  end

  # ---------------------------------------------------------------------------
  # delete_project_service_account/4
  # ---------------------------------------------------------------------------

  describe "delete_project_service_account/4 (DELETE /organization/projects/{project_id}/service_accounts/{service_account_id})" do
    test "deletes a project service account" do
      stub_json(200, Fixtures.sample_deleted_service_account())

      assert {:ok, deleted} =
               ExOpenAI.delete_project_service_account(client(), @project_id, @service_account_id)

      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request(
          "DELETE",
          "/v1/organization/projects/proj_test_123/service_accounts/sa_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               ServiceAccounts.delete_project_service_account(client(), @project_id, "sa_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # create_service_account_api_key/5
  # ---------------------------------------------------------------------------

  describe "create_service_account_api_key/5 (POST /organization/projects/{project_id}/service_accounts/{service_account_id}/api_keys)" do
    test "creates an API key for a service account" do
      stub_json(200, Fixtures.sample_service_account_api_key())

      params = %{"name" => "key"}

      assert {:ok, api_key} =
               ExOpenAI.create_service_account_api_key(
                 client(),
                 @project_id,
                 @service_account_id,
                 params
               )

      assert api_key["id"] == "sak_test_123"
      assert api_key["service_account_id"] == @service_account_id

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/organization/projects/proj_test_123/service_accounts/sa_test_123/api_keys"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               ServiceAccounts.create_service_account_api_key(
                 client(),
                 @project_id,
                 "sa_missing",
                 %{"name" => "key"}
               )
    end
  end
end

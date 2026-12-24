defmodule ExOpenAI.Admin.WorkloadIdentityTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Admin.WorkloadIdentity
  alias ExOpenAI.{Error, Fixtures}

  doctest ExOpenAI.Admin.WorkloadIdentity

  @stub_name :admin_workload_identity_test_stub

  @provider_id "wip_test_123"
  @rule_id "wir_test_123"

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
  # list_workload_identity_providers/2
  # ---------------------------------------------------------------------------

  describe "list_workload_identity_providers/2 (GET /organization/workload_identity_providers)" do
    test "lists the organization's workload identity providers" do
      stub_json(200, Fixtures.sample_workload_identity_providers_list())

      assert {:ok, result} = ExOpenAI.list_workload_identity_providers(client())
      assert [%{"id" => @provider_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/organization/workload_identity_providers")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} =
               WorkloadIdentity.list_workload_identity_providers(client())
    end

    test "expands list query params and overrides the org/project headers per request" do
      stub_json(200, Fixtures.sample_workload_identity_providers_list())

      assert {:ok, _result} =
               WorkloadIdentity.list_workload_identity_providers(client(),
                 organization: "org_per_request",
                 project: "proj_per_request",
                 params: [limit: 25, after: ["wip_a", "wip_b"]]
               )

      conn = assert_stubbed_request("GET", "/v1/organization/workload_identity_providers")
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
      assert conn.query_string =~ "limit=25"
      assert conn.query_string =~ "after=wip_a"
      assert conn.query_string =~ "after=wip_b"
    end
  end

  # ---------------------------------------------------------------------------
  # create_workload_identity_provider/3
  # ---------------------------------------------------------------------------

  describe "create_workload_identity_provider/3 (POST /organization/workload_identity_providers)" do
    test "creates a workload identity provider" do
      stub_json(200, Fixtures.sample_workload_identity_provider())

      params = %{
        "display_name" => "GitHub Actions",
        "issuer" => "https://token.actions.githubusercontent.com"
      }

      assert {:ok, provider} = ExOpenAI.create_workload_identity_provider(client(), params)
      assert provider["id"] == @provider_id

      conn = assert_stubbed_request("POST", "/v1/organization/workload_identity_providers")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               WorkloadIdentity.create_workload_identity_provider(client(), %{})
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_workload_identity_provider/3
  # ---------------------------------------------------------------------------

  describe "retrieve_workload_identity_provider/3 (GET /organization/workload_identity_providers/{workload_identity_provider_id})" do
    test "retrieves a workload identity provider" do
      stub_json(200, Fixtures.sample_workload_identity_provider())

      assert {:ok, provider} =
               ExOpenAI.retrieve_workload_identity_provider(client(), @provider_id)

      assert provider["id"] == @provider_id

      conn =
        assert_stubbed_request("GET", "/v1/organization/workload_identity_providers/wip_test_123")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               WorkloadIdentity.retrieve_workload_identity_provider(client(), "wip_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # update_workload_identity_provider/4
  # ---------------------------------------------------------------------------

  describe "update_workload_identity_provider/4 (POST /organization/workload_identity_providers/{workload_identity_provider_id})" do
    test "updates a workload identity provider" do
      stub_json(200, Fixtures.sample_workload_identity_provider())

      params = %{"display_name" => "GitHub Actions (prod)"}

      assert {:ok, provider} =
               ExOpenAI.update_workload_identity_provider(client(), @provider_id, params)

      assert provider["id"] == @provider_id

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/organization/workload_identity_providers/wip_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               WorkloadIdentity.update_workload_identity_provider(client(), "wip_missing", %{})
    end
  end

  # ---------------------------------------------------------------------------
  # delete_workload_identity_provider/3
  # ---------------------------------------------------------------------------

  describe "delete_workload_identity_provider/3 (DELETE /organization/workload_identity_providers/{workload_identity_provider_id})" do
    test "deletes a workload identity provider" do
      stub_json(200, Fixtures.sample_deleted_workload_identity_provider())

      assert {:ok, deleted} = ExOpenAI.delete_workload_identity_provider(client(), @provider_id)
      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request(
          "DELETE",
          "/v1/organization/workload_identity_providers/wip_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               WorkloadIdentity.delete_workload_identity_provider(client(), "wip_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # list_workload_identity_federation_rules/3
  # ---------------------------------------------------------------------------

  describe "list_workload_identity_federation_rules/3 (GET /organization/workload_identity_providers/{workload_identity_provider_id}/federation_rules)" do
    test "lists a provider's federation rules" do
      stub_json(200, Fixtures.sample_workload_identity_federation_rules_list())

      assert {:ok, result} =
               ExOpenAI.list_workload_identity_federation_rules(client(), @provider_id)

      assert [%{"id" => @rule_id}] = result["data"]

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/organization/workload_identity_providers/wip_test_123/federation_rules"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown provider" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               WorkloadIdentity.list_workload_identity_federation_rules(client(), "wip_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # create_workload_identity_federation_rule/4
  # ---------------------------------------------------------------------------

  describe "create_workload_identity_federation_rule/4 (POST /organization/workload_identity_providers/{workload_identity_provider_id}/federation_rules)" do
    test "creates a federation rule" do
      stub_json(200, Fixtures.sample_workload_identity_federation_rule())

      params = %{"name" => "deploy"}

      assert {:ok, rule} =
               ExOpenAI.create_workload_identity_federation_rule(client(), @provider_id, params)

      assert rule["id"] == @rule_id

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/organization/workload_identity_providers/wip_test_123/federation_rules"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               WorkloadIdentity.create_workload_identity_federation_rule(
                 client(),
                 @provider_id,
                 %{}
               )
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_workload_identity_federation_rule/4
  # ---------------------------------------------------------------------------

  describe "retrieve_workload_identity_federation_rule/4 (GET /organization/workload_identity_providers/{workload_identity_provider_id}/federation_rules/{workload_identity_federation_rule_id})" do
    test "retrieves a federation rule" do
      stub_json(200, Fixtures.sample_workload_identity_federation_rule())

      assert {:ok, rule} =
               ExOpenAI.retrieve_workload_identity_federation_rule(
                 client(),
                 @provider_id,
                 @rule_id
               )

      assert rule["id"] == @rule_id

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/organization/workload_identity_providers/wip_test_123/federation_rules/wir_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               WorkloadIdentity.retrieve_workload_identity_federation_rule(
                 client(),
                 @provider_id,
                 "wir_missing"
               )
    end
  end

  # ---------------------------------------------------------------------------
  # update_workload_identity_federation_rule/5
  # ---------------------------------------------------------------------------

  describe "update_workload_identity_federation_rule/5 (POST /organization/workload_identity_providers/{workload_identity_provider_id}/federation_rules/{workload_identity_federation_rule_id})" do
    test "updates a federation rule" do
      stub_json(200, Fixtures.sample_workload_identity_federation_rule())

      params = %{"enabled" => false}

      assert {:ok, rule} =
               ExOpenAI.update_workload_identity_federation_rule(
                 client(),
                 @provider_id,
                 @rule_id,
                 params
               )

      assert rule["id"] == @rule_id

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/organization/workload_identity_providers/wip_test_123/federation_rules/wir_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               WorkloadIdentity.update_workload_identity_federation_rule(
                 client(),
                 @provider_id,
                 "wir_missing",
                 %{}
               )
    end
  end

  # ---------------------------------------------------------------------------
  # delete_workload_identity_federation_rule/4
  # ---------------------------------------------------------------------------

  describe "delete_workload_identity_federation_rule/4 (DELETE /organization/workload_identity_providers/{workload_identity_provider_id}/federation_rules/{workload_identity_federation_rule_id})" do
    test "deletes a federation rule" do
      stub_json(200, Fixtures.sample_deleted_workload_identity_federation_rule())

      assert {:ok, deleted} =
               ExOpenAI.delete_workload_identity_federation_rule(client(), @provider_id, @rule_id)

      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request(
          "DELETE",
          "/v1/organization/workload_identity_providers/wip_test_123/federation_rules/wir_test_123"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               WorkloadIdentity.delete_workload_identity_federation_rule(
                 client(),
                 @provider_id,
                 "wir_missing"
               )
    end
  end
end

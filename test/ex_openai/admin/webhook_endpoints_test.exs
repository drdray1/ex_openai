defmodule ExOpenAI.Admin.WebhookEndpointsTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Admin.WebhookEndpoints
  alias ExOpenAI.{Error, Fixtures}

  doctest ExOpenAI.Admin.WebhookEndpoints

  @stub_name :admin_webhook_endpoints_test_stub

  @endpoint_id "orgwhce_test_123"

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
  # list_organization_webhook_endpoints/2 (GET /organization/webhook_endpoints)
  # ---------------------------------------------------------------------------

  describe "list_organization_webhook_endpoints/2 (GET /organization/webhook_endpoints)" do
    test "lists the organization's webhook endpoints" do
      stub_json(200, Fixtures.sample_organization_webhook_endpoints_list())

      assert {:ok, result} = ExOpenAI.list_organization_webhook_endpoints(client())
      assert [%{"id" => @endpoint_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/organization/webhook_endpoints")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} =
               WebhookEndpoints.list_organization_webhook_endpoints(client())
    end

    test "expands list query params and overrides the org/project headers per request" do
      stub_json(200, Fixtures.sample_organization_webhook_endpoints_list())

      assert {:ok, _result} =
               WebhookEndpoints.list_organization_webhook_endpoints(client(),
                 organization: "org_per_request",
                 project: "proj_per_request",
                 params: [limit: 25, after: ["orgwhce_a", "orgwhce_b"]]
               )

      conn = assert_stubbed_request("GET", "/v1/organization/webhook_endpoints")
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
      assert conn.query_string =~ "limit=25"
      assert conn.query_string =~ "after=orgwhce_a"
      assert conn.query_string =~ "after=orgwhce_b"
    end
  end

  # ---------------------------------------------------------------------------
  # create_organization_webhook_endpoint/3 (POST /organization/webhook_endpoints)
  # ---------------------------------------------------------------------------

  describe "create_organization_webhook_endpoint/3 (POST /organization/webhook_endpoints)" do
    test "creates an organization webhook endpoint" do
      stub_json(200, Fixtures.sample_organization_webhook_endpoint())

      params = %{
        "url" => "https://example.com/webhook",
        "events" => ["response.completed"]
      }

      assert {:ok, endpoint} = ExOpenAI.create_organization_webhook_endpoint(client(), params)
      assert endpoint["id"] == @endpoint_id

      conn = assert_stubbed_request("POST", "/v1/organization/webhook_endpoints")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               WebhookEndpoints.create_organization_webhook_endpoint(client(), %{})
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_organization_webhook_endpoint/3
  # ---------------------------------------------------------------------------

  describe "retrieve_organization_webhook_endpoint/3 (GET /organization/webhook_endpoints/{webhook_endpoint_id})" do
    test "retrieves an organization webhook endpoint" do
      stub_json(200, Fixtures.sample_organization_webhook_endpoint())

      assert {:ok, endpoint} =
               ExOpenAI.retrieve_organization_webhook_endpoint(client(), @endpoint_id)

      assert endpoint["id"] == @endpoint_id

      conn =
        assert_stubbed_request("GET", "/v1/organization/webhook_endpoints/orgwhce_test_123")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               WebhookEndpoints.retrieve_organization_webhook_endpoint(
                 client(),
                 "orgwhce_missing"
               )
    end
  end

  # ---------------------------------------------------------------------------
  # update_organization_webhook_endpoint/4
  # ---------------------------------------------------------------------------

  describe "update_organization_webhook_endpoint/4 (POST /organization/webhook_endpoints/{webhook_endpoint_id})" do
    test "updates an organization webhook endpoint" do
      stub_json(200, Fixtures.sample_organization_webhook_endpoint())

      params = %{"url" => "https://example.com/webhook-v2"}

      assert {:ok, endpoint} =
               ExOpenAI.update_organization_webhook_endpoint(client(), @endpoint_id, params)

      assert endpoint["id"] == @endpoint_id

      conn =
        assert_stubbed_request("POST", "/v1/organization/webhook_endpoints/orgwhce_test_123")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               WebhookEndpoints.update_organization_webhook_endpoint(
                 client(),
                 "orgwhce_missing",
                 %{}
               )
    end
  end

  # ---------------------------------------------------------------------------
  # delete_organization_webhook_endpoint/3
  # ---------------------------------------------------------------------------

  describe "delete_organization_webhook_endpoint/3 (DELETE /organization/webhook_endpoints/{webhook_endpoint_id})" do
    test "deletes an organization webhook endpoint" do
      stub_json(200, Fixtures.sample_deleted_organization_webhook_endpoint())

      assert {:ok, deleted} =
               ExOpenAI.delete_organization_webhook_endpoint(client(), @endpoint_id)

      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request("DELETE", "/v1/organization/webhook_endpoints/orgwhce_test_123")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               WebhookEndpoints.delete_organization_webhook_endpoint(client(), "orgwhce_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # rotate_organization_webhook_endpoint_secret/4
  # ---------------------------------------------------------------------------

  describe "rotate_organization_webhook_endpoint_secret/4 (POST /organization/webhook_endpoints/{webhook_endpoint_id}/rotate_secret)" do
    test "rotates an organization webhook endpoint's signing secret" do
      stub_json(200, Fixtures.sample_rotated_organization_webhook_endpoint())

      assert {:ok, endpoint} =
               ExOpenAI.rotate_organization_webhook_endpoint_secret(client(), @endpoint_id)

      assert endpoint["secret"] == "whsec_org_rotated_456"

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/organization/webhook_endpoints/orgwhce_test_123/rotate_secret"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "rotates with an explicit empty payload and a per-request org override" do
      stub_json(200, Fixtures.sample_rotated_organization_webhook_endpoint())

      assert {:ok, endpoint} =
               ExOpenAI.rotate_organization_webhook_endpoint_secret(
                 client(),
                 @endpoint_id,
                 %{},
                 organization: "org_per_request"
               )

      assert endpoint["secret"] == "whsec_org_rotated_456"

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/organization/webhook_endpoints/orgwhce_test_123/rotate_secret"
        )

      assert {"openai-organization", "org_per_request"} in conn.req_headers
    end

    test "accepts an explicit empty payload with default opts at both layers" do
      stub_json(200, Fixtures.sample_rotated_organization_webhook_endpoint())

      assert {:ok, endpoint} =
               ExOpenAI.rotate_organization_webhook_endpoint_secret(client(), @endpoint_id, %{})

      assert endpoint["secret"] == "whsec_org_rotated_456"

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/organization/webhook_endpoints/orgwhce_test_123/rotate_secret"
        )

      assert read_json_body(conn) == %{}

      assert {:ok, _endpoint} =
               WebhookEndpoints.rotate_organization_webhook_endpoint_secret(
                 client(),
                 @endpoint_id,
                 %{}
               )

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/organization/webhook_endpoints/orgwhce_test_123/rotate_secret"
        )

      assert read_json_body(conn) == %{}
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               WebhookEndpoints.rotate_organization_webhook_endpoint_secret(
                 client(),
                 "orgwhce_missing"
               )
    end
  end

  # ---------------------------------------------------------------------------
  # test_organization_webhook_endpoint/4
  # ---------------------------------------------------------------------------

  describe "test_organization_webhook_endpoint/4 (POST /organization/webhook_endpoints/{webhook_endpoint_id}/test)" do
    test "tests an organization webhook endpoint" do
      stub_json(200, Fixtures.sample_organization_webhook_endpoint_test())

      assert {:ok, result} =
               ExOpenAI.test_organization_webhook_endpoint(client(), @endpoint_id)

      assert result["delivered"] == true

      conn =
        assert_stubbed_request("POST", "/v1/organization/webhook_endpoints/orgwhce_test_123/test")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "tests with an explicit empty payload and a per-request org override" do
      stub_json(200, Fixtures.sample_organization_webhook_endpoint_test())

      assert {:ok, result} =
               ExOpenAI.test_organization_webhook_endpoint(
                 client(),
                 @endpoint_id,
                 %{},
                 organization: "org_per_request"
               )

      assert result["delivered"] == true

      conn =
        assert_stubbed_request("POST", "/v1/organization/webhook_endpoints/orgwhce_test_123/test")

      assert {"openai-organization", "org_per_request"} in conn.req_headers
    end

    test "accepts an explicit empty payload with default opts" do
      stub_json(200, Fixtures.sample_organization_webhook_endpoint_test())

      assert {:ok, result} =
               ExOpenAI.test_organization_webhook_endpoint(client(), @endpoint_id, %{})

      assert result["delivered"] == true

      conn =
        assert_stubbed_request("POST", "/v1/organization/webhook_endpoints/orgwhce_test_123/test")

      assert read_json_body(conn) == %{}
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               WebhookEndpoints.test_organization_webhook_endpoint(client(), "orgwhce_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # list_organization_webhook_event_types/2
  # ---------------------------------------------------------------------------

  describe "list_organization_webhook_event_types/2 (GET /organization/webhook_event_types)" do
    test "lists the organization's webhook event types" do
      stub_json(200, Fixtures.sample_organization_webhook_event_types_list())

      assert {:ok, result} = ExOpenAI.list_organization_webhook_event_types(client())
      assert [%{"event_type" => "response.completed"}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/organization/webhook_event_types")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} =
               WebhookEndpoints.list_organization_webhook_event_types(client())
    end
  end
end

defmodule ExOpenAI.WebhooksTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.{Error, Fixtures, Webhooks}

  @stub_name :webhooks_test_stub

  doctest Webhooks

  @webhook_endpoint_id "whsec_ep_test_123"

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp client(opts \\ []), do: Fixtures.test_client(@stub_name, opts)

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

  # The Standard Webhooks headers for a payload signed with the fixture
  # secret, as Plug.Conn.req_headers/1 returns them.
  defp signed_headers(body, secret, opts \\ []) do
    webhook_id = Keyword.get(opts, :webhook_id, "msg_evt_test_123")
    timestamp = Keyword.get(opts, :timestamp, to_string(System.system_time(:second)))
    signature = Fixtures.webhook_signature(body, webhook_id, timestamp, secret)

    Fixtures.webhook_headers(webhook_id, timestamp, "v1," <> signature)
  end

  # ---------------------------------------------------------------------------
  # list/2 — GET /webhook_endpoints
  # ---------------------------------------------------------------------------

  describe "list/2 (GET /webhook_endpoints)" do
    test "lists webhook endpoints" do
      stub_json(200, Fixtures.sample_webhook_endpoints_list())

      assert {:ok, endpoints} = Webhooks.list(client())
      assert endpoints["object"] == "list"
      assert [%{"id" => @webhook_endpoint_id}] = endpoints["data"]

      conn = assert_stubbed_request("GET", "/v1/webhook_endpoints")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "forwards scalar and list query params" do
      stub_json(200, Fixtures.sample_webhook_endpoints_list())

      assert {:ok, _endpoints} =
               Webhooks.list(client(),
                 params: [limit: 10, after: ["whsec_cursor_a", "whsec_cursor_b"]]
               )

      conn = assert_stubbed_request("GET", "/v1/webhook_endpoints")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert conn.query_string =~ "limit=10"
      assert conn.query_string =~ "after=whsec_cursor_a"
      assert conn.query_string =~ "after=whsec_cursor_b"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} = Webhooks.list(client())

      conn = assert_stubbed_request("GET", "/v1/webhook_endpoints")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # create/3 — POST /webhook_endpoints
  # ---------------------------------------------------------------------------

  describe "create/3 (POST /webhook_endpoints)" do
    test "creates a webhook endpoint and returns its one-time secret" do
      stub_json(200, Fixtures.sample_created_webhook_endpoint())

      params = %{
        "url" => "https://example.com/webhooks/openai",
        "description" => "Production endpoint",
        "events" => ["response.completed"]
      }

      assert {:ok, created} = Webhooks.create(client(), params)
      assert created["secret"] == Fixtures.webhook_signing_secret()

      conn = assert_stubbed_request("POST", "/v1/webhook_endpoints")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 400 for an invalid body to :api_error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error} = error} =
               Webhooks.create(client(), %{"events" => []})

      assert error.message == "Incorrect API key provided"

      conn = assert_stubbed_request("POST", "/v1/webhook_endpoints")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # get/3 — GET /webhook_endpoints/{webhook_endpoint_id}
  # ---------------------------------------------------------------------------

  describe "get/3 (GET /webhook_endpoints/{webhook_endpoint_id})" do
    test "retrieves a webhook endpoint" do
      stub_json(200, Fixtures.sample_webhook_endpoint())

      assert {:ok, endpoint} = Webhooks.get(client(), @webhook_endpoint_id)
      assert endpoint == Fixtures.sample_webhook_endpoint()

      conn = assert_stubbed_request("GET", "/v1/webhook_endpoints/whsec_ep_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 error to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Webhooks.get(client(), "whsec_ep_missing")

      assert_stubbed_request("GET", "/v1/webhook_endpoints/whsec_ep_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # update/4 — POST /webhook_endpoints/{webhook_endpoint_id}
  # ---------------------------------------------------------------------------

  describe "update/4 (POST /webhook_endpoints/{webhook_endpoint_id})" do
    test "updates a webhook endpoint" do
      stub_json(200, Fixtures.sample_webhook_endpoint())

      params = %{
        "url" => "https://example.com/webhooks/openai/v2",
        "events" => ["response.completed", "batch.completed"]
      }

      assert {:ok, updated} = Webhooks.update(client(), @webhook_endpoint_id, params)
      assert updated == Fixtures.sample_webhook_endpoint()

      conn = assert_stubbed_request("POST", "/v1/webhook_endpoints/whsec_ep_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      assert read_json_body(conn) == params
    end
  end

  # ---------------------------------------------------------------------------
  # delete/3 — DELETE /webhook_endpoints/{webhook_endpoint_id}
  # ---------------------------------------------------------------------------

  describe "delete/3 (DELETE /webhook_endpoints/{webhook_endpoint_id})" do
    test "deletes a webhook endpoint" do
      stub_json(200, %{
        "id" => @webhook_endpoint_id,
        "object" => "webhook.endpoint",
        "deleted" => true
      })

      assert {:ok, deleted} = Webhooks.delete(client(), @webhook_endpoint_id)
      assert deleted["deleted"] == true

      conn = assert_stubbed_request("DELETE", "/v1/webhook_endpoints/whsec_ep_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # rotate_secret/4 — POST /webhook_endpoints/{webhook_endpoint_id}/rotate_secret
  # ---------------------------------------------------------------------------

  describe "rotate_secret/4 (POST /webhook_endpoints/{id}/rotate_secret)" do
    test "rotates the signing secret without parameters" do
      stub_json(
        200,
        Fixtures.sample_created_webhook_endpoint(Fixtures.rotated_webhook_signing_secret())
      )

      assert {:ok, rotated} = Webhooks.rotate_secret(client(), @webhook_endpoint_id)
      assert rotated["secret"] == Fixtures.rotated_webhook_signing_secret()

      conn =
        assert_stubbed_request("POST", "/v1/webhook_endpoints/whsec_ep_test_123/rotate_secret")

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      # The default empty params are still sent as a JSON object.
      assert read_json_body(conn) == %{}
    end

    test "forwards request options" do
      stub_json(200, Fixtures.sample_created_webhook_endpoint())

      assert {:ok, _rotated} =
               Webhooks.rotate_secret(
                 client(),
                 @webhook_endpoint_id,
                 %{"webhook_url" => "https://example.com/hook"},
                 headers: [{"x-trace", "1"}]
               )

      conn =
        assert_stubbed_request("POST", "/v1/webhook_endpoints/whsec_ep_test_123/rotate_secret")

      assert {"x-trace", "1"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # test/4 — POST /webhook_endpoints/{webhook_endpoint_id}/test
  # ---------------------------------------------------------------------------

  describe "test/4 (POST /webhook_endpoints/{id}/test)" do
    test "sends a test event without parameters" do
      stub_json(200, %{"http_session" => %{"is_test" => true}})

      assert {:ok, %{"http_session" => session}} = Webhooks.test(client(), @webhook_endpoint_id)
      assert session["is_test"] == true

      conn = assert_stubbed_request("POST", "/v1/webhook_endpoints/whsec_ep_test_123/test")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_json_body(conn) == %{}
    end

    test "forwards the event through parameters" do
      stub_json(200, %{"http_session" => %{"is_test" => true}})

      params = %{"event" => "response.completed"}

      assert {:ok, _result} = Webhooks.test(client(), @webhook_endpoint_id, params)

      conn = assert_stubbed_request("POST", "/v1/webhook_endpoints/whsec_ep_test_123/test")
      assert read_json_body(conn) == params
    end
  end

  # ---------------------------------------------------------------------------
  # list_event_types/2 — GET /webhook_event_types
  # ---------------------------------------------------------------------------

  describe "list_event_types/2 (GET /webhook_event_types)" do
    test "lists the webhook event types" do
      stub_json(200, Fixtures.sample_webhook_event_types_list())

      assert {:ok, event_types} = Webhooks.list_event_types(client())
      assert event_types["object"] == "list"

      assert [%{"event" => "response.completed"}, %{"event" => "batch.completed"}] =
               event_types["data"]

      conn = assert_stubbed_request("GET", "/v1/webhook_event_types")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # Per-request options
  # ---------------------------------------------------------------------------

  describe "per-request options" do
    test "forwards :headers plus organization and project overrides" do
      stub_json(200, Fixtures.sample_webhook_endpoints_list())

      opts = [
        headers: [{"x-trace", "1"}],
        organization: "org_per_request",
        project: "proj_per_request"
      ]

      assert {:ok, _endpoints} = Webhooks.list(client(), opts)

      conn = assert_stubbed_request("GET", "/v1/webhook_endpoints")

      assert {"x-trace", "1"} in conn.req_headers
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
    end

    test "client-level organization and project headers are set per client" do
      stub_json(200, Fixtures.sample_webhook_endpoints_list())

      client = client(organization: "org_client", project: "proj_client")

      assert {:ok, _endpoints} = Webhooks.list(client)

      conn = assert_stubbed_request("GET", "/v1/webhook_endpoints")

      assert {"openai-organization", "org_client"} in conn.req_headers
      assert {"openai-project", "proj_client"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # Extraction helpers
  # ---------------------------------------------------------------------------

  describe "extract helpers" do
    test "extract_webhook_endpoints/1 reads data-keyed responses only" do
      assert [%{"id" => "whsec_1"}] =
               Webhooks.extract_webhook_endpoints(%{"data" => [%{"id" => "whsec_1"}]})

      assert Webhooks.extract_webhook_endpoints(%{}) == []
      assert Webhooks.extract_webhook_endpoints(%{"data" => "not-a-list"}) == []
    end

    test "extract_webhook_event_types/1 reads data-keyed responses only" do
      assert [%{"event" => "response.completed"}] =
               Webhooks.extract_webhook_event_types(%{
                 "data" => [%{"event" => "response.completed"}]
               })

      assert Webhooks.extract_webhook_event_types(%{}) == []
      assert Webhooks.extract_webhook_event_types(%{"data" => "not-a-list"}) == []
    end
  end

  # ---------------------------------------------------------------------------
  # verify_signature/4 — Standard Webhooks signature verification
  # ---------------------------------------------------------------------------

  describe "verify_signature/4" do
    test "verifies a payload signed with a whsec_-prefixed secret" do
      body = Fixtures.sample_webhook_event_body()
      secret = Fixtures.webhook_signing_secret()
      headers = signed_headers(body, secret)

      assert Webhooks.verify_signature(body, headers, secret) == :ok
    end

    test "verifies a payload signed with a secret without the prefix" do
      body = Fixtures.sample_webhook_event_body()
      secret = "raw-key-without-prefix!"
      headers = signed_headers(body, secret)

      assert Webhooks.verify_signature(body, headers, secret) == :ok
    end

    test "accepts a map of headers with mixed casing and atom keys" do
      body = Fixtures.sample_webhook_event_body()
      secret = Fixtures.webhook_signing_secret()
      timestamp = to_string(System.system_time(:second))

      signature =
        Fixtures.webhook_signature(
          body,
          "msg_evt_test_123",
          timestamp,
          secret
        )

      headers = %{
        "Webhook-Id" => "msg_evt_test_123",
        :"webhook-timestamp" => timestamp,
        "WEBHOOK-SIGNATURE" => "v1," <> signature
      }

      assert Webhooks.verify_signature(body, headers, secret) == :ok
    end

    test "accepts one of several v1 signatures (secret rotation window)" do
      body = Fixtures.sample_webhook_event_body()
      timestamp = to_string(System.system_time(:second))
      old_secret = Fixtures.rotated_webhook_signing_secret()
      new_secret = Fixtures.webhook_signing_secret()

      old_signature =
        Fixtures.webhook_signature(
          body,
          "msg_evt_test_123",
          timestamp,
          old_secret
        )

      new_signature =
        Fixtures.webhook_signature(
          body,
          "msg_evt_test_123",
          timestamp,
          new_secret
        )

      headers =
        Fixtures.webhook_headers(
          "msg_evt_test_123",
          timestamp,
          "v1," <> new_signature <> " v1," <> old_signature
        )

      assert Webhooks.verify_signature(body, headers, new_secret) == :ok
      assert Webhooks.verify_signature(body, headers, old_secret) == :ok
    end

    test "rejects a tampered payload" do
      body = Fixtures.sample_webhook_event_body()
      secret = Fixtures.webhook_signing_secret()
      headers = signed_headers(body, secret)

      tampered = body <> " "

      assert Webhooks.verify_signature(tampered, headers, secret) ==
               {:error, :no_matching_signature}
    end

    test "rejects a payload signed with the wrong secret" do
      body = Fixtures.sample_webhook_event_body()
      headers = signed_headers(body, Fixtures.rotated_webhook_signing_secret())

      assert Webhooks.verify_signature(body, headers, Fixtures.webhook_signing_secret()) ==
               {:error, :no_matching_signature}
    end

    test "rejects signature entries of other schemes (for example v0)" do
      body = Fixtures.sample_webhook_event_body()
      secret = Fixtures.webhook_signing_secret()
      timestamp = to_string(System.system_time(:second))

      signature =
        Fixtures.webhook_signature(
          body,
          "msg_evt_test_123",
          timestamp,
          secret
        )

      headers =
        Fixtures.webhook_headers(
          "msg_evt_test_123",
          timestamp,
          "v0," <> signature
        )

      assert Webhooks.verify_signature(body, headers, secret) == {:error, :no_matching_signature}
    end

    test "rejects a v1 signature whose encoding has the wrong length" do
      body = Fixtures.sample_webhook_event_body()
      secret = Fixtures.webhook_signing_secret()

      headers =
        Fixtures.webhook_headers(
          "msg_evt_test_123",
          to_string(System.system_time(:second)),
          "v1,short"
        )

      assert Webhooks.verify_signature(body, headers, secret) == {:error, :no_matching_signature}
    end

    test "reports the missing webhook-id header" do
      body = Fixtures.sample_webhook_event_body()
      secret = Fixtures.webhook_signing_secret()
      headers = signed_headers(body, secret) |> List.delete_at(0)

      assert Webhooks.verify_signature(body, headers, secret) == {:error, :missing_webhook_id}
    end

    test "ignores a webhook-id header with a non-binary value" do
      body = Fixtures.sample_webhook_event_body()
      secret = Fixtures.webhook_signing_secret()
      timestamp = to_string(System.system_time(:second))

      signature =
        Fixtures.webhook_signature(
          body,
          "msg_evt_test_123",
          timestamp,
          secret
        )

      headers = [
        {"webhook-id", 123},
        {"webhook-timestamp", timestamp},
        {"webhook-signature", "v1," <> signature}
      ]

      assert Webhooks.verify_signature(body, headers, secret) == {:error, :missing_webhook_id}
    end

    test "reports the missing webhook-timestamp header" do
      body = Fixtures.sample_webhook_event_body()
      secret = Fixtures.webhook_signing_secret()
      headers = signed_headers(body, secret) |> List.delete_at(1)

      assert Webhooks.verify_signature(body, headers, secret) ==
               {:error, :missing_webhook_timestamp}
    end

    test "reports the missing webhook-signature header" do
      body = Fixtures.sample_webhook_event_body()
      secret = Fixtures.webhook_signing_secret()
      headers = signed_headers(body, secret) |> List.delete_at(2)

      assert Webhooks.verify_signature(body, headers, secret) ==
               {:error, :missing_webhook_signature}
    end

    test "rejects a non-integer timestamp" do
      body = Fixtures.sample_webhook_event_body()
      secret = Fixtures.webhook_signing_secret()
      headers = Fixtures.webhook_headers("msg_evt_test_123", "not-a-number", "v1,whatever")

      assert Webhooks.verify_signature(body, headers, secret) == {:error, :invalid_timestamp}
    end

    test "rejects a timestamp older than the default tolerance" do
      body = Fixtures.sample_webhook_event_body()
      secret = Fixtures.webhook_signing_secret()

      stale_timestamp = to_string(System.system_time(:second) - 400)
      headers = signed_headers(body, secret, timestamp: stale_timestamp)

      assert Webhooks.verify_signature(body, headers, secret) ==
               {:error, :timestamp_out_of_tolerance}
    end

    test "honours a custom :tolerance option" do
      body = Fixtures.sample_webhook_event_body()
      secret = Fixtures.webhook_signing_secret()

      old_timestamp = to_string(System.system_time(:second) - 400)
      headers = signed_headers(body, secret, timestamp: old_timestamp)

      assert Webhooks.verify_signature(body, headers, secret) ==
               {:error, :timestamp_out_of_tolerance}

      assert Webhooks.verify_signature(body, headers, secret, tolerance: 600) == :ok
    end

    test "rejects a whsec_-prefixed secret that is not valid base64" do
      body = Fixtures.sample_webhook_event_body()
      headers = signed_headers(body, Fixtures.webhook_signing_secret())

      assert Webhooks.verify_signature(body, headers, "whsec_not base64!!") ==
               {:error, :invalid_secret}
    end
  end

  # The earlier describes cover behavior; this exercises every function's
  # exact method and path shapes in one pass.
  describe "path shapes" do
    test "every endpoint builds its exact path" do
      stub_json(200, Fixtures.sample_webhook_endpoints_list())

      assert {:ok, _endpoints} = Webhooks.list(client())

      assert_stubbed_request("GET", "/v1/webhook_endpoints")

      stub_json(200, Fixtures.sample_created_webhook_endpoint())

      assert {:ok, _endpoint} =
               Webhooks.create(client(), %{
                 "url" => "https://example.com/webhooks/openai",
                 "events" => ["response.completed"]
               })

      assert_stubbed_request("POST", "/v1/webhook_endpoints")

      stub_json(200, Fixtures.sample_webhook_endpoint())

      assert {:ok, _endpoint} = Webhooks.get(client(), @webhook_endpoint_id)

      assert_stubbed_request("GET", "/v1/webhook_endpoints/whsec_ep_test_123")

      stub_json(200, Fixtures.sample_webhook_endpoint())

      assert {:ok, _endpoint} =
               Webhooks.update(client(), @webhook_endpoint_id, %{"description" => "x"})

      assert_stubbed_request("POST", "/v1/webhook_endpoints/whsec_ep_test_123")

      stub_json(200, %{"id" => @webhook_endpoint_id, "deleted" => true})

      assert {:ok, _deleted} = Webhooks.delete(client(), @webhook_endpoint_id)

      assert_stubbed_request("DELETE", "/v1/webhook_endpoints/whsec_ep_test_123")

      stub_json(200, Fixtures.sample_created_webhook_endpoint())

      assert {:ok, _rotated} = Webhooks.rotate_secret(client(), @webhook_endpoint_id, %{})

      assert_stubbed_request("POST", "/v1/webhook_endpoints/whsec_ep_test_123/rotate_secret")

      stub_json(200, %{"http_session" => %{"is_test" => true}})

      assert {:ok, _result} = Webhooks.test(client(), @webhook_endpoint_id, %{"event" => "ping"})

      assert_stubbed_request("POST", "/v1/webhook_endpoints/whsec_ep_test_123/test")

      stub_json(200, Fixtures.sample_webhook_event_types_list())

      assert {:ok, _event_types} = Webhooks.list_event_types(client())

      assert_stubbed_request("GET", "/v1/webhook_event_types")
    end
  end
end

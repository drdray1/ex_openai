defmodule ExOpenAI.Admin.ExternalKeysTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Admin.ExternalKeys
  alias ExOpenAI.{Error, Fixtures}

  doctest ExOpenAI.Admin.ExternalKeys

  @stub_name :admin_external_keys_test_stub

  @external_key_id "extkey_test_123"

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
  # create/3 — POST /organization/external_keys
  # ---------------------------------------------------------------------------

  describe "create/3 (POST /organization/external_keys)" do
    test "adds an external key config for the organization" do
      stub_json(200, Fixtures.sample_external_key())

      params = %{"provider" => "azure", "tenant_id" => "tenant_1"}

      assert {:ok, key} = ExOpenAI.create_external_key(client(), params)
      assert key["id"] == @external_key_id

      conn = assert_stubbed_request("POST", "/v1/organization/external_keys")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               ExternalKeys.create(client(), %{})
    end
  end

  # ---------------------------------------------------------------------------
  # list/2 — GET /organization/external_keys
  # ---------------------------------------------------------------------------

  describe "list/2 (GET /organization/external_keys)" do
    test "lists the organization's external key configs" do
      stub_json(200, Fixtures.sample_external_keys_list())

      assert {:ok, result} = ExOpenAI.list_external_keys(client())
      assert [%{"id" => @external_key_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/organization/external_keys")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "expands list query params and overrides the org/project headers per request" do
      stub_json(200, Fixtures.sample_external_keys_list())

      assert {:ok, _result} =
               ExternalKeys.list(client(),
                 organization: "org_per_request",
                 project: "proj_per_request",
                 params: [limit: 25, after: ["extkey_a", "extkey_b"]]
               )

      conn = assert_stubbed_request("GET", "/v1/organization/external_keys")
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
      assert conn.query_string =~ "limit=25"
      assert conn.query_string =~ "after=extkey_a"
      assert conn.query_string =~ "after=extkey_b"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} =
               ExternalKeys.list(client())
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve/3 — GET /organization/external_keys/{external_key_id}
  # ---------------------------------------------------------------------------

  describe "retrieve/3 (GET /organization/external_keys/{external_key_id})" do
    test "retrieves an external key registration" do
      stub_json(200, Fixtures.sample_external_key())

      assert {:ok, key} = ExOpenAI.retrieve_external_key(client(), @external_key_id)
      assert key["id"] == @external_key_id

      conn =
        assert_stubbed_request("GET", "/v1/organization/external_keys/extkey_test_123")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               ExternalKeys.retrieve(client(), "extkey_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # delete/3 — DELETE /organization/external_keys/{external_key_id}
  # ---------------------------------------------------------------------------

  describe "delete/3 (DELETE /organization/external_keys/{external_key_id})" do
    test "deletes an external key config" do
      stub_json(200, Fixtures.sample_deleted_external_key())

      assert {:ok, deleted} = ExOpenAI.delete_external_key(client(), @external_key_id)
      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request("DELETE", "/v1/organization/external_keys/extkey_test_123")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               ExternalKeys.delete(client(), "extkey_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # validate/3 — POST /organization/external_keys/{external_key_id}/validate
  # ---------------------------------------------------------------------------

  describe "validate/3 (POST /organization/external_keys/{external_key_id}/validate)" do
    test "validates an external key config" do
      stub_json(200, Fixtures.sample_external_key_validation())

      assert {:ok, result} = ExOpenAI.validate_external_key(client(), @external_key_id)
      assert result["valid"] == true

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/organization/external_keys/extkey_test_123/validate"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      # The validate endpoint takes no body.
      assert read_body(conn) == ""
    end

    test "maps a 400 when the config fails validation" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               ExternalKeys.validate(client(), @external_key_id)
    end
  end
end

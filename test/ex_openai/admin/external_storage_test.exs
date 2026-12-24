defmodule ExOpenAI.Admin.ExternalStorageTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Admin.ExternalStorage
  alias ExOpenAI.{Error, Fixtures}

  doctest ExOpenAI.Admin.ExternalStorage

  @stub_name :admin_external_storage_test_stub

  @external_storage_id "extstore_test_123"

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
  # list/2 — GET /organization/external_storage
  # ---------------------------------------------------------------------------

  describe "list/2 (GET /organization/external_storage)" do
    test "lists external storage configurations" do
      stub_json(200, Fixtures.sample_external_storage_configurations_list())

      assert {:ok, result} = ExOpenAI.list_external_storage_configurations(client())
      assert [%{"id" => @external_storage_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/organization/external_storage")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "expands list query params and overrides the org/project headers per request" do
      stub_json(200, Fixtures.sample_external_storage_configurations_list())

      assert {:ok, _result} =
               ExternalStorage.list(client(),
                 organization: "org_per_request",
                 project: "proj_per_request",
                 params: [limit: 25, after: ["extstore_a", "extstore_b"]]
               )

      conn = assert_stubbed_request("GET", "/v1/organization/external_storage")
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
      assert conn.query_string =~ "limit=25"
      assert conn.query_string =~ "after=extstore_a"
      assert conn.query_string =~ "after=extstore_b"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} =
               ExternalStorage.list(client())
    end
  end

  # ---------------------------------------------------------------------------
  # create/3 — POST /organization/external_storage
  # ---------------------------------------------------------------------------

  describe "create/3 (POST /organization/external_storage)" do
    test "creates an external storage configuration" do
      stub_json(200, Fixtures.sample_external_storage_configuration())

      params = %{"bucket" => "new-bucket", "region" => "us-east-1"}

      assert {:ok, config} = ExOpenAI.create_external_storage_configuration(client(), params)
      assert config["id"] == @external_storage_id

      conn = assert_stubbed_request("POST", "/v1/organization/external_storage")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               ExternalStorage.create(client(), %{})
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve/3 — GET /organization/external_storage/{external_storage_id}
  # ---------------------------------------------------------------------------

  describe "retrieve/3 (GET /organization/external_storage/{external_storage_id})" do
    test "retrieves an external storage configuration" do
      stub_json(200, Fixtures.sample_external_storage_configuration())

      assert {:ok, config} =
               ExOpenAI.retrieve_external_storage_configuration(client(), @external_storage_id)

      assert config["id"] == @external_storage_id

      conn =
        assert_stubbed_request("GET", "/v1/organization/external_storage/extstore_test_123")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               ExternalStorage.retrieve(client(), "extstore_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # delete/3 — DELETE /organization/external_storage/{external_storage_id}
  # ---------------------------------------------------------------------------

  describe "delete/3 (DELETE /organization/external_storage/{external_storage_id})" do
    test "deletes an external storage configuration" do
      stub_json(200, Fixtures.sample_deleted_external_storage_configuration())

      assert {:ok, deleted} =
               ExOpenAI.delete_external_storage_configuration(client(), @external_storage_id)

      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request("DELETE", "/v1/organization/external_storage/extstore_test_123")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               ExternalStorage.delete(client(), "extstore_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # validate/3 — POST .../external_storage/{external_storage_id}/validate
  # ---------------------------------------------------------------------------

  describe "validate/3 (POST /organization/external_storage/{external_storage_id}/validate)" do
    test "validates an external storage configuration" do
      stub_json(200, Fixtures.sample_external_storage_validation())

      assert {:ok, result} =
               ExOpenAI.validate_external_storage_configuration(client(), @external_storage_id)

      assert result["valid"] == true

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/organization/external_storage/extstore_test_123/validate"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      # The validate endpoint takes no body.
      assert read_body(conn) == ""
    end

    test "maps a 400 when the config fails validation" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               ExternalStorage.validate(client(), @external_storage_id)
    end
  end
end

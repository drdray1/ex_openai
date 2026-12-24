defmodule ExOpenAI.Admin.CertificatesTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Admin.Certificates
  alias ExOpenAI.{Error, Fixtures}

  doctest ExOpenAI.Admin.Certificates

  @stub_name :admin_certificates_test_stub

  @certificate_id "cert_test_123"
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
  # list/2 — GET /organization/certificates
  # ---------------------------------------------------------------------------

  describe "list/2 (GET /organization/certificates)" do
    test "lists organization certificates" do
      stub_json(200, Fixtures.sample_certificates_list())

      assert {:ok, result} = ExOpenAI.list_organization_certificates(client())
      assert [%{"id" => @certificate_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/organization/certificates")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "expands list query params and overrides the org/project headers per request" do
      stub_json(200, Fixtures.sample_certificates_list())

      assert {:ok, _result} =
               Certificates.list(client(),
                 organization: "org_per_request",
                 project: "proj_per_request",
                 params: [limit: 25, after: ["cert_a", "cert_b"]]
               )

      conn = assert_stubbed_request("GET", "/v1/organization/certificates")
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
      assert conn.query_string =~ "limit=25"
      assert conn.query_string =~ "after=cert_a"
      assert conn.query_string =~ "after=cert_b"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} =
               Certificates.list(client())
    end
  end

  # ---------------------------------------------------------------------------
  # upload/3 — POST /organization/certificates
  # ---------------------------------------------------------------------------

  describe "upload/3 (POST /organization/certificates)" do
    test "uploads a certificate" do
      stub_json(200, Fixtures.sample_certificate())

      params = %{"filename" => "cert_test.pem", "certificate" => "-----BEGIN CERTIFICATE-----"}

      assert {:ok, certificate} = ExOpenAI.upload_certificate(client(), params)
      assert certificate["id"] == @certificate_id

      conn = assert_stubbed_request("POST", "/v1/organization/certificates")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Certificates.upload(client(), %{})
    end
  end

  # ---------------------------------------------------------------------------
  # activate/3 — POST /organization/certificates/activate
  # ---------------------------------------------------------------------------

  describe "activate/3 (POST /organization/certificates/activate)" do
    test "activates certificates for the organization" do
      stub_json(200, Fixtures.sample_certificate_activation())

      params = %{"ids" => [@certificate_id]}

      assert {:ok, result} = ExOpenAI.activate_organization_certificates(client(), params)
      assert result["active"] == true

      conn = assert_stubbed_request("POST", "/v1/organization/certificates/activate")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 error to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Certificates.activate(client(), %{"ids" => ["cert_missing"]})
    end
  end

  # ---------------------------------------------------------------------------
  # deactivate/3 — POST /organization/certificates/deactivate
  # ---------------------------------------------------------------------------

  describe "deactivate/3 (POST /organization/certificates/deactivate)" do
    test "deactivates certificates for the organization" do
      stub_json(200, Fixtures.sample_certificate_deactivation())

      params = %{"ids" => [@certificate_id]}

      assert {:ok, result} = ExOpenAI.deactivate_organization_certificates(client(), params)
      assert result["active"] == false

      conn = assert_stubbed_request("POST", "/v1/organization/certificates/deactivate")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 error to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Certificates.deactivate(client(), %{})
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve/3 — GET /organization/certificates/{certificate_id}
  # ---------------------------------------------------------------------------

  describe "retrieve/3 (GET /organization/certificates/{certificate_id})" do
    test "retrieves a certificate" do
      stub_json(200, Fixtures.sample_certificate())

      assert {:ok, certificate} = ExOpenAI.retrieve_certificate(client(), @certificate_id)
      assert certificate["id"] == @certificate_id

      conn = assert_stubbed_request("GET", "/v1/organization/certificates/cert_test_123")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Certificates.retrieve(client(), "cert_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # update/4 — POST /organization/certificates/{certificate_id}
  # ---------------------------------------------------------------------------

  describe "update/4 (POST /organization/certificates/{certificate_id})" do
    test "modifies a certificate" do
      stub_json(200, Fixtures.sample_certificate())

      params = %{"filename" => "renamed.pem"}

      assert {:ok, certificate} = ExOpenAI.update_certificate(client(), @certificate_id, params)
      assert certificate["id"] == @certificate_id

      conn = assert_stubbed_request("POST", "/v1/organization/certificates/cert_test_123")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Certificates.update(client(), "cert_missing", %{})
    end
  end

  # ---------------------------------------------------------------------------
  # delete/3 — DELETE /organization/certificates/{certificate_id}
  # ---------------------------------------------------------------------------

  describe "delete/3 (DELETE /organization/certificates/{certificate_id})" do
    test "deletes a certificate" do
      stub_json(200, Fixtures.sample_deleted_certificate())

      assert {:ok, deleted} = ExOpenAI.delete_certificate(client(), @certificate_id)
      assert deleted["deleted"] == true

      conn = assert_stubbed_request("DELETE", "/v1/organization/certificates/cert_test_123")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Certificates.delete(client(), "cert_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # list_project_certificates/3 — GET .../projects/{project_id}/certificates
  # ---------------------------------------------------------------------------

  describe "list_project_certificates/3 (GET /organization/projects/{project_id}/certificates)" do
    test "lists a project's certificates" do
      stub_json(200, Fixtures.sample_certificates_list())

      assert {:ok, result} = ExOpenAI.list_project_certificates(client(), @project_id)
      assert [%{"id" => @certificate_id}] = result["data"]

      conn =
        assert_stubbed_request("GET", "/v1/organization/projects/proj_test_123/certificates")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Certificates.list_project_certificates(client(), "proj_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # activate_project_certificates/4 — POST .../certificates/activate
  # ---------------------------------------------------------------------------

  describe "activate_project_certificates/4 (POST .../projects/{project_id}/certificates/activate)" do
    test "activates certificates for the project" do
      stub_json(200, Fixtures.sample_certificate_activation())

      params = %{"ids" => [@certificate_id]}

      assert {:ok, result} =
               ExOpenAI.activate_project_certificates(client(), @project_id, params)

      assert result["active"] == true

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/organization/projects/proj_test_123/certificates/activate"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Certificates.activate_project_certificates(client(), @project_id, %{})
    end
  end

  # ---------------------------------------------------------------------------
  # deactivate_project_certificates/4 — POST .../certificates/deactivate
  # ---------------------------------------------------------------------------

  describe "deactivate_project_certificates/4 (POST .../projects/{project_id}/certificates/deactivate)" do
    test "deactivates certificates for the project" do
      stub_json(200, Fixtures.sample_certificate_deactivation())

      params = %{"ids" => [@certificate_id]}

      assert {:ok, result} =
               ExOpenAI.deactivate_project_certificates(client(), @project_id, params)

      assert result["active"] == false

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/organization/projects/proj_test_123/certificates/deactivate"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Certificates.deactivate_project_certificates(client(), @project_id, %{})
    end
  end
end

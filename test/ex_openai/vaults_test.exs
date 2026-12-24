defmodule ExOpenAI.VaultsTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.{Error, Fixtures, Vaults}

  @stub_name :vaults_test_stub

  doctest Vaults

  @vault_id "vault_test_123"
  @credential_id "vcred_test_123"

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
  # list/2 — GET /vaults
  # ---------------------------------------------------------------------------

  describe "list/2 (GET /vaults)" do
    test "lists vaults" do
      stub_json(200, Fixtures.sample_vaults_list())

      assert {:ok, result} = Vaults.list(client())
      assert result["object"] == "list"
      assert [%{"id" => @vault_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/vaults")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert conn.query_string == ""
    end

    test "forwards query params" do
      stub_json(200, Fixtures.sample_vaults_list())

      assert {:ok, _result} =
               Vaults.list(client(), params: [limit: 10, order: "desc", after: ["vault_a"]])

      conn = assert_stubbed_request("GET", "/v1/vaults")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert conn.query_string =~ "limit=10"
      assert conn.query_string =~ "order=desc"
      assert conn.query_string =~ "after=vault_a"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} = Vaults.list(client())

      _conn = assert_stubbed_request("GET", "/v1/vaults")
    end
  end

  # ---------------------------------------------------------------------------
  # create/3 — POST /vaults
  # ---------------------------------------------------------------------------

  describe "create/3 (POST /vaults)" do
    test "creates a vault" do
      stub_json(200, Fixtures.sample_vault())

      params = %{"name" => "prod integrations"}

      assert {:ok, vault} = Vaults.create(client(), params)
      assert vault["id"] == @vault_id
      assert vault["object"] == "vault"

      conn = assert_stubbed_request("POST", "/v1/vaults")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 400 for an invalid body to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_container_create_error())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Vaults.create(client(), %{"released" => true})

      conn = assert_stubbed_request("POST", "/v1/vaults")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve/3 — GET /vaults/{vault_id}
  # ---------------------------------------------------------------------------

  describe "retrieve/3 (GET /vaults/{vault_id})" do
    test "retrieves a vault" do
      stub_json(200, Fixtures.sample_vault())

      assert {:ok, vault} = Vaults.retrieve(client(), @vault_id)
      assert vault["id"] == @vault_id
      assert vault["name"] == "prod integrations"

      conn = assert_stubbed_request("GET", "/v1/vaults/vault_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Vaults.retrieve(client(), "vault_0")

      conn = assert_stubbed_request("GET", "/v1/vaults/vault_0")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # update/4 — POST /vaults/{vault_id}
  # ---------------------------------------------------------------------------

  describe "update/4 (POST /vaults/{vault_id})" do
    test "updates a vault" do
      stub_json(200, Fixtures.sample_vault())

      params = %{"name" => "renamed vault"}

      assert {:ok, vault} = Vaults.update(client(), @vault_id, params)
      assert vault["id"] == @vault_id

      conn = assert_stubbed_request("POST", "/v1/vaults/vault_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Vaults.update(client(), "vault_0", %{"name" => "x"})

      conn = assert_stubbed_request("POST", "/v1/vaults/vault_0")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # delete/3 — DELETE /vaults/{vault_id}
  # ---------------------------------------------------------------------------

  describe "delete/3 (DELETE /vaults/{vault_id})" do
    test "deletes a vault" do
      stub_json(200, Fixtures.sample_deleted_vault())

      assert {:ok, deleted} = Vaults.delete(client(), @vault_id)
      assert deleted["object"] == "vault.deleted"
      assert deleted["deleted"] == true

      conn = assert_stubbed_request("DELETE", "/v1/vaults/vault_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_body(conn) == ""
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = Vaults.delete(client(), "vault_0")

      conn = assert_stubbed_request("DELETE", "/v1/vaults/vault_0")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # list_credentials/3 — GET /vaults/{vault_id}/credentials
  # ---------------------------------------------------------------------------

  describe "list_credentials/3 (GET /vaults/{vault_id}/credentials)" do
    test "lists a vault's credentials" do
      stub_json(200, Fixtures.sample_vault_credentials_list())

      assert {:ok, result} = Vaults.list_credentials(client(), @vault_id)
      assert [%{"id" => @credential_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/vaults/vault_test_123/credentials")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "forwards pagination query params" do
      stub_json(200, Fixtures.sample_vault_credentials_list())

      assert {:ok, _result} =
               Vaults.list_credentials(client(), @vault_id, params: [limit: 5])

      conn = assert_stubbed_request("GET", "/v1/vaults/vault_test_123/credentials")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert conn.query_string =~ "limit=5"
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Vaults.list_credentials(client(), "vault_0")

      conn = assert_stubbed_request("GET", "/v1/vaults/vault_0/credentials")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # create_credential/4 — POST /vaults/{vault_id}/credentials
  # ---------------------------------------------------------------------------

  describe "create_credential/4 (POST /vaults/{vault_id}/credentials)" do
    test "creates a vault credential" do
      stub_json(200, Fixtures.sample_vault_credential())

      params = %{"name" => "github-token", "value" => "ghp_secret"}

      assert {:ok, credential} =
               Vaults.create_credential(client(), @vault_id, params)

      assert credential["id"] == @credential_id
      assert credential["object"] == "vault.credential"

      conn =
        assert_stubbed_request("POST", "/v1/vaults/vault_test_123/credentials")

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 404 for an unknown vault to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Vaults.create_credential(client(), "vault_0", %{"name" => "x"})

      conn = assert_stubbed_request("POST", "/v1/vaults/vault_0/credentials")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_credential/4 —
  # GET /vaults/{vault_id}/credentials/{credential_id}
  # ---------------------------------------------------------------------------

  describe "retrieve_credential/4 (GET /vaults/{vault_id}/credentials/{credential_id})" do
    test "retrieves a vault credential" do
      stub_json(200, Fixtures.sample_vault_credential())

      assert {:ok, credential} =
               Vaults.retrieve_credential(client(), @vault_id, @credential_id)

      assert credential["id"] == @credential_id
      assert credential["name"] == "github-token"

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/vaults/vault_test_123/credentials/vcred_test_123"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Vaults.retrieve_credential(client(), "vault_0", "vcred_0")

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/vaults/vault_0/credentials/vcred_0"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # rotate_credential/5 —
  # POST /vaults/{vault_id}/credentials/{credential_id}
  # ---------------------------------------------------------------------------

  describe "rotate_credential/5 (POST /vaults/{vault_id}/credentials/{credential_id})" do
    test "rotates a vault credential with a JSON body" do
      stub_json(200, Fixtures.sample_rotated_vault_credential())

      params = %{"value" => "ghp_rotated_secret"}

      assert {:ok, credential} =
               Vaults.rotate_credential(client(), @vault_id, @credential_id, params)

      assert credential["id"] == @credential_id
      assert credential["value"] == "ghp_rotated_secret"

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/vaults/vault_test_123/credentials/vcred_test_123"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 404 for an unknown credential to ExOpenAI.Error" do
      stub_json(404, Fixtures.sample_vault_credential_not_found())

      assert {:error, %Error{status: 404, reason: :not_found} = error} =
               Vaults.rotate_credential(client(), @vault_id, "vcred_missing", %{
                 "value" => "x"
               })

      assert error.message =~ "No such vault credential"

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/vaults/vault_test_123/credentials/vcred_missing"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # delete_credential/4 —
  # DELETE /vaults/{vault_id}/credentials/{credential_id}
  # ---------------------------------------------------------------------------

  describe "delete_credential/4 (DELETE /vaults/{vault_id}/credentials/{credential_id})" do
    test "deletes a vault credential" do
      stub_json(200, Fixtures.sample_deleted_vault_credential())

      assert {:ok, deleted} =
               Vaults.delete_credential(client(), @vault_id, @credential_id)

      assert deleted["object"] == "vault.credential.deleted"
      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request(
          "DELETE",
          "/v1/vaults/vault_test_123/credentials/vcred_test_123"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_body(conn) == ""
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Vaults.delete_credential(client(), "vault_0", "vcred_0")

      conn =
        assert_stubbed_request(
          "DELETE",
          "/v1/vaults/vault_0/credentials/vcred_0"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # Per-request options
  # ---------------------------------------------------------------------------

  describe "per-request options" do
    test "forwards :headers plus organization and project overrides" do
      stub_json(200, Fixtures.sample_vaults_list())

      opts = [
        headers: [{"x-trace", "1"}],
        organization: "org_per_request",
        project: "proj_per_request"
      ]

      assert {:ok, _vaults} = Vaults.list(client(), opts)

      conn = assert_stubbed_request("GET", "/v1/vaults")

      assert {"x-trace", "1"} in conn.req_headers
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
    end

    test "client-level organization and project headers are set per client" do
      stub_json(200, Fixtures.sample_vaults_list())

      client = client(organization: "org_client", project: "proj_client")

      assert {:ok, _vaults} = Vaults.list(client)

      conn = assert_stubbed_request("GET", "/v1/vaults")

      assert {"openai-organization", "org_client"} in conn.req_headers
      assert {"openai-project", "proj_client"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # ExOpenAI facade delegates — one call per endpoint, exact paths
  # ---------------------------------------------------------------------------

  describe "path shapes" do
    test "every ExOpenAI vaults delegate hits its exact path" do
      client = client()

      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.send_resp(200, Jason.encode!(Fixtures.sample_vault_credential()))
      end)

      calls = [
        {ExOpenAI, :list_vaults, [client]},
        {ExOpenAI, :create_vault, [client, %{"name" => "x"}]},
        {ExOpenAI, :retrieve_vault, [client, "vlt_x"]},
        {ExOpenAI, :update_vault, [client, "vlt_x", %{"name" => "y"}]},
        {ExOpenAI, :delete_vault, [client, "vlt_x"]},
        {ExOpenAI, :list_vault_credentials, [client, "vlt_x"]},
        {ExOpenAI, :create_vault_credential, [client, "vlt_x", %{"name" => "github-token"}]},
        {ExOpenAI, :retrieve_vault_credential, [client, "vlt_x", "vcr_y"]},
        {ExOpenAI, :rotate_vault_credential, [client, "vlt_x", "vcr_y", %{"value" => "x"}]},
        {ExOpenAI, :delete_vault_credential, [client, "vlt_x", "vcr_y"]}
      ]

      for {module, function, args} <- calls do
        assert {:ok, _body} = apply(module, function, args)
      end

      paths =
        for _ <- calls do
          assert_received {:stubbed_request, conn}
          "#{conn.method} #{conn.request_path}"
        end

      assert paths == [
               "GET /v1/vaults",
               "POST /v1/vaults",
               "GET /v1/vaults/vlt_x",
               "POST /v1/vaults/vlt_x",
               "DELETE /v1/vaults/vlt_x",
               "GET /v1/vaults/vlt_x/credentials",
               "POST /v1/vaults/vlt_x/credentials",
               "GET /v1/vaults/vlt_x/credentials/vcr_y",
               "POST /v1/vaults/vlt_x/credentials/vcr_y",
               "DELETE /v1/vaults/vlt_x/credentials/vcr_y"
             ]

      refute_received {:stubbed_request, _}
    end
  end
end

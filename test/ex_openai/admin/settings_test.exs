defmodule ExOpenAI.Admin.SettingsTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Admin.Settings
  alias ExOpenAI.{Error, Fixtures}

  doctest ExOpenAI.Admin.Settings

  @stub_name :admin_settings_test_stub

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
  # get_service_tier_settings/2 — GET /organization/service_tier_settings
  # ---------------------------------------------------------------------------

  describe "get_service_tier_settings/2 (GET /organization/service_tier_settings)" do
    test "retrieves the organization service tier settings" do
      stub_json(200, Fixtures.sample_service_tier_settings())

      assert {:ok, settings} = ExOpenAI.get_service_tier_settings(client())
      assert settings["object"] == "organization.service_tier_settings"

      conn = assert_stubbed_request("GET", "/v1/organization/service_tier_settings")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} =
               Settings.get_service_tier_settings(client())
    end

    test "expands list query params and overrides the org/project headers per request" do
      stub_json(200, Fixtures.sample_service_tier_settings())

      assert {:ok, _settings} =
               Settings.get_service_tier_settings(client(),
                 organization: "org_per_request",
                 project: "proj_per_request",
                 params: [limit: 25, after: ["st_a", "st_b"]]
               )

      conn = assert_stubbed_request("GET", "/v1/organization/service_tier_settings")
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
      assert conn.query_string =~ "limit=25"
      assert conn.query_string =~ "after=st_a"
      assert conn.query_string =~ "after=st_b"
    end
  end

  # ---------------------------------------------------------------------------
  # update_service_tier_settings/3 — POST /organization/service_tier_settings
  # ---------------------------------------------------------------------------

  describe "update_service_tier_settings/3 (POST /organization/service_tier_settings)" do
    test "updates the organization service tier settings" do
      stub_json(200, Fixtures.sample_service_tier_settings())

      params = %{"default_service_tier" => "scale"}

      assert {:ok, settings} = ExOpenAI.update_service_tier_settings(client(), params)
      assert settings["object"] == "organization.service_tier_settings"

      conn = assert_stubbed_request("POST", "/v1/organization/service_tier_settings")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Settings.update_service_tier_settings(client(), %{})
    end
  end

  # ---------------------------------------------------------------------------
  # get_api_key_settings/2 — GET /organization/api_key_settings
  # ---------------------------------------------------------------------------

  describe "get_api_key_settings/2 (GET /organization/api_key_settings)" do
    test "retrieves the organization API key settings" do
      stub_json(200, Fixtures.sample_api_key_settings())

      assert {:ok, settings} = ExOpenAI.get_api_key_settings(client())
      assert settings["object"] == "organization.api_key_settings"
      assert settings["expiry_days"] == 90

      conn = assert_stubbed_request("GET", "/v1/organization/api_key_settings")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} =
               Settings.get_api_key_settings(client())
    end
  end

  # ---------------------------------------------------------------------------
  # update_api_key_settings/3 — POST /organization/api_key_settings
  # ---------------------------------------------------------------------------

  describe "update_api_key_settings/3 (POST /organization/api_key_settings)" do
    test "updates the organization API key settings" do
      stub_json(200, Fixtures.sample_api_key_settings())

      params = %{"expiry_days" => 30}

      assert {:ok, settings} = ExOpenAI.update_api_key_settings(client(), params)
      assert settings["object"] == "organization.api_key_settings"

      conn = assert_stubbed_request("POST", "/v1/organization/api_key_settings")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Settings.update_api_key_settings(client(), %{})
    end
  end

  # ---------------------------------------------------------------------------
  # get_api_key_expiry_policy/2 — GET /organization/api_key_expiry_policy
  # ---------------------------------------------------------------------------

  describe "get_api_key_expiry_policy/2 (GET /organization/api_key_expiry_policy)" do
    test "retrieves the organization API key expiry policy" do
      stub_json(200, Fixtures.sample_api_key_expiry_policy())

      assert {:ok, policy} = ExOpenAI.get_api_key_expiry_policy(client())
      assert policy["max_expiry_days"] == 366

      conn = assert_stubbed_request("GET", "/v1/organization/api_key_expiry_policy")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} =
               Settings.get_api_key_expiry_policy(client())
    end
  end

  # ---------------------------------------------------------------------------
  # get_project_service_tier_settings/3
  # ---------------------------------------------------------------------------

  describe "get_project_service_tier_settings/3 (GET /organization/projects/{project_id}/service_tier_settings)" do
    test "retrieves a project's service tier settings" do
      stub_json(200, Fixtures.sample_service_tier_settings())

      assert {:ok, settings} = ExOpenAI.get_project_service_tier_settings(client(), @project_id)
      assert settings["object"] == "organization.service_tier_settings"

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/organization/projects/proj_test_123/service_tier_settings"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Settings.get_project_service_tier_settings(client(), "proj_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # update_project_service_tier_settings/4
  # ---------------------------------------------------------------------------

  describe "update_project_service_tier_settings/4 (POST /organization/projects/{project_id}/service_tier_settings)" do
    test "updates a project's service tier settings" do
      stub_json(200, Fixtures.sample_service_tier_settings())

      params = %{"default_service_tier" => "scale"}

      assert {:ok, settings} =
               ExOpenAI.update_project_service_tier_settings(client(), @project_id, params)

      assert settings["object"] == "organization.service_tier_settings"

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/organization/projects/proj_test_123/service_tier_settings"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Settings.update_project_service_tier_settings(client(), "proj_missing", %{})
    end
  end

  # ---------------------------------------------------------------------------
  # get_project_api_key_expiry_policy/3
  # ---------------------------------------------------------------------------

  describe "get_project_api_key_expiry_policy/3 (GET /organization/projects/{project_id}/api_key_expiry_policy)" do
    test "retrieves a project's API key expiry policy" do
      stub_json(200, Fixtures.sample_api_key_expiry_policy())

      assert {:ok, policy} = ExOpenAI.get_project_api_key_expiry_policy(client(), @project_id)
      assert policy["max_expiry_days"] == 366

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/organization/projects/proj_test_123/api_key_expiry_policy"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Settings.get_project_api_key_expiry_policy(client(), "proj_missing")
    end
  end
end

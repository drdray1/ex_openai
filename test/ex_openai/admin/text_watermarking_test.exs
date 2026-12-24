defmodule ExOpenAI.Admin.TextWatermarkingTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Admin.TextWatermarking
  alias ExOpenAI.{Error, Fixtures}

  doctest ExOpenAI.Admin.TextWatermarking

  @stub_name :admin_text_watermarking_test_stub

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
  # get_text_watermarking_settings/2 — GET /organization/text_watermarking
  # ---------------------------------------------------------------------------

  describe "get_text_watermarking_settings/2 (GET /organization/text_watermarking)" do
    test "gets the organization text watermarking settings" do
      stub_json(200, Fixtures.sample_text_watermarking_settings())

      assert {:ok, settings} = ExOpenAI.get_text_watermarking_settings(client())
      assert settings["enabled"] == false

      conn = assert_stubbed_request("GET", "/v1/organization/text_watermarking")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "expands list query params and overrides the org/project headers per request" do
      stub_json(200, Fixtures.sample_text_watermarking_settings())

      assert {:ok, _settings} =
               TextWatermarking.get_text_watermarking_settings(client(),
                 organization: "org_per_request",
                 project: "proj_per_request",
                 params: [limit: 25, after: ["tw_a", "tw_b"]]
               )

      conn = assert_stubbed_request("GET", "/v1/organization/text_watermarking")
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
      assert conn.query_string =~ "limit=25"
      assert conn.query_string =~ "after=tw_a"
      assert conn.query_string =~ "after=tw_b"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} =
               TextWatermarking.get_text_watermarking_settings(client())
    end
  end

  # ---------------------------------------------------------------------------
  # update_text_watermarking_settings/3 — POST /organization/text_watermarking
  # ---------------------------------------------------------------------------

  describe "update_text_watermarking_settings/3 (POST /organization/text_watermarking)" do
    test "updates the organization text watermarking settings" do
      stub_json(200, Fixtures.sample_text_watermarking_settings())

      params = %{"enabled" => true}

      assert {:ok, settings} = ExOpenAI.update_text_watermarking_settings(client(), params)
      assert settings["object"] == "organization.text_watermarking"

      conn = assert_stubbed_request("POST", "/v1/organization/text_watermarking")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               TextWatermarking.update_text_watermarking_settings(client(), %{})
    end
  end

  # ---------------------------------------------------------------------------
  # get_project_text_watermarking_settings/3 — GET .../text_watermarking
  # ---------------------------------------------------------------------------

  describe "get_project_text_watermarking_settings/3 (GET /organization/projects/{project_id}/text_watermarking)" do
    test "gets a project's text watermarking settings" do
      stub_json(200, Fixtures.sample_text_watermarking_settings())

      assert {:ok, settings} =
               ExOpenAI.get_project_text_watermarking_settings(client(), @project_id)

      assert settings["object"] == "organization.text_watermarking"

      conn =
        assert_stubbed_request("GET", "/v1/organization/projects/proj_test_123/text_watermarking")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found for an unknown project" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               TextWatermarking.get_project_text_watermarking_settings(client(), "proj_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # update_project_text_watermarking_settings/4 — POST .../text_watermarking
  # ---------------------------------------------------------------------------

  describe "update_project_text_watermarking_settings/4 (POST /organization/projects/{project_id}/text_watermarking)" do
    test "updates a project's text watermarking settings" do
      stub_json(200, Fixtures.sample_text_watermarking_settings())

      params = %{"enabled" => true}

      assert {:ok, settings} =
               ExOpenAI.update_project_text_watermarking_settings(client(), @project_id, params)

      assert settings["object"] == "organization.text_watermarking"

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/organization/projects/proj_test_123/text_watermarking"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               TextWatermarking.update_project_text_watermarking_settings(
                 client(),
                 "proj_missing",
                 %{}
               )
    end
  end
end

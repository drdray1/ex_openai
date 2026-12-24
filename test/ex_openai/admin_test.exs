defmodule ExOpenAI.AdminTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Admin
  alias ExOpenAI.{Error, Fixtures}

  doctest ExOpenAI.Admin

  @stub_name :admin_test_stub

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
  # get_organization/2 — GET /organization
  # ---------------------------------------------------------------------------

  describe "get_organization/2 (GET /organization)" do
    test "gets the organization profile with the admin bearer token" do
      stub_json(200, Fixtures.sample_organization())

      assert {:ok, org} = ExOpenAI.get_organization(client())
      assert org["id"] == "org_test_123"
      assert org["object"] == "organization"

      conn = assert_stubbed_request("GET", "/v1/organization")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert conn.query_string == ""
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} =
               Admin.get_organization(client())
    end
  end

  # ---------------------------------------------------------------------------
  # update_organization/3 — POST /organization
  # ---------------------------------------------------------------------------

  describe "update_organization/3 (POST /organization)" do
    test "updates the organization profile" do
      stub_json(200, Fixtures.sample_organization())

      params = %{"title" => "Renamed Org"}

      assert {:ok, org} = ExOpenAI.update_organization(client(), params)
      assert org["id"] == "org_test_123"

      conn = assert_stubbed_request("POST", "/v1/organization")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Admin.update_organization(client(), %{"title" => nil})
    end
  end

  # ---------------------------------------------------------------------------
  # Per-request header overrides — :organization / :project options
  # ---------------------------------------------------------------------------

  describe "per-request header overrides" do
    test "forwards the :organization and :project overrides as headers" do
      stub_json(200, Fixtures.sample_organization())

      assert {:ok, _org} =
               ExOpenAI.get_organization(client(),
                 organization: "org_override_123",
                 project: "proj_override_123"
               )

      conn = assert_stubbed_request("GET", "/v1/organization")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert {"openai-organization", "org_override_123"} in conn.req_headers
      assert {"openai-project", "proj_override_123"} in conn.req_headers
    end

    test "forwards query params, expanding list values into repeated keys" do
      stub_json(200, Fixtures.sample_organization())

      assert {:ok, _org} =
               Admin.get_organization(client(),
                 params: [limit: 25, after: ["org_a", "org_b"]]
               )

      conn = assert_stubbed_request("GET", "/v1/organization")
      assert conn.query_string =~ "limit=25"
      assert conn.query_string =~ "after=org_a"
      assert conn.query_string =~ "after=org_b"
    end
  end
end

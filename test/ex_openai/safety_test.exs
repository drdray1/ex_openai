defmodule ExOpenAI.SafetyTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Safety
  alias ExOpenAI.{Error, Fixtures}

  doctest ExOpenAI.Safety

  @stub_name :safety_test_stub

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  # Safety operations don't require an admin key; a regular client works.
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

  # A real, short-lived file on disk for the path-based upload sources.
  defp with_temp_file(fun) do
    path =
      Path.join(
        System.tmp_dir!(),
        "ex_openai_safety_test_#{System.unique_integer([:positive])}.png"
      )

    File.write!(path, <<137, 80, 78, 71>>)

    try do
      fun.(path)
    after
      File.rm(path)
    end
  end

  # ---------------------------------------------------------------------------
  # get_safety_case/3 — GET /safety/cases/{id}
  # ---------------------------------------------------------------------------

  describe "get_safety_case/3 (GET /safety/cases/{id})" do
    test "gets a safety case" do
      stub_json(200, Fixtures.sample_safety_case())

      assert {:ok, safety_case} = ExOpenAI.get_safety_case(client(), "case_test_123")
      assert safety_case["id"] == "case_test_123"

      conn = assert_stubbed_request("GET", "/v1/safety/cases/case_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Safety.get_safety_case(client(), "case_missing")
    end

    test "expands list query params and overrides the org/project headers per request" do
      stub_json(200, Fixtures.sample_safety_case())

      assert {:ok, _safety_case} =
               Safety.get_safety_case(client(), "case_test_123",
                 organization: "org_per_request",
                 project: "proj_per_request",
                 params: [limit: 25, after: ["case_a", "case_b"]]
               )

      conn = assert_stubbed_request("GET", "/v1/safety/cases/case_test_123")
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
      assert conn.query_string =~ "limit=25"
      assert conn.query_string =~ "after=case_a"
      assert conn.query_string =~ "after=case_b"
    end
  end

  # ---------------------------------------------------------------------------
  # get_project_safety_alert/3 — GET /safety/alerts/{id}
  # ---------------------------------------------------------------------------

  describe "get_project_safety_alert/3 (GET /safety/alerts/{id})" do
    test "gets a project safety alert" do
      stub_json(200, Fixtures.sample_project_safety_alert())

      assert {:ok, alert} = ExOpenAI.get_project_safety_alert(client(), "salert_test_123")
      assert alert["id"] == "salert_test_123"

      conn = assert_stubbed_request("GET", "/v1/safety/alerts/salert_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Safety.get_project_safety_alert(client(), "salert_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # create_decision/3 — POST /decisions
  # ---------------------------------------------------------------------------

  describe "create_decision/3 (POST /decisions)" do
    test "creates a decision" do
      stub_json(200, Fixtures.sample_decision())

      params = %{"decision_id" => "decision_test_123", "note" => "reviewed"}

      assert {:ok, decision} = ExOpenAI.create_decision(client(), params)
      assert decision["id"] == "decision_test_123"

      conn = assert_stubbed_request("POST", "/v1/decisions")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Safety.create_decision(client(), %{})
    end
  end

  # ---------------------------------------------------------------------------
  # create_content_provenance_check/3 — POST /content_provenance_checks
  # ---------------------------------------------------------------------------

  describe "create_content_provenance_check/3 (POST /content_provenance_checks)" do
    test "creates a check with a JSON body when no :file option is given" do
      stub_json(200, Fixtures.sample_content_provenance_check())

      params = %{"note" => "reviewed"}

      assert {:ok, check} = ExOpenAI.create_content_provenance_check(client(), params)
      assert check["id"] == "cprov_test_123"

      conn = assert_stubbed_request("POST", "/v1/content_provenance_checks")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "uploads multipart/form-data with the :file option" do
      stub_json(200, Fixtures.sample_content_provenance_check())

      # The nil-valued field is dropped from the multipart body.
      params = %{"note" => "reviewed", "unused" => nil}
      png = <<137, 80, 78, 71>>

      assert {:ok, check} =
               ExOpenAI.create_content_provenance_check(client(), params,
                 file: {"evidence.png", png}
               )

      assert check["id"] == "cprov_test_123"

      conn = assert_stubbed_request("POST", "/v1/content_provenance_checks")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      # The :file option switches the request to multipart/form-data.
      {"content-type", content_type} = List.keyfind(conn.req_headers, "content-type", 0)
      assert String.starts_with?(content_type, "multipart/form-data; boundary=")

      body = read_body(conn)
      assert body =~ ~s|name="file"|
      assert body =~ ~s|filename="evidence.png"|
      assert body =~ ~s|name="note"|
      assert body =~ "reviewed"
      refute body =~ ~s|name="unused"|
    end

    test "uploads multipart/form-data from a file path" do
      stub_json(200, Fixtures.sample_content_provenance_check())

      with_temp_file(fn path ->
        assert {:ok, check} =
                 ExOpenAI.create_content_provenance_check(client(), %{"note" => "reviewed"},
                   file: path
                 )

        assert check["id"] == "cprov_test_123"

        conn = assert_stubbed_request("POST", "/v1/content_provenance_checks")

        {"content-type", content_type} = List.keyfind(conn.req_headers, "content-type", 0)
        assert String.starts_with?(content_type, "multipart/form-data; boundary=")

        body = read_body(conn)
        assert body =~ ~s|name="file"|
        assert body =~ ~s|filename="#{Path.basename(path)}"|
        assert body =~ ~s|name="note"|
        assert body =~ "reviewed"
      end)
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Safety.create_content_provenance_check(client(), %{})
    end
  end
end

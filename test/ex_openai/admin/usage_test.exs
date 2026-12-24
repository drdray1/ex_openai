defmodule ExOpenAI.Admin.UsageTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Admin.Usage
  alias ExOpenAI.{Error, Fixtures}

  doctest ExOpenAI.Admin.Usage

  @stub_name :admin_usage_test_stub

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

  defp stub_json(status, term) do
    Req.Test.stub(@stub_name, fn conn ->
      send(self(), {:stubbed_request, conn})

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.send_resp(status, Jason.encode!(term))
    end)
  end

  # ---------------------------------------------------------------------------
  # get_costs/2 — GET /organization/costs
  # ---------------------------------------------------------------------------

  describe "get_costs/2 (GET /organization/costs)" do
    test "gets the organization's costs" do
      stub_json(200, Fixtures.sample_usage_costs())

      assert {:ok, costs} =
               ExOpenAI.get_usage_costs(client(),
                 params: [start_time: 0, end_time: 1_734_307_200]
               )

      assert costs["object"] == "usage.costs"
      assert costs["total_cost"] == 12.34

      conn = assert_stubbed_request("GET", "/v1/organization/costs")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert conn.query_string =~ "start_time=0"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} =
               Usage.get_costs(client(), params: [start_time: 0])
    end

    test "expands list query params and overrides the org/project headers per request" do
      stub_json(200, Fixtures.sample_usage_costs())

      assert {:ok, _costs} =
               Usage.get_costs(client(),
                 organization: "org_per_request",
                 project: "proj_per_request",
                 params: [start_time: 0, group: ["g_a", "g_b"]]
               )

      conn = assert_stubbed_request("GET", "/v1/organization/costs")
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
      assert conn.query_string =~ "start_time=0"
      assert conn.query_string =~ "group=g_a"
      assert conn.query_string =~ "group=g_b"
    end
  end

  # ---------------------------------------------------------------------------
  # audio_speeches/2 — GET /organization/usage/audio_speeches
  # ---------------------------------------------------------------------------

  describe "audio_speeches/2 (GET /organization/usage/audio_speeches)" do
    test "lists audio speech usage" do
      stub_json(200, Fixtures.sample_usage_page())

      assert {:ok, page} =
               ExOpenAI.list_usage_audio_speeches(client(), params: [start_time: 1_734_307_200])

      assert [%{"model" => "gpt-4o"}] = page["data"]

      conn = assert_stubbed_request("GET", "/v1/organization/usage/audio_speeches")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert conn.query_string =~ "start_time=1734307200"
    end
  end

  # ---------------------------------------------------------------------------
  # audio_transcriptions/2 — GET /organization/usage/audio_transcriptions
  # ---------------------------------------------------------------------------

  describe "audio_transcriptions/2 (GET /organization/usage/audio_transcriptions)" do
    test "lists audio transcription usage" do
      stub_json(200, Fixtures.sample_usage_page())

      assert {:ok, _page} =
               ExOpenAI.list_usage_audio_transcriptions(client(), params: [start_time: 0])

      conn =
        assert_stubbed_request("GET", "/v1/organization/usage/audio_transcriptions")

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # code_interpreter_sessions/2
  # ---------------------------------------------------------------------------

  describe "code_interpreter_sessions/2 (GET /organization/usage/code_interpreter_sessions)" do
    test "lists code interpreter session usage" do
      stub_json(200, Fixtures.sample_usage_page())

      assert {:ok, _page} =
               ExOpenAI.list_usage_code_interpreter_sessions(client(), params: [start_time: 0])

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/organization/usage/code_interpreter_sessions"
        )

      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # completions/2 — GET /organization/usage/completions
  # ---------------------------------------------------------------------------

  describe "completions/2 (GET /organization/usage/completions)" do
    test "lists completion usage with grouping and pagination parameters" do
      stub_json(200, Fixtures.sample_usage_page())

      assert {:ok, page} =
               ExOpenAI.list_usage_completions(
                 client(),
                 params: [
                   start_time: 1_734_307_200,
                   bucket_width: "1d",
                   page: "page_c_123"
                 ]
               )

      assert page["object"] == "page"

      conn = assert_stubbed_request("GET", "/v1/organization/usage/completions")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert conn.query_string =~ "start_time=1734307200"
      assert conn.query_string =~ "bucket_width=1d"
      assert conn.query_string =~ "page=page_c_123"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} =
               Usage.completions(client(), params: [start_time: 0])
    end
  end

  # ---------------------------------------------------------------------------
  # embeddings/2
  # ---------------------------------------------------------------------------

  describe "embeddings/2 (GET /organization/usage/embeddings)" do
    test "lists embedding usage" do
      stub_json(200, Fixtures.sample_usage_page())

      assert {:ok, _page} = ExOpenAI.list_usage_embeddings(client(), params: [start_time: 0])

      conn = assert_stubbed_request("GET", "/v1/organization/usage/embeddings")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # file_search_calls/2
  # ---------------------------------------------------------------------------

  describe "file_search_calls/2 (GET /organization/usage/file_search_calls)" do
    test "lists file search usage" do
      stub_json(200, Fixtures.sample_usage_page())

      assert {:ok, _page} =
               ExOpenAI.list_usage_file_search_calls(client(), params: [start_time: 0])

      conn = assert_stubbed_request("GET", "/v1/organization/usage/file_search_calls")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # images/2
  # ---------------------------------------------------------------------------

  describe "images/2 (GET /organization/usage/images)" do
    test "lists image usage" do
      stub_json(200, Fixtures.sample_usage_page())

      assert {:ok, _page} = ExOpenAI.list_usage_images(client(), params: [start_time: 0])

      conn = assert_stubbed_request("GET", "/v1/organization/usage/images")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # moderations/2
  # ---------------------------------------------------------------------------

  describe "moderations/2 (GET /organization/usage/moderations)" do
    test "lists moderation usage" do
      stub_json(200, Fixtures.sample_usage_page())

      assert {:ok, _page} = ExOpenAI.list_usage_moderations(client(), params: [start_time: 0])

      conn = assert_stubbed_request("GET", "/v1/organization/usage/moderations")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # vector_stores/2
  # ---------------------------------------------------------------------------

  describe "vector_stores/2 (GET /organization/usage/vector_stores)" do
    test "lists vector store usage" do
      stub_json(200, Fixtures.sample_usage_page())

      assert {:ok, _page} = ExOpenAI.list_usage_vector_stores(client(), params: [start_time: 0])

      conn = assert_stubbed_request("GET", "/v1/organization/usage/vector_stores")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # web_search_calls/2
  # ---------------------------------------------------------------------------

  describe "web_search_calls/2 (GET /organization/usage/web_search_calls)" do
    test "lists web search usage" do
      stub_json(200, Fixtures.sample_usage_page())

      assert {:ok, _page} =
               ExOpenAI.list_usage_web_search_calls(client(), params: [start_time: 0])

      conn = assert_stubbed_request("GET", "/v1/organization/usage/web_search_calls")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # decisions/2
  # ---------------------------------------------------------------------------

  describe "decisions/2 (GET /organization/usage/decisions)" do
    test "lists decision usage" do
      stub_json(200, Fixtures.sample_usage_page())

      assert {:ok, _page} = ExOpenAI.list_usage_decisions(client(), params: [start_time: 0])

      conn = assert_stubbed_request("GET", "/v1/organization/usage/decisions")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # Default options — every endpoint directly through the module without opts
  # ---------------------------------------------------------------------------

  describe "default opts/[]" do
    test "supports every endpoint without options" do
      stub_json(200, Fixtures.sample_usage_page())

      assert {:ok, _} = Usage.get_costs(client())
      assert {:ok, _} = Usage.audio_speeches(client())
      assert {:ok, _} = Usage.audio_transcriptions(client())
      assert {:ok, _} = Usage.code_interpreter_sessions(client())
      assert {:ok, _} = Usage.completions(client())
      assert {:ok, _} = Usage.embeddings(client())
      assert {:ok, _} = Usage.file_search_calls(client())
      assert {:ok, _} = Usage.images(client())
      assert {:ok, _} = Usage.moderations(client())
      assert {:ok, _} = Usage.vector_stores(client())
      assert {:ok, _} = Usage.web_search_calls(client())
      assert {:ok, _} = Usage.decisions(client())

      for _ <- 1..12 do
        assert_received {:stubbed_request, conn}
        assert conn.method == "GET"
        assert String.starts_with?(conn.request_path, "/v1/organization/")
      end
    end
  end
end

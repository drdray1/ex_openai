defmodule ExOpenAI.ChatKitTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.{ChatKit, Error, Fixtures}

  @stub_name :chatkit_test_stub

  doctest ChatKit

  @session_id "chatkit_sess_test_123"
  @thread_id "chatkit_thread_test_123"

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
  # create_session/3 — POST /chatkit/sessions
  # ---------------------------------------------------------------------------

  describe "create_session/3 (POST /chatkit/sessions)" do
    test "creates a chatkit session" do
      stub_json(200, Fixtures.sample_chatkit_session())

      params = %{"workflow" => "chatkit_workflow_test_123"}

      assert {:ok, session} = ChatKit.create_session(client(), params)
      assert session["id"] == @session_id
      assert session["object"] == "chatkit.session"
      assert session["client_secret"]["value"] == "csk_test_secret_123"

      conn = assert_stubbed_request("POST", "/v1/chatkit/sessions")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 400 for an invalid body to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_chatkit_session_state_error())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               ChatKit.create_session(client(), %{"session_id" => "bogus"})

      conn = assert_stubbed_request("POST", "/v1/chatkit/sessions")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # cancel_session/3 — POST /chatkit/sessions/{session_id}/cancel
  # ---------------------------------------------------------------------------

  describe "cancel_session/3 (POST /chatkit/sessions/{session_id}/cancel)" do
    test "cancels a chatkit session with a body-less POST" do
      stub_json(200, Fixtures.sample_cancelled_chatkit_session())

      assert {:ok, session} = ChatKit.cancel_session(client(), @session_id)
      assert session["status"] == "cancelled"

      conn =
        assert_stubbed_request("POST", "/v1/chatkit/sessions/chatkit_sess_test_123/cancel")

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_body(conn) == ""
    end

    test "maps a 400 state error to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_chatkit_session_state_error())

      assert {:error, %Error{status: 400, reason: :api_error} = error} =
               ChatKit.cancel_session(client(), @session_id)

      assert error.message =~ "already cancelled"

      conn =
        assert_stubbed_request("POST", "/v1/chatkit/sessions/chatkit_sess_test_123/cancel")

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               ChatKit.cancel_session(client(), "chatkit_sess_0")

      conn =
        assert_stubbed_request("POST", "/v1/chatkit/sessions/chatkit_sess_0/cancel")

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # list_threads/2 — GET /chatkit/threads
  # ---------------------------------------------------------------------------

  describe "list_threads/2 (GET /chatkit/threads)" do
    test "lists chatkit threads" do
      stub_json(200, Fixtures.sample_chatkit_threads_list())

      assert {:ok, result} = ChatKit.list_threads(client())
      assert result["object"] == "list"
      assert [%{"id" => @thread_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/chatkit/threads")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert conn.query_string == ""
    end

    test "forwards scalar and list query params" do
      stub_json(200, Fixtures.sample_chatkit_threads_list())

      assert {:ok, _result} =
               ChatKit.list_threads(client(),
                 params: [limit: 10, order: "desc", after: ["thread_a", "thread_b"]]
               )

      conn = assert_stubbed_request("GET", "/v1/chatkit/threads")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert conn.query_string =~ "limit=10"
      assert conn.query_string =~ "order=desc"
      assert conn.query_string =~ "after=thread_a"
      assert conn.query_string =~ "after=thread_b"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} = ChatKit.list_threads(client())

      _conn = assert_stubbed_request("GET", "/v1/chatkit/threads")
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_thread/3 — GET /chatkit/threads/{thread_id}
  # ---------------------------------------------------------------------------

  describe "retrieve_thread/3 (GET /chatkit/threads/{thread_id})" do
    test "retrieves a chatkit thread" do
      stub_json(200, Fixtures.sample_chatkit_thread())

      assert {:ok, thread} = ChatKit.retrieve_thread(client(), @thread_id)
      assert thread["id"] == @thread_id
      assert thread["object"] == "chatkit.thread"

      conn = assert_stubbed_request("GET", "/v1/chatkit/threads/chatkit_thread_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               ChatKit.retrieve_thread(client(), "thread_0")

      conn = assert_stubbed_request("GET", "/v1/chatkit/threads/thread_0")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # delete_thread/3 — DELETE /chatkit/threads/{thread_id}
  # ---------------------------------------------------------------------------

  describe "delete_thread/3 (DELETE /chatkit/threads/{thread_id})" do
    test "deletes a chatkit thread" do
      stub_json(200, Fixtures.sample_deleted_chatkit_thread())

      assert {:ok, deleted} = ChatKit.delete_thread(client(), @thread_id)
      assert deleted["object"] == "chatkit.thread.deleted"
      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request("DELETE", "/v1/chatkit/threads/chatkit_thread_test_123")

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_body(conn) == ""
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = ChatKit.delete_thread(client(), "thread_0")

      conn = assert_stubbed_request("DELETE", "/v1/chatkit/threads/thread_0")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # list_thread_items/3 — GET /chatkit/threads/{thread_id}/items
  # ---------------------------------------------------------------------------

  describe "list_thread_items/3 (GET /chatkit/threads/{thread_id}/items)" do
    test "lists a thread's items" do
      stub_json(200, Fixtures.sample_chatkit_thread_items_list())

      assert {:ok, result} = ChatKit.list_thread_items(client(), @thread_id)
      assert [%{"id" => "chatkit_item_test_123"}] = result["data"]

      conn =
        assert_stubbed_request("GET", "/v1/chatkit/threads/chatkit_thread_test_123/items")

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "forwards pagination query params" do
      stub_json(200, Fixtures.sample_chatkit_thread_items_list())

      assert {:ok, _result} =
               ChatKit.list_thread_items(client(), @thread_id, params: [limit: 5])

      conn =
        assert_stubbed_request("GET", "/v1/chatkit/threads/chatkit_thread_test_123/items")

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert conn.query_string =~ "limit=5"
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               ChatKit.list_thread_items(client(), "thread_0")

      conn = assert_stubbed_request("GET", "/v1/chatkit/threads/thread_0/items")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # Per-request options
  # ---------------------------------------------------------------------------

  describe "per-request options" do
    test "forwards :headers plus organization and project overrides" do
      stub_json(200, Fixtures.sample_chatkit_threads_list())

      opts = [
        headers: [{"x-trace", "1"}],
        organization: "org_per_request",
        project: "proj_per_request"
      ]

      assert {:ok, _threads} = ChatKit.list_threads(client(), opts)

      conn = assert_stubbed_request("GET", "/v1/chatkit/threads")

      assert {"x-trace", "1"} in conn.req_headers
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
    end

    test "client-level organization and project headers are set per client" do
      stub_json(200, Fixtures.sample_chatkit_threads_list())

      client = client(organization: "org_client", project: "proj_client")

      assert {:ok, _threads} = ChatKit.list_threads(client)

      conn = assert_stubbed_request("GET", "/v1/chatkit/threads")

      assert {"openai-organization", "org_client"} in conn.req_headers
      assert {"openai-project", "proj_client"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # ExOpenAI facade delegates — one call per endpoint, exact paths
  # ---------------------------------------------------------------------------

  describe "path shapes" do
    test "every ExOpenAI chatkit delegate hits its exact path" do
      client = client()

      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.send_resp(200, Jason.encode!(Fixtures.sample_chatkit_thread()))
      end)

      calls = [
        {ExOpenAI, :create_chatkit_session, [client, %{"workflow" => "wf_x"}]},
        {ExOpenAI, :cancel_chatkit_session, [client, "csn_x"]},
        {ExOpenAI, :list_chatkit_threads, [client]},
        {ExOpenAI, :retrieve_chatkit_thread, [client, "thd_x"]},
        {ExOpenAI, :delete_chatkit_thread, [client, "thd_x"]},
        {ExOpenAI, :list_chatkit_thread_items, [client, "thd_x"]}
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
               "POST /v1/chatkit/sessions",
               "POST /v1/chatkit/sessions/csn_x/cancel",
               "GET /v1/chatkit/threads",
               "GET /v1/chatkit/threads/thd_x",
               "DELETE /v1/chatkit/threads/thd_x",
               "GET /v1/chatkit/threads/thd_x/items"
             ]

      refute_received {:stubbed_request, _}
    end
  end
end

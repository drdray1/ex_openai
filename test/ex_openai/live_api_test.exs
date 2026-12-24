defmodule ExOpenAI.LiveApiTest do
  # Named LiveApiTest (not LiveTest) because test/ex_openai/live_test.exs
  # already defines ExOpenAI.LiveTest for the :live-tagged smoke suite.
  use ExUnit.Case, async: true

  alias ExOpenAI.{Error, Fixtures, Live}

  @stub_name :live_api_test_stub

  doctest Live

  @session_id "live_test_123"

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

  # Responds with a raw body of the given content type (the recording
  # bytes the JSON decoders leave alone).
  defp stub_raw(status, content_type, body) do
    Req.Test.stub(@stub_name, fn conn ->
      send(self(), {:stubbed_request, conn})

      conn
      |> Plug.Conn.put_resp_content_type(content_type)
      |> Plug.Conn.send_resp(status, body)
    end)
  end

  # ---------------------------------------------------------------------------
  # create_session/3 — POST /live/sessions
  # ---------------------------------------------------------------------------

  describe "create_session/3 (POST /live/sessions)" do
    test "creates a live session" do
      stub_json(200, Fixtures.sample_live_session("active"))

      params = %{"session" => %{"model" => "gpt-realtime"}}

      assert {:ok, session} = Live.create_session(client(), params)
      assert session["status"] == "active"

      conn = assert_stubbed_request("POST", "/v1/live/sessions")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps an error to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_batch_create_error())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Live.create_session(client(), %{})
    end
  end

  # ---------------------------------------------------------------------------
  # accept_session/4 — POST /live/sessions/{session_id}/accept
  # ---------------------------------------------------------------------------

  describe "accept_session/4 (POST /live/sessions/{session_id}/accept)" do
    test "accepts a session" do
      stub_json(200, Fixtures.sample_live_session("accepted"))

      params = %{"session" => %{"model" => "gpt-realtime"}}

      assert {:ok, session} = Live.accept_session(client(), @session_id, params)
      assert session["status"] == "accepted"

      conn = assert_stubbed_request("POST", "/v1/live/sessions/#{@session_id}/accept")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "defaults the body to an empty object" do
      stub_json(200, Fixtures.sample_live_session("accepted"))

      assert {:ok, _session} = Live.accept_session(client(), @session_id)

      conn = assert_stubbed_request("POST", "/v1/live/sessions/#{@session_id}/accept")
      assert read_json_body(conn) == %{}
    end

    test "maps a 404 for an unknown session to ExOpenAI.Error" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Live.accept_session(client(), "ses_missing")

      assert_stubbed_request("POST", "/v1/live/sessions/ses_missing/accept")
    end
  end

  # ---------------------------------------------------------------------------
  # fork_session/4 — POST /live/sessions/{session_id}/fork
  # ---------------------------------------------------------------------------

  describe "fork_session/4 (POST /live/sessions/{session_id}/fork)" do
    test "forks a session" do
      stub_json(200, Fixtures.sample_live_session("active"))

      params = %{"session" => %{}}

      assert {:ok, forked} = Live.fork_session(client(), @session_id, params)
      assert forked["id"] == "live_test_123"

      conn = assert_stubbed_request("POST", "/v1/live/sessions/#{@session_id}/fork")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 400 state error to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_live_session_state_error())

      assert {:error, %Error{status: 400, reason: :api_error} = error} =
               Live.fork_session(client(), @session_id, %{})

      assert error.message == "Cannot fork live session live_test_123: it is no longer active"

      assert_stubbed_request("POST", "/v1/live/sessions/#{@session_id}/fork")
    end
  end

  # ---------------------------------------------------------------------------
  # hangup_session/3 — POST /live/sessions/{session_id}/hangup
  # ---------------------------------------------------------------------------

  describe "hangup_session/3 (POST /live/sessions/{session_id}/hangup)" do
    test "hangs up a session with an empty body" do
      stub_json(200, Fixtures.sample_live_session("ended"))

      assert {:ok, session} = Live.hangup_session(client(), @session_id)
      assert session["status"] == "ended"

      conn = assert_stubbed_request("POST", "/v1/live/sessions/#{@session_id}/hangup")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_body(conn) == ""
    end

    test "maps an error to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_live_session_state_error())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Live.hangup_session(client(), @session_id)

      assert_stubbed_request("POST", "/v1/live/sessions/#{@session_id}/hangup")
    end
  end

  # ---------------------------------------------------------------------------
  # refer_session/4 — POST /live/sessions/{session_id}/refer
  # ---------------------------------------------------------------------------

  describe "refer_session/4 (POST /live/sessions/{session_id}/refer)" do
    test "refers (transfers) a session" do
      stub_json(200, Fixtures.sample_live_session("referred"))

      params = %{"sip" => %{"to" => "sip:agent@example.com"}}

      assert {:ok, session} = Live.refer_session(client(), @session_id, params)
      assert session["status"] == "referred"

      conn = assert_stubbed_request("POST", "/v1/live/sessions/#{@session_id}/refer")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps an error to ExOpenAI.Error" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Live.refer_session(client(), "ses_missing")

      assert_stubbed_request("POST", "/v1/live/sessions/ses_missing/refer")
    end
  end

  # ---------------------------------------------------------------------------
  # reject_session/4 — POST /live/sessions/{session_id}/reject
  # ---------------------------------------------------------------------------

  describe "reject_session/4 (POST /live/sessions/{session_id}/reject)" do
    test "rejects a session" do
      stub_json(200, Fixtures.sample_live_session("rejected"))

      params = %{"reason" => "busy"}

      assert {:ok, session} = Live.reject_session(client(), @session_id, params)
      assert session["status"] == "rejected"

      conn = assert_stubbed_request("POST", "/v1/live/sessions/#{@session_id}/reject")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps an error to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_live_session_state_error())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Live.reject_session(client(), @session_id)

      assert_stubbed_request("POST", "/v1/live/sessions/#{@session_id}/reject")
    end
  end

  # ---------------------------------------------------------------------------
  # content/3 — GET /live/sessions/{session_id}/content
  # ---------------------------------------------------------------------------

  describe "content/3 (GET /live/sessions/{session_id}/content)" do
    test "downloads the recording as raw bytes" do
      stub_raw(200, "audio/wav", Fixtures.sample_live_recording_content())

      assert {:ok, bytes} = Live.content(client(), @session_id)

      # The response is undecoded: exactly the recording bytes, untouched.
      assert bytes == Fixtures.sample_live_recording_content()
      assert is_binary(bytes)

      conn = assert_stubbed_request("GET", "/v1/live/sessions/#{@session_id}/content")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_body(conn) == ""
    end

    test "maps an error to ExOpenAI.Error" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = Live.content(client(), "ses_missing")

      assert_stubbed_request("GET", "/v1/live/sessions/ses_missing/content")
    end
  end

  # ---------------------------------------------------------------------------
  # Per-request options
  # ---------------------------------------------------------------------------

  describe "per-request options" do
    test "forwards :headers plus organization and project overrides" do
      stub_json(200, Fixtures.sample_live_session())

      opts = [
        headers: [{"x-trace", "1"}],
        organization: "org_per_request",
        project: "proj_per_request"
      ]

      assert {:ok, _session} =
               Live.create_session(client(), %{"session" => %{"model" => "gpt-realtime"}}, opts)

      conn = assert_stubbed_request("POST", "/v1/live/sessions")

      assert {"x-trace", "1"} in conn.req_headers
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
    end

    test "client-level organization and project headers are set per client" do
      stub_json(200, Fixtures.sample_live_session())

      client = client(organization: "org_client", project: "proj_client")

      assert {:ok, _session} =
               Live.create_session(client, %{"session" => %{"model" => "gpt-realtime"}})

      conn = assert_stubbed_request("POST", "/v1/live/sessions")

      assert {"openai-organization", "org_client"} in conn.req_headers
      assert {"openai-project", "proj_client"} in conn.req_headers
    end

    test "expands list-valued :params into repeated query keys" do
      stub_json(200, Fixtures.sample_live_session())

      opts = [params: [filter: ["a", "b"], format: "json"]]

      assert {:ok, _session} =
               Live.create_session(client(), %{"session" => %{"model" => "gpt-realtime"}}, opts)

      conn = assert_stubbed_request("POST", "/v1/live/sessions")

      assert conn.query_string =~ "filter=a"
      assert conn.query_string =~ "filter=b"
      assert conn.query_string =~ "format=json"
    end
  end

  # The doctest examples cover the simple cases; this exercises the
  # guard-protected paths of every endpoint with the exact path shapes.
  describe "path shapes" do
    test "every function builds its exact path" do
      calls = [
        {Live, :create_session, [client(), %{}]},
        {Live, :accept_session, [client(), "ses_x"]},
        {Live, :fork_session, [client(), "ses_x"]},
        {Live, :hangup_session, [client(), "ses_x"]},
        {Live, :refer_session, [client(), "ses_x"]},
        {Live, :reject_session, [client(), "ses_x"]},
        {Live, :content, [client(), "ses_x"]}
      ]

      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})

        conn
        |> Plug.Conn.put_resp_content_type("audio/wav")
        |> Plug.Conn.send_resp(200, Fixtures.sample_live_recording_content())
      end)

      for {module, function, args} <- calls do
        assert {:ok, _body} = apply(module, function, args)
      end

      paths =
        for _ <- calls do
          assert_received {:stubbed_request, conn}
          "#{conn.method} #{conn.request_path}"
        end

      assert paths == [
               "POST /v1/live/sessions",
               "POST /v1/live/sessions/ses_x/accept",
               "POST /v1/live/sessions/ses_x/fork",
               "POST /v1/live/sessions/ses_x/hangup",
               "POST /v1/live/sessions/ses_x/refer",
               "POST /v1/live/sessions/ses_x/reject",
               "GET /v1/live/sessions/ses_x/content"
             ]

      refute_received {:stubbed_request, _}
    end
  end
end

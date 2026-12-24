defmodule ExOpenAI.RealtimeTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.{Error, Fixtures, Realtime}

  @stub_name :realtime_test_stub

  doctest Realtime

  @call_id "call_test_123"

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

  # Responds with a raw body of the given content type (SDP text, audio,
  # recording bytes — content the JSON decoders leave alone).
  defp stub_raw(status, content_type, body) do
    Req.Test.stub(@stub_name, fn conn ->
      send(self(), {:stubbed_request, conn})

      conn
      |> Plug.Conn.put_resp_content_type(content_type)
      |> Plug.Conn.send_resp(status, body)
    end)
  end

  # ---------------------------------------------------------------------------
  # create_call/3 — POST /realtime/calls
  # ---------------------------------------------------------------------------

  describe "create_call/3 (POST /realtime/calls)" do
    test "posts the SDP offer as an application/sdp body" do
      stub_raw(200, "application/sdp", Fixtures.sample_sdp_answer())

      assert {:ok, answer} = Realtime.create_call(client(), Fixtures.sample_sdp_offer())

      # The API's SDP answer comes back undecoded.
      assert answer == Fixtures.sample_sdp_answer()

      conn = assert_stubbed_request("POST", "/v1/realtime/calls")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/sdp"} in conn.req_headers

      assert read_body(conn) == Fixtures.sample_sdp_offer()
    end

    test "with :session switches to multipart with the sdp file and session field" do
      stub_raw(200, "application/sdp", Fixtures.sample_sdp_answer())

      session = %{"type" => "client_secret", "model" => "gpt-realtime"}

      assert {:ok, answer} =
               Realtime.create_call(client(), Fixtures.sample_sdp_offer(), session: session)

      assert answer == Fixtures.sample_sdp_answer()

      conn = assert_stubbed_request("POST", "/v1/realtime/calls")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      {"content-type", content_type} = List.keyfind(conn.req_headers, "content-type", 0)
      assert String.starts_with?(content_type, "multipart/form-data; boundary=")

      body = read_body(conn)
      # The SDP offer travels as the "sdp" file part...
      assert body =~ Fixtures.sample_sdp_offer()
      assert body =~ ~s(name="sdp")
      assert body =~ "application/sdp"

      # ...and the session configuration as the JSON-encoded "session" field.
      assert body =~ ~s(name="session")
      assert body =~ Jason.encode!(session)
    end

    test "maps an error to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_batch_create_error())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Realtime.create_call(client(), "not really sdp")

      conn = assert_stubbed_request("POST", "/v1/realtime/calls")
      assert {"content-type", "application/sdp"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # accept_call/4 — POST /realtime/calls/{call_id}/accept
  # ---------------------------------------------------------------------------

  describe "accept_call/4 (POST /realtime/calls/{call_id}/accept)" do
    test "accepts a call" do
      stub_json(200, Fixtures.sample_realtime_call("accepted"))

      params = %{"session" => %{"model" => "gpt-realtime"}}

      assert {:ok, call} = Realtime.accept_call(client(), @call_id, params)
      assert call["status"] == "accepted"

      conn = assert_stubbed_request("POST", "/v1/realtime/calls/#{@call_id}/accept")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "defaults the body to an empty object" do
      stub_json(200, Fixtures.sample_realtime_call("accepted"))

      assert {:ok, _call} = Realtime.accept_call(client(), @call_id)

      conn = assert_stubbed_request("POST", "/v1/realtime/calls/#{@call_id}/accept")
      assert read_json_body(conn) == %{}
    end

    test "maps a 404 for an unknown call to ExOpenAI.Error" do
      stub_json(404, Fixtures.sample_realtime_call_not_found())

      assert {:error, %Error{status: 404, reason: :not_found} = error} =
               Realtime.accept_call(client(), "call_missing")

      assert error.message == "No such realtime call: call_missing"

      assert_stubbed_request("POST", "/v1/realtime/calls/call_missing/accept")
    end
  end

  # ---------------------------------------------------------------------------
  # hangup_call/3 — POST /realtime/calls/{call_id}/hangup
  # ---------------------------------------------------------------------------

  describe "hangup_call/3 (POST /realtime/calls/{call_id}/hangup)" do
    test "hangs up a call with an empty body" do
      stub_json(200, Fixtures.sample_realtime_call("ended"))

      assert {:ok, call} = Realtime.hangup_call(client(), @call_id)
      assert call["status"] == "ended"

      conn = assert_stubbed_request("POST", "/v1/realtime/calls/#{@call_id}/hangup")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_body(conn) == ""
    end

    test "maps a 400 state error to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_realtime_call_state_error())

      assert {:error, %Error{status: 400, reason: :api_error} = error} =
               Realtime.hangup_call(client(), @call_id)

      assert error.message == "Cannot hang up call call_test_123: it is no longer active"

      assert_stubbed_request("POST", "/v1/realtime/calls/#{@call_id}/hangup")
    end
  end

  # ---------------------------------------------------------------------------
  # refer_call/4 — POST /realtime/calls/{call_id}/refer
  # ---------------------------------------------------------------------------

  describe "refer_call/4 (POST /realtime/calls/{call_id}/refer)" do
    test "refers a call" do
      stub_json(200, Fixtures.sample_realtime_call("referred"))

      params = %{"sip" => %{"to" => "sip:agent@example.com"}}

      assert {:ok, call} = Realtime.refer_call(client(), @call_id, params)
      assert call["status"] == "referred"

      conn = assert_stubbed_request("POST", "/v1/realtime/calls/#{@call_id}/refer")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps an error to ExOpenAI.Error" do
      stub_json(404, Fixtures.sample_realtime_call_not_found())

      assert {:error, %Error{reason: :not_found}} =
               Realtime.refer_call(client(), "call_missing", %{})

      assert_stubbed_request("POST", "/v1/realtime/calls/call_missing/refer")
    end
  end

  # ---------------------------------------------------------------------------
  # reject_call/4 — POST /realtime/calls/{call_id}/reject
  # ---------------------------------------------------------------------------

  describe "reject_call/4 (POST /realtime/calls/{call_id}/reject)" do
    test "rejects a call" do
      stub_json(200, Fixtures.sample_realtime_call("rejected"))

      params = %{"reason" => "busy"}

      assert {:ok, call} = Realtime.reject_call(client(), @call_id, params)
      assert call["status"] == "rejected"

      conn = assert_stubbed_request("POST", "/v1/realtime/calls/#{@call_id}/reject")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps an error to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_realtime_call_state_error())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Realtime.reject_call(client(), @call_id)

      assert_stubbed_request("POST", "/v1/realtime/calls/#{@call_id}/reject")
    end
  end

  # ---------------------------------------------------------------------------
  # create_client_secret/3 — POST /realtime/client_secrets
  # ---------------------------------------------------------------------------

  describe "create_client_secret/3 (POST /realtime/client_secrets)" do
    test "creates a client secret" do
      stub_json(200, Fixtures.sample_realtime_client_secret())

      params = %{
        "session" => %{"model" => "gpt-realtime"},
        "expires_after" => %{"seconds" => 3600}
      }

      assert {:ok, secret} = Realtime.create_client_secret(client(), params)

      # The short-lived value clients present on the WebSocket handshake.
      assert secret["client_secret"]["value"] == "cs_sk_test_realtime_secret_123"

      conn = assert_stubbed_request("POST", "/v1/realtime/client_secrets")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps an error to ExOpenAI.Error" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{reason: :unauthorized}} =
               Realtime.create_client_secret(client(), %{})
    end
  end

  # ---------------------------------------------------------------------------
  # create_session/3 — POST /realtime/sessions
  # ---------------------------------------------------------------------------

  describe "create_session/3 (POST /realtime/sessions)" do
    test "creates a session" do
      stub_json(200, Fixtures.sample_realtime_session())

      params = %{"model" => "gpt-realtime", "modalities" => ["audio", "text"]}

      assert {:ok, session} = Realtime.create_session(client(), params)
      assert session["model"] == "gpt-realtime"

      conn = assert_stubbed_request("POST", "/v1/realtime/sessions")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps an error to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_batch_create_error())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Realtime.create_session(client(), %{})
    end
  end

  # ---------------------------------------------------------------------------
  # create_transcription_session/3 — POST /realtime/transcription_sessions
  # ---------------------------------------------------------------------------

  describe "create_transcription_session/3 (POST /realtime/transcription_sessions)" do
    test "creates a transcription session" do
      stub_json(200, Fixtures.sample_realtime_transcription_session())

      params = %{
        "model" => "gpt-realtime-whisper",
        "transcription" => %{"model" => "gpt-transcribe"}
      }

      assert {:ok, session} = Realtime.create_transcription_session(client(), params)
      assert session["modalities"] == ["text"]

      conn = assert_stubbed_request("POST", "/v1/realtime/transcription_sessions")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps an error to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_batch_create_error())

      assert {:error, %Error{reason: :api_error}} =
               Realtime.create_transcription_session(client(), %{})
    end
  end

  # ---------------------------------------------------------------------------
  # create_translation_client_secret/3 — POST /realtime/translations/client_secrets
  # ---------------------------------------------------------------------------

  describe "create_translation_client_secret/3 (POST /realtime/translations/client_secrets)" do
    test "creates a translation client secret" do
      stub_json(200, Fixtures.sample_realtime_client_secret())

      params = %{"session" => %{"model" => "gpt-realtime-translate"}}

      assert {:ok, secret} = Realtime.create_translation_client_secret(client(), params)
      assert is_binary(secret["client_secret"]["value"])

      conn = assert_stubbed_request("POST", "/v1/realtime/translations/client_secrets")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps an error to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_batch_create_error())

      assert {:error, %Error{reason: :api_error}} =
               Realtime.create_translation_client_secret(client(), %{})
    end
  end

  # ---------------------------------------------------------------------------
  # Per-request options
  # ---------------------------------------------------------------------------

  describe "per-request options" do
    test "forwards :headers plus organization and project overrides" do
      stub_json(200, Fixtures.sample_realtime_session())

      opts = [
        headers: [{"x-trace", "1"}],
        organization: "org_per_request",
        project: "proj_per_request"
      ]

      assert {:ok, _session} =
               Realtime.create_session(client(), %{"model" => "gpt-realtime"}, opts)

      conn = assert_stubbed_request("POST", "/v1/realtime/sessions")

      assert {"x-trace", "1"} in conn.req_headers
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
    end

    test "client-level organization and project headers are set per client" do
      stub_json(200, Fixtures.sample_realtime_session())

      client = client(organization: "org_client", project: "proj_client")

      assert {:ok, _session} = Realtime.create_session(client, %{"model" => "gpt-realtime"})

      conn = assert_stubbed_request("POST", "/v1/realtime/sessions")

      assert {"openai-organization", "org_client"} in conn.req_headers
      assert {"openai-project", "proj_client"} in conn.req_headers
    end

    test "keeps the content type for create_call when extra headers are given" do
      stub_raw(200, "application/sdp", Fixtures.sample_sdp_answer())

      assert {:ok, _answer} =
               Realtime.create_call(client(), Fixtures.sample_sdp_offer(),
                 headers: [{"x-trace", "1"}]
               )

      conn = assert_stubbed_request("POST", "/v1/realtime/calls")

      assert {"x-trace", "1"} in conn.req_headers
      assert {"content-type", "application/sdp"} in conn.req_headers
    end

    test "expands list-valued :params into repeated query keys" do
      stub_json(200, Fixtures.sample_realtime_session())

      opts = [params: [filter: ["a", "b"], format: "json"]]

      assert {:ok, _session} =
               Realtime.create_session(client(), %{"model" => "gpt-realtime"}, opts)

      conn = assert_stubbed_request("POST", "/v1/realtime/sessions")

      assert conn.query_string =~ "filter=a"
      assert conn.query_string =~ "filter=b"
      assert conn.query_string =~ "format=json"
    end
  end

  # ---------------------------------------------------------------------------
  # Codec: client-event builders
  # ---------------------------------------------------------------------------

  describe "client event builders" do
    test "session_update wraps the config" do
      config = %{"voice" => "alloy", "turn_detection" => %{"type" => "server_vad"}}

      assert Realtime.session_update(config) ==
               %{"type" => "session.update", "session" => config}
    end

    test "append_audio_event base64-encodes the PCM bytes" do
      event = Realtime.append_audio_event("rawpcm")

      assert event["type"] == "input_audio_buffer.append"
      assert Base.decode64!(event["audio"]) == "rawpcm"
    end

    test "commit_event" do
      assert Realtime.commit_event() == %{"type" => "input_audio_buffer.commit"}
    end

    test "create_response_event with and without config" do
      assert Realtime.create_response_event() == %{"type" => "response.create"}

      assert Realtime.create_response_event(%{"modalities" => ["audio"]}) == %{
               "type" => "response.create",
               "response" => %{"modalities" => ["audio"]}
             }
    end

    test "text_item builds a user message item" do
      event = Realtime.text_item("hello")

      assert event["type"] == "conversation.item.create"

      assert event["item"]["content"] == [
               %{"type" => "input_text", "text" => "hello"}
             ]
    end

    test "function_call_output builds a tool-result item" do
      event = Realtime.function_call_output("call_1", "72F")

      assert event["item"]["type"] == "function_call_output"
      assert event["item"]["call_id"] == "call_1"
      assert event["item"]["output"] == "72F"
    end
  end

  # ---------------------------------------------------------------------------
  # Codec: encode/parse
  # ---------------------------------------------------------------------------

  describe "encode/parse round-trip" do
    test "encode produces JSON that parse_event decodes back" do
      event = Realtime.session_update(%{"voice" => "alloy"})
      json = Realtime.encode(event)

      assert is_binary(json)
      assert {:ok, ^event} = Realtime.parse_event(json)
    end

    test "parse_event passes a map through unchanged" do
      assert {:ok, %{"type" => "x"}} = Realtime.parse_event(%{"type" => "x"})
    end

    test "round-trips the fixture events" do
      for event <- [
            Fixtures.sample_realtime_session_updated_event(),
            Fixtures.sample_realtime_audio_delta_event(),
            Fixtures.sample_realtime_response_done_event()
          ] do
        assert {:ok, ^event} = Realtime.parse_event(Realtime.encode(event))
      end
    end
  end

  # Malformed frames: text that is not valid JSON surfaces a
  # Jason.DecodeError instead of crashing; Connection drops such frames.
  describe "parse_event/1 malformed frames" do
    test "maps invalid JSON to a Jason.DecodeError" do
      assert {:error, %Jason.DecodeError{}} = Realtime.parse_event("{not json")
    end
  end

  # ---------------------------------------------------------------------------
  # Codec: server-event helpers
  # ---------------------------------------------------------------------------

  describe "server event helpers" do
    test "audio_delta extracts base64 audio only from the audio delta event" do
      delta_event = Fixtures.sample_realtime_audio_delta_event()

      assert Realtime.audio_delta(delta_event) == Base.encode64("rawpcm")

      assert Realtime.audio_delta(Fixtures.sample_realtime_response_done_event()) == nil
      assert Realtime.audio_delta(%{}) == nil
    end

    test "event_type reads the type or nil" do
      assert Realtime.event_type(Fixtures.sample_realtime_session_updated_event()) ==
               "session.updated"

      assert Realtime.event_type(%{}) == nil
    end
  end

  # The doctest examples cover the simple cases; this exercises the
  # guard-protected paths of every endpoint with the exact path shapes.
  describe "path shapes" do
    test "every function builds its exact path" do
      calls = [
        {Realtime, :create_call, [client(), Fixtures.sample_sdp_offer()]},
        {Realtime, :accept_call, [client(), "call_x"]},
        {Realtime, :hangup_call, [client(), "call_x"]},
        {Realtime, :refer_call, [client(), "call_x"]},
        {Realtime, :reject_call, [client(), "call_x"]},
        {Realtime, :create_client_secret, [client(), %{}]},
        {Realtime, :create_session, [client(), %{}]},
        {Realtime, :create_transcription_session, [client(), %{}]},
        {Realtime, :create_translation_client_secret, [client(), %{}]}
      ]

      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.send_resp(200, Jason.encode!(Fixtures.sample_realtime_call()))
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
               "POST /v1/realtime/calls",
               "POST /v1/realtime/calls/call_x/accept",
               "POST /v1/realtime/calls/call_x/hangup",
               "POST /v1/realtime/calls/call_x/refer",
               "POST /v1/realtime/calls/call_x/reject",
               "POST /v1/realtime/client_secrets",
               "POST /v1/realtime/sessions",
               "POST /v1/realtime/transcription_sessions",
               "POST /v1/realtime/translations/client_secrets"
             ]

      refute_received {:stubbed_request, _}
    end
  end
end

defmodule ExOpenAI.AudioTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.{Audio, Error, Fixtures}

  @stub_name :audio_test_stub

  doctest Audio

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

  defp read_body(conn) do
    {:ok, body, _conn} = Plug.Conn.read_body(conn)
    body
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

  # Responds with a raw body of the given content type (audio bytes, plain
  # text), bypassing JSON decoding.
  defp stub_raw(status, content_type, body) do
    Req.Test.stub(@stub_name, fn conn ->
      send(self(), {:stubbed_request, conn})

      conn
      |> Plug.Conn.put_resp_content_type(content_type)
      |> Plug.Conn.send_resp(status, body)
    end)
  end

  # Streams `wire` (an SSE body) as a chunked text/event-stream response.
  defp stub_sse(wire) do
    Req.Test.stub(@stub_name, fn conn ->
      send(self(), {:stubbed_request, conn})

      conn =
        conn
        |> Plug.Conn.put_resp_content_type("text/event-stream")
        |> Plug.Conn.send_chunked(200)

      {:ok, conn} = Plug.Conn.chunk(conn, wire)
      conn
    end)
  end

  # A real, short-lived file on disk for the path-based upload sources.
  defp with_temp_audio_file(fun) do
    path =
      Path.join(
        System.tmp_dir!(),
        "ex_openai_audio_test_#{System.unique_integer([:positive])}.wav"
      )

    File.write!(path, Fixtures.sample_speech_audio())

    try do
      fun.(path)
    after
      File.rm(path)
    end
  end

  defp speech_params do
    %{
      "model" => "gpt-4o-mini-tts",
      "input" => "Hello from ExOpenAI",
      "voice" => "alloy"
    }
  end

  # ---------------------------------------------------------------------------
  # create_speech/3 — POST /audio/speech
  # ---------------------------------------------------------------------------

  describe "create_speech/3 (POST /audio/speech)" do
    test "sends a JSON body and returns the raw audio bytes" do
      stub_raw(200, "audio/mpeg", Fixtures.sample_speech_audio())

      params = speech_params()

      assert {:ok, audio} = Audio.create_speech(client(), params)
      assert audio == Fixtures.sample_speech_audio()

      conn = assert_stubbed_request("POST", "/v1/audio/speech")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "returns parsed SSE events when the response is text/event-stream" do
      stub_sse(
        Fixtures.sample_speech_sse_wire([
          Fixtures.sample_speech_delta_event("aGVsbG8="),
          Fixtures.sample_speech_done_event()
        ])
      )

      params = Map.put(speech_params(), "stream", true)

      assert {:ok, events} = Audio.create_speech(client(), params)

      assert [
               %{"type" => "speech.audio.delta", "audio" => "aGVsbG8="},
               %{"type" => "speech.audio.done"}
             ] = events

      conn = assert_stubbed_request("POST", "/v1/audio/speech")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_json_body(conn)["stream"] == true
    end

    test "maps error responses to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{reason: :api_error} = error} =
               Audio.create_speech(client(), speech_params())

      assert error.status == 400
      assert error.message == "Incorrect API key provided"

      conn = assert_stubbed_request("POST", "/v1/audio/speech")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "propagates transport errors as {:error, %ExOpenAI.Error{reason: :connection_error}}" do
      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})
        Req.Test.transport_error(conn, :timeout)
      end)

      assert {:error, %Error{reason: :connection_error} = error} =
               Audio.create_speech(client(), speech_params())

      assert Exception.message(error) =~ "timeout"
    end

    test "maps non-exception transport failures to inspect() text" do
      # The Req adapter only carries exception terms, so the non-exception
      # branch is covered through the public handler, like client_test.exs
      # does for ExOpenAI.Client.handle_response/1.
      assert {:error, %Error{reason: :connection_error, message: message}} =
               Audio.handle_audio_response({:error, :closed})

      assert message == ":closed"
    end
  end

  # ---------------------------------------------------------------------------
  # stream_speech/4 — POST /audio/speech with "stream" => true
  # ---------------------------------------------------------------------------

  describe "stream_speech/4 (POST /audio/speech, SSE)" do
    setup do
      [parent: self()]
    end

    test "forces stream: true and delivers each event to the callback", %{parent: parent} do
      stub_sse(
        Fixtures.sample_speech_sse_wire([
          Fixtures.sample_speech_delta_event("aGVsbG8="),
          Fixtures.sample_speech_done_event()
        ])
      )

      assert :ok =
               Audio.stream_speech(client(), speech_params(), fn event ->
                 send(parent, {:chunk, event})
               end)

      assert_receive {:chunk, %{"type" => "speech.audio.delta", "audio" => "aGVsbG8="}}
      assert_receive {:chunk, %{"type" => "speech.audio.done"}}
      refute_receive {:chunk, _}

      conn = assert_stubbed_request("POST", "/v1/audio/speech")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_json_body(conn)["stream"] == true
    end

    test "overrides a caller-supplied stream value with true", %{parent: parent} do
      stub_sse(Fixtures.sample_speech_sse_wire([Fixtures.sample_speech_done_event()]))

      params = Map.put(speech_params(), "stream", false)

      assert :ok =
               Audio.stream_speech(client(), params, fn event -> send(parent, {:chunk, event}) end)

      assert_receive {:chunk, %{"type" => "speech.audio.done"}}
      assert read_json_body(assert_stubbed_request("POST", "/v1/audio/speech"))["stream"] == true
    end

    test "maps non-2xx responses to ExOpenAI.Error" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{reason: :unauthorized} = error} =
               Audio.stream_speech(client(), speech_params(), fn _event -> :ok end)

      # Streamed responses keep their raw body, so the error message is not
      # extracted; the status, reason and request still carry through.
      assert error.status == 401
    end

    test "propagates transport errors as {:error, reason}" do
      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})
        Req.Test.transport_error(conn, :timeout)
      end)

      assert {:error, %Req.TransportError{reason: :timeout}} =
               Audio.stream_speech(client(), speech_params(), fn _event -> :ok end)
    end
  end

  # ---------------------------------------------------------------------------
  # create_transcription/4 — POST /audio/transcriptions
  # ---------------------------------------------------------------------------

  describe "create_transcription/4 (POST /audio/transcriptions)" do
    setup do
      [parent: self()]
    end

    test "uploads in-memory audio and returns the decoded transcription" do
      stub_json(200, Fixtures.sample_transcription())

      source = {:content, Fixtures.sample_speech_audio(), "meeting.wav"}
      params = %{"model" => "gpt-transcribe"}

      assert {:ok, result} = Audio.create_transcription(client(), source, params)
      assert result == Fixtures.sample_transcription()

      conn = assert_stubbed_request("POST", "/v1/audio/transcriptions")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert {"content-type", content_type} = List.keyfind(conn.req_headers, "content-type", 0)

      assert String.starts_with?(content_type, "multipart/form-data; boundary=")

      body = read_body(conn)
      assert body =~ ~s(name="file"; filename="meeting.wav")
      assert body =~ "content-type: audio/wav"
      assert body =~ ~s(name="model")
      assert body =~ "gpt-transcribe"
    end

    test "reads a local file path and uploads it with filename and content type" do
      stub_json(200, Fixtures.sample_transcription())

      with_temp_audio_file(fn path ->
        assert {:ok, _result} =
                 Audio.create_transcription(client(), path, %{"model" => "gpt-transcribe"})
      end)

      conn = assert_stubbed_request("POST", "/v1/audio/transcriptions")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      body = read_body(conn)
      assert body =~ ~s(name="file"; filename=")
      assert body =~ ".wav"
      assert body =~ "content-type: audio/wav"
      assert body =~ ~s(name="model")
    end

    test "accepts {:file, path} and {filename, contents} sources" do
      with_temp_audio_file(fn path ->
        stub_json(200, Fixtures.sample_transcription())

        assert {:ok, _result} =
                 Audio.create_transcription(client(), {:file, path}, %{"model" => "whisper-1"})

        conn = assert_stubbed_request("POST", "/v1/audio/transcriptions")
        body = read_body(conn)
        assert body =~ ~s(name="file"; filename=")
        assert body =~ ".wav\""
        assert body =~ "content-type: audio/wav"
      end)

      stub_json(200, Fixtures.sample_transcription())

      assert {:ok, _result} =
               Audio.create_transcription(
                 client(),
                 {"clip.wav", Fixtures.sample_speech_audio()},
                 %{"model" => "whisper-1"}
               )

      conn = assert_stubbed_request("POST", "/v1/audio/transcriptions")
      body = read_body(conn)
      assert body =~ ~s(name="file"; filename="clip.wav")
      assert body =~ "content-type: audio/wav"
    end

    test "sends a plain url field for {:url, url} sources" do
      stub_json(200, Fixtures.sample_transcription())

      url = "https://example.com/meeting.wav"

      assert {:ok, _result} =
               Audio.create_transcription(client(), {:url, url}, %{"model" => "gpt-transcribe"})

      conn = assert_stubbed_request("POST", "/v1/audio/transcriptions")
      body = read_body(conn)
      assert body =~ ~s(name="url")
      assert body =~ url
      refute body =~ "filename="
    end

    test "returns the plain text body for response_format: text" do
      stub_raw(200, "text/plain", Fixtures.sample_transcription_text())

      params = %{
        "model" => "whisper-1",
        "response_format" => "text"
      }

      source = {:content, Fixtures.sample_speech_audio(), "meeting.wav"}

      assert {:ok, text} = Audio.create_transcription(client(), source, params)
      assert text == Fixtures.sample_transcription_text()

      conn = assert_stubbed_request("POST", "/v1/audio/transcriptions")
      assert read_body(conn) =~ ~s(name="response_format")
    end

    test "sends the diarized_json response format and returns speaker-labeled segments" do
      stub_json(200, Fixtures.sample_diarized_transcription())

      params = %{
        "model" => "whisper-1",
        "response_format" => "diarized_json",
        "timestamp_granularities" => ["word", "segment"]
      }

      source = {:content, Fixtures.sample_speech_audio(), "meeting.wav"}

      assert {:ok, result} = Audio.create_transcription(client(), source, params)
      assert result == Fixtures.sample_diarized_transcription()
      assert [%{"speaker" => "SPEAKER_00"}] = result["segments"]

      conn = assert_stubbed_request("POST", "/v1/audio/transcriptions")
      body = read_body(conn)
      assert body =~ ~s(name="response_format")
      assert body =~ "diarized_json"
      assert length(Regex.scan(~r/timestamp_granularities\[\]/, body)) == 2
    end

    test "sends list parameters as repeated key[] parts and drops nil values" do
      stub_json(200, Fixtures.sample_transcription())

      params = %{
        "model" => "whisper-1",
        "timestamp_granularities" => ["word", "segment"],
        "include" => ["logprobs"],
        "prompt" => nil
      }

      source = {:content, Fixtures.sample_speech_audio(), "meeting.wav"}

      assert {:ok, _result} = Audio.create_transcription(client(), source, params)

      body = read_body(assert_stubbed_request("POST", "/v1/audio/transcriptions"))

      assert length(Regex.scan(~r/timestamp_granularities\[\]/, body)) == 2
      assert body =~ "word"
      assert body =~ "segment"
      assert body =~ ~s(name="include[]")
      assert body =~ "logprobs"
      refute body =~ ~s(name="prompt")
    end

    test "maps a 400 for an undecodable file to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_audio_file_error())

      source = {:content, <<0, 1, 2>>, "broken.wav"}

      assert {:error, %Error{reason: :api_error} = error} =
               Audio.create_transcription(client(), source, %{"model" => "whisper-1"})

      assert error.status == 400
      assert error.message == "The audio file could not be decoded"

      _conn = assert_stubbed_request("POST", "/v1/audio/transcriptions")
    end

    test "raises File.Error for a missing local file" do
      missing = Path.join(System.tmp_dir!(), "ex_openai_audio_missing_test.wav")

      assert_raise File.Error, ~r/no.such.file/, fn ->
        Audio.create_transcription(client(), {:file, missing}, %{"model" => "whisper-1"})
      end
    end

    test "streams transcript events to the callback when :callback is given", %{parent: parent} do
      stub_sse(
        Fixtures.sample_transcription_sse_wire([
          Fixtures.sample_transcript_text_delta_event("Imagine "),
          Fixtures.sample_transcript_text_delta_event("the wildest idea"),
          Fixtures.sample_transcript_text_done_event()
        ])
      )

      params = %{"model" => "gpt-transcribe", "response_format" => "text"}
      source = {:content, Fixtures.sample_speech_audio(), "meeting.wav"}

      assert :ok =
               Audio.create_transcription(
                 client(),
                 source,
                 params,
                 callback: fn event -> send(parent, {:chunk, event}) end
               )

      assert_receive {:chunk, %{"type" => "transcript.text.delta", "delta" => "Imagine "}}
      assert_receive {:chunk, %{"type" => "transcript.text.delta", "delta" => "the wildest idea"}}
      assert_receive {:chunk, %{"type" => "transcript.text.done"}}
      refute_receive {:chunk, _}

      conn = assert_stubbed_request("POST", "/v1/audio/transcriptions")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", content_type} = List.keyfind(conn.req_headers, "content-type", 0)
      assert String.starts_with?(content_type, "multipart/form-data; boundary=")

      body = read_body(conn)
      assert body =~ ~s(name="stream")
      assert body =~ "true"
      assert body =~ ~s(name="file")
    end

    test "maps an HTTP error to ExOpenAI.Error before the stream starts with :callback" do
      stub_json(429, Fixtures.sample_rate_limit_error())

      params = %{"model" => "whisper-1"}
      source = {:content, Fixtures.sample_speech_audio(), "meeting.wav"}

      assert {:error, %Error{status: 429, reason: :rate_limited}} =
               Audio.create_transcription(
                 client(),
                 source,
                 params,
                 callback: fn _event -> :ok end
               )

      conn = assert_stubbed_request("POST", "/v1/audio/transcriptions")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # create_voice_consent/4 — POST /audio/voice_consents
  # ---------------------------------------------------------------------------

  describe "create_voice_consent/4 (POST /audio/voice_consents)" do
    test "uploads the recording with name and language fields" do
      stub_json(200, Fixtures.sample_voice_consent())

      source = {"consent.wav", Fixtures.sample_speech_audio()}

      params = %{
        "name" => "Jane Doe consent",
        "language" => "en-US"
      }

      assert {:ok, consent} = Audio.create_voice_consent(client(), source, params)
      assert consent["object"] == "audio.voice_consent"
      assert consent["id"] == "cons_test_1234"

      conn = assert_stubbed_request("POST", "/v1/audio/voice_consents")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert {"content-type", content_type} = List.keyfind(conn.req_headers, "content-type", 0)

      assert String.starts_with?(content_type, "multipart/form-data; boundary=")

      body = read_body(conn)
      assert body =~ ~s(name="recording"; filename="consent.wav")
      assert body =~ "content-type: audio/wav"
      assert body =~ ~s(name="name")
      assert body =~ "Jane Doe consent"
      assert body =~ ~s(name="language")
      assert body =~ "en-US"
    end

    test "maps errors to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_audio_file_error())

      source = {:content, <<0, 1, 2>>, "broken.wav"}

      assert {:error, %Error{reason: :api_error} = error} =
               Audio.create_voice_consent(client(), source, %{
                 "name" => "Broken",
                 "language" => "en-US"
               })

      assert error.status == 400
      assert error.message == "The audio file could not be decoded"

      _conn = assert_stubbed_request("POST", "/v1/audio/voice_consents")
    end
  end

  # ---------------------------------------------------------------------------
  # list_voice_consents/2 — GET /audio/voice_consents
  # ---------------------------------------------------------------------------

  describe "list_voice_consents/2 (GET /audio/voice_consents)" do
    test "lists voice consents" do
      stub_json(200, Fixtures.sample_voice_consent_list())

      assert {:ok, result} = Audio.list_voice_consents(client())
      assert result["object"] == "list"
      assert [%{"id" => "cons_test_1234"}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/audio/voice_consents")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "forwards scalar and list query params" do
      stub_json(200, Fixtures.sample_voice_consent_list())

      assert {:ok, _result} =
               Audio.list_voice_consents(client(), params: [limit: 20])

      conn = assert_stubbed_request("GET", "/v1/audio/voice_consents")
      assert conn.query_string =~ "limit=20"

      stub_json(200, Fixtures.sample_voice_consent_list())

      assert {:ok, _result} =
               Audio.list_voice_consents(client(),
                 params: [after: ["cons_a", "cons_b"], limit: 2]
               )

      conn = assert_stubbed_request("GET", "/v1/audio/voice_consents")
      assert conn.query_string =~ "after=cons_a"
      assert conn.query_string =~ "after=cons_b"
      assert conn.query_string =~ "limit=2"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} =
               Audio.list_voice_consents(client())

      conn = assert_stubbed_request("GET", "/v1/audio/voice_consents")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # get_voice_consent/3 — GET /audio/voice_consents/{consent_id}
  # ---------------------------------------------------------------------------

  describe "get_voice_consent/3 (GET /audio/voice_consents/{consent_id})" do
    test "retrieves a voice consent" do
      stub_json(200, Fixtures.sample_voice_consent())

      assert {:ok, consent} = Audio.get_voice_consent(client(), "cons_test_1234")
      assert consent["id"] == "cons_test_1234"
      assert consent["language"] == "en-US"

      conn = assert_stubbed_request("GET", "/v1/audio/voice_consents/cons_test_1234")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to ExOpenAI.Error" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found} = error} =
               Audio.get_voice_consent(client(), "cons_missing")

      assert error.status == 404

      _conn = assert_stubbed_request("GET", "/v1/audio/voice_consents/cons_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # update_voice_consent/4 — POST /audio/voice_consents/{consent_id}
  # ---------------------------------------------------------------------------

  describe "update_voice_consent/4 (POST /audio/voice_consents/{consent_id})" do
    test "updates the consent label" do
      updated = Map.put(Fixtures.sample_voice_consent(), "name", "Renamed consent")
      stub_json(200, updated)

      assert {:ok, consent} =
               Audio.update_voice_consent(client(), "cons_test_1234", %{
                 "name" => "Renamed consent"
               })

      assert consent["name"] == "Renamed consent"

      conn = assert_stubbed_request("POST", "/v1/audio/voice_consents/cons_test_1234")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers
      assert read_json_body(conn) == %{"name" => "Renamed consent"}
    end

    test "maps errors to ExOpenAI.Error" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Audio.update_voice_consent(client(), "cons_missing", %{"name" => "Nope"})

      _conn = assert_stubbed_request("POST", "/v1/audio/voice_consents/cons_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # delete_voice_consent/3 — DELETE /audio/voice_consents/{consent_id}
  # ---------------------------------------------------------------------------

  describe "delete_voice_consent/3 (DELETE /audio/voice_consents/{consent_id})" do
    test "deletes a voice consent" do
      stub_json(200, Fixtures.sample_deleted_voice_consent())

      assert {:ok, deleted} = Audio.delete_voice_consent(client(), "cons_test_1234")
      assert deleted["object"] == "audio.voice_consent"
      assert deleted["deleted"] == true

      conn = assert_stubbed_request("DELETE", "/v1/audio/voice_consents/cons_test_1234")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Audio.delete_voice_consent(client(), "cons_missing")

      conn = assert_stubbed_request("DELETE", "/v1/audio/voice_consents/cons_missing")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # create_voice/3 — POST /audio/voices
  # ---------------------------------------------------------------------------

  describe "create_voice/3 (POST /audio/voices)" do
    test "sends a prompt-voice JSON body" do
      stub_json(200, Fixtures.sample_voice())

      params = %{
        "type" => "prompt",
        "name" => "Warm narrator",
        "prompt" => "A warm, mid-Atlantic late-night radio voice"
      }

      assert {:ok, voice} = Audio.create_voice(client(), params)
      assert voice["object"] == "audio.voice"
      assert voice["type"] == "prompt"

      conn = assert_stubbed_request("POST", "/v1/audio/voices")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "sends an audio_sample recording with fields as multipart" do
      stub_json(200, Fixtures.sample_voice())

      params = %{
        "name" => "Warm narrator",
        "consent" => "cons_test_1234"
      }

      assert {:ok, _voice} =
               Audio.create_voice(
                 client(),
                 params,
                 audio_sample: {"sample.wav", Fixtures.sample_speech_audio()}
               )

      conn = assert_stubbed_request("POST", "/v1/audio/voices")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert {"content-type", content_type} = List.keyfind(conn.req_headers, "content-type", 0)

      assert String.starts_with?(content_type, "multipart/form-data; boundary=")

      body = read_body(conn)
      assert body =~ ~s(name="audio_sample"; filename="sample.wav")
      assert body =~ "content-type: audio/wav"
      assert body =~ ~s(name="name")
      assert body =~ "Warm narrator"
      assert body =~ ~s(name="consent")
      assert body =~ "cons_test_1234"
    end

    test "maps errors to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      params = %{"type" => "prompt", "name" => "", "prompt" => "x"}

      assert {:error, %Error{reason: :api_error} = error} = Audio.create_voice(client(), params)
      assert error.message == "Incorrect API key provided"

      _conn = assert_stubbed_request("POST", "/v1/audio/voices")
    end
  end

  # ---------------------------------------------------------------------------
  # delete_voice/3 — DELETE /audio/voices/{voice_id}
  # ---------------------------------------------------------------------------

  describe "delete_voice/3 (DELETE /audio/voices/{voice_id})" do
    test "deletes a custom voice" do
      stub_json(200, Fixtures.sample_deleted_voice())

      assert {:ok, deleted} = Audio.delete_voice(client(), "voice_test_1234")
      assert deleted["object"] == "audio.voice.deleted"
      assert deleted["deleted"] == true

      conn = assert_stubbed_request("DELETE", "/v1/audio/voices/voice_test_1234")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Audio.delete_voice(client(), "voice_missing")

      conn = assert_stubbed_request("DELETE", "/v1/audio/voices/voice_missing")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # Per-request options
  # ---------------------------------------------------------------------------

  describe "per-request options" do
    test "forwards :headers plus organization and project overrides" do
      stub_raw(200, "audio/mpeg", Fixtures.sample_speech_audio())

      opts = [
        headers: [{"x-trace", "1"}],
        organization: "org_per_request",
        project: "proj_per_request"
      ]

      assert {:ok, _audio} = Audio.create_speech(client(), speech_params(), opts)

      conn = assert_stubbed_request("POST", "/v1/audio/speech")

      assert {"x-trace", "1"} in conn.req_headers
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
    end

    test "client-level organization and project headers are set per client" do
      stub_raw(200, "audio/mpeg", Fixtures.sample_speech_audio())

      client = client(organization: "org_client", project: "proj_client")

      assert {:ok, _audio} = Audio.create_speech(client, speech_params())

      conn = assert_stubbed_request("POST", "/v1/audio/speech")

      assert {"openai-organization", "org_client"} in conn.req_headers
      assert {"openai-project", "proj_client"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  describe "save/2 and extract_transcript/1" do
    test "saves raw audio bytes to a file" do
      path = Path.join(System.tmp_dir!(), "ex_openai_audio_save_test.mp3")

      try do
        assert :ok = Audio.save(Fixtures.sample_speech_audio(), path)
        assert File.read!(path) == Fixtures.sample_speech_audio()
      after
        File.rm(path)
      end
    end

    test "extract_transcript returns the text or nil" do
      assert Audio.extract_transcript(%{"text" => "hello"}) == "hello"
      assert Audio.extract_transcript(%{"text" => 42}) == nil
      assert Audio.extract_transcript(%{}) == nil
    end
  end
end

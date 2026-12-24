defmodule ExOpenAITest do
  @moduledoc "Smoke tests for the top-level ExOpenAI facade."
  use ExUnit.Case, async: true

  alias ExOpenAI.{Error, Fixtures}

  @stub_name :facade_test_stub

  doctest ExOpenAI

  test "version/0 returns the project version" do
    assert ExOpenAI.version() == Mix.Project.config()[:version]
  end

  test "the OTP application starts its supervisor" do
    assert is_pid(Process.whereis(ExOpenAI.Supervisor))
  end

  describe "facade delegates" do
    test "new/2 delegates to ExOpenAI.Client.new/2" do
      client = ExOpenAI.new("sk-test", plug: {Req.Test, @stub_name})

      assert %Req.Request{} = client
      assert Keyword.has_key?(client.request_steps, :openai_auth)

      # The one-argument form also delegates.
      assert %Req.Request{} = ExOpenAI.new("sk-test")
    end

    test "admin_client/2 delegates and authenticates with the admin key" do
      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})
        Req.Test.json(conn, %{"data" => []})
      end)

      client =
        ExOpenAI.admin_client("sk-admin-1", plug: {Req.Test, @stub_name})
        |> Req.Request.merge_options(retry: false)

      # The one-argument form also delegates.
      assert %Req.Request{} = ExOpenAI.admin_client("sk-admin-1")

      assert {:ok, %{"data" => []}} = ExOpenAI.get(client, "/organization/admin_api_keys")

      assert_received {:stubbed_request, conn}
      assert {"authorization", "Bearer sk-admin-1"} in conn.req_headers
    end

    test "get/3, post/4, delete/3 delegate to the client helpers" do
      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})
        Req.Test.json(conn, Fixtures.sample_models_response())
      end)

      client = Fixtures.test_client(@stub_name)

      assert {:ok, _body} = ExOpenAI.get(client, "/models")
      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/models"

      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})
        Req.Test.json(conn, Fixtures.sample_chat_completion())
      end)

      assert {:ok, _completion} =
               ExOpenAI.post(client, "/chat/completions", %{
                 "model" => "gpt-4o-mini",
                 "messages" => []
               })

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/chat/completions"
    end

    test "post_multipart/4 delegates to the client helper" do
      Req.Test.stub(@stub_name, fn conn ->
        Req.Test.json(conn, %{"id" => "file-1"})
      end)

      client = Fixtures.test_client(@stub_name)

      assert {:ok, %{"id" => "file-1"}} =
               ExOpenAI.post_multipart(client, "/files", [
                 ExOpenAI.Multipart.field("purpose", "assistants")
               ])
    end

    test "delete/3 delegates to the client helper and maps errors" do
      Req.Test.stub(@stub_name, fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.send_resp(404, Jason.encode!(Fixtures.sample_not_found_error()))
      end)

      client = Fixtures.test_client(@stub_name)

      assert {:error, %Error{reason: :not_found}} = ExOpenAI.delete(client, "/models/gpt-7")
    end

    test "healthcheck/1 delegates to the client helper" do
      Req.Test.stub(@stub_name, fn conn ->
        Req.Test.json(conn, Fixtures.sample_models_response())
      end)

      client = Fixtures.test_client(@stub_name)

      assert :ok = ExOpenAI.healthcheck(client)
    end
  end

  describe "Responses API delegates" do
    defp stub_json(term) do
      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})
        Req.Test.json(conn, term)
      end)
    end

    test "create_response, get_response, delete_response, cancel_response, list_input_items, input_tokens and compact_response reach the API" do
      client = Fixtures.test_client(@stub_name)
      params = %{"model" => "gpt-6-luna", "input" => "Say hi"}

      stub_json(Fixtures.sample_response())
      assert {:ok, _response} = ExOpenAI.create_response(client, params)
      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/responses"

      stub_json(Fixtures.sample_response())
      assert {:ok, _response} = ExOpenAI.get_response(client, "resp_test_123")
      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/responses/resp_test_123"

      # The three-arity form forwards options too.
      stub_json(Fixtures.sample_response())
      assert {:ok, _response} = ExOpenAI.get_response(client, "resp_test_123", beta: true)
      assert_received {:stubbed_request, conn}
      assert {"openai-beta", "responses_multi_agent=v1"} in conn.req_headers

      stub_json(Fixtures.sample_deleted_response())
      assert {:ok, %{"deleted" => true}} = ExOpenAI.delete_response(client, "resp_test_123")
      assert_received {:stubbed_request, conn}
      assert conn.method == "DELETE"
      assert conn.request_path == "/v1/responses/resp_test_123"

      stub_json(Fixtures.sample_cancelled_response())

      assert {:ok, %{"status" => "cancelled"}} =
               ExOpenAI.cancel_response(client, "resp_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/responses/resp_test_123/cancel"

      stub_json(Fixtures.sample_input_items())

      assert {:ok, %{"object" => "list"}} =
               ExOpenAI.list_input_items(client, "resp_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/responses/resp_test_123/input_items"

      stub_json(Fixtures.sample_input_tokens())
      assert {:ok, %{"input_tokens" => 11}} = ExOpenAI.input_tokens(client, params)
      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/responses/input_tokens"

      stub_json(Fixtures.sample_compact_response())
      assert {:ok, %{"id" => "resp_compacted_123"}} = ExOpenAI.compact_response(client, params)
      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/responses/compact"
    end

    test "stream_response delegates to Responses.stream/4" do
      client = Fixtures.test_client(@stub_name)

      wire =
        Fixtures.sample_responses_sse_wire([
          Fixtures.sample_response_created_event(Fixtures.sample_response()),
          Fixtures.sample_response_completed_event(Fixtures.sample_response())
        ])

      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})

        conn =
          conn
          |> Plug.Conn.put_resp_content_type("text/event-stream")
          |> Plug.Conn.send_chunked(200)

        {:ok, conn} = Plug.Conn.chunk(conn, wire)
        conn
      end)

      parent = self()

      assert :ok =
               ExOpenAI.stream_response(
                 client,
                 %{"model" => "gpt-6-luna", "input" => "Say hi"},
                 fn event -> send(parent, {:event, event}) end
               )

      assert_receive {:event, %{"type" => "response.created"}}
      assert_receive {:event, %{"type" => "response.completed"}}

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/responses"
    end

    test "extract_output_text delegates to Responses.extract_output_text/1" do
      assert ExOpenAI.extract_output_text(Fixtures.sample_response()) ==
               "Hello from a stubbed OpenAI."

      assert ExOpenAI.extract_output_text(%{"status" => "queued"}) == nil
    end
  end

  describe "Chat Completions delegates" do
    defp chat_params do
      %{
        "model" => "gpt-4o-mini",
        "messages" => [
          ExOpenAI.Chat.user_message("Say hi")
        ]
      }
    end

    test "create_chat_completion, get_chat_completion, update_chat_completion, delete_chat_completion, list_chat_completions and list_chat_completion_messages reach the API" do
      client = Fixtures.test_client(@stub_name)
      params = chat_params()

      stub_json(Fixtures.sample_chat_completion())
      assert {:ok, _completion} = ExOpenAI.create_chat_completion(client, params)
      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/chat/completions"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      stub_json(Fixtures.sample_chat_completion())
      assert {:ok, _completion} = ExOpenAI.get_chat_completion(client, "chatcmpl-test-123")
      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/chat/completions/chatcmpl-test-123"

      stub_json(Fixtures.sample_chat_completion())

      assert {:ok, _completion} =
               ExOpenAI.update_chat_completion(client, "chatcmpl-test-123", %{
                 "metadata" => %{"ticket" => "support-123"}
               })

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/chat/completions/chatcmpl-test-123"

      stub_json(Fixtures.sample_chat_completions_list())
      assert {:ok, %{"object" => "list"}} = ExOpenAI.list_chat_completions(client)
      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/chat/completions"

      stub_json(Fixtures.sample_deleted_chat_completion())

      assert {:ok, %{"deleted" => true}} =
               ExOpenAI.delete_chat_completion(client, "chatcmpl-test-123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "DELETE"
      assert conn.request_path == "/v1/chat/completions/chatcmpl-test-123"

      stub_json(Fixtures.sample_chat_completion_messages())

      assert {:ok, %{"object" => "list"}} =
               ExOpenAI.list_chat_completion_messages(client, "chatcmpl-test-123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/chat/completions/chatcmpl-test-123/messages"
    end

    test "stream_chat_completion delegates to Chat.stream/4" do
      client = Fixtures.test_client(@stub_name)

      wire =
        Fixtures.sample_chat_sse_wire([
          Fixtures.sample_stream_chunk_role(),
          Fixtures.sample_stream_chunk_content("Hello"),
          Fixtures.sample_stream_chunk_done()
        ])

      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})

        conn =
          conn
          |> Plug.Conn.put_resp_content_type("text/event-stream")
          |> Plug.Conn.send_chunked(200)

        {:ok, conn} = Plug.Conn.chunk(conn, wire)
        conn
      end)

      parent = self()

      assert :ok =
               ExOpenAI.stream_chat_completion(
                 client,
                 chat_params(),
                 fn chunk -> send(parent, {:chunk, chunk}) end,
                 include_usage: true
               )

      assert_receive {:chunk, %{"choices" => [%{"delta" => %{"content" => "Hello"}}]}}
      assert_receive {:chunk, %{"choices" => [%{"finish_reason" => "stop"}]}}

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/chat/completions"

      {:ok, body, _conn} = Plug.Conn.read_body(conn)
      body = Jason.decode!(body)
      assert body["stream"] == true
      assert body["stream_options"] == %{"include_usage" => true}
    end

    test "message builder and extraction delegates reach ExOpenAI.Chat" do
      assert ExOpenAI.user_message("Hello") == %{"role" => "user", "content" => "Hello"}
      assert ExOpenAI.system_message("Be nice.") == %{"role" => "system", "content" => "Be nice."}

      assert ExOpenAI.developer_message("Be terse.") ==
               %{"role" => "developer", "content" => "Be terse."}

      assert ExOpenAI.assistant_message("Hi.") == %{"role" => "assistant", "content" => "Hi."}

      assert ExOpenAI.tool_result_message("call_1", "ok") ==
               %{"role" => "tool", "tool_call_id" => "call_1", "content" => "ok"}

      completion = Fixtures.sample_chat_completion()

      assert ExOpenAI.extract_content(completion) == "Hello from a stubbed OpenAI."
      assert ExOpenAI.extract_tool_calls(completion) == []
      assert ExOpenAI.extract_usage(completion)["total_tokens"] == 16
      assert ExOpenAI.extract_finish_reason(completion) == "stop"
    end
  end

  describe "Conversations delegates" do
    test "create, get, update, delete, and item operations reach the API" do
      client = Fixtures.test_client(@stub_name)

      stub_json(Fixtures.sample_conversation())

      assert {:ok, %{"id" => "conv_test_123"}} =
               ExOpenAI.create_conversation(client, %{"metadata" => %{}})

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/conversations"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      stub_json(Fixtures.sample_conversation())
      assert {:ok, _conversation} = ExOpenAI.get_conversation(client, "conv_test_123")
      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/conversations/conv_test_123"

      stub_json(Fixtures.sample_conversation())

      assert {:ok, _conversation} =
               ExOpenAI.update_conversation(client, "conv_test_123", %{"metadata" => %{}})

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/conversations/conv_test_123"

      stub_json(Fixtures.sample_deleted_conversation())
      assert {:ok, %{"deleted" => true}} = ExOpenAI.delete_conversation(client, "conv_test_123")
      assert_received {:stubbed_request, conn}
      assert conn.method == "DELETE"
      assert conn.request_path == "/v1/conversations/conv_test_123"

      stub_json(Fixtures.sample_conversation_item())

      assert {:ok, %{"id" => "item_test_123"}} =
               ExOpenAI.create_conversation_items(client, "conv_test_123", %{
                 "items" => [%{"type" => "message", "role" => "user", "content" => "Say hi"}]
               })

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/conversations/conv_test_123/items"

      stub_json(Fixtures.sample_conversation_items())

      assert {:ok, %{"object" => "list"}} =
               ExOpenAI.list_conversation_items(client, "conv_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/conversations/conv_test_123/items"

      stub_json(Fixtures.sample_conversation_item())

      assert {:ok, _item} =
               ExOpenAI.get_conversation_item(client, "conv_test_123", "item_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/conversations/conv_test_123/items/item_test_123"

      stub_json(Fixtures.sample_deleted_conversation_item())

      assert {:ok, %{"deleted" => true}} =
               ExOpenAI.delete_conversation_item(client, "conv_test_123", "item_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "DELETE"
      assert conn.request_path == "/v1/conversations/conv_test_123/items/item_test_123"
    end
  end

  describe "Models, Embeddings and Moderations delegates" do
    test "list_models, get_model and delete_model reach the API" do
      client = Fixtures.test_client(@stub_name)

      stub_json(Fixtures.sample_models_response())
      assert {:ok, %{"object" => "list"}} = ExOpenAI.list_models(client)
      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/models"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      stub_json(Fixtures.sample_model())
      assert {:ok, %{"id" => "gpt-4o"}} = ExOpenAI.get_model(client, "gpt-4o")
      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/models/gpt-4o"

      stub_json(Fixtures.sample_deleted_model())

      assert {:ok, %{"deleted" => true}} =
               ExOpenAI.delete_model(client, "ft:gpt-4o-mini:openai:my-project:abc123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "DELETE"
      assert conn.request_path == "/v1/models/ft:gpt-4o-mini:openai:my-project:abc123"
    end

    test "extract_models and extract_model_ids delegate to ExOpenAI.Models" do
      response = Fixtures.sample_models_response()

      assert [%{"id" => "gpt-4o-mini"} | _] = ExOpenAI.extract_models(response)
      assert ExOpenAI.extract_models(%{}) == []
      assert ExOpenAI.extract_model_ids(response) == ["gpt-4o-mini", "gpt-4o"]
      assert ExOpenAI.extract_model_ids(%{}) == []
    end

    test "create_embedding reaches the API" do
      client = Fixtures.test_client(@stub_name)

      stub_json(Fixtures.sample_embedding())

      assert {:ok, %{"object" => "list"}} =
               ExOpenAI.create_embedding(client, %{
                 "model" => "text-embedding-3-small",
                 "input" => "The quick brown fox"
               })

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/embeddings"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "create_moderation reaches the API" do
      client = Fixtures.test_client(@stub_name)

      stub_json(Fixtures.sample_moderation())

      assert {:ok, %{"id" => "modr_test_123"}} =
               ExOpenAI.create_moderation(client, %{"input" => "Having a bad day!"})

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/moderations"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  describe "Audio delegates" do
    # Responds with raw bytes of the given content type (audio, plain text).
    defp stub_raw(content_type, body) do
      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})

        conn
        |> Plug.Conn.put_resp_content_type(content_type)
        |> Plug.Conn.send_resp(200, body)
      end)
    end

    # Streams `wire` as a chunked SSE body.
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

    defp speech_params do
      %{
        "model" => "gpt-4o-mini-tts",
        "input" => "Say hi",
        "voice" => "alloy"
      }
    end

    test "create_speech reaches the API and returns raw audio bytes" do
      client = Fixtures.test_client(@stub_name)

      stub_raw("audio/mpeg", Fixtures.sample_speech_audio())

      assert {:ok, audio} = ExOpenAI.create_speech(client, speech_params())
      assert audio == Fixtures.sample_speech_audio()

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/audio/speech"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "stream_speech delegates and delivers events to the callback" do
      client = Fixtures.test_client(@stub_name)
      parent = self()

      stub_sse(
        Fixtures.sample_speech_sse_wire([
          Fixtures.sample_speech_delta_event("aGVsbG8="),
          Fixtures.sample_speech_done_event()
        ])
      )

      assert :ok =
               ExOpenAI.stream_speech(client, speech_params(), fn event ->
                 send(parent, {:chunk, event})
               end)

      assert_receive {:chunk, %{"type" => "speech.audio.delta"}}
      assert_receive {:chunk, %{"type" => "speech.audio.done"}}

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/audio/speech"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "create_transcription delegates and uploads multipart audio" do
      client = Fixtures.test_client(@stub_name)

      stub_json(Fixtures.sample_transcription())

      source = {:content, Fixtures.sample_speech_audio(), "meeting.wav"}

      assert {:ok, %{"text" => _text}} =
               ExOpenAI.create_transcription(client, source, %{"model" => "gpt-transcribe"})

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/audio/transcriptions"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      {:ok, body, _conn} = Plug.Conn.read_body(conn)
      assert body =~ ~s(name="file"; filename="meeting.wav")
    end

    test "voice consent delegates reach the API" do
      client = Fixtures.test_client(@stub_name)

      stub_json(Fixtures.sample_voice_consent_list())

      assert {:ok, %{"object" => "list"}} = ExOpenAI.list_voice_consents(client)

      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/audio/voice_consents"

      stub_json(Fixtures.sample_voice_consent())

      assert {:ok, %{"id" => "cons_test_1234"}} =
               ExOpenAI.get_voice_consent(client, "cons_test_1234")

      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/audio/voice_consents/cons_test_1234"

      stub_json(Fixtures.sample_voice_consent())

      assert {:ok, %{"id" => "cons_test_1234"}} =
               ExOpenAI.update_voice_consent(client, "cons_test_1234", %{"name" => "Renamed"})

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/audio/voice_consents/cons_test_1234"

      stub_json(Fixtures.sample_deleted_voice_consent())

      assert {:ok, %{"deleted" => true}} =
               ExOpenAI.delete_voice_consent(client, "cons_test_1234")

      assert_received {:stubbed_request, conn}
      assert conn.method == "DELETE"
      assert conn.request_path == "/v1/audio/voice_consents/cons_test_1234"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "create_voice_consent delegates and uploads the recording" do
      client = Fixtures.test_client(@stub_name)

      stub_json(Fixtures.sample_voice_consent())

      assert {:ok, %{"id" => "cons_test_1234"}} =
               ExOpenAI.create_voice_consent(
                 client,
                 {"consent.wav", Fixtures.sample_speech_audio()},
                 %{"name" => "Jane Doe consent", "language" => "en-US"}
               )

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/audio/voice_consents"

      {:ok, body, _conn} = Plug.Conn.read_body(conn)
      assert body =~ ~s(name="recording"; filename="consent.wav")
    end

    test "voice delegates reach the API" do
      client = Fixtures.test_client(@stub_name)

      stub_json(Fixtures.sample_voice())

      assert {:ok, %{"id" => "voice_test_1234"}} =
               ExOpenAI.create_voice(client, %{
                 "type" => "prompt",
                 "name" => "Warm narrator",
                 "prompt" => "A warm late-night radio voice"
               })

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/audio/voices"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      # The audio_sample option switches the request to multipart.
      stub_json(Fixtures.sample_voice())

      assert {:ok, _voice} =
               ExOpenAI.create_voice(
                 client,
                 %{"name" => "Sample voice", "consent" => "cons_test_1234"},
                 audio_sample: {"sample.wav", Fixtures.sample_speech_audio()}
               )

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/audio/voices"

      {:ok, body, _conn} = Plug.Conn.read_body(conn)
      assert body =~ ~s(name="audio_sample"; filename="sample.wav")

      stub_json(Fixtures.sample_deleted_voice())

      assert {:ok, %{"deleted" => true}} = ExOpenAI.delete_voice(client, "voice_test_1234")

      assert_received {:stubbed_request, conn}
      assert conn.method == "DELETE"
      assert conn.request_path == "/v1/audio/voices/voice_test_1234"
    end

    test "save and extract_transcript delegate to ExOpenAI.Audio" do
      path = Path.join(System.tmp_dir!(), "ex_openai_facade_audio_test.mp3")

      try do
        assert :ok = ExOpenAI.save(Fixtures.sample_speech_audio(), path)
        assert File.read!(path) == Fixtures.sample_speech_audio()
      after
        File.rm(path)
      end

      assert ExOpenAI.extract_transcript(%{"text" => "hello"}) == "hello"
      assert ExOpenAI.extract_transcript(%{}) == nil
    end
  end

  describe "Files and Uploads delegates" do
    defp read_json_body(conn) do
      {:ok, body, _conn} = Plug.Conn.read_body(conn)
      Jason.decode!(body)
    end

    test "upload_file, list_files, get_file and delete_file reach the API" do
      client = Fixtures.test_client(@stub_name)

      stub_json(Fixtures.sample_file())

      assert {:ok, %{"id" => "file_test_123"}} =
               ExOpenAI.upload_file(
                 client,
                 {"examples.jsonl", Fixtures.sample_file_content()},
                 %{"purpose" => "fine-tune"}
               )

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/files"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      {:ok, body, _conn} = Plug.Conn.read_body(conn)
      assert body =~ ~s(name="file"; filename="examples.jsonl")
      assert body =~ ~s(name="purpose")

      stub_json(Fixtures.sample_files_list())

      assert {:ok, %{"object" => "list"}} = ExOpenAI.list_files(client)

      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/files"

      stub_json(Fixtures.sample_file())

      assert {:ok, %{"id" => "file_test_123"}} = ExOpenAI.get_file(client, "file_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/files/file_test_123"

      stub_json(Fixtures.sample_deleted_file())

      assert {:ok, %{"deleted" => true}} = ExOpenAI.delete_file(client, "file_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "DELETE"
      assert conn.request_path == "/v1/files/file_test_123"
    end

    test "download_file delegates and returns raw file bytes" do
      client = Fixtures.test_client(@stub_name)

      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})

        conn
        |> Plug.Conn.put_resp_content_type("application/jsonl")
        |> Plug.Conn.send_resp(200, Fixtures.sample_file_content())
      end)

      assert {:ok, bytes} = ExOpenAI.download_file(client, "file_test_123")
      assert bytes == Fixtures.sample_file_content()

      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/files/file_test_123/content"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "upload_large_file delegates and runs the chunked upload flow" do
      client = Fixtures.test_client(@stub_name)

      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})

        cond do
          conn.request_path == "/v1/uploads" ->
            Req.Test.json(conn, Fixtures.sample_upload())

          String.ends_with?(conn.request_path, "/parts") ->
            count = Process.get(:facade_part_count, 0) + 1
            Process.put(:facade_part_count, count)
            Req.Test.json(conn, Fixtures.sample_upload_part("part_#{count}"))

          String.ends_with?(conn.request_path, "/complete") ->
            Req.Test.json(conn, Fixtures.sample_file())
        end
      end)

      assert {:ok, %{"id" => "file_test_123"}} =
               ExOpenAI.upload_large_file(client, {"big.jsonl", <<1, 2, 3>>}, %{
                 "purpose" => "fine-tune"
               })

      create_conn = assert_received_stub()
      assert create_conn.method == "POST"
      assert create_conn.request_path == "/v1/uploads"

      assert read_json_body(create_conn) == %{
               "filename" => "big.jsonl",
               "purpose" => "fine-tune"
             }

      part_conn = assert_received_stub()
      assert part_conn.method == "POST"
      assert part_conn.request_path == "/v1/uploads/upload_test_123/parts"

      complete_conn = assert_received_stub()
      assert complete_conn.method == "POST"
      assert complete_conn.request_path == "/v1/uploads/upload_test_123/complete"
      assert {"authorization", "Bearer sk-test-123"} in complete_conn.req_headers

      assert read_json_body(complete_conn) == %{"part_ids" => ["part_1"]}
    end

    defp assert_received_stub() do
      assert_received {:stubbed_request, conn}
      conn
    end

    test "extract_file_id and extract_files delegate to ExOpenAI.Files" do
      assert ExOpenAI.extract_file_id(%{"id" => "file-abc123"}) == "file-abc123"
      assert ExOpenAI.extract_file_id(%{}) == nil

      assert [%{"id" => "file-1"}] = ExOpenAI.extract_files(%{"data" => [%{"id" => "file-1"}]})
      assert ExOpenAI.extract_files(%{}) == []
    end

    test "create_upload, add_upload_part, complete_upload and cancel_upload reach the API" do
      client = Fixtures.test_client(@stub_name)

      stub_json(Fixtures.sample_upload())

      assert {:ok, %{"id" => "upload_test_123"}} =
               ExOpenAI.create_upload(client, %{
                 "filename" => "big.jsonl",
                 "purpose" => "fine-tune"
               })

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/uploads"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_json_body(conn) == %{"filename" => "big.jsonl", "purpose" => "fine-tune"}

      stub_json(Fixtures.sample_upload_part())

      assert {:ok, %{"id" => "part_test_123"}} =
               ExOpenAI.add_upload_part(client, "upload_test_123", <<1, 2, 3>>)

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/uploads/upload_test_123/parts"

      {:ok, body, _conn} = Plug.Conn.read_body(conn)
      assert body =~ ~s(name="data"; filename="part.bin")

      stub_json(Fixtures.sample_file())

      assert {:ok, %{"id" => "file_test_123"}} =
               ExOpenAI.complete_upload(client, "upload_test_123", %{
                 "part_ids" => ["part_test_123"]
               })

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/uploads/upload_test_123/complete"
      assert read_json_body(conn) == %{"part_ids" => ["part_test_123"]}

      stub_json(%{"id" => "upload_test_123", "object" => "upload", "status" => "cancelled"})

      assert {:ok, %{"status" => "cancelled"}} = ExOpenAI.cancel_upload(client, "upload_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/uploads/upload_test_123/cancel"
    end
  end

  describe "Vector Stores delegates" do
    test "vector store CRUD delegates reach the API" do
      client = Fixtures.test_client(@stub_name)

      stub_json(Fixtures.sample_vector_stores_list())

      assert {:ok, %{"object" => "list"}} = ExOpenAI.list_vector_stores(client)

      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/vector_stores"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      stub_json(Fixtures.sample_vector_store())

      assert {:ok, %{"id" => "vs_test_123"}} =
               ExOpenAI.create_vector_store(client, %{"name" => "Support docs"})

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/vector_stores"
      assert read_json_body(conn) == %{"name" => "Support docs"}

      stub_json(Fixtures.sample_vector_store())

      assert {:ok, %{"id" => "vs_test_123"}} = ExOpenAI.get_vector_store(client, "vs_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/vector_stores/vs_test_123"

      stub_json(Fixtures.sample_vector_store())

      assert {:ok, %{"id" => "vs_test_123"}} =
               ExOpenAI.update_vector_store(client, "vs_test_123", %{"name" => "Renamed"})

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/vector_stores/vs_test_123"
      assert read_json_body(conn) == %{"name" => "Renamed"}

      stub_json(Fixtures.sample_deleted_vector_store())

      assert {:ok, %{"deleted" => true}} = ExOpenAI.delete_vector_store(client, "vs_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "DELETE"
      assert conn.request_path == "/v1/vector_stores/vs_test_123"
    end

    test "vector store file delegates reach the API" do
      client = Fixtures.test_client(@stub_name)

      stub_json(Fixtures.sample_vector_store_files_list())

      assert {:ok, %{"object" => "list"}} =
               ExOpenAI.list_vector_store_files(client, "vs_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/vector_stores/vs_test_123/files"

      stub_json(Fixtures.sample_vector_store_file("in_progress"))

      assert {:ok, %{"status" => "in_progress"}} =
               ExOpenAI.create_vector_store_file(client, "vs_test_123", %{
                 "file_id" => "file_test_123",
                 "chunking_strategy" => %{"type" => "auto"}
               })

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/vector_stores/vs_test_123/files"

      assert read_json_body(conn) == %{
               "file_id" => "file_test_123",
               "chunking_strategy" => %{"type" => "auto"}
             }

      stub_json(Fixtures.sample_vector_store_file())

      assert {:ok, %{"id" => "vsfile_test_123"}} =
               ExOpenAI.get_vector_store_file(client, "vs_test_123", "vsfile_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/vector_stores/vs_test_123/files/vsfile_test_123"

      stub_json(Fixtures.sample_vector_store_file_with_attributes())

      assert {:ok, %{"attributes" => %{"department" => "support"}}} =
               ExOpenAI.update_vector_store_file(client, "vs_test_123", "vsfile_test_123", %{
                 "attributes" => %{"department" => "support"}
               })

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/vector_stores/vs_test_123/files/vsfile_test_123"
      assert read_json_body(conn) == %{"attributes" => %{"department" => "support"}}

      stub_json(Fixtures.sample_deleted_vector_store_file())

      assert {:ok, %{"deleted" => true}} =
               ExOpenAI.delete_vector_store_file(client, "vs_test_123", "vsfile_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "DELETE"
      assert conn.request_path == "/v1/vector_stores/vs_test_123/files/vsfile_test_123"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "download_vector_store_file delegates and returns raw file bytes" do
      client = Fixtures.test_client(@stub_name)

      stub_raw("application/jsonl", Fixtures.sample_vector_store_file_content())

      assert {:ok, bytes} =
               ExOpenAI.download_vector_store_file(client, "vs_test_123", "vsfile_test_123")

      assert bytes == Fixtures.sample_vector_store_file_content()

      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/vector_stores/vs_test_123/files/vsfile_test_123/content"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "vector store file batch and search delegates reach the API" do
      client = Fixtures.test_client(@stub_name)

      stub_json(Fixtures.sample_vector_store_file_batch("in_progress"))

      assert {:ok, %{"status" => "in_progress"}} =
               ExOpenAI.create_vector_store_file_batch(client, "vs_test_123", %{
                 "file_ids" => ["file_test_123"]
               })

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/vector_stores/vs_test_123/file_batches"
      assert read_json_body(conn) == %{"file_ids" => ["file_test_123"]}

      stub_json(Fixtures.sample_vector_store_file_batch())

      assert {:ok, %{"id" => "vsfb_test_123"}} =
               ExOpenAI.get_vector_store_file_batch(client, "vs_test_123", "vsfb_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/vector_stores/vs_test_123/file_batches/vsfb_test_123"

      stub_json(Fixtures.sample_vector_store_file_batch("cancelled"))

      assert {:ok, %{"status" => "cancelled"}} =
               ExOpenAI.cancel_vector_store_file_batch(client, "vs_test_123", "vsfb_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"

      assert conn.request_path ==
               "/v1/vector_stores/vs_test_123/file_batches/vsfb_test_123/cancel"

      stub_json(Fixtures.sample_vector_store_file_batch_files_list())

      assert {:ok, %{"object" => "list"}} =
               ExOpenAI.list_vector_store_file_batch_files(
                 client,
                 "vs_test_123",
                 "vsfb_test_123"
               )

      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"

      assert conn.request_path ==
               "/v1/vector_stores/vs_test_123/file_batches/vsfb_test_123/files"

      stub_json(Fixtures.sample_vector_store_search_results())

      assert {:ok, %{"results" => [%{"score" => _score}]}} =
               ExOpenAI.search_vector_store(client, "vs_test_123", %{
                 "query" => "How do I reset my password?",
                 "filters" => %{
                   "type" => "equals",
                   "key" => "department",
                   "value" => "support"
                 }
               })

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/vector_stores/vs_test_123/search"

      body = read_json_body(conn)
      assert body["query"] == "How do I reset my password?"
      assert body["filters"] == %{"type" => "equals", "key" => "department", "value" => "support"}
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "extract_vector_stores and extract_vector_store_files delegate to ExOpenAI.VectorStores" do
      assert [%{"id" => "vs-1"}] =
               ExOpenAI.extract_vector_stores(%{"data" => [%{"id" => "vs-1"}]})

      assert ExOpenAI.extract_vector_stores(%{}) == []

      assert [%{"id" => "vsfile-1"}] =
               ExOpenAI.extract_vector_store_files(%{"files" => [%{"id" => "vsfile-1"}]})

      assert ExOpenAI.extract_vector_store_files(%{}) == []
    end
  end

  describe "Images delegates" do
    test "create_image reaches the API" do
      client = Fixtures.test_client(@stub_name)

      stub_json(Fixtures.sample_images_response())

      params = %{
        "model" => "gpt-image-2.6-flare",
        "prompt" => "A cute baby sea otter"
      }

      assert {:ok, %{"created" => _created}} = ExOpenAI.create_image(client, params)

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/images/generations"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "stream_image delegates and delivers partial-image events to the callback" do
      client = Fixtures.test_client(@stub_name)
      parent = self()

      stub_sse(
        Fixtures.sample_image_sse_wire([
          Fixtures.sample_image_gen_partial_event(0),
          Fixtures.sample_image_gen_completed_event()
        ])
      )

      assert :ok =
               ExOpenAI.stream_image(
                 client,
                 %{"model" => "gpt-image-2.6-flare", "prompt" => "hi"},
                 fn event -> send(parent, {:chunk, event}) end
               )

      assert_receive {:chunk, %{"type" => "image_generation.partial_image"}}
      assert_receive {:chunk, %{"type" => "image_generation.completed"}}
      refute_receive {:chunk, _}

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/images/generations"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "create_image_edit delegates and uploads the image[]" do
      client = Fixtures.test_client(@stub_name)

      stub_json(Fixtures.sample_images_response())

      params = %{
        "model" => "gpt-image-2.6-flare",
        "prompt" => "Add a watercolor effect"
      }

      assert {:ok, %{"created" => _created}} =
               ExOpenAI.create_image_edit(
                 client,
                 {"photo.png", Fixtures.sample_image_bytes()},
                 params
               )

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/images/edits"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      {:ok, body, _conn} = Plug.Conn.read_body(conn)
      assert body =~ ~s(name="image[]"; filename="photo.png")
      assert body =~ "Add a watercolor effect"
    end

    test "create_image_edit delegate forwards a mask" do
      client = Fixtures.test_client(@stub_name)

      stub_json(Fixtures.sample_images_response())

      assert {:ok, %{"created" => _created}} =
               ExOpenAI.create_image_edit(
                 client,
                 {"photo.png", Fixtures.sample_image_bytes()},
                 %{"model" => "gpt-image-2.6-flare", "prompt" => "Replace the sky"},
                 mask: {"mask.png", Fixtures.sample_image_bytes()}
               )

      _conn = assert_received {:stubbed_request, conn}
      {:ok, body, _conn} = Plug.Conn.read_body(conn)
      assert body =~ ~s(name="mask"; filename="mask.png")
    end

    test "extract and handle helpers delegate to ExOpenAI.Images" do
      response = Fixtures.sample_images_response()

      assert [%{"b64_json" => _asset}] = ExOpenAI.extract_images(response)
      assert ExOpenAI.extract_images(%{}) == []
      assert ExOpenAI.extract_image_b64(response) == [Fixtures.sample_image_b64()]

      assert ExOpenAI.extract_image_urls(Fixtures.sample_image_url_response()) ==
               ["https://example.com/img.png"]

      assert {:error, %Error{reason: :connection_error}} =
               ExOpenAI.handle_image_response({:error, :closed})
    end
  end

  describe "Batches delegates" do
    test "create_batch reaches the API" do
      client = Fixtures.test_client(@stub_name)

      stub_json(Fixtures.sample_batch("in_progress"))

      params = %{
        "input_file_id" => "file_test_456",
        "endpoint" => "/v1/chat/completions",
        "completion_window" => "24h"
      }

      assert {:ok, %{"id" => "batch_test_123"}} = ExOpenAI.create_batch(client, params)

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/batches"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "list_batches and get_batch delegate with the right paths" do
      client = Fixtures.test_client(@stub_name)

      stub_json(Fixtures.sample_batches_list())

      assert {:ok, %{"data" => [%{"id" => "batch_test_123"}]}} =
               ExOpenAI.list_batches(client, params: [after: "batch_before", limit: 20])

      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/batches"
      assert conn.query_string =~ "after=batch_before"
      assert conn.query_string =~ "limit=20"

      stub_json(Fixtures.sample_batch())

      assert {:ok, %{"id" => "batch_test_123"}} = ExOpenAI.get_batch(client, "batch_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/batches/batch_test_123"
    end

    test "cancel_batch and await_batch delegate" do
      client = Fixtures.test_client(@stub_name)

      stub_json(Fixtures.sample_batch("cancelled"))

      assert {:ok, %{"status" => "cancelled"}} = ExOpenAI.cancel_batch(client, "batch_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/batches/batch_test_123/cancel"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      stub_json(Fixtures.sample_completed_batch())

      assert {:ok, %{"status" => "completed"}} =
               ExOpenAI.await_batch(client, "batch_test_123", poll_interval: 0)

      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/batches/batch_test_123"
    end

    test "extract_batches delegates to ExOpenAI.Batches" do
      assert [%{"id" => "batch-1"}] =
               ExOpenAI.extract_batches(%{"data" => [%{"id" => "batch-1"}]})

      assert ExOpenAI.extract_batches(%{}) == []
    end
  end

  describe "Realtime delegates" do
    test "create_realtime_call reaches POST /realtime/calls" do
      client = Fixtures.test_client(@stub_name)

      stub_json(Fixtures.sample_realtime_client_secret())

      assert {:ok, %{"client_secret" => _secret}} =
               ExOpenAI.create_realtime_call(client, Fixtures.sample_sdp_offer())

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/realtime/calls"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "the call control delegates reach their exact paths" do
      client = Fixtures.test_client(@stub_name)

      stub_json(Fixtures.sample_realtime_call("accepted"))

      assert {:ok, %{"id" => "call_test_123"}} =
               ExOpenAI.accept_realtime_call(client, "call_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/realtime/calls/call_test_123/accept"
      assert read_json_body(conn) == %{}

      stub_json(Fixtures.sample_realtime_call("ended"))

      assert {:ok, %{"status" => "ended"}} =
               ExOpenAI.hangup_realtime_call(client, "call_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/realtime/calls/call_test_123/hangup"
      {:ok, "", _conn} = Plug.Conn.read_body(conn)

      stub_json(Fixtures.sample_realtime_call("referred"))

      assert {:ok, %{"status" => "referred"}} =
               ExOpenAI.refer_realtime_call(client, "call_test_123", %{"sip" => %{}})

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/realtime/calls/call_test_123/refer"

      stub_json(Fixtures.sample_realtime_call("rejected"))

      assert {:ok, %{"status" => "rejected"}} =
               ExOpenAI.reject_realtime_call(client, "call_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/realtime/calls/call_test_123/reject"
    end

    test "the client secret and session delegates reach their exact paths" do
      client = Fixtures.test_client(@stub_name)

      stub_json(Fixtures.sample_realtime_client_secret())

      assert {:ok, %{"client_secret" => _secret}} =
               ExOpenAI.create_realtime_client_secret(client, %{"session" => %{}})

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/realtime/client_secrets"

      stub_json(Fixtures.sample_realtime_session())

      assert {:ok, %{"id" => "sess_test_456"}} =
               ExOpenAI.create_realtime_session(client, %{"model" => "gpt-realtime"})

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/realtime/sessions"

      stub_json(Fixtures.sample_realtime_transcription_session())

      assert {:ok, %{"id" => "sess_test_789"}} =
               ExOpenAI.create_realtime_transcription_session(client, %{
                 "model" => "gpt-realtime-whisper"
               })

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/realtime/transcription_sessions"

      stub_json(Fixtures.sample_realtime_client_secret())

      assert {:ok, %{"client_secret" => _secret}} =
               ExOpenAI.create_realtime_translation_client_secret(
                 client,
                 %{"session" => %{"model" => "gpt-realtime-translate"}}
               )

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/realtime/translations/client_secrets"
    end

    test "the codec delegates delegate to ExOpenAI.Realtime" do
      config = %{"voice" => "alloy"}

      assert ExOpenAI.realtime_session_update(config) ==
               %{"type" => "session.update", "session" => config}

      assert %{"type" => "input_audio_buffer.append", "audio" => audio} =
               ExOpenAI.realtime_append_audio_event("rawpcm")

      assert Base.decode64!(audio) == "rawpcm"

      assert ExOpenAI.realtime_commit_event() == %{"type" => "input_audio_buffer.commit"}

      assert ExOpenAI.realtime_create_response_event() == %{"type" => "response.create"}

      assert ExOpenAI.realtime_create_response_event(%{"modalities" => ["audio"]}) == %{
               "type" => "response.create",
               "response" => %{"modalities" => ["audio"]}
             }

      event = ExOpenAI.realtime_text_item("hello")
      assert event["item"]["content"] == [%{"type" => "input_text", "text" => "hello"}]

      output = ExOpenAI.realtime_function_call_output("call_1", "72F")
      assert output["item"]["call_id"] == "call_1"

      json = ExOpenAI.realtime_encode_event(event)
      assert {:ok, ^event} = ExOpenAI.realtime_parse_event(json)
      assert {:error, %Jason.DecodeError{}} = ExOpenAI.realtime_parse_event("{not json")

      assert ExOpenAI.realtime_audio_delta(Fixtures.sample_realtime_audio_delta_event()) ==
               Base.encode64("rawpcm")

      assert ExOpenAI.realtime_event_type(Fixtures.sample_realtime_response_done_event()) ==
               "response.done"
    end

    test "realtime_connect delegates to ExOpenAI.Realtime.Connection" do
      # A closed local port makes the WebSocket connect fail; the delegate
      # surfaces the structured error instead of exiting the caller.
      {:ok, socket} = :gen_tcp.listen(0, [])
      {:ok, port} = :inet.port(socket)
      :ok = :gen_tcp.close(socket)

      assert {:error, {:connect_failed, _reason}} =
               ExOpenAI.realtime_connect(
                 api_key: "sk-test",
                 on_event: fn _event -> :ok end,
                 host: "127.0.0.1",
                 port: port
               )
    end
  end

  describe "Live delegates" do
    test "the session delegates reach their exact paths" do
      client = Fixtures.test_client(@stub_name)

      stub_json(Fixtures.sample_live_session("active"))

      assert {:ok, %{"id" => "live_test_123"}} =
               ExOpenAI.create_live_session(client, %{"session" => %{}})

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/live/sessions"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      stub_json(Fixtures.sample_live_session("accepted"))

      assert {:ok, %{"status" => "accepted"}} =
               ExOpenAI.accept_live_session(client, "live_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/live/sessions/live_test_123/accept"

      stub_json(Fixtures.sample_live_session("active"))

      assert {:ok, %{"status" => "active"}} =
               ExOpenAI.fork_live_session(client, "live_test_123", %{"session" => %{}})

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/live/sessions/live_test_123/fork"

      stub_json(Fixtures.sample_live_session("ended"))

      assert {:ok, %{"status" => "ended"}} =
               ExOpenAI.hangup_live_session(client, "live_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/live/sessions/live_test_123/hangup"

      stub_json(Fixtures.sample_live_session("referred"))

      assert {:ok, %{"status" => "referred"}} =
               ExOpenAI.refer_live_session(client, "live_test_123", %{"sip" => %{}})

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/live/sessions/live_test_123/refer"

      stub_json(Fixtures.sample_live_session("rejected"))

      assert {:ok, %{"status" => "rejected"}} =
               ExOpenAI.reject_live_session(client, "live_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/live/sessions/live_test_123/reject"
    end

    test "download_live_recording delegates to ExOpenAI.Live.content/3" do
      client = Fixtures.test_client(@stub_name)

      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})
        Req.Test.text(conn, "RIFF-wav-bytes")
      end)

      assert {:ok, "RIFF-wav-bytes"} =
               ExOpenAI.download_live_recording(client, "live_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/live/sessions/live_test_123/content"
    end
  end

  describe "Webhooks delegates" do
    test "the endpoint delegates reach their exact paths" do
      client = Fixtures.test_client(@stub_name)

      stub_json(Fixtures.sample_webhook_endpoints_list())

      assert {:ok, %{"data" => [%{"id" => "whsec_ep_test_123"}]}} =
               ExOpenAI.list_webhook_endpoints(client)

      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/webhook_endpoints"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      stub_json(Fixtures.sample_created_webhook_endpoint())

      params = %{
        "url" => "https://example.com/webhooks/openai",
        "events" => ["response.completed"]
      }

      assert {:ok, %{"secret" => _secret}} =
               ExOpenAI.create_webhook_endpoint(client, params)

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/webhook_endpoints"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_json_body(conn) == params

      stub_json(Fixtures.sample_webhook_endpoint())

      assert {:ok, %{"id" => "whsec_ep_test_123"}} =
               ExOpenAI.get_webhook_endpoint(client, "whsec_ep_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/webhook_endpoints/whsec_ep_test_123"

      stub_json(Fixtures.sample_webhook_endpoint())

      assert {:ok, %{"id" => "whsec_ep_test_123"}} =
               ExOpenAI.update_webhook_endpoint(client, "whsec_ep_test_123", %{
                 "description" => "Rotated endpoint"
               })

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/webhook_endpoints/whsec_ep_test_123"
      assert read_json_body(conn) == %{"description" => "Rotated endpoint"}

      stub_json(%{"id" => "whsec_ep_test_123", "object" => "webhook.endpoint", "deleted" => true})

      assert {:ok, %{"deleted" => true}} =
               ExOpenAI.delete_webhook_endpoint(client, "whsec_ep_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "DELETE"
      assert conn.request_path == "/v1/webhook_endpoints/whsec_ep_test_123"

      stub_json(
        Fixtures.sample_created_webhook_endpoint(Fixtures.rotated_webhook_signing_secret())
      )

      assert {:ok, %{"secret" => _secret}} =
               ExOpenAI.rotate_webhook_endpoint_secret(client, "whsec_ep_test_123")

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/webhook_endpoints/whsec_ep_test_123/rotate_secret"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      # Exercise the generated default-parameter clauses of the delegate
      # (the call with fewer arguments inserts the remaining defaults).
      stub_json(
        Fixtures.sample_created_webhook_endpoint(Fixtures.rotated_webhook_signing_secret())
      )

      assert {:ok, %{"secret" => _secret}} =
               ExOpenAI.rotate_webhook_endpoint_secret(client, "whsec_ep_test_123", %{})

      assert_received {:stubbed_request, conn}
      assert conn.request_path == "/v1/webhook_endpoints/whsec_ep_test_123/rotate_secret"
      assert read_json_body(conn) == %{}

      stub_json(
        Fixtures.sample_created_webhook_endpoint(Fixtures.rotated_webhook_signing_secret())
      )

      assert {:ok, %{"secret" => _secret}} =
               ExOpenAI.rotate_webhook_endpoint_secret(client, "whsec_ep_test_123", %{}, [])

      assert_received {:stubbed_request, conn}
      assert conn.request_path == "/v1/webhook_endpoints/whsec_ep_test_123/rotate_secret"
      assert read_json_body(conn) == %{}

      assert {:ok, _result} =
               ExOpenAI.test_webhook_endpoint(client, "whsec_ep_test_123", %{
                 "event" => "ping"
               })

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/webhook_endpoints/whsec_ep_test_123/test"
      assert read_json_body(conn) == %{"event" => "ping"}

      stub_json(%{"http_session" => %{"is_test" => true}})

      assert {:ok, _result} =
               ExOpenAI.test_webhook_endpoint(
                 client,
                 "whsec_ep_test_123",
                 %{"event" => "ping"},
                 []
               )

      assert_received {:stubbed_request, conn}
      assert conn.request_path == "/v1/webhook_endpoints/whsec_ep_test_123/test"
      assert read_json_body(conn) == %{"event" => "ping"}

      stub_json(Fixtures.sample_webhook_event_types_list())

      assert {:ok, %{"data" => [%{"event" => "response.completed"} | _more]}} =
               ExOpenAI.list_webhook_event_types(client)

      assert_received {:stubbed_request, conn}
      assert conn.method == "GET"
      assert conn.request_path == "/v1/webhook_event_types"
    end

    test "extract and verify delegates reach ExOpenAI.Webhooks" do
      assert [%{"id" => "whsec_1"}] =
               ExOpenAI.extract_webhook_endpoints(%{"data" => [%{"id" => "whsec_1"}]})

      assert ExOpenAI.extract_webhook_endpoints(%{}) == []

      assert [%{"event" => "response.completed"}] =
               ExOpenAI.extract_webhook_event_types(%{
                 "data" => [%{"event" => "response.completed"}]
               })

      assert ExOpenAI.extract_webhook_event_types(%{}) == []

      body = Fixtures.sample_webhook_event_body()
      secret = Fixtures.webhook_signing_secret()
      timestamp = to_string(System.system_time(:second))

      signature = Fixtures.webhook_signature(body, "msg_evt_test_123", timestamp, secret)
      headers = Fixtures.webhook_headers("msg_evt_test_123", timestamp, "v1," <> signature)

      assert :ok = ExOpenAI.verify_webhook_signature(body, headers, secret)

      assert {:error, :no_matching_signature} =
               ExOpenAI.verify_webhook_signature(body <> "!", headers, secret)
    end
  end
end

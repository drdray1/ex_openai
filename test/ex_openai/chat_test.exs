defmodule ExOpenAI.ChatTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.{Chat, Error, Fixtures}

  @stub_name :chat_test_stub

  doctest ExOpenAI.Chat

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

  defp decoded_body do
    conn = assert_received_stub()
    {:ok, body, _conn} = Plug.Conn.read_body(conn)
    Jason.decode!(body)
  end

  # Reads the request body of an already-asserted stubbed conn (avoids
  # consuming the {:stubbed_request, conn} message a second time).
  defp read_json_body(conn) do
    {:ok, body, _conn} = Plug.Conn.read_body(conn)
    Jason.decode!(body)
  end

  defp assert_received_stub do
    assert_received {:stubbed_request, conn}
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

  # Streams `chunks` (chat.completion.chunk maps) as an SSE body,
  # terminated by the `[DONE]` sentinel.
  defp stub_chat_sse(chunks) do
    stub_chat_sse_wire(Fixtures.sample_chat_sse_wire(chunks))
  end

  defp stub_chat_sse_wire(wire) do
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

  defp sample_params do
    %{
      "model" => "gpt-4o-mini",
      "messages" => [
        Chat.system_message("You are a helpful assistant."),
        Chat.user_message("Say hi")
      ]
    }
  end

  # ---------------------------------------------------------------------------
  # create/3 — POST /chat/completions
  # ---------------------------------------------------------------------------

  describe "create/3 (POST /chat/completions)" do
    test "posts the JSON body to /chat/completions and returns the completion" do
      stub_json(200, Fixtures.sample_chat_completion())

      params = sample_params()

      assert {:ok, completion} = Chat.create(client(), params)
      assert completion == Fixtures.sample_chat_completion()

      conn = assert_stubbed_request("POST", "/v1/chat/completions")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "passes response_format JSON mode, reasoning_effort and tools through unchanged" do
      stub_json(200, Fixtures.sample_chat_completion())

      params =
        sample_params()
        |> Map.put("response_format", %{"type" => "json_object"})
        |> Map.put("reasoning_effort", "low")
        |> Map.put("tool_choice", "auto")
        |> Map.put("tools", [
          %{
            "type" => "function",
            "function" => %{
              "name" => "get_weather",
              "description" => "Get the current weather",
              "parameters" => %{
                "type" => "object",
                "properties" => %{"location" => %{"type" => "string"}}
              }
            }
          }
        ])

      assert {:ok, _completion} = Chat.create(client(), params)
      # Byte-for-byte passthrough: the API receives exactly what we sent.
      assert decoded_body() == params
    end

    test "passes a json_schema response_format through unchanged" do
      stub_json(200, Fixtures.sample_chat_completion())

      response_format = %{
        "type" => "json_schema",
        "json_schema" => %{
          "name" => "answer",
          "schema" => %{
            "type" => "object",
            "properties" => %{"summary" => %{"type" => "string"}},
            "required" => ["summary"]
          },
          "strict" => true
        }
      }

      params = Map.put(sample_params(), "response_format", response_format)

      assert {:ok, _completion} = Chat.create(client(), params)
      assert decoded_body()["response_format"] == response_format
    end

    test "forwards :headers and :params options" do
      stub_json(200, Fixtures.sample_chat_completion())

      params = sample_params()

      assert {:ok, _completion} =
               Chat.create(client(), params,
                 headers: [{"x-custom", "yes"}],
                 params: [user: "me"]
               )

      conn = assert_stubbed_request("POST", "/v1/chat/completions")
      assert {"x-custom", "yes"} in conn.req_headers
      assert conn.query_string =~ "user=me"
    end

    test "maps a 400 error and preserves the API message" do
      stub_json(400, Fixtures.sample_not_found_error())

      assert {:error, %Error{} = error} =
               Chat.create(client(), %{"model" => "gpt-7", "messages" => []})

      assert error.status == 400
      assert error.reason == :api_error
      assert error.message == "The model `gpt-7` does not exist"
      assert error.code == "model_not_found"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized} = error} =
               Chat.create(client(), sample_params())

      assert error.message == "Incorrect API key provided"
    end
  end

  describe "create/3 store: false default (HIPAA / ZDR)" do
    test "applies store: false from the client default when unset" do
      stub_json(200, Fixtures.sample_chat_completion())

      assert {:ok, _completion} = Chat.create(client(store: false), sample_params())
      assert decoded_body()["store"] == false
    end

    test "an explicit store: true overrides the client default" do
      stub_json(200, Fixtures.sample_chat_completion())

      params = Map.put(sample_params(), "store", true)

      assert {:ok, _completion} = Chat.create(client(store: false), params)
      assert decoded_body()["store"] == true
    end

    test "adds nothing when the client has no store default" do
      stub_json(200, Fixtures.sample_chat_completion())

      assert {:ok, _completion} = Chat.create(client(), sample_params())
      refute Map.has_key?(decoded_body(), "store")
    end
  end

  # ---------------------------------------------------------------------------
  # list/2 — GET /chat/completions
  # ---------------------------------------------------------------------------

  describe "list/2 (GET /chat/completions)" do
    test "lists stored completions" do
      stub_json(200, Fixtures.sample_chat_completions_list())

      assert {:ok, list} = Chat.list(client())
      assert list["object"] == "list"
      assert [%{"id" => "chatcmpl-test-123"}] = list["data"]

      conn = assert_stubbed_request("GET", "/v1/chat/completions")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "forwards pagination and list-valued query parameters" do
      stub_json(200, Fixtures.sample_chat_completions_list())

      assert {:ok, _list} =
               Chat.list(client(),
                 params: [
                   after: "chatcmpl_cursor_1",
                   limit: 10,
                   order: "desc",
                   model: ["gpt-4o", "gpt-4o-mini"]
                 ]
               )

      conn = assert_stubbed_request("GET", "/v1/chat/completions")

      assert conn.query_string =~ "after=chatcmpl_cursor_1"
      assert conn.query_string =~ "limit=10"
      assert conn.query_string =~ "order=desc"
      assert conn.query_string =~ "model=gpt-4o&model=gpt-4o-mini"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} = Chat.list(client())
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve/3 — GET /chat/completions/{completion_id}
  # ---------------------------------------------------------------------------

  describe "retrieve/3 (GET /chat/completions/{completion_id})" do
    test "gets a stored completion by id" do
      stub_json(200, Fixtures.sample_chat_completion())

      assert {:ok, completion} = Chat.retrieve(client(), "chatcmpl-test-123")
      assert completion == Fixtures.sample_chat_completion()

      conn = assert_stubbed_request("GET", "/v1/chat/completions/chatcmpl-test-123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "the two-arity form works too" do
      stub_json(200, Fixtures.sample_chat_completion())

      assert {:ok, _completion} = Chat.retrieve(client(), "chatcmpl-test-123")
      assert_stubbed_request("GET", "/v1/chat/completions/chatcmpl-test-123")
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found} = error} =
               Chat.retrieve(client(), "chatcmpl_missing")

      assert error.message == "The model `gpt-7` does not exist"
    end
  end

  # ---------------------------------------------------------------------------
  # update/4 — POST /chat/completions/{completion_id}
  # ---------------------------------------------------------------------------

  describe "update/4 (POST /chat/completions/{completion_id})" do
    test "updates a stored completion and returns the updated object" do
      stub_json(200, Fixtures.sample_chat_completion())

      params = %{"metadata" => %{"ticket" => "support-123"}}

      assert {:ok, completion} = Chat.update(client(), "chatcmpl-test-123", params)
      assert completion["id"] == "chatcmpl-test-123"

      conn = assert_stubbed_request("POST", "/v1/chat/completions/chatcmpl-test-123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "the store default does not leak into the update body" do
      stub_json(200, Fixtures.sample_chat_completion())

      params = %{"metadata" => %{"ticket" => "support-123"}}

      assert {:ok, _completion} =
               Chat.update(client(store: false), "chatcmpl-test-123", params)

      refute Map.has_key?(decoded_body(), "store")
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Chat.update(client(), "chatcmpl_missing", %{"metadata" => %{}})
    end
  end

  # ---------------------------------------------------------------------------
  # delete/3 — DELETE /chat/completions/{completion_id}
  # ---------------------------------------------------------------------------

  describe "delete/3 (DELETE /chat/completions/{completion_id})" do
    test "deletes a stored completion by id" do
      stub_json(200, Fixtures.sample_deleted_chat_completion())

      assert {:ok, deleted} = Chat.delete(client(), "chatcmpl-test-123")
      assert deleted["deleted"] == true

      conn = assert_stubbed_request("DELETE", "/v1/chat/completions/chatcmpl-test-123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Chat.delete(client(), "chatcmpl_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # list_messages/3 — GET /chat/completions/{completion_id}/messages
  # ---------------------------------------------------------------------------

  describe "list_messages/3 (GET /chat/completions/{completion_id}/messages)" do
    test "gets the messages of a stored completion" do
      stub_json(200, Fixtures.sample_chat_completion_messages())

      assert {:ok, messages} = Chat.list_messages(client(), "chatcmpl-test-123")
      assert messages["object"] == "list"
      assert [%{"role" => "user"}, %{"role" => "assistant"}] = messages["data"]

      conn = assert_stubbed_request("GET", "/v1/chat/completions/chatcmpl-test-123/messages")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "forwards pagination parameters" do
      stub_json(200, Fixtures.sample_chat_completion_messages())

      assert {:ok, _messages} =
               Chat.list_messages(client(), "chatcmpl-test-123",
                 params: [after: "msg_cursor_1", limit: 10, order: "asc"]
               )

      conn = assert_stubbed_request("GET", "/v1/chat/completions/chatcmpl-test-123/messages")
      assert conn.query_string =~ "after=msg_cursor_1"
      assert conn.query_string =~ "limit=10"
      assert conn.query_string =~ "order=asc"
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Chat.list_messages(client(), "chatcmpl_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # stream/4 — POST /chat/completions with "stream" => true
  # ---------------------------------------------------------------------------

  describe "stream/4 (POST /chat/completions, SSE)" do
    setup do
      [parent: self()]
    end

    test "sends stream: true and delivers each parsed chunk to the callback", %{
      parent: parent
    } do
      stub_chat_sse([
        Fixtures.sample_stream_chunk_role(),
        Fixtures.sample_stream_chunk_content("Hello"),
        Fixtures.sample_stream_chunk_content(" world"),
        Fixtures.sample_stream_chunk_done()
      ])

      params = sample_params()

      # The three-arity form (no options) works too.
      assert :ok =
               Chat.stream(client(), params, fn chunk -> send(parent, {:chunk, chunk}) end)

      assert_receive {:chunk,
                      %{
                        "object" => "chat.completion.chunk",
                        "choices" => [%{"delta" => %{"role" => "assistant"}}]
                      }}

      assert_receive {:chunk,
                      %{
                        "choices" => [%{"delta" => %{"content" => "Hello"}}]
                      }}

      assert_receive {:chunk,
                      %{
                        "choices" => [%{"delta" => %{"content" => " world"}}]
                      }}

      assert_receive {:chunk, %{"choices" => [%{"finish_reason" => "stop"}]}}

      conn = assert_stubbed_request("POST", "/v1/chat/completions")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      body = read_json_body(conn)
      assert body["stream"] == true
      assert body["model"] == "gpt-4o-mini"
    end

    test "overrides a caller-supplied stream value with true", %{parent: parent} do
      stub_chat_sse([Fixtures.sample_stream_chunk_done()])

      params = Map.put(sample_params(), "stream", false)

      assert :ok =
               Chat.stream(client(), params, fn chunk -> send(parent, {:chunk, chunk}) end)

      assert received_chunks(parent)
      assert decoded_body()["stream"] == true
    end

    test "include_usage: true sends stream_options with include_usage", %{parent: parent} do
      stub_chat_sse([
        Fixtures.sample_stream_chunk_content("Hello"),
        Fixtures.sample_stream_chunk_usage()
      ])

      params = sample_params()

      assert :ok =
               Chat.stream(
                 client(),
                 params,
                 fn chunk -> send(parent, {:chunk, chunk}) end,
                 include_usage: true
               )

      body = decoded_body()
      assert body["stream"] == true
      assert body["stream_options"] == %{"include_usage" => true}

      # The final usage-only chunk with empty "choices" reaches the callback.
      chunks = received_chunks(parent)

      assert %{
               "choices" => [],
               "usage" => %{"prompt_tokens" => 9, "completion_tokens" => 7, "total_tokens" => 16}
             } = List.last(chunks)

      assert Chat.extract_usage(List.last(chunks))["total_tokens"] == 16
    end

    test "an explicit stream_options in params wins over :include_usage", %{parent: parent} do
      stub_chat_sse([Fixtures.sample_stream_chunk_done()])

      stream_options = %{"include_usage" => false}
      params = Map.put(sample_params(), "stream_options", stream_options)

      assert :ok =
               Chat.stream(
                 client(),
                 params,
                 fn chunk -> send(parent, {:chunk, chunk}) end,
                 include_usage: true
               )

      assert decoded_body()["stream_options"] == stream_options
    end

    test "applies the store: false client default to the stream request", %{parent: parent} do
      stub_chat_sse([Fixtures.sample_stream_chunk_done()])

      params = sample_params()

      assert :ok =
               Chat.stream(client(store: false), params, fn chunk ->
                 send(parent, {:chunk, chunk})
               end)

      assert decoded_body()["store"] == false
    end

    test "an explicit store: true survives the client default", %{parent: parent} do
      stub_chat_sse([Fixtures.sample_stream_chunk_done()])

      params = Map.put(sample_params(), "store", true)

      assert :ok =
               Chat.stream(
                 client(store: false),
                 params,
                 fn chunk -> send(parent, {:chunk, chunk}) end
               )

      assert decoded_body()["store"] == true
    end

    test "delivers tool-call delta chunks to the callback", %{parent: parent} do
      stub_chat_sse([
        Fixtures.sample_stream_chunk_tool_call("get_weather", ""),
        Fixtures.sample_stream_chunk_tool_call(nil, ~s({"location": "SA)),
        Fixtures.sample_stream_chunk_tool_call(nil, ~S(NF", "days": 1}))
      ])

      params = sample_params()

      assert :ok =
               Chat.stream(client(), params, fn chunk -> send(parent, {:chunk, chunk}) end)

      tool_calls =
        parent
        |> received_chunks()
        |> Enum.flat_map(fn chunk -> hd(chunk["choices"])["delta"]["tool_calls"] end)

      assert [%{"function" => %{"name" => "get_weather", "arguments" => ""}} | rest] =
               tool_calls

      assert [%{"function" => %{"arguments" => ~s({"location": "SA)}} | rest] = rest

      assert [
               %{"function" => %{"arguments" => ~S(NF", "days": 1})}}
             ] = rest

      # The arguments fragments concatenate into one valid JSON object.
      assembled = Enum.map_join(tool_calls, "", & &1["function"]["arguments"])

      assert Jason.decode!(assembled) == %{"location" => "SANF", "days" => 1}
    end

    test "delivers a mid-stream error frame to the callback", %{parent: parent} do
      stub_chat_sse([
        Fixtures.sample_stream_chunk_role(),
        Fixtures.sample_stream_error_event("upstream exploded")
      ])

      params = sample_params()

      assert :ok =
               Chat.stream(client(), params, fn chunk -> send(parent, {:chunk, chunk}) end)

      assert_receive {:chunk,
                      %{
                        "error" => %{"message" => "upstream exploded", "type" => "server_error"}
                      }}
    end

    test "stops at the [DONE] sentinel", %{parent: parent} do
      wire =
        Fixtures.sample_chat_sse_wire([Fixtures.sample_stream_chunk_role()]) <>
          "data: #{Jason.encode!(%{"id" => "never"})}\n\n"

      stub_chat_sse_wire(wire)

      params = sample_params()

      assert :ok =
               Chat.stream(client(), params, fn chunk -> send(parent, {:chunk, chunk}) end)

      assert_receive {:chunk, %{"object" => "chat.completion.chunk"}}
      refute_received {:chunk, %{"id" => "never"}}
    end

    test "sends extra headers and query params for the stream", %{parent: parent} do
      stub_chat_sse([Fixtures.sample_stream_chunk_done()])

      params = sample_params()

      assert :ok =
               Chat.stream(
                 client(),
                 params,
                 fn chunk -> send(parent, {:chunk, chunk}) end,
                 headers: [{"x-custom", "yes"}],
                 params: [foo: "bar"]
               )

      conn = assert_stubbed_request("POST", "/v1/chat/completions")
      assert {"x-custom", "yes"} in conn.req_headers
      assert conn.query_string =~ "foo=bar"
    end

    test "maps HTTP error statuses", %{parent: parent} do
      stub_json(429, Fixtures.sample_rate_limit_error())

      params = sample_params()

      assert {:error, %Error{status: 429, reason: :rate_limited}} =
               Chat.stream(client(), params, fn chunk -> send(parent, {:chunk, chunk}) end)
    end

    test "propagates transport errors as {:error, reason}", %{parent: parent} do
      Req.Test.stub(@stub_name, fn conn ->
        Req.Test.transport_error(conn, :timeout)
      end)

      params = sample_params()

      assert {:error, %Req.TransportError{reason: :timeout}} =
               Chat.stream(client(), params, fn chunk -> send(parent, {:chunk, chunk}) end)
    end
  end

  defp received_chunks(parent), do: collect_chunks(parent, [])

  defp collect_chunks(parent, acc) do
    receive do
      {:chunk, chunk} -> collect_chunks(parent, [chunk | acc])
    after
      0 -> Enum.reverse(acc)
    end
  end

  # ---------------------------------------------------------------------------
  # Message builders
  # ---------------------------------------------------------------------------

  describe "message builders" do
    test "build the canonical chat message maps" do
      assert Chat.user_message("Hello") == %{"role" => "user", "content" => "Hello"}
      assert Chat.system_message("Be nice.") == %{"role" => "system", "content" => "Be nice."}

      assert Chat.developer_message("Be terse.") ==
               %{"role" => "developer", "content" => "Be terse."}

      assert Chat.assistant_message("Hi.") == %{"role" => "assistant", "content" => "Hi."}

      assert Chat.tool_result_message("call_123", "72°F and sunny") ==
               %{"role" => "tool", "tool_call_id" => "call_123", "content" => "72°F and sunny"}
    end
  end

  # ---------------------------------------------------------------------------
  # Extraction helpers
  # ---------------------------------------------------------------------------

  describe "extraction helpers" do
    test "extract_content/1 pulls the assistant text from a completion" do
      assert Chat.extract_content(Fixtures.sample_chat_completion()) ==
               "Hello from a stubbed OpenAI."

      assert Chat.extract_content(%{}) == nil
      assert Chat.extract_content(%{"choices" => []}) == nil
    end

    test "extract_tool_calls/1 pulls tool calls from a completion" do
      completion = %{
        "choices" => [
          %{
            "message" => %{
              "role" => "assistant",
              "tool_calls" => [
                %{
                  "id" => "call_1",
                  "type" => "function",
                  "function" => %{"name" => "get_weather", "arguments" => "{}"}
                }
              ]
            }
          }
        ]
      }

      assert [%{"id" => "call_1"}] = Chat.extract_tool_calls(completion)
      assert Chat.extract_tool_calls(%{}) == []
    end

    test "extract_usage/1 pulls usage from a completion or usage-only chunk" do
      assert Chat.extract_usage(Fixtures.sample_chat_completion()) == %{
               "prompt_tokens" => 9,
               "completion_tokens" => 7,
               "total_tokens" => 16
             }

      assert Chat.extract_usage(Fixtures.sample_stream_chunk_usage())["total_tokens"] == 16
      assert Chat.extract_usage(%{}) == nil
    end

    test "extract_finish_reason/1 pulls the finish reason from a completion or chunk" do
      assert Chat.extract_finish_reason(Fixtures.sample_chat_completion()) == "stop"
      assert Chat.extract_finish_reason(Fixtures.sample_stream_chunk_done()) == "stop"
      assert Chat.extract_finish_reason(%{}) == nil
    end
  end
end

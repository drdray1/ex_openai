defmodule ExOpenAI.ResponsesTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.{Error, Fixtures, Responses}

  @stub_name :responses_test_stub

  doctest ExOpenAI.Responses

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

  # Streams `events` as an SSE body (chunked, `event:`-named frames plus the
  # terminal `done` / `[DONE]` frame).
  defp stub_sse(events) do
    stub_sse_wire(Fixtures.sample_responses_sse_wire(events))
  end

  defp stub_sse_wire(wire) do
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

  # ---------------------------------------------------------------------------
  # create/3 — POST /responses
  # ---------------------------------------------------------------------------

  describe "create/3 (POST /responses)" do
    test "posts the JSON body to /responses and returns the response" do
      stub_json(200, Fixtures.sample_response())

      params = %{"model" => "gpt-6-luna", "input" => "Say hi"}

      assert {:ok, response} = Responses.create(client(), params)
      assert response == Fixtures.sample_response()

      conn = assert_stubbed_request("POST", "/v1/responses")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "passes text.format, reasoning.effort and tools through unchanged" do
      stub_json(200, Fixtures.sample_response())

      params = %{
        "model" => "gpt-6-luna",
        "input" => [
          %{
            "role" => "user",
            "content" => [
              %{"type" => "input_text", "text" => "What is in this chart?"},
              %{
                "type" => "input_image",
                "image_url" => "https://example.com/chart.png",
                "detail" => "high"
              }
            ]
          }
        ],
        "instructions" => "Be terse.",
        "text" => %{
          "format" => %{
            "type" => "json_schema",
            "name" => "chart_summary",
            "schema" => %{
              "type" => "object",
              "properties" => %{"summary" => %{"type" => "string"}},
              "required" => ["summary"]
            },
            "strict" => true
          }
        },
        "reasoning" => %{"effort" => "high"},
        "tools" => [
          %{
            "type" => "function",
            "name" => "get_weather",
            "description" => "Get weather",
            "parameters" => %{"type" => "object", "properties" => %{}}
          }
        ],
        "tool_choice" => "auto",
        "previous_response_id" => "resp_prev_123",
        "conversation" => "cnv_123",
        "background" => true,
        "store" => true
      }

      assert {:ok, _response} = Responses.create(client(), params)
      # Byte-for-byte passthrough: the API receives exactly what we sent.
      assert decoded_body() == params
    end

    test "maps a 400 error and preserves the API message" do
      stub_json(400, Fixtures.sample_not_found_error())

      assert {:error, %Error{} = error} =
               Responses.create(client(), %{"model" => "gpt-7", "input" => "Hi"})

      assert error.status == 400
      assert error.reason == :api_error
      assert error.message == "The model `gpt-7` does not exist"
      assert error.code == "model_not_found"
    end
  end

  describe "create/3 store: false default (HIPAA / ZDR)" do
    test "applies store: false from the client default when unset" do
      stub_json(200, Fixtures.sample_response())

      params = %{"model" => "gpt-6-luna", "input" => "Say hi"}

      assert {:ok, _response} = Responses.create(client(store: false), params)
      assert decoded_body()["store"] == false
    end

    test "an explicit store: true overrides the client default" do
      stub_json(200, Fixtures.sample_response())

      params = %{"model" => "gpt-6-luna", "input" => "Say hi", "store" => true}

      assert {:ok, _response} = Responses.create(client(store: false), params)
      assert decoded_body()["store"] == true
    end

    test "adds nothing when the client has no store default" do
      stub_json(200, Fixtures.sample_response())

      params = %{"model" => "gpt-6-luna", "input" => "Say hi"}

      assert {:ok, _response} = Responses.create(client(), params)
      refute Map.has_key?(decoded_body(), "store")
    end
  end

  describe "background responses" do
    test "create with background: true returns a queued response" do
      stub_json(200, Fixtures.sample_background_response("queued"))

      params = %{"model" => "gpt-6-luna", "input" => "Long report", "background" => true}

      assert {:ok, response} = Responses.create(client(), params)
      assert response["status"] == "queued"
      assert decoded_body()["background"] == true
    end

    test "retrieve works for in_progress background responses" do
      stub_json(200, Fixtures.sample_background_response("in_progress"))

      assert {:ok, response} = Responses.retrieve(client(), "resp_test_123")
      assert response["status"] == "in_progress"
    end
  end

  describe "create/3 headers and beta options" do
    test "beta: true sends OpenAI-Beta: responses_multi_agent=v1" do
      stub_json(200, Fixtures.sample_response())

      params = %{"model" => "gpt-6-luna", "input" => "Say hi"}

      assert {:ok, _response} =
               Responses.create(client(), params, beta: true)

      conn = assert_stubbed_request("POST", "/v1/responses")
      assert {"openai-beta", "responses_multi_agent=v1"} in conn.req_headers
    end

    test "beta: <string> sends that header value" do
      stub_json(200, Fixtures.sample_response())

      params = %{"model" => "gpt-6-luna", "input" => "Say hi"}

      assert {:ok, _response} =
               Responses.create(client(), params, beta: "responses_multi_agent=v2")

      conn = assert_stubbed_request("POST", "/v1/responses")
      assert {"openai-beta", "responses_multi_agent=v2"} in conn.req_headers
    end

    test "extra :headers are sent, and beta: false adds nothing" do
      stub_json(200, Fixtures.sample_response())

      params = %{"model" => "gpt-6-luna", "input" => "Say hi"}

      assert {:ok, _response} =
               Responses.create(client(), params,
                 headers: [{"x-custom", "yes"}],
                 beta: false
               )

      conn = assert_stubbed_request("POST", "/v1/responses")
      assert {"x-custom", "yes"} in conn.req_headers
      refute Enum.any?(conn.req_headers, &(elem(&1, 0) == "openai-beta"))
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve/3 — GET /responses/{id}
  # ---------------------------------------------------------------------------

  describe "retrieve/3 (GET /responses/{id})" do
    test "gets the response by id" do
      stub_json(200, Fixtures.sample_response())

      assert {:ok, response} = Responses.retrieve(client(), "resp_test_123")
      assert response == Fixtures.sample_response()

      conn = assert_stubbed_request("GET", "/v1/responses/resp_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "the two-arity form works too" do
      stub_json(200, Fixtures.sample_response())

      assert {:ok, _response} = Responses.retrieve(client(), "resp_test_123")
      assert_stubbed_request("GET", "/v1/responses/resp_test_123")
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found} = error} =
               Responses.retrieve(client(), "resp_missing")

      assert error.message == "The model `gpt-7` does not exist"
    end

    test "forwards :params as query parameters" do
      stub_json(200, Fixtures.sample_response())

      assert {:ok, _response} =
               Responses.retrieve(client(), "resp_test_123",
                 params: [include: ["message.output_text.logprobs"]]
               )

      conn = assert_stubbed_request("GET", "/v1/responses/resp_test_123")
      assert conn.query_string =~ "include="
    end
  end

  describe "retrieve/3 streaming (GET /responses/{id}?stream=true)" do
    test "delivers each SSE event to the callback and returns :ok" do
      stub_sse([
        Fixtures.sample_response_created_event(
          Fixtures.sample_background_response("in_progress")
        ),
        Fixtures.sample_output_text_delta_event("Hello"),
        Fixtures.sample_response_completed_event(Fixtures.sample_response())
      ])

      parent = self()

      assert :ok =
               Responses.retrieve(client(), "resp_test_123",
                 stream: true,
                 callback: fn event -> send(parent, {:event, event}) end
               )

      assert_receive {:event, %{"type" => "response.created"}}
      assert_receive {:event, %{"type" => "response.output_text.delta", "delta" => "Hello"}}
      assert_receive {:event, %{"type" => "response.completed"}}

      conn = assert_stubbed_request("GET", "/v1/responses/resp_test_123")
      assert conn.query_string == "stream=true"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "buffers and returns all events without a callback" do
      stub_sse([
        Fixtures.sample_response_created_event(Fixtures.sample_response()),
        Fixtures.sample_response_completed_event(Fixtures.sample_response())
      ])

      assert {:ok, events} = Responses.retrieve(client(), "resp_test_123", stream: true)

      assert Enum.map(events, & &1["type"]) == [
               "response.created",
               "response.completed"
             ]
    end

    test "merges extra query parameters into the streaming request" do
      stub_sse([Fixtures.sample_response_created_event(Fixtures.sample_response())])

      parent = self()

      assert :ok =
               Responses.retrieve(client(), "resp_test_123",
                 stream: true,
                 callback: fn event -> send(parent, {:event, event}) end,
                 params: [include: ["message.output_text.logprobs"]]
               )

      assert_receive {:event, %{"type" => "response.created"}}

      conn = assert_stubbed_request("GET", "/v1/responses/resp_test_123")
      assert conn.query_string =~ "stream=true"
      assert conn.query_string =~ "include=message.output_text.logprobs"
    end

    test "delivers mid-stream error events to the callback" do
      stub_sse([
        Fixtures.sample_response_created_event(Fixtures.sample_response()),
        Fixtures.sample_response_error_event("upstream exploded")
      ])

      parent = self()

      assert :ok =
               Responses.retrieve(client(), "resp_test_123",
                 stream: true,
                 callback: fn event -> send(parent, {:event, event}) end
               )

      assert_receive {:event,
                      %{
                        "type" => "response.failed",
                        "response" => %{"error" => %{"message" => "upstream exploded"}}
                      }}
    end

    test "maps an HTTP error status before the stream starts" do
      stub_json(429, Fixtures.sample_rate_limit_error())

      assert {:error, %Error{status: 429, reason: :rate_limited}} =
               Responses.retrieve(client(), "resp_test_123",
                 stream: true,
                 callback: fn _event -> :ok end
               )
    end

    test "maps an HTTP error in the buffered form too" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Responses.retrieve(client(), "resp_missing", stream: true)
    end

    test "propagates transport errors as {:error, reason}" do
      Req.Test.stub(@stub_name, fn conn ->
        Req.Test.transport_error(conn, :timeout)
      end)

      assert {:error, %Req.TransportError{reason: :timeout}} =
               Responses.retrieve(client(), "resp_test_123",
                 stream: true,
                 callback: fn _event -> :ok end
               )
    end

    test "raises when :callback is not a function of arity 1" do
      assert_raise ArgumentError, ~r/arity 1/, fn ->
        Responses.retrieve(client(), "resp_test_123", stream: true, callback: :not_a_function)
      end
    end
  end

  # ---------------------------------------------------------------------------
  # delete/3 — DELETE /responses/{id}
  # ---------------------------------------------------------------------------

  describe "delete/3 (DELETE /responses/{id})" do
    test "deletes the response by id" do
      stub_json(200, Fixtures.sample_deleted_response())

      assert {:ok, deleted} = Responses.delete(client(), "resp_test_123")
      assert deleted["deleted"] == true

      conn = assert_stubbed_request("DELETE", "/v1/responses/resp_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Responses.delete(client(), "resp_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # cancel/3 — POST /responses/{id}/cancel
  # ---------------------------------------------------------------------------

  describe "cancel/3 (POST /responses/{id}/cancel)" do
    test "cancels a background response" do
      stub_json(200, Fixtures.sample_cancelled_response())

      assert {:ok, response} = Responses.cancel(client(), "resp_test_123")
      assert response["status"] == "cancelled"

      conn = assert_stubbed_request("POST", "/v1/responses/resp_test_123/cancel")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "cancelling a non-background response returns a 400 error" do
      stub_json(400, Fixtures.sample_not_cancellable_error())

      assert {:error, %Error{status: 400, reason: :api_error} = error} =
               Responses.cancel(client(), "resp_test_123")

      assert error.message =~ "not running in the background"
      assert error.code == "response_not_cancellable"
    end

    test "sends the OpenAI-Beta header with beta: true" do
      stub_json(200, Fixtures.sample_cancelled_response())

      assert {:ok, _response} = Responses.cancel(client(), "resp_test_123", beta: true)

      conn = assert_stubbed_request("POST", "/v1/responses/resp_test_123/cancel")
      assert {"openai-beta", "responses_multi_agent=v1"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # list_input_items/3 — GET /responses/{id}/input_items
  # ---------------------------------------------------------------------------

  describe "list_input_items/3 (GET /responses/{id}/input_items)" do
    test "lists the input items" do
      stub_json(200, Fixtures.sample_input_items())

      assert {:ok, items} = Responses.list_input_items(client(), "resp_test_123")
      assert items["object"] == "list"
      assert [%{"type" => "message"}] = items["data"]

      conn = assert_stubbed_request("GET", "/v1/responses/resp_test_123/input_items")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "forwards pagination params" do
      stub_json(200, Fixtures.sample_input_items())

      assert {:ok, _items} =
               Responses.list_input_items(client(), "resp_test_123",
                 params: [after: "msg_cursor_1", limit: 10, order: "desc"]
               )

      conn = assert_stubbed_request("GET", "/v1/responses/resp_test_123/input_items")
      assert conn.query_string =~ "after=msg_cursor_1"
      assert conn.query_string =~ "limit=10"
      assert conn.query_string =~ "order=desc"
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Responses.list_input_items(client(), "resp_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # input_tokens/3 — POST /responses/input_tokens
  # ---------------------------------------------------------------------------

  describe "input_tokens/3 (POST /responses/input_tokens)" do
    test "posts the token-count request and returns the counts" do
      stub_json(200, Fixtures.sample_input_tokens())

      params = %{"model" => "gpt-6-luna", "input" => "Say hi"}

      assert {:ok, counts} = Responses.input_tokens(client(), params)
      assert counts["input_tokens"] == 11

      conn = assert_stubbed_request("POST", "/v1/responses/input_tokens")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "the store default does not leak into this endpoint" do
      stub_json(200, Fixtures.sample_input_tokens())

      params = %{"model" => "gpt-6-luna", "input" => "Say hi"}

      assert {:ok, _counts} = Responses.input_tokens(client(store: false), params)
      refute Map.has_key?(decoded_body(), "store")
    end

    test "maps a 400 error" do
      stub_json(400, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Responses.input_tokens(client(), %{"model" => "gpt-7", "input" => "Hi"})
    end
  end

  # ---------------------------------------------------------------------------
  # compact/3 — POST /responses/compact
  # ---------------------------------------------------------------------------

  describe "compact/3 (POST /responses/compact)" do
    test "compacts the conversation and returns the compacted response" do
      stub_json(200, Fixtures.sample_compact_response())

      params = %{
        "model" => "gpt-6-luna",
        "input" => "Long conversation to compress"
      }

      assert {:ok, compacted} = Responses.compact(client(), params)
      assert compacted["id"] == "resp_compacted_123"

      conn = assert_stubbed_request("POST", "/v1/responses/compact")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error" do
      stub_json(400, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Responses.compact(client(), %{"model" => "gpt-7", "input" => "Hi"})
    end
  end

  # ---------------------------------------------------------------------------
  # stream/3,4 — POST /responses with "stream" => true
  # ---------------------------------------------------------------------------

  describe "stream/4 (POST /responses, SSE)" do
    setup do
      [parent: self()]
    end

    test "sends stream: true and delivers each parsed event to the callback", %{
      parent: parent
    } do
      stub_sse([
        Fixtures.sample_response_created_event(
          Fixtures.sample_background_response("in_progress")
        ),
        Fixtures.sample_output_text_delta_event("Hello"),
        Fixtures.sample_output_text_delta_event(" world"),
        Fixtures.sample_response_completed_event(Fixtures.sample_response())
      ])

      params = %{"model" => "gpt-6-luna", "input" => "Say hi"}

      # The three-arity form (no options) works too.
      assert :ok =
               Responses.stream(client(), params, fn event -> send(parent, {:event, event}) end)

      assert_receive {:event, %{"type" => "response.created"}}

      assert_receive {:event,
                      %{
                        "type" => "response.output_text.delta",
                        "delta" => "Hello"
                      }}

      assert_receive {:event,
                      %{
                        "type" => "response.output_text.delta",
                        "delta" => " world"
                      }}

      assert_receive {:event, %{"type" => "response.completed"}}

      conn = assert_stubbed_request("POST", "/v1/responses")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      body = read_json_body(conn)
      assert body["stream"] == true
      assert body["model"] == "gpt-6-luna"
    end

    test "overrides a caller-supplied stream value with true", %{parent: parent} do
      stub_sse([Fixtures.sample_response_completed_event(Fixtures.sample_response())])

      params = %{"model" => "gpt-6-luna", "input" => "Say hi", "stream" => false}

      assert :ok =
               Responses.stream(client(), params, fn event -> send(parent, {:event, event}) end)

      assert decoded_body()["stream"] == true
    end

    test "applies the store: false client default to the stream request", %{parent: parent} do
      stub_sse([Fixtures.sample_response_completed_event(Fixtures.sample_response())])

      params = %{"model" => "gpt-6-luna", "input" => "Say hi"}

      assert :ok =
               Responses.stream(
                 client(store: false),
                 params,
                 fn event -> send(parent, {:event, event}) end
               )

      assert decoded_body()["store"] == false
    end

    test "an explicit store: true survives the client default", %{parent: parent} do
      stub_sse([Fixtures.sample_response_completed_event(Fixtures.sample_response())])

      params = %{"model" => "gpt-6-luna", "input" => "Say hi", "store" => true}

      assert :ok =
               Responses.stream(
                 client(store: false),
                 params,
                 fn event -> send(parent, {:event, event}) end
               )

      assert decoded_body()["store"] == true
    end

    test "delivers mid-stream error events to the callback", %{parent: parent} do
      stub_sse([
        Fixtures.sample_response_created_event(Fixtures.sample_response()),
        Fixtures.sample_response_error_event("upstream exploded")
      ])

      params = %{"model" => "gpt-6-luna", "input" => "Say hi"}

      assert :ok =
               Responses.stream(client(), params, fn event -> send(parent, {:event, event}) end)

      assert_receive {:event,
                      %{
                        "type" => "response.failed",
                        "response" => %{"error" => %{"message" => "upstream exploded"}}
                      }}
    end

    test "stops at the [DONE] sentinel", %{parent: parent} do
      stub_sse_wire(
        Fixtures.sample_responses_sse_wire([
          Fixtures.sample_response_created_event(Fixtures.sample_response())
        ]) <> "data: {\"type\":\"never_delivered\"}\n\n"
      )

      params = %{"model" => "gpt-6-luna", "input" => "Say hi"}

      assert :ok =
               Responses.stream(client(), params, fn event -> send(parent, {:event, event}) end)

      assert_receive {:event, %{"type" => "response.created"}}
      refute_received {:event, %{"type" => "never_delivered"}}
    end

    test "maps HTTP error statuses", %{parent: parent} do
      stub_json(429, Fixtures.sample_rate_limit_error())

      params = %{"model" => "gpt-6-luna", "input" => "Say hi"}

      assert {:error, %Error{status: 429, reason: :rate_limited}} =
               Responses.stream(client(), params, fn event -> send(parent, {:event, event}) end)
    end

    test "propagates transport errors as {:error, reason}", %{parent: parent} do
      Req.Test.stub(@stub_name, fn conn ->
        Req.Test.transport_error(conn, :timeout)
      end)

      params = %{"model" => "gpt-6-luna", "input" => "Say hi"}

      assert {:error, %Req.TransportError{reason: :timeout}} =
               Responses.stream(client(), params, fn event -> send(parent, {:event, event}) end)
    end

    test "sends extra headers and the beta header", %{parent: parent} do
      stub_sse([Fixtures.sample_response_completed_event(Fixtures.sample_response())])

      params = %{"model" => "gpt-6-luna", "input" => "Say hi"}

      assert :ok =
               Responses.stream(client(), params, fn event -> send(parent, {:event, event}) end,
                 headers: [{"x-custom", "yes"}],
                 beta: true
               )

      conn = assert_stubbed_request("POST", "/v1/responses")
      assert {"x-custom", "yes"} in conn.req_headers
      assert {"openai-beta", "responses_multi_agent=v1"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # extract_output_text/1
  # ---------------------------------------------------------------------------

  describe "extract_output_text/1" do
    test "concatenates output_text across message items" do
      response = %{
        "output" => [
          %{
            "type" => "message",
            "content" => [%{"type" => "output_text", "text" => "Hello "}]
          },
          %{
            "type" => "message",
            "content" => [%{"type" => "output_text", "text" => "world"}]
          }
        ]
      }

      assert Responses.extract_output_text(response) == "Hello world"
    end

    test "ignores non-message output items such as function calls" do
      response = %{
        "output" => [
          %{
            "type" => "function_call",
            "call_id" => "call_1",
            "name" => "get_weather",
            "arguments" => "{}"
          },
          %{
            "type" => "message",
            "content" => [%{"type" => "output_text", "text" => "done"}]
          }
        ]
      }

      assert Responses.extract_output_text(response) == "done"
    end

    test "returns nil for responses without message output" do
      assert Responses.extract_output_text(Fixtures.sample_background_response()) == nil
      assert Responses.extract_output_text(%{}) == nil
    end

    test "returns nil for empty output text" do
      response = %{"output" => [%{"type" => "message", "content" => []}]}

      assert Responses.extract_output_text(response) == nil
    end

    test "tolerates messages whose content is not a list" do
      response = %{
        "output" => [
          %{"type" => "message", "content" => "unexpected plain string"},
          %{"type" => "message"}
        ]
      }

      assert Responses.extract_output_text(response) == nil
    end
  end
end

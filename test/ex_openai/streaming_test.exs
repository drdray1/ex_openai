defmodule ExOpenAI.StreamingTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.{Fixtures, Streaming}

  import ExOpenAI.Streaming,
    only: [
      parse_sse: 1,
      parse_sse: 2,
      done?: 1,
      extract_delta_content: 1,
      extract_finish_reason: 1
    ]

  @stub_name :streaming_test_stub

  doctest ExOpenAI.Streaming

  describe "parse_sse/1" do
    test "parses a single SSE event" do
      data = "data: {\"id\":\"123\",\"content\":\"hello\"}\n\n"
      assert [%{"id" => "123", "content" => "hello"}] = Streaming.parse_sse(data)
    end

    test "parses multiple events packed into one chunk" do
      data = """
      data: {"id":"1"}

      data: {"id":"2"}

      data: {"id":"3"}

      """

      chunks = Streaming.parse_sse(data)
      assert length(chunks) == 3
      assert Enum.map(chunks, & &1["id"]) == ["1", "2", "3"]
    end

    test "filters out the [DONE] sentinel" do
      data = "data: {\"id\":\"123\"}\n\ndata: [DONE]\n\n"
      assert [%{"id" => "123"}] = Streaming.parse_sse(data)
    end

    test "also filters [DONE] without a space after the colon" do
      assert [] = Streaming.parse_sse("data:[DONE]\n\n")
    end

    test "skips comment lines" do
      data = ": keep-alive\n\ndata: {\"id\":\"123\"}\n\n: another comment\n\n"
      assert [%{"id" => "123"}] = Streaming.parse_sse(data)
    end

    test "skips non-data fields other than event" do
      data = "id: 456\nretry: 100\ndata: {\"id\":\"123\"}\n\n"
      assert [%{"id" => "123"}] = Streaming.parse_sse(data)
    end

    test "attaches event: line names under __event__" do
      data = "event: response.completed\ndata: {\"id\":\"123\"}\n\n"
      assert [%{"__event__" => "response.completed", "id" => "123"}] = Streaming.parse_sse(data)
    end

    test "joins multi-line data payloads per the SSE spec" do
      data = "data: {\"a\":\ndata:  1}\n\n"
      assert [%{"a" => 1}] = Streaming.parse_sse(data)
    end

    test "handles CRLF line endings" do
      data = "data: {\"id\":\"123\"}\r\n\r\n"
      assert [%{"id" => "123"}] = Streaming.parse_sse(data)
    end

    test "skips invalid JSON" do
      data = "data: {invalid json}\n\ndata: {\"id\":\"123\"}\n\n"
      assert [%{"id" => "123"}] = Streaming.parse_sse(data)
    end

    test "returns an empty list for empty data" do
      assert [] = Streaming.parse_sse("")
    end

    test "returns an empty list for only [DONE]" do
      assert [] = Streaming.parse_sse("data: [DONE]\n\n")
    end

    test "parses realistic streaming chunks" do
      chunks = Streaming.parse_sse(Fixtures.sample_sse_data())

      assert length(chunks) == 4

      assert get_in(chunks, [Access.at(0), "choices", Access.at(0), "delta", "role"]) ==
               "assistant"

      assert get_in(chunks, [Access.at(1), "choices", Access.at(0), "delta", "content"]) ==
               "Hello"

      assert get_in(chunks, [Access.at(2), "choices", Access.at(0), "delta", "content"]) ==
               " world"

      assert get_in(chunks, [Access.at(3), "choices", Access.at(0), "finish_reason"]) == "stop"
    end
  end

  describe "parse_sse/2 (chunked streams)" do
    test "an event split mid-line across two chunks survives" do
      {events, rest} = Streaming.parse_sse(~s(data: {"type":"a"}\n\ndata: {"ty), "")
      assert events == [%{"type" => "a"}]
      assert rest == ~s(data: {"ty)

      assert {[%{"type" => "b"}], ""} = Streaming.parse_sse(~s(pe":"b"}\n\n), rest)
    end

    test "an event split across many chunks survives" do
      json = ~s(data: {"type":"response.completed","response":{"output":[1,2,3]}}\n\n)

      {events, rest} =
        json
        |> String.graphemes()
        |> Enum.reduce({[], ""}, fn ch, {acc, buf} ->
          {events, rest} = Streaming.parse_sse(ch, buf)
          {acc ++ events, rest}
        end)

      assert rest == ""
      assert [%{"type" => "response.completed", "response" => %{"output" => [1, 2, 3]}}] = events
    end

    test "a chunk ending exactly on an event boundary leaves nothing buffered" do
      assert {[%{"a" => 1}], ""} = Streaming.parse_sse(~s(data: {"a": 1}\n\n), "")
    end

    test "the [DONE] sentinel is still filtered" do
      assert {[], ""} = Streaming.parse_sse("data: [DONE]\n\n", "")
    end

    test "parse_sse/1 still reads whole events, ignoring any partial tail" do
      assert [%{"a" => 1}] = Streaming.parse_sse(~s(data: {"a": 1}\n\ndata: {"b))
    end
  end

  describe "done?/1" do
    test "returns true for [DONE] data" do
      assert Streaming.done?("data: [DONE]\n\n")
    end

    test "returns true when [DONE] is mixed with other data" do
      assert Streaming.done?("data: {\"id\":\"123\"}\n\ndata: [DONE]\n\n")
    end

    test "returns false for normal data" do
      refute Streaming.done?("data: {\"id\":\"123\"}\n\n")
    end

    test "returns false for empty data" do
      refute Streaming.done?("")
    end
  end

  describe "parse_chunk/2" do
    test "reports done? when the sentinel appears" do
      assert {_events, "", true} = Streaming.parse_chunk("data: [DONE]\n\n", "")
    end

    test "reports done? false otherwise" do
      assert {[%{"a" => 1}], "", false} = Streaming.parse_chunk(~s(data: {"a": 1}\n\n), "")
    end

    test "carries partial frames in rest" do
      assert {[], "data: {\"a", false} = Streaming.parse_chunk("data: {\"a", "")
    end
  end

  describe "extract_delta_content/1 and extract_finish_reason/1" do
    test "extract content from delta" do
      chunk = %{"choices" => [%{"delta" => %{"content" => "Hello"}, "index" => 0}]}
      assert Streaming.extract_delta_content(chunk) == "Hello"
    end

    test "returns nil for empty delta" do
      chunk = %{"choices" => [%{"delta" => %{}, "index" => 0}]}
      assert Streaming.extract_delta_content(chunk) == nil
    end

    test "extract finish reason" do
      chunk = %{"choices" => [%{"finish_reason" => "stop", "index" => 0}]}
      assert Streaming.extract_finish_reason(chunk) == "stop"
    end

    test "returns nil for invalid structure" do
      assert Streaming.extract_finish_reason(%{}) == nil
    end
  end

  describe "stream/3" do
    test "invokes the callback per event and stops at [DONE]" do
      Req.Test.stub(@stub_name, fn conn ->
        # Simulate transport chunks that split an event mid-line: the first
        # chunk cuts the first SSE frame in half.
        wire =
          "data: #{Jason.encode!(Fixtures.sample_stream_chunk_content("Hello"))}\n\n" <>
            "data: #{Jason.encode!(Fixtures.sample_stream_chunk_content(" world"))}\n\n" <>
            "data: [DONE]\n\n" <>
            "data: never delivered\n\n"

        {chunk1, chunk2} = String.split_at(wire, 40)

        conn =
          conn
          |> Plug.Conn.put_resp_content_type("text/event-stream")
          |> Plug.Conn.send_chunked(200)

        Enum.reduce([chunk1, chunk2], conn, fn chunk, conn ->
          # Plug's chunk/2 returns {:ok, conn} in this version.
          {:ok, conn} = Plug.Conn.chunk(conn, chunk)
          conn
        end)
      end)

      parent = self()

      assert :ok =
               Streaming.stream(client(), [url: "/chat/completions", json: %{}], fn event ->
                 send(parent, {:event, event})
               end)

      assert_received {:event, %{"choices" => [%{"delta" => %{"content" => "Hello"}}]}}
      assert_received {:event, %{"choices" => [%{"delta" => %{"content" => " world"}}]}}
      refute_received {:event, %{"choices" => [%{"delta" => %{"content" => "never"}}]}}
    end

    test "maps HTTP error statuses" do
      Req.Test.stub(@stub_name, fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.send_resp(429, Jason.encode!(Fixtures.sample_rate_limit_error()))
      end)

      assert {:error, error} =
               Streaming.stream(client(), [url: "/chat/completions", json: %{}], fn _ -> :ok end)

      assert error.reason == :rate_limited
      assert error.status == 429
    end

    test "propagates transport errors as {:error, reason}" do
      Req.Test.stub(@stub_name, fn conn ->
        Req.Test.transport_error(conn, :timeout)
      end)

      assert {:error, %Req.TransportError{reason: :timeout}} =
               Streaming.stream(client(), [url: "/chat/completions", json: %{}], fn _ -> :ok end)
    end

    defp client do
      Fixtures.test_client(@stub_name)
    end
  end
end

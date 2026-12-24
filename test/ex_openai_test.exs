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
end

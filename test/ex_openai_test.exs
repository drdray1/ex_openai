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
end

defmodule ExOpenAI.ClientTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.{Client, Error, Fixtures}

  @stub_name :client_test_stub

  defp assert_stubbed_request(method, path) do
    assert_received {:stubbed_request, conn}
    assert conn.method == method
    # The client's base URL carries the /v1 prefix.
    assert String.ends_with?(conn.request_path, path)
    conn
  end

  defp json_resp(conn, term, status) do
    conn
    |> Plug.Conn.put_resp_content_type("application/json")
    |> Plug.Conn.send_resp(status, Jason.encode!(term))
  end

  describe "new/2" do
    test "creates a Req.Request with the auth step attached" do
      client = Fixtures.test_client(@stub_name)
      assert %Req.Request{} = client
      assert Keyword.has_key?(client.request_steps, :openai_auth)
    end

    test "defaults to transient retries like ex_grok" do
      client = Client.new("sk-test")
      assert client.options[:retry] == :transient
      assert client.options[:max_retries] == 3
      assert client.options[:receive_timeout] == Client.timeout()
    end

    test "retry: false disables Req retries for callers that own them" do
      client = Client.new("sk-test", retry: false)
      assert client.options[:retry] == false
      assert client.options[:max_retries] == 0
    end

    test "exposes the default exponential retry_delay" do
      client = Client.new("sk-test")
      retry_delay = client.options[:retry_delay]

      assert is_function(retry_delay, 1)
      assert retry_delay.(0) == 500
      assert retry_delay.(2) == 2000
    end

    test "sends Authorization: Bearer <api_key> on GET /models" do
      client = Fixtures.test_client(@stub_name)

      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})
        Req.Test.json(conn, Fixtures.sample_models_response())
      end)

      assert {:ok, body} = Client.get(client, "/models")
      assert body == Fixtures.sample_models_response()

      conn = assert_stubbed_request("GET", "/models")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "attaches OpenAI-Organization and OpenAI-Project headers when configured" do
      client =
        Fixtures.sample_api_key()
        |> Client.new(
          plug: {Req.Test, @stub_name},
          organization: "org_abc123",
          project: "proj_xyz789"
        )
        |> Req.Request.merge_options(retry: false)

      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})
        Req.Test.json(conn, Fixtures.sample_models_response())
      end)

      assert {:ok, _body} = Client.get(client, "/models")

      conn = assert_stubbed_request("GET", "/models")
      assert {"openai-organization", "org_abc123"} in conn.req_headers
      assert {"openai-project", "proj_xyz789"} in conn.req_headers
    end

    test "omits org/project headers when not configured" do
      client = Fixtures.test_client(@stub_name)

      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})
        Req.Test.json(conn, Fixtures.sample_models_response())
      end)

      assert {:ok, _body} = Client.get(client, "/models")

      conn = assert_stubbed_request("GET", "/models")
      refute Enum.any?(conn.req_headers, &(elem(&1, 0) == "openai-organization"))
      refute Enum.any?(conn.req_headers, &(elem(&1, 0) == "openai-project"))
    end
  end

  describe "admin_client/2" do
    test "authenticates with the organization Admin API key" do
      client = Fixtures.test_admin_client(@stub_name)

      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})
        Req.Test.json(conn, %{"data" => []})
      end)

      assert {:ok, body} = Client.get(client, "/organization/admin_api_keys")
      assert body == %{"data" => []}

      conn = assert_stubbed_request("GET", "/organization/admin_api_keys")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "admin_client/1 works without options" do
      client = Client.admin_client(Fixtures.sample_admin_api_key())

      assert %Req.Request{} = client
      assert Keyword.has_key?(client.request_steps, :openai_auth)
    end
  end

  describe "per-request overrides" do
    test "request-level org/project options override the client defaults" do
      client =
        Fixtures.sample_api_key()
        |> Client.new(
          plug: {Req.Test, @stub_name},
          organization: "org_default",
          project: "proj_default"
        )
        |> Req.Request.merge_options(retry: false)

      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})
        Req.Test.json(conn, Fixtures.sample_models_response())
      end)

      assert {:ok, _body} =
               Req.get(
                 client,
                 url: "/models",
                 openai_organization: "org_other",
                 openai_project: "proj_other"
               )

      conn = assert_stubbed_request("GET", "/models")
      assert {"openai-organization", "org_other"} in conn.req_headers
      assert {"openai-project", "proj_other"} in conn.req_headers
    end
  end

  describe "store: false default (HIPAA / ZDR)" do
    setup do
      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})
        Req.Test.json(conn, Fixtures.sample_chat_completion())
      end)

      :ok
    end

    defp decoded_body do
      conn = assert_received_stub()
      {:ok, body, _conn} = Plug.Conn.read_body(conn)
      Jason.decode!(body)
    end

    defp assert_received_stub do
      assert_received {:stubbed_request, conn}
      conn
    end

    test "adds store: false to POST /chat/completions unless set explicitly" do
      client = Fixtures.test_client(@stub_name, store: false)

      params = %{
        "model" => "gpt-4o-mini",
        "messages" => [%{"role" => "user", "content" => "Hi"}]
      }

      assert {:ok, _completion} = Client.post(client, "/chat/completions", params)
      assert %{"store" => false, "model" => "gpt-4o-mini"} = decoded_body()
    end

    test "adds store: false to POST /responses unless set explicitly" do
      client = Fixtures.test_client(@stub_name, store: false)

      params = %{"model" => "gpt-4o-mini", "input" => "Say hi"}

      assert {:ok, _response} = Client.post(client, "/responses", params)
      assert decoded_body()["store"] == false
    end

    test "an explicit store: true from the caller is not overridden" do
      client = Fixtures.test_client(@stub_name, store: false)

      params = %{
        "model" => "gpt-4o-mini",
        "messages" => [%{"role" => "user", "content" => "Hi"}],
        "store" => true
      }

      assert {:ok, _completion} = Client.post(client, "/chat/completions", params)
      assert decoded_body()["store"] == true
    end

    test "an explicit store: false from the caller is left alone" do
      client = Fixtures.test_client(@stub_name)

      params = %{
        "model" => "gpt-4o-mini",
        "messages" => [%{"role" => "user", "content" => "Hi"}],
        "store" => false
      }

      assert {:ok, _completion} = Client.post(client, "/chat/completions", params)
      assert decoded_body()["store"] == false
    end

    test "a client without the store default does not add the key" do
      client = Fixtures.test_client(@stub_name)

      params = %{
        "model" => "gpt-4o-mini",
        "messages" => [%{"role" => "user", "content" => "Hi"}]
      }

      assert {:ok, _completion} = Client.post(client, "/chat/completions", params)
      refute Map.has_key?(decoded_body(), "store")
    end

    test "the store default does not apply to other endpoints" do
      client = Fixtures.test_client(@stub_name, store: false)

      params = %{"model" => "text-embedding-3-small", "input" => "Hi"}

      assert {:ok, _} = Client.post(client, "/embeddings", params)
      refute Map.has_key?(decoded_body(), "store")
    end

    test "a store: false client sends store: false on direct Req.post too" do
      client = Fixtures.test_client(@stub_name, store: false)

      params = %{
        "model" => "gpt-4o-mini",
        "messages" => [%{"role" => "user", "content" => "Hi"}]
      }

      assert {:ok, _completion} = Req.post(client, url: "/chat/completions", json: params)
      assert decoded_body()["store"] == false
    end

    test "the step leaves requests it should not touch alone" do
      client = Fixtures.test_client(@stub_name, store: false)
      step = client.request_steps[:openai_store_default]

      # A POST to a store-default path without a JSON body passes through.
      post = %Req.Request{
        method: :post,
        url: "https://api.openai.com/v1/responses",
        options: []
      }

      assert step.(post) == post

      # Non-POST requests never get the default, whatever the URL shape.
      get = %Req.Request{method: :get, url: "https://api.openai.com/v1/models", options: []}
      assert step.(get) == get
    end
  end

  describe "POST /chat/completions (probe endpoint)" do
    test "sends the JSON body with JSON content type and returns the completion" do
      client = Fixtures.test_client(@stub_name)

      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})
        Req.Test.json(conn, Fixtures.sample_chat_completion())
      end)

      params = %{
        "model" => "gpt-4o-mini",
        "messages" => [%{"role" => "user", "content" => "Hello"}]
      }

      assert {:ok, completion} = Client.post(client, "/chat/completions", params)
      assert completion["id"] == "chatcmpl-test-123"

      conn = assert_stubbed_request("POST", "/chat/completions")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      {:ok, body, _conn} = Plug.Conn.read_body(conn)
      assert Jason.decode!(body) == params
    end

    test "maps a 400 invalid_request_error and preserves the API message" do
      client = Fixtures.test_client(@stub_name)

      Req.Test.stub(@stub_name, fn conn ->
        conn
        |> Plug.Conn.put_resp_header("x-request-id", "req_abc123")
        |> json_resp(Fixtures.sample_not_found_error(), 400)
      end)

      params = %{
        "model" => "gpt-7",
        "messages" => [%{"role" => "user", "content" => "Hello"}]
      }

      assert {:error, %Error{} = error} =
               Client.post(client, "/chat/completions", params)

      assert error.status == 400
      assert error.reason == :api_error
      assert error.message == "The model `gpt-7` does not exist"
      assert error.type == "invalid_request_error"
      assert error.code == "model_not_found"
      assert error.param == "model"
      assert error.request_id == "req_abc123"
    end
  end

  describe "error mapping" do
    defp stub_status(status, body) do
      Req.Test.stub(@stub_name, fn conn ->
        json_resp(conn, body, status)
      end)
    end

    for {status, reason} <- [
          {401, :unauthorized},
          {403, :forbidden},
          {404, :not_found},
          {429, :rate_limited},
          {500, :api_error},
          {503, :api_error}
        ] do
      test "maps #{status} to #{reason}" do
        stub_status(unquote(status), Fixtures.sample_error_response())

        assert {:error, %Error{} = error} =
                 Client.get(Fixtures.test_client(@stub_name), "/models")

        assert error.status == unquote(status)
        assert error.reason == unquote(reason)
        assert error.message == "Incorrect API key provided"
      end
    end

    test "preserves the message for error bodies that are not JSON" do
      Req.Test.stub(@stub_name, fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("text/html")
        |> Plug.Conn.send_resp(502, "<html>Bad Gateway</html>")
      end)

      assert {:error, %Error{} = error} = Client.get(Fixtures.test_client(@stub_name), "/models")
      assert error.status == 502
      assert error.reason == :api_error
      assert error.message == "<html>Bad Gateway</html>"
      assert error.type == nil
    end

    test "transport errors map to :connection_error" do
      exception = %Mint.TransportError{reason: :econnrefused}
      error = Client.handle_response({:error, exception})

      assert {:error, %Error{reason: :connection_error} = error} = error
      assert Exception.message(error) =~ "connection refused"
    end

    test "handle_response maps non-exception transport failures to inspect() text" do
      assert {:error, %Error{reason: :connection_error, message: message}} =
               Client.handle_response({:error, :closed})

      assert message == ":closed"
    end
  end

  describe "binary responses" do
    test "returns raw bytes instead of JSON-decoding them" do
      client = Fixtures.test_client(@stub_name)
      bytes = <<0, 1, 2, 255, "id3"::binary>>

      Req.Test.stub(@stub_name, fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("audio/mpeg")
        |> Plug.Conn.send_resp(200, bytes)
      end)

      assert {:ok, ^bytes} = Client.get(client, "/files/file-abc123/content")
    end

    test "decoders: false keeps even a JSON content type as raw bytes" do
      client = Fixtures.test_client(@stub_name)

      Req.Test.stub(@stub_name, fn conn ->
        json_resp(conn, %{"object" => "list"}, 200)
      end)

      assert {:ok, body} = Client.get(client, "/models", decoders: false)
      assert body == ~s({"object":"list"})
    end
  end

  describe "healthcheck/1" do
    test "returns :ok when the API answers" do
      client = Fixtures.test_client(@stub_name)

      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})
        Req.Test.json(conn, Fixtures.sample_models_response())
      end)

      assert :ok == Client.healthcheck(client)
      assert_stubbed_request("GET", "/models")
    end

    test "returns the mapped error when the API rejects" do
      client = Fixtures.test_client(@stub_name)

      Req.Test.stub(@stub_name, fn conn ->
        json_resp(conn, Fixtures.sample_error_response(), 401)
      end)

      assert {:error, %Error{reason: :unauthorized}} = Client.healthcheck(client)
    end
  end

  describe "delete/3" do
    test "sends a DELETE request and maps error responses" do
      client = Fixtures.test_client(@stub_name)

      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})
        json_resp(conn, Fixtures.sample_not_found_error(), 404)
      end)

      # Call with the default options to exercise the `opts \\ []` clause.
      assert {:error, %Error{reason: :not_found}} = Client.delete(client, "/models/gpt-7")

      conn = assert_stubbed_request("DELETE", "/models/gpt-7")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  describe "base_url/0 and timeout/0" do
    test "defaults" do
      assert Client.base_url() == "https://api.openai.com/v1"
      assert Client.timeout() == 60_000
    end

    test "configuration overrides" do
      Application.put_env(:ex_openai, :config,
        base_url: "http://localhost:4010/v1",
        timeout: 1000
      )

      try do
        assert Client.base_url() == "http://localhost:4010/v1"
        assert Client.timeout() == 1000
      after
        Application.delete_env(:ex_openai, :config)
      end
    end
  end
end

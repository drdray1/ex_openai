defmodule ExOpenAI.EmbeddingsTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.{Embeddings, Error, Fixtures}

  @stub_name :embeddings_test_stub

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

  defp decoded_body do
    assert_received {:stubbed_request, conn}
    read_json_body(conn)
  end

  defp stub_json(status, term) do
    Req.Test.stub(@stub_name, fn conn ->
      send(self(), {:stubbed_request, conn})

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.send_resp(status, Jason.encode!(term))
    end)
  end

  defp sample_params do
    %{
      "model" => "text-embedding-3-small",
      "input" => "The quick brown fox"
    }
  end

  # ---------------------------------------------------------------------------
  # create/3 — POST /embeddings
  # ---------------------------------------------------------------------------

  describe "create/3 (POST /embeddings)" do
    test "creates an embedding and returns the list response" do
      stub_json(200, Fixtures.sample_embedding())

      params = sample_params()

      assert {:ok, result} = Embeddings.create(client(), params)
      assert result["object"] == "list"
      assert [%{"embedding" => [0.0023 | _]}] = result["data"]

      conn = assert_stubbed_request("POST", "/v1/embeddings")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "passes input lists, encoding_format and dimensions through unchanged" do
      stub_json(200, Fixtures.sample_embedding_base64())

      params = %{
        "model" => "text-embedding-3-small",
        "input" => ["first", "second"],
        "encoding_format" => "base64",
        "dimensions" => 256
      }

      assert {:ok, _result} = Embeddings.create(client(), params)
      assert decoded_body() == params
    end

    test "returns a base64 embedding string unchanged" do
      stub_json(200, Fixtures.sample_embedding_base64())

      expected = Base.encode64(<<1, 2, 3, 4, 5, 6, 7, 8>>)

      params =
        sample_params()
        |> Map.put("encoding_format", "base64")

      assert {:ok, result} = Embeddings.create(client(), params)
      assert [%{"embedding" => embedding}] = result["data"]

      # The base64 string is returned exactly as the API sent it; the
      # caller decodes it.
      assert embedding == expected
      assert Base.decode64!(embedding) == <<1, 2, 3, 4, 5, 6, 7, 8>>
    end

    test "forwards query parameters, expanding list values" do
      stub_json(200, Fixtures.sample_embedding())

      params = sample_params()

      assert {:ok, _result} =
               Embeddings.create(client(), params, params: [foo: "bar", tag: ["a", "b"]])

      conn = assert_stubbed_request("POST", "/v1/embeddings")
      assert conn.query_string =~ "foo=bar"
      assert conn.query_string =~ "tag=a&tag=b"
    end

    test "maps a 400 error and preserves the API message" do
      stub_json(400, Fixtures.sample_not_found_error())

      assert {:error, %Error{} = error} =
               Embeddings.create(client(), %{
                 "model" => "gpt-7",
                 "input" => "hello"
               })

      assert error.status == 400
      assert error.reason == :api_error
      assert error.message == "The model `gpt-7` does not exist"
      assert error.code == "model_not_found"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} =
               Embeddings.create(client(), sample_params())
    end
  end

  # ---------------------------------------------------------------------------
  # Options
  # ---------------------------------------------------------------------------

  describe "options" do
    test "forwards :headers and per-request organization/project overrides" do
      stub_json(200, Fixtures.sample_embedding())

      params = sample_params()

      assert {:ok, _result} =
               Embeddings.create(client(), params,
                 headers: [{"x-custom", "yes"}],
                 organization: "org_override",
                 project: "proj_override"
               )

      conn = assert_stubbed_request("POST", "/v1/embeddings")
      assert {"x-custom", "yes"} in conn.req_headers
      assert {"openai-organization", "org_override"} in conn.req_headers
      assert {"openai-project", "proj_override"} in conn.req_headers
    end
  end
end

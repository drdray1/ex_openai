defmodule ExOpenAI.ModerationsTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.{Error, Fixtures, Moderations}

  @stub_name :moderations_test_stub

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

  # ---------------------------------------------------------------------------
  # create/3 — POST /moderations
  # ---------------------------------------------------------------------------

  describe "create/3 (POST /moderations)" do
    test "moderates a text input and returns the classification" do
      stub_json(200, Fixtures.sample_moderation())

      params = %{"input" => "Having a bad day!"}

      assert {:ok, moderation} = Moderations.create(client(), params)
      assert moderation["id"] == "modr_test_123"
      assert [result] = moderation["results"]
      assert result["flagged"] == true

      conn = assert_stubbed_request("POST", "/v1/moderations")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "passes an explicit model through unchanged" do
      stub_json(200, Fixtures.sample_moderation())

      params = %{
        "model" => "omni-moderation-latest",
        "input" => "Having a bad day!"
      }

      assert {:ok, moderation} = Moderations.create(client(), params)
      assert moderation["model"] == "omni-moderation-latest"
      assert decoded_body() == params
    end

    test "moderates image inputs (multimodal omni-moderation)" do
      stub_json(200, Fixtures.sample_image_moderation())

      params = %{
        "model" => "omni-moderation-latest",
        "input" => [
          %{"type" => "text", "text" => "What kind of animal is this?"},
          %{
            "type" => "image_url",
            "image_url" => %{"url" => "https://example.com/cat.png"}
          }
        ]
      }

      assert {:ok, moderation} = Moderations.create(client(), params)
      assert [result] = moderation["results"]
      assert result["flagged"] == false

      # The mixed text/image input list is passed through byte-for-byte.
      assert decoded_body() == params
    end

    test "forwards query parameters, expanding list values" do
      stub_json(200, Fixtures.sample_moderation())

      params = %{"input" => "Having a bad day!"}

      assert {:ok, _moderation} =
               Moderations.create(client(), params, params: [foo: "bar", tag: ["a", "b"]])

      conn = assert_stubbed_request("POST", "/v1/moderations")
      assert conn.query_string =~ "foo=bar"
      assert conn.query_string =~ "tag=a&tag=b"
    end

    test "maps a 400 error and preserves the API message" do
      stub_json(400, Fixtures.sample_not_found_error())

      assert {:error, %Error{} = error} =
               Moderations.create(client(), %{
                 "model" => "gpt-7",
                 "input" => "hello"
               })

      assert error.status == 400
      assert error.reason == :api_error
      assert error.message == "The model `gpt-7` does not exist"
      assert error.code == "model_not_found"
    end

    test "maps a 429 error to :rate_limited" do
      stub_json(429, Fixtures.sample_rate_limit_error())

      assert {:error, %Error{status: 429, reason: :rate_limited}} =
               Moderations.create(client(), %{"input" => "hi"})
    end
  end

  # ---------------------------------------------------------------------------
  # Options
  # ---------------------------------------------------------------------------

  describe "options" do
    test "forwards :headers and per-request organization/project overrides" do
      stub_json(200, Fixtures.sample_moderation())

      params = %{"input" => "Having a bad day!"}

      assert {:ok, _moderation} =
               Moderations.create(client(), params,
                 headers: [{"x-custom", "yes"}],
                 organization: "org_override",
                 project: "proj_override"
               )

      conn = assert_stubbed_request("POST", "/v1/moderations")
      assert {"x-custom", "yes"} in conn.req_headers
      assert {"openai-organization", "org_override"} in conn.req_headers
      assert {"openai-project", "proj_override"} in conn.req_headers
    end
  end
end

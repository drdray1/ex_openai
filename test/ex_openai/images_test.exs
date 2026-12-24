defmodule ExOpenAI.ImagesTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.{Error, Fixtures, Images}

  @stub_name :images_test_stub

  doctest Images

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

  # A real, short-lived PNG file on disk for the path-based upload sources.
  defp with_temp_image_file(fun) do
    path =
      Path.join(
        System.tmp_dir!(),
        "ex_openai_images_test_#{System.unique_integer([:positive])}.png"
      )

    File.write!(path, Fixtures.sample_image_bytes())

    try do
      fun.(path)
    after
      File.rm(path)
    end
  end

  # A valid transparent-PNG mask body for the mask uploads.
  defp mask_bytes, do: <<0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00>>

  defp generation_params(overrides \\ %{}) do
    Map.merge(
      %{
        "model" => "gpt-image-2.6-flare",
        "prompt" => "A cute baby sea otter",
        "n" => 1,
        "size" => "1024x1024"
      },
      overrides
    )
  end

  # ---------------------------------------------------------------------------
  # create_image/3 — POST /images/generations
  # ---------------------------------------------------------------------------

  describe "create_image/3 (POST /images/generations)" do
    test "sends a JSON body and returns the generated images" do
      stub_json(200, Fixtures.sample_images_response())

      params = generation_params()

      assert {:ok, result} = Images.create_image(client(), params)
      assert result == Fixtures.sample_images_response()
      assert [%{"b64_json" => b64}] = result["data"]
      assert b64 == Fixtures.sample_image_b64()

      conn = assert_stubbed_request("POST", "/v1/images/generations")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "passes quality and partial_images through unchanged" do
      stub_json(200, Fixtures.sample_images_response())

      params = generation_params(%{"quality" => "high", "partial_images" => 2})

      assert {:ok, _result} = Images.create_image(client(), params)

      body = read_json_body(assert_stubbed_request("POST", "/v1/images/generations"))
      assert body["quality"] == "high"
      assert body["partial_images"] == 2
    end

    test "returns parsed SSE events when the response is text/event-stream" do
      stub_sse(
        Fixtures.sample_image_sse_wire([
          Fixtures.sample_image_gen_partial_event(0),
          Fixtures.sample_image_gen_completed_event()
        ])
      )

      params = generation_params(%{"stream" => true})

      assert {:ok, events} = Images.create_image(client(), params)

      assert [partial, completed] = events
      assert partial["type"] == "image_generation.partial_image"
      assert partial["b64_json"] == Fixtures.sample_image_b64()
      assert partial["partial_image_index"] == 0
      assert completed["type"] == "image_generation.completed"
      assert completed["b64_json"] == Fixtures.sample_image_b64()
      assert completed["usage"] == Fixtures.sample_image_usage()

      conn = assert_stubbed_request("POST", "/v1/images/generations")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_json_body(conn)["stream"] == true
    end

    test "maps error responses to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_image_file_error())

      assert {:error, %Error{reason: :api_error} = error} =
               Images.create_image(client(), generation_params())

      assert error.status == 400
      assert error.message == "The image could not be decoded"

      conn = assert_stubbed_request("POST", "/v1/images/generations")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 403 to ExOpenAI.Error" do
      stub_json(403, %{
        "error" => %{
          "message" => "The project does not have access to the requested model",
          "type" => "invalid_request_error",
          "code" => "model_access_denied"
        }
      })

      assert {:error, %Error{status: 403, reason: :forbidden}} =
               Images.create_image(client(), generation_params())

      _conn = assert_stubbed_request("POST", "/v1/images/generations")
    end

    test "propagates transport errors as {:error, %ExOpenAI.Error{reason: :connection_error}}" do
      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})
        Req.Test.transport_error(conn, :timeout)
      end)

      assert {:error, %Error{reason: :connection_error} = error} =
               Images.create_image(client(), generation_params())

      assert Exception.message(error) =~ "timeout"
    end

    test "maps non-exception transport failures to inspect() text" do
      # The Req adapter only carries exception terms, so the non-exception
      # branch is covered through the public handler, like client_test.exs
      # does for ExOpenAI.Client.handle_response/1.
      assert {:error, %Error{reason: :connection_error, message: message}} =
               Images.handle_image_response({:error, :closed})

      assert message == ":closed"
    end
  end

  # ---------------------------------------------------------------------------
  # stream_image/4 — POST /images/generations with "stream" => true
  # ---------------------------------------------------------------------------

  describe "stream_image/4 (POST /images/generations, SSE)" do
    setup do
      [parent: self()]
    end

    test "forces stream: true and delivers each partial-image event to the callback", %{
      parent: parent
    } do
      stub_sse(
        Fixtures.sample_image_sse_wire([
          Fixtures.sample_image_gen_partial_event(0),
          Fixtures.sample_image_gen_partial_event(1),
          Fixtures.sample_image_gen_completed_event()
        ])
      )

      params = generation_params(%{"partial_images" => 2})

      assert :ok =
               Images.stream_image(client(), params, fn event ->
                 send(parent, {:chunk, event})
               end)

      assert_receive {:chunk,
                      %{"type" => "image_generation.partial_image", "partial_image_index" => 0}}

      assert_receive {:chunk,
                      %{"type" => "image_generation.partial_image", "partial_image_index" => 1}}

      assert_receive {:chunk, %{"type" => "image_generation.completed"}}
      refute_receive {:chunk, _}

      conn = assert_stubbed_request("POST", "/v1/images/generations")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_json_body(conn)["stream"] == true
    end

    test "overrides a caller-supplied stream value with true", %{parent: parent} do
      stub_sse(Fixtures.sample_image_sse_wire([Fixtures.sample_image_gen_completed_event()]))

      params = generation_params(%{"stream" => false})

      assert :ok =
               Images.stream_image(client(), params, fn event -> send(parent, {:chunk, event}) end)

      assert_receive {:chunk, %{"type" => "image_generation.completed"}}

      assert read_json_body(assert_stubbed_request("POST", "/v1/images/generations"))["stream"] ==
               true
    end

    test "maps non-2xx responses to ExOpenAI.Error" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{reason: :unauthorized} = error} =
               Images.stream_image(client(), generation_params(), fn _event -> :ok end)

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
               Images.stream_image(client(), generation_params(), fn _event -> :ok end)
    end
  end

  # ---------------------------------------------------------------------------
  # create_image_edit/4 — POST /images/edits
  # ---------------------------------------------------------------------------

  describe "create_image_edit/4 (POST /images/edits)" do
    setup do
      [parent: self()]
    end

    test "sends a single {filename, contents} source as an image[] part" do
      stub_json(200, Fixtures.sample_images_response())

      params = %{
        "model" => "gpt-image-2.6-flare",
        "prompt" => "Add a watercolor effect"
      }

      assert {:ok, result} =
               Images.create_image_edit(
                 client(),
                 {"photo.png", Fixtures.sample_image_bytes()},
                 params
               )

      assert result == Fixtures.sample_images_response()

      conn = assert_stubbed_request("POST", "/v1/images/edits")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert {"content-type", content_type} = List.keyfind(conn.req_headers, "content-type", 0)

      assert String.starts_with?(content_type, "multipart/form-data; boundary=")

      body = read_body(conn)
      assert body =~ ~s(name="image[]"; filename="photo.png")
      assert body =~ "content-type: image/png"
      assert body =~ ~s(name="prompt")
      assert body =~ "Add a watercolor effect"
    end

    test "sends multiple input images as repeated image[] parts" do
      stub_json(200, Fixtures.sample_images_response())

      params = %{
        "model" => "gpt-image-2.6-flare",
        "prompt" => "Create a gift basket with these items"
      }

      with_temp_image_file(fn path ->
        assert {:ok, _result} =
                 Images.create_image_edit(
                   client(),
                   [path, {"hat.png", Fixtures.sample_image_bytes()}],
                   params
                 )
      end)

      conn = assert_stubbed_request("POST", "/v1/images/edits")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      body = read_body(conn)

      assert length(Regex.scan(~r/name="image\[\]"/, body)) == 2
      assert body =~ ~s(filename="hat.png")
      assert body =~ "content-type: image/png"
      assert body =~ ~s(name="prompt")
    end

    test "accepts a local file path and reads it with its basename" do
      stub_json(200, Fixtures.sample_images_response())

      params = %{"model" => "gpt-image-2.6-flare", "prompt" => "Replace the background"}

      with_temp_image_file(fn path ->
        assert {:ok, _result} = Images.create_image_edit(client(), {:file, path}, params)
      end)

      conn = assert_stubbed_request("POST", "/v1/images/edits")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      body = read_body(conn)
      assert body =~ ~s(name="image[]"; filename=")
      assert body =~ ".png\""
      assert body =~ "content-type: image/png"
    end

    test "uploads a mask as a single mask part alongside the image[]" do
      stub_json(200, Fixtures.sample_images_response())

      params = %{
        "model" => "gpt-image-2.6-flare",
        "prompt" => "Replace the sky"
      }

      with_temp_image_file(fn path ->
        assert {:ok, _result} =
                 Images.create_image_edit(
                   client(),
                   path,
                   params,
                   mask: {:content, mask_bytes(), "mask.png"}
                 )
      end)

      conn = assert_stubbed_request("POST", "/v1/images/edits")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      body = read_body(conn)

      assert body =~ ~s(name="mask"; filename="mask.png")
      assert body =~ ~s(name="image[]"; filename=")
      assert length(Regex.scan(~r/name="image\[\]"/, body)) == 1
    end

    test "drops nil fields and sends list fields as repeated key[] parts" do
      stub_json(200, Fixtures.sample_images_response())

      params = %{
        "model" => "gpt-image-2.6-flare",
        "prompt" => "Edit this",
        "output_format" => nil,
        "n" => [1, 2]
      }

      assert {:ok, _result} =
               Images.create_image_edit(
                 client(),
                 {"photo.png", Fixtures.sample_image_bytes()},
                 params
               )

      body = read_body(assert_stubbed_request("POST", "/v1/images/edits"))

      assert body =~ ~s(name="model")
      refute body =~ ~s(name="output_format")
      assert length(Regex.scan(~r/name="n\[\]"/, body)) == 2
    end

    test "sends reference maps as a JSON body with an images field" do
      stub_json(200, Fixtures.sample_images_response())

      params = %{"model" => "gpt-image-2.6-flare", "prompt" => "Replace the background"}

      assert {:ok, _result} =
               Images.create_image_edit(
                 client(),
                 [%{"file_id" => "file_abc123"}],
                 params
               )

      conn = assert_stubbed_request("POST", "/v1/images/edits")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      body = read_json_body(conn)
      assert body["images"] == [%{"file_id" => "file_abc123"}]
      assert body["prompt"] == "Replace the background"
    end

    test "sends a single reference map as a one-element images field" do
      stub_json(200, Fixtures.sample_images_response())

      params = %{"model" => "gpt-image-2.6-flare", "prompt" => "Warm it up"}

      assert {:ok, _result} =
               Images.create_image_edit(
                 client(),
                 %{"image_url" => "https://example.com/source.png"},
                 params
               )

      body = read_json_body(assert_stubbed_request("POST", "/v1/images/edits"))
      assert body["images"] == [%{"image_url" => "https://example.com/source.png"}]
    end

    test "sends a previous_request_id continuation as a JSON body" do
      stub_json(200, Fixtures.sample_images_response())

      params = %{"previous_request_id" => "req_example", "prompt" => "Add a soft shadow."}

      assert {:ok, _result} = Images.create_image_edit(client(), nil, params)

      conn = assert_stubbed_request("POST", "/v1/images/edits")
      assert {"content-type", "application/json"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps an invalid image to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_image_file_error())

      assert {:error, %Error{reason: :api_error} = error} =
               Images.create_image_edit(
                 client(),
                 {"broken.png", <<0, 1, 2>>},
                 %{"model" => "gpt-image-2.6-flare", "prompt" => "Fix me"}
               )

      assert error.status == 400
      assert error.message == "The image could not be decoded"

      _conn = assert_stubbed_request("POST", "/v1/images/edits")
    end

    test "raises File.Error for a missing local file" do
      missing = Path.join(System.tmp_dir!(), "ex_openai_images_missing_test.png")

      assert_raise File.Error, ~r/no.such.file/, fn ->
        Images.create_image_edit(client(), {:file, missing}, %{
          "model" => "gpt-image-2.6-flare",
          "prompt" => "Edit"
        })
      end
    end

    test "streams partial-image edit events to the callback with :callback", %{
      parent: parent
    } do
      stub_sse(
        Fixtures.sample_image_sse_wire([
          Fixtures.sample_image_edit_partial_event(0),
          Fixtures.sample_image_edit_partial_event(1),
          Fixtures.sample_image_edit_completed_event()
        ])
      )

      params = %{
        "model" => "gpt-image-2.6-flare",
        "prompt" => "Create a gift basket",
        "partial_images" => 2
      }

      assert :ok =
               Images.create_image_edit(
                 client(),
                 {"photo.png", Fixtures.sample_image_bytes()},
                 params,
                 callback: fn event -> send(parent, {:chunk, event}) end
               )

      assert_receive {:chunk,
                      %{
                        "type" => "image_edit.partial_image",
                        "b64_json" => b64,
                        "partial_image_index" => 0
                      }}

      assert b64 == Fixtures.sample_image_b64()

      assert_receive {:chunk, %{"type" => "image_edit.partial_image", "partial_image_index" => 1}}
      assert_receive {:chunk, %{"type" => "image_edit.completed"}}
      refute_receive {:chunk, _}

      conn = assert_stubbed_request("POST", "/v1/images/edits")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert {"content-type", content_type} = List.keyfind(conn.req_headers, "content-type", 0)

      assert String.starts_with?(content_type, "multipart/form-data; boundary=")

      body = read_body(conn)
      assert body =~ ~s(name="stream")
      assert body =~ "true"
      assert body =~ ~s(name="image[]")
    end

    test "streams JSON-reference edit events with :callback", %{parent: parent} do
      stub_sse(
        Fixtures.sample_image_sse_wire([
          Fixtures.sample_image_edit_completed_event()
        ])
      )

      params = %{"model" => "gpt-image-2.6-flare", "prompt" => "Edit it"}

      assert :ok =
               Images.create_image_edit(
                 client(),
                 [%{"file_id" => "file_abc123"}],
                 params,
                 callback: fn event -> send(parent, {:chunk, event}) end
               )

      assert_receive {:chunk, %{"type" => "image_edit.completed"}}

      conn = assert_stubbed_request("POST", "/v1/images/edits")
      body = read_json_body(conn)
      assert body["stream"] == true
      assert body["images"] == [%{"file_id" => "file_abc123"}]
    end

    test "maps an HTTP error before the stream starts with :callback" do
      stub_json(429, Fixtures.sample_rate_limit_error())

      params = %{"model" => "gpt-image-2.6-flare", "prompt" => "Edit it"}

      assert {:error, %Error{status: 429, reason: :rate_limited}} =
               Images.create_image_edit(
                 client(),
                 {"photo.png", Fixtures.sample_image_bytes()},
                 params,
                 callback: fn _event -> :ok end
               )

      conn = assert_stubbed_request("POST", "/v1/images/edits")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # Extraction helpers
  # ---------------------------------------------------------------------------

  describe "extract_images/1, extract_image_urls/1, extract_image_b64/1" do
    test "extracts image assets and their payloads" do
      response = Fixtures.sample_images_response()

      assert [%{"b64_json" => _asset}] = Images.extract_images(response)
      assert Images.extract_images(%{}) == []
      assert Images.extract_images(nil) == []
      assert Images.extract_image_b64(response) == [Fixtures.sample_image_b64()]
      assert Images.extract_image_b64(%{}) == []
    end

    test "extracts image URLs and skips assets without them" do
      assert Images.extract_image_urls(Fixtures.sample_image_url_response()) ==
               ["https://example.com/img.png"]

      assert Images.extract_image_urls(Fixtures.sample_images_response()) == []
    end
  end

  # ---------------------------------------------------------------------------
  # Per-request options
  # ---------------------------------------------------------------------------

  describe "per-request options" do
    test "forwards :headers plus organization and project overrides" do
      stub_json(200, Fixtures.sample_images_response())

      opts = [
        headers: [{"x-trace", "1"}],
        organization: "org_per_request",
        project: "proj_per_request"
      ]

      assert {:ok, _result} = Images.create_image(client(), generation_params(), opts)

      conn = assert_stubbed_request("POST", "/v1/images/generations")

      assert {"x-trace", "1"} in conn.req_headers
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
    end

    test "client-level organization and project headers are set per client" do
      stub_json(200, Fixtures.sample_images_response())

      client = client(organization: "org_client", project: "proj_client")

      assert {:ok, _result} = Images.create_image(client, generation_params())

      conn = assert_stubbed_request("POST", "/v1/images/generations")

      assert {"openai-organization", "org_client"} in conn.req_headers
      assert {"openai-project", "proj_client"} in conn.req_headers
    end
  end
end

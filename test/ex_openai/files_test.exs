defmodule ExOpenAI.FilesTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.{Error, Files, Fixtures}

  @stub_name :files_test_stub

  doctest Files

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

  # Responds with a raw body of the given content type (file content —
  # JSONL, binaries...), bypassing JSON decoding.
  defp stub_raw(status, content_type, body) do
    Req.Test.stub(@stub_name, fn conn ->
      send(self(), {:stubbed_request, conn})

      conn
      |> Plug.Conn.put_resp_content_type(content_type)
      |> Plug.Conn.send_resp(status, body)
    end)
  end

  defp stub_json_response(conn, {status, term}) do
    conn
    |> Plug.Conn.put_resp_content_type("application/json")
    |> Plug.Conn.send_resp(status, Jason.encode!(term))
  end

  # Dispatches the chunked-upload flow: POST /uploads creates the upload,
  # each /parts call returns the next part receipt (part_1, part_2, ...),
  # and /complete returns the completed file object. `create_response` and
  # `complete_response` take {status, term} tuples; `part_failure_after`
  # fails the part call after that many successful parts.
  defp stub_chunked_flow(opts \\ []) do
    create_response = Keyword.get(opts, :create_response, {200, Fixtures.sample_upload()})
    part_failure_after = Keyword.get(opts, :part_failure_after)
    complete_response = Keyword.get(opts, :complete_response, {200, Fixtures.sample_file()})

    Req.Test.stub(@stub_name, fn conn ->
      send(self(), {:stubbed_request, conn})

      cond do
        conn.request_path == "/v1/uploads" ->
          stub_json_response(conn, create_response)

        String.ends_with?(conn.request_path, "/parts") ->
          count = Process.get(:stub_part_count, 0) + 1
          Process.put(:stub_part_count, count)

          if part_failure_after && count > part_failure_after do
            stub_json_response(conn, {400, Fixtures.sample_upload_part_error()})
          else
            stub_json_response(conn, {200, Fixtures.sample_upload_part("part_#{count}")})
          end

        String.ends_with?(conn.request_path, "/complete") ->
          stub_json_response(conn, complete_response)
      end
    end)
  end

  # A real, short-lived file on disk for the path-based upload sources.
  defp with_temp_file(fun) do
    path =
      Path.join(
        System.tmp_dir!(),
        "ex_openai_files_test_#{System.unique_integer([:positive])}.jsonl"
      )

    File.write!(path, Fixtures.sample_file_content())

    try do
      fun.(path)
    after
      File.rm(path)
    end
  end

  # ---------------------------------------------------------------------------
  # list/2 — GET /files
  # ---------------------------------------------------------------------------

  describe "list/2 (GET /files)" do
    test "lists files" do
      stub_json(200, Fixtures.sample_files_list())

      assert {:ok, result} = Files.list(client())
      assert result["object"] == "list"
      assert [%{"id" => "file_test_123"}, %{"id" => "file_test_456"}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/files")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "forwards scalar and list query params" do
      stub_json(200, Fixtures.sample_files_list())

      assert {:ok, _result} =
               Files.list(client(),
                 params: [purpose: "fine-tune", limit: 2, after: ["file_a", "file_b"]]
               )

      conn = assert_stubbed_request("GET", "/v1/files")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert conn.query_string =~ "purpose=fine-tune"
      assert conn.query_string =~ "limit=2"
      assert conn.query_string =~ "after=file_a"
      assert conn.query_string =~ "after=file_b"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} = Files.list(client())

      conn = assert_stubbed_request("GET", "/v1/files")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # upload/4 — POST /files
  # ---------------------------------------------------------------------------

  describe "upload/4 (POST /files)" do
    test "uploads in-memory bytes with fields and returns the file object" do
      stub_json(200, Fixtures.sample_file())

      source = {:content, Fixtures.sample_file_content(), "training_examples.jsonl"}
      params = %{"purpose" => "fine-tune"}

      assert {:ok, file} = Files.upload(client(), source, params)
      assert file == Fixtures.sample_file()

      conn = assert_stubbed_request("POST", "/v1/files")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert {"content-type", content_type} = List.keyfind(conn.req_headers, "content-type", 0)

      assert String.starts_with?(content_type, "multipart/form-data; boundary=")

      body = read_body(conn)
      assert body =~ ~s(name="file"; filename="training_examples.jsonl")
      assert body =~ ~s(name="purpose")
      assert body =~ "fine-tune"
    end

    test "reads a local file path and a {:file, path} source" do
      with_temp_file(fn path ->
        stub_json(200, Fixtures.sample_file())

        assert {:ok, _file} = Files.upload(client(), path, %{"purpose" => "fine-tune"})

        conn = assert_stubbed_request("POST", "/v1/files")
        assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

        body = read_body(conn)
        assert body =~ ~s(name="file"; filename=")
        assert body =~ ".jsonl"
        assert body =~ ~s(name="purpose")

        stub_json(200, Fixtures.sample_file())

        assert {:ok, _file} = Files.upload(client(), {:file, path}, %{"purpose" => "fine-tune"})

        conn = assert_stubbed_request("POST", "/v1/files")
        body = read_body(conn)
        assert body =~ ~s(name="file"; filename=")
        assert body =~ ~s(name="purpose")
      end)
    end

    test "accepts a {filename, contents} source" do
      stub_json(200, Fixtures.sample_file())

      assert {:ok, _file} =
               Files.upload(
                 client(),
                 {"handpicked.jsonl", Fixtures.sample_file_content()},
                 %{"purpose" => "fine-tune"}
               )

      conn = assert_stubbed_request("POST", "/v1/files")
      body = read_body(conn)
      assert body =~ ~s(name="file"; filename="handpicked.jsonl")
    end

    test "JSON-encodes map fields and drops nil fields" do
      stub_json(200, Fixtures.sample_file())

      params = %{
        "purpose" => "fine-tune",
        "expires_after" => %{"minutes" => 60},
        "unused" => nil
      }

      source = {:content, Fixtures.sample_file_content(), "examples.jsonl"}

      assert {:ok, _file} = Files.upload(client(), source, params)

      body = read_body(assert_stubbed_request("POST", "/v1/files"))

      assert body =~ ~s({"minutes":60})
      assert body =~ ~s(name="expires_after")
      assert body =~ ~s(name="purpose")
      refute body =~ ~s(name="unused")
    end

    test "maps a 400 for an unknown purpose to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      source = {:content, Fixtures.sample_file_content(), "examples.jsonl"}

      assert {:error, %Error{reason: :api_error} = error} =
               Files.upload(client(), source, %{"purpose" => "not-a-purpose"})

      assert error.status == 400
      assert error.message == "Incorrect API key provided"

      _conn = assert_stubbed_request("POST", "/v1/files")
    end

    test "raises File.Error for a missing local file" do
      missing = Path.join(System.tmp_dir!(), "ex_openai_files_missing_test.jsonl")

      assert_raise File.Error, ~r/no.such.file/, fn ->
        Files.upload(client(), {:file, missing}, %{"purpose" => "fine-tune"})
      end
    end
  end

  # ---------------------------------------------------------------------------
  # get/3 — GET /files/{file_id}
  # ---------------------------------------------------------------------------

  describe "get/3 (GET /files/{file_id})" do
    test "retrieves a file" do
      stub_json(200, Fixtures.sample_file())

      assert {:ok, file} = Files.get(client(), "file_test_123")
      assert file["id"] == "file_test_123"
      assert file["filename"] == "training_examples.jsonl"

      conn = assert_stubbed_request("GET", "/v1/files/file_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to ExOpenAI.Error" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found} = error} = Files.get(client(), "file_missing")

      assert error.status == 404

      _conn = assert_stubbed_request("GET", "/v1/files/file_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # content/3 — GET /files/{file_id}/content
  # ---------------------------------------------------------------------------

  describe "content/3 (GET /files/{file_id}/content)" do
    test "downloads JSONL file content as raw bytes" do
      stub_raw(200, "application/jsonl", Fixtures.sample_file_content())

      assert {:ok, bytes} = Files.content(client(), "file_test_123")
      assert bytes == Fixtures.sample_file_content()
      assert is_binary(bytes)

      conn = assert_stubbed_request("GET", "/v1/files/file_test_123/content")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "downloads binary content as raw bytes" do
      png = <<137, 80, 78, 71, 13, 10, 26, 10, 0, 1, 2, 3>>

      stub_raw(200, "image/png", png)

      assert {:ok, bytes} = Files.content(client(), "file_test_123")
      assert bytes == png

      _conn = assert_stubbed_request("GET", "/v1/files/file_test_123/content")
    end

    test "maps a 404 to ExOpenAI.Error" do
      stub_raw(404, "application/json", Jason.encode!(Fixtures.sample_not_found_error()))

      assert {:error, %Error{reason: :not_found}} = Files.content(client(), "file_missing")

      _conn = assert_stubbed_request("GET", "/v1/files/file_missing/content")
    end
  end

  # ---------------------------------------------------------------------------
  # delete/3 — DELETE /files/{file_id}
  # ---------------------------------------------------------------------------

  describe "delete/3 (DELETE /files/{file_id})" do
    test "deletes a file" do
      stub_json(200, Fixtures.sample_deleted_file())

      assert {:ok, deleted} = Files.delete(client(), "file_test_123")
      assert deleted["object"] == "file"
      assert deleted["deleted"] == true

      conn = assert_stubbed_request("DELETE", "/v1/files/file_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} = Files.delete(client(), "file_0")

      conn = assert_stubbed_request("DELETE", "/v1/files/file_0")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # upload_large/4 — the ExOpenAI.Uploads flow
  # ---------------------------------------------------------------------------

  describe "upload_large/4 (uploads flow)" do
    test "creates an upload, uploads each part in order, and completes it" do
      stub_chunked_flow()

      contents = <<1, 2, 3, 4, 5>>
      expected_parts = [<<1, 2>>, <<3, 4>>, <<5>>]

      assert {:ok, file} =
               Files.upload_large(
                 client(),
                 {"big.jsonl", contents},
                 %{
                   "purpose" => "fine-tune"
                 },
                 chunk_size: 2
               )

      assert file == Fixtures.sample_file()

      create_conn = assert_stubbed_request("POST", "/v1/uploads")
      assert {"authorization", "Bearer sk-test-123"} in create_conn.req_headers
      assert {"content-type", "application/json"} in create_conn.req_headers

      assert read_json_body(create_conn) == %{
               "filename" => "big.jsonl",
               "purpose" => "fine-tune"
             }

      # 5 bytes at 2 bytes per part: three parts, the last one partial.
      for part_bytes <- expected_parts do
        part_conn = assert_stubbed_request("POST", "/v1/uploads/upload_test_123/parts")

        assert {"authorization", "Bearer sk-test-123"} in part_conn.req_headers

        assert {"content-type", content_type} =
                 List.keyfind(part_conn.req_headers, "content-type", 0)

        assert String.starts_with?(content_type, "multipart/form-data; boundary=")

        body = read_body(part_conn)
        assert body =~ ~s(name="data"; filename="part.bin")
        assert :binary.match(body, part_bytes) != :nomatch
      end

      complete_conn = assert_stubbed_request("POST", "/v1/uploads/upload_test_123/complete")
      assert {"authorization", "Bearer sk-test-123"} in complete_conn.req_headers

      assert read_json_body(complete_conn) == %{
               "part_ids" => ["part_1", "part_2", "part_3"]
             }
    end

    test "sends whole parts only when the content divides evenly" do
      stub_chunked_flow()

      assert {:ok, _file} =
               Files.upload_large(client(), {"exact.jsonl", <<1, 2, 3, 4>>}, %{}, chunk_size: 2)

      assert_stubbed_request("POST", "/v1/uploads")

      for _ <- 1..2 do
        assert_stubbed_request("POST", "/v1/uploads/upload_test_123/parts")
      end

      complete_conn = assert_stubbed_request("POST", "/v1/uploads/upload_test_123/complete")

      assert read_json_body(complete_conn) == %{
               "part_ids" => ["part_1", "part_2"]
             }
    end

    test "propagates a create failure without uploading parts" do
      stub_chunked_flow(create_response: {400, Fixtures.sample_error_response()})

      assert {:error, %Error{status: 400}} =
               Files.upload_large(client(), {"big.jsonl", <<1, 2, 3>>}, %{
                 "purpose" => "fine-tune"
               })

      conn = assert_stubbed_request("POST", "/v1/uploads")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      refute_received {:stubbed_request, _}
    end

    test "propagates a part failure and never completes the upload" do
      stub_chunked_flow(part_failure_after: 1)

      assert {:error, %Error{status: 400} = error} =
               Files.upload_large(
                 client(),
                 {"big.jsonl", <<1, 2, 3, 4, 5>>},
                 %{"purpose" => "fine-tune"},
                 chunk_size: 2
               )

      assert error.status == 400

      assert error.message ==
               "Cannot add a part to upload upload_test_123: it is already completed"

      assert_stubbed_request("POST", "/v1/uploads")
      assert_stubbed_request("POST", "/v1/uploads/upload_test_123/parts")
      assert_stubbed_request("POST", "/v1/uploads/upload_test_123/parts")
      refute_received {:stubbed_request, _}
    end

    test "propagates a complete failure" do
      stub_chunked_flow(complete_response: {400, Fixtures.sample_upload_complete_error()})

      assert {:error, %Error{status: 400} = error} =
               Files.upload_large(
                 client(),
                 {"big.jsonl", <<1, 2, 3, 4>>},
                 %{"purpose" => "fine-tune"},
                 chunk_size: 2
               )

      assert error.message == "Cannot complete upload upload_test_123: it is already cancelled"

      assert_stubbed_request("POST", "/v1/uploads")
      assert_stubbed_request("POST", "/v1/uploads/upload_test_123/parts")
      assert_stubbed_request("POST", "/v1/uploads/upload_test_123/parts")
      assert_stubbed_request("POST", "/v1/uploads/upload_test_123/complete")
      refute_received {:stubbed_request, _}
    end

    test "raises when the create response carries no id" do
      stub_chunked_flow(create_response: {200, Fixtures.sample_id_less_response()})

      assert_raise ArgumentError, ~r|expected an upload object with an "id"|, fn ->
        Files.upload_large(client(), {"big.jsonl", <<1, 2, 3>>}, %{"purpose" => "fine-tune"})
      end
    end

    test "raises when a part receipt carries no id" do
      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})

        if conn.request_path == "/v1/uploads" do
          stub_json_response(conn, {200, Fixtures.sample_upload()})
        else
          stub_json_response(conn, {200, Fixtures.sample_id_less_response()})
        end
      end)

      assert_raise ArgumentError, ~r|expected a response with an "id"|, fn ->
        Files.upload_large(client(), {"big.jsonl", <<1, 2, 3>>}, %{"purpose" => "fine-tune"})
      end
    end

    test "a caller-supplied filename in params wins over the source filename" do
      stub_chunked_flow()

      assert {:ok, _file} =
               Files.upload_large(
                 client(),
                 {"source.jsonl", <<1, 2, 3>>},
                 %{"filename" => "override.jsonl", "purpose" => "fine-tune"}
               )

      create_conn = assert_stubbed_request("POST", "/v1/uploads")

      assert read_json_body(create_conn) == %{
               "filename" => "override.jsonl",
               "purpose" => "fine-tune"
             }
    end
  end

  # ---------------------------------------------------------------------------
  # Per-request options
  # ---------------------------------------------------------------------------

  describe "per-request options" do
    test "forwards :headers plus organization and project overrides" do
      stub_json(200, Fixtures.sample_files_list())

      opts = [
        headers: [{"x-trace", "1"}],
        organization: "org_per_request",
        project: "proj_per_request"
      ]

      assert {:ok, _files} = Files.list(client(), opts)

      conn = assert_stubbed_request("GET", "/v1/files")

      assert {"x-trace", "1"} in conn.req_headers
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
    end

    test "client-level organization and project headers are set per client" do
      stub_json(200, Fixtures.sample_files_list())

      client = client(organization: "org_client", project: "proj_client")

      assert {:ok, _files} = Files.list(client)

      conn = assert_stubbed_request("GET", "/v1/files")

      assert {"openai-organization", "org_client"} in conn.req_headers
      assert {"openai-project", "proj_client"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # Extraction helpers
  # ---------------------------------------------------------------------------

  describe "extract_file_id/1 and extract_files/1" do
    test "extract_file_id reads file_id-shaped responses too" do
      assert Files.extract_file_id(%{"file_id" => "file-xyz"}) == "file-xyz"
      assert Files.extract_file_id(%{"id" => 42}) == nil
      assert Files.extract_file_id(%{}) == nil
    end

    test "extract_files reads files-keyed responses" do
      assert Files.extract_files(%{"files" => [%{"id" => "file-1"}]}) == [%{"id" => "file-1"}]
      assert Files.extract_files(%{}) == []
    end
  end
end

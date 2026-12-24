defmodule ExOpenAI.UploadsTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.{Error, Fixtures, Uploads}

  @stub_name :uploads_test_stub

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

  defp upload_params do
    %{
      "filename" => "big.jsonl",
      "purpose" => "fine-tune"
    }
  end

  # ---------------------------------------------------------------------------
  # create/3 — POST /uploads
  # ---------------------------------------------------------------------------

  describe "create/3 (POST /uploads)" do
    test "creates an upload and returns the upload object" do
      stub_json(200, Fixtures.sample_upload())

      assert {:ok, upload} = Uploads.create(client(), upload_params())
      assert upload["id"] == "upload_test_123"
      assert upload["object"] == "upload"

      conn = assert_stubbed_request("POST", "/v1/uploads")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers
      assert read_json_body(conn) == upload_params()
    end

    test "maps a 400 to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{reason: :api_error} = error} =
               Uploads.create(client(), upload_params())

      assert error.status == 400
      assert error.message == "Incorrect API key provided"

      _conn = assert_stubbed_request("POST", "/v1/uploads")
    end

    test "propagates transport errors as {:error, %ExOpenAI.Error{reason: :connection_error}}" do
      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})
        Req.Test.transport_error(conn, :timeout)
      end)

      assert {:error, %Error{reason: :connection_error} = error} =
               Uploads.create(client(), upload_params())

      assert Exception.message(error) =~ "timeout"
    end
  end

  # ---------------------------------------------------------------------------
  # add_part/4 — POST /uploads/{upload_id}/parts
  # ---------------------------------------------------------------------------

  describe "add_part/4 (POST /uploads/{upload_id}/parts)" do
    test "uploads the part bytes as the data file part" do
      stub_json(200, Fixtures.sample_upload_part("part_test_123"))

      data = <<104, 101, 108, 108, 111>>

      assert {:ok, part} = Uploads.add_part(client(), "upload_test_123", data)
      assert part["id"] == "part_test_123"

      conn = assert_stubbed_request("POST", "/v1/uploads/upload_test_123/parts")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert {"content-type", content_type} = List.keyfind(conn.req_headers, "content-type", 0)

      assert String.starts_with?(content_type, "multipart/form-data; boundary=")

      body = read_body(conn)
      assert body =~ ~s(name="data"; filename="part.bin")
      assert body =~ "content-type: application/octet-stream"
      assert :binary.match(body, data) != :nomatch
    end

    test "maps a state error to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_upload_part_error())

      assert {:error, %Error{status: 400, reason: :api_error} = error} =
               Uploads.add_part(client(), "upload_test_123", <<1, 2, 3>>)

      assert error.message ==
               "Cannot add a part to upload upload_test_123: it is already completed"

      _conn = assert_stubbed_request("POST", "/v1/uploads/upload_test_123/parts")
    end
  end

  # ---------------------------------------------------------------------------
  # complete/4 — POST /uploads/{upload_id}/complete
  # ---------------------------------------------------------------------------

  describe "complete/4 (POST /uploads/{upload_id}/complete)" do
    test "completes the upload with the part ids and returns the file object" do
      stub_json(200, Fixtures.sample_file())

      params = %{"part_ids" => ["part_test_123", "part_test_456"]}

      assert {:ok, file} = Uploads.complete(client(), "upload_test_123", params)
      assert file["id"] == "file_test_123"
      assert file["filename"] == "training_examples.jsonl"

      conn = assert_stubbed_request("POST", "/v1/uploads/upload_test_123/complete")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a state error (already cancelled) to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_upload_complete_error())

      assert {:error, %Error{status: 400, reason: :api_error} = error} =
               Uploads.complete(client(), "upload_test_123", %{"part_ids" => ["part_1"]})

      assert error.message == "Cannot complete upload upload_test_123: it is already cancelled"

      _conn = assert_stubbed_request("POST", "/v1/uploads/upload_test_123/complete")
    end

    test "maps a 404 for an unknown upload to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Uploads.complete(client(), "upload_missing", %{"part_ids" => []})

      _conn = assert_stubbed_request("POST", "/v1/uploads/upload_missing/complete")
    end
  end

  # ---------------------------------------------------------------------------
  # cancel/3 — POST /uploads/{upload_id}/cancel
  # ---------------------------------------------------------------------------

  describe "cancel/3 (POST /uploads/{upload_id}/cancel)" do
    test "cancels an in-progress upload" do
      cancelled =
        Fixtures.sample_upload()
        |> Map.put("status", "cancelled")

      stub_json(200, cancelled)

      assert {:ok, upload} = Uploads.cancel(client(), "upload_test_123")
      assert upload["status"] == "cancelled"

      conn = assert_stubbed_request("POST", "/v1/uploads/upload_test_123/cancel")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a state error (already completed) to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_upload_cancel_error())

      assert {:error, %Error{status: 400, reason: :api_error} = error} =
               Uploads.cancel(client(), "upload_test_123")

      assert error.message ==
               "Cannot cancel upload upload_test_123: it is already completed"

      _conn = assert_stubbed_request("POST", "/v1/uploads/upload_test_123/cancel")
    end

    test "maps a 404 for an unknown upload to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Uploads.cancel(client(), "upload_missing")

      _conn = assert_stubbed_request("POST", "/v1/uploads/upload_missing/cancel")
    end
  end

  # ---------------------------------------------------------------------------
  # Per-request options
  # ---------------------------------------------------------------------------

  describe "per-request options" do
    test "forwards :headers plus organization and project overrides" do
      stub_json(200, Fixtures.sample_upload())

      opts = [
        headers: [{"x-trace", "1"}],
        organization: "org_per_request",
        project: "proj_per_request"
      ]

      assert {:ok, _upload} = Uploads.create(client(), upload_params(), opts)

      conn = assert_stubbed_request("POST", "/v1/uploads")

      assert {"x-trace", "1"} in conn.req_headers
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
    end

    test "client-level organization and project headers are set per client" do
      stub_json(200, Fixtures.sample_upload())

      client = client(organization: "org_client", project: "proj_client")

      assert {:ok, _upload} = Uploads.create(client, upload_params())

      conn = assert_stubbed_request("POST", "/v1/uploads")

      assert {"openai-organization", "org_client"} in conn.req_headers
      assert {"openai-project", "proj_client"} in conn.req_headers
    end
  end
end

defmodule ExOpenAI.VectorStoresTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.{Error, Fixtures, VectorStores}

  @stub_name :vector_stores_test_stub

  doctest VectorStores

  @vector_store_id "vs_test_123"
  @file_id "vsfile_test_123"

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

  defp read_body(conn) do
    {:ok, body, _conn} = Plug.Conn.read_body(conn)
    body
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
  # list/2 — GET /vector_stores
  # ---------------------------------------------------------------------------

  describe "list/2 (GET /vector_stores)" do
    test "lists vector stores" do
      stub_json(200, Fixtures.sample_vector_stores_list())

      assert {:ok, result} = VectorStores.list(client())
      assert result["object"] == "list"
      assert [%{"id" => @vector_store_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/vector_stores")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "forwards scalar and list query params" do
      stub_json(200, Fixtures.sample_vector_stores_list())

      assert {:ok, _result} =
               VectorStores.list(client(),
                 params: [limit: 10, order: "desc", after: ["vs_a", "vs_b"]]
               )

      conn = assert_stubbed_request("GET", "/v1/vector_stores")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert conn.query_string =~ "limit=10"
      assert conn.query_string =~ "order=desc"
      assert conn.query_string =~ "after=vs_a"
      assert conn.query_string =~ "after=vs_b"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} = VectorStores.list(client())

      conn = assert_stubbed_request("GET", "/v1/vector_stores")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # create/3 — POST /vector_stores
  # ---------------------------------------------------------------------------

  describe "create/3 (POST /vector_stores)" do
    test "creates a vector store" do
      stub_json(200, Fixtures.sample_vector_store())

      params = %{"name" => "Support docs", "metadata" => %{"team" => "support"}}

      assert {:ok, store} = VectorStores.create(client(), params)
      assert store == Fixtures.sample_vector_store()

      conn = assert_stubbed_request("POST", "/v1/vector_stores")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 400 for an invalid body to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error} = error} =
               VectorStores.create(client(), %{"name" => ""})

      assert error.message == "Incorrect API key provided"

      conn = assert_stubbed_request("POST", "/v1/vector_stores")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # get/3 — GET /vector_stores/{vector_store_id}
  # ---------------------------------------------------------------------------

  describe "get/3 (GET /vector_stores/{vector_store_id})" do
    test "retrieves a vector store" do
      stub_json(200, Fixtures.sample_vector_store())

      assert {:ok, store} = VectorStores.get(client(), @vector_store_id)
      assert store["id"] == @vector_store_id
      assert store["name"] == "Support docs"

      conn = assert_stubbed_request("GET", "/v1/vector_stores/vs_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to ExOpenAI.Error" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found} = error} = VectorStores.get(client(), "vs_0")

      assert error.status == 404

      _conn = assert_stubbed_request("GET", "/v1/vector_stores/vs_0")
    end
  end

  # ---------------------------------------------------------------------------
  # update/4 — POST /vector_stores/{vector_store_id}
  # ---------------------------------------------------------------------------

  describe "update/4 (POST /vector_stores/{vector_store_id})" do
    test "modifies a vector store" do
      stub_json(200, Fixtures.sample_vector_store())

      params = %{"name" => "Renamed docs"}

      assert {:ok, store} = VectorStores.update(client(), @vector_store_id, params)
      assert store == Fixtures.sample_vector_store()

      conn = assert_stubbed_request("POST", "/v1/vector_stores/vs_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               VectorStores.update(client(), "vs_0", %{"name" => "x"})

      conn = assert_stubbed_request("POST", "/v1/vector_stores/vs_0")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # delete/3 — DELETE /vector_stores/{vector_store_id}
  # ---------------------------------------------------------------------------

  describe "delete/3 (DELETE /vector_stores/{vector_store_id})" do
    test "deletes a vector store" do
      stub_json(200, Fixtures.sample_deleted_vector_store())

      assert {:ok, deleted} = VectorStores.delete(client(), @vector_store_id)
      assert deleted["object"] == "vector_store.deleted"
      assert deleted["deleted"] == true

      conn = assert_stubbed_request("DELETE", "/v1/vector_stores/vs_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               VectorStores.delete(client(), "vs_0")

      conn = assert_stubbed_request("DELETE", "/v1/vector_stores/vs_0")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # list_files/3 — GET /vector_stores/{vector_store_id}/files
  # ---------------------------------------------------------------------------

  describe "list_files/3 (GET /vector_stores/{vector_store_id}/files)" do
    test "lists the files attached to a vector store" do
      stub_json(200, Fixtures.sample_vector_store_files_list())

      assert {:ok, result} = VectorStores.list_files(client(), @vector_store_id)
      assert [%{"id" => @file_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/vector_stores/vs_test_123/files")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "forwards query params" do
      stub_json(200, Fixtures.sample_vector_store_files_list())

      assert {:ok, _result} =
               VectorStores.list_files(client(), @vector_store_id,
                 params: [limit: 5, order: "asc", filter: "field eq \"x\""]
               )

      conn = assert_stubbed_request("GET", "/v1/vector_stores/vs_test_123/files")
      assert conn.query_string =~ "limit=5"
      assert conn.query_string =~ "order=asc"

      assert conn.query_string =~ "filter=field+eq+%22x%22" or
               conn.query_string =~ "filter=field%20eq%20%22x%22"
    end
  end

  # ---------------------------------------------------------------------------
  # create_file/4 — POST /vector_stores/{vector_store_id}/files
  # ---------------------------------------------------------------------------

  describe "create_file/4 (POST /vector_stores/{vector_store_id}/files)" do
    test "attaches a file and returns the in-progress vector store file" do
      stub_json(200, Fixtures.sample_vector_store_file("in_progress"))

      params = %{
        "file_id" => "file_test_123",
        "chunking_strategy" => %{"type" => "auto"}
      }

      assert {:ok, vector_store_file} =
               VectorStores.create_file(client(), @vector_store_id, params)

      # The freshly attached file is still indexing.
      assert vector_store_file["status"] == "in_progress"

      conn = assert_stubbed_request("POST", "/v1/vector_stores/vs_test_123/files")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "passes attributes through unchanged" do
      stub_json(200, Fixtures.sample_vector_store_file_with_attributes())

      params = %{
        "file_id" => "file_test_123",
        "attributes" => %{"department" => "support"}
      }

      assert {:ok, vector_store_file} =
               VectorStores.create_file(client(), @vector_store_id, params)

      assert vector_store_file["attributes"] == %{"department" => "support"}

      conn = assert_stubbed_request("POST", "/v1/vector_stores/vs_test_123/files")
      assert read_json_body(conn) == params
    end

    test "maps a 404 for an unknown file to ExOpenAI.Error" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               VectorStores.create_file(client(), @vector_store_id, %{"file_id" => "file_0"})

      _conn = assert_stubbed_request("POST", "/v1/vector_stores/vs_test_123/files")
    end
  end

  # ---------------------------------------------------------------------------
  # get_file/4 — GET /vector_stores/{vector_store_id}/files/{file_id}
  # ---------------------------------------------------------------------------

  describe "get_file/4 (GET /vector_stores/{vector_store_id}/files/{file_id})" do
    test "retrieves a vector store file" do
      stub_json(200, Fixtures.sample_vector_store_file("in_progress"))

      assert {:ok, vector_store_file} =
               VectorStores.get_file(client(), @vector_store_id, @file_id)

      assert vector_store_file["status"] == "in_progress"

      conn = assert_stubbed_request("GET", "/v1/vector_stores/vs_test_123/files/vsfile_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               VectorStores.get_file(client(), @vector_store_id, "vsfile_0")

      conn = assert_stubbed_request("GET", "/v1/vector_stores/vs_test_123/files/vsfile_0")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # update_file/5 — POST /vector_stores/{vector_store_id}/files/{file_id}
  # ---------------------------------------------------------------------------

  describe "update_file/5 (POST /vector_stores/{vector_store_id}/files/{file_id})" do
    test "updates the file attributes" do
      stub_json(200, Fixtures.sample_vector_store_file_with_attributes())

      params = %{"attributes" => %{"department" => "support"}}

      assert {:ok, vector_store_file} =
               VectorStores.update_file(client(), @vector_store_id, @file_id, params)

      assert vector_store_file["attributes"] == %{"department" => "support"}

      conn = assert_stubbed_request("POST", "/v1/vector_stores/vs_test_123/files/vsfile_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end
  end

  # ---------------------------------------------------------------------------
  # delete_file/4 — DELETE /vector_stores/{vector_store_id}/files/{file_id}
  # ---------------------------------------------------------------------------

  describe "delete_file/4 (DELETE /vector_stores/{vector_store_id}/files/{file_id})" do
    test "removes a file from the vector store" do
      stub_json(200, Fixtures.sample_deleted_vector_store_file())

      assert {:ok, deleted} = VectorStores.delete_file(client(), @vector_store_id, @file_id)
      assert deleted["object"] == "vector_store.file.deleted"
      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request("DELETE", "/v1/vector_stores/vs_test_123/files/vsfile_test_123")

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               VectorStores.delete_file(client(), @vector_store_id, "vsfile_0")

      conn =
        assert_stubbed_request("DELETE", "/v1/vector_stores/vs_test_123/files/vsfile_0")

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # content/4 — GET /vector_stores/{vector_store_id}/files/{file_id}/content
  # ---------------------------------------------------------------------------

  describe "content/4 (GET /vector_stores/{vector_store_id}/files/{file_id}/content)" do
    test "downloads the attached file's content as raw bytes" do
      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})

        conn
        |> Plug.Conn.put_resp_content_type("application/jsonl")
        |> Plug.Conn.send_resp(200, Fixtures.sample_vector_store_file_content())
      end)

      assert {:ok, bytes} = VectorStores.content(client(), @vector_store_id, @file_id)
      assert bytes == Fixtures.sample_vector_store_file_content()
      assert is_binary(bytes)

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/vector_stores/vs_test_123/files/vsfile_test_123/content"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               VectorStores.content(client(), @vector_store_id, "vsfile_0")

      _conn =
        assert_stubbed_request(
          "GET",
          "/v1/vector_stores/vs_test_123/files/vsfile_0/content"
        )
    end
  end

  # ---------------------------------------------------------------------------
  # create_file_batch/4 — POST /vector_stores/{vector_store_id}/file_batches
  # ---------------------------------------------------------------------------

  describe "create_file_batch/4 (POST /vector_stores/{vector_store_id}/file_batches)" do
    test "creates an in-progress file batch" do
      stub_json(200, Fixtures.sample_vector_store_file_batch("in_progress"))

      params = %{"file_ids" => ["file_test_123"]}

      assert {:ok, batch} = VectorStores.create_file_batch(client(), @vector_store_id, params)

      # The batch runs asynchronously: a new batch is "in_progress".
      assert batch["status"] == "in_progress"
      assert batch["file_counts"]["in_progress"] == 1

      conn = assert_stubbed_request("POST", "/v1/vector_stores/vs_test_123/file_batches")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      assert read_json_body(conn) == params
    end
  end

  # ---------------------------------------------------------------------------
  # get_file_batch/4 — GET /vector_stores/{vector_store_id}/file_batches/{batch_id}
  # ---------------------------------------------------------------------------

  describe "get_file_batch/4 (GET /vector_stores/{vector_store_id}/file_batches/{batch_id})" do
    test "polls an in-progress batch until it completes" do
      client = client()

      # First poll: the batch is still running.
      stub_json(200, Fixtures.sample_vector_store_file_batch("in_progress"))
      assert {:ok, batch} = VectorStores.get_file_batch(client, @vector_store_id, "vsfb_test_123")
      assert batch["status"] == "in_progress"

      conn =
        assert_stubbed_request("GET", "/v1/vector_stores/vs_test_123/file_batches/vsfb_test_123")

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      # Second poll: every file finished.
      stub_json(200, Fixtures.sample_vector_store_file_batch("completed"))
      assert {:ok, batch} = VectorStores.get_file_batch(client, @vector_store_id, "vsfb_test_123")
      assert batch["status"] == "completed"
      assert batch["file_counts"]["completed"] == 0
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               VectorStores.get_file_batch(client(), @vector_store_id, "vsfb_0")

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/vector_stores/vs_test_123/file_batches/vsfb_0"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # cancel_file_batch/4 — POST .../file_batches/{batch_id}/cancel
  # ---------------------------------------------------------------------------

  describe "cancel_file_batch/4 (POST .../file_batches/{batch_id}/cancel)" do
    test "cancels an in-progress batch" do
      stub_json(200, Fixtures.sample_vector_store_file_batch("cancelled"))

      assert {:ok, batch} =
               VectorStores.cancel_file_batch(client(), @vector_store_id, "vsfb_test_123")

      assert batch["status"] == "cancelled"

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/vector_stores/vs_test_123/file_batches/vsfb_test_123/cancel"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      # The cancel endpoint takes no body.
      assert read_body(conn) == ""
    end

    test "maps a 400 for a batch that already finished" do
      stub_json(400, Fixtures.sample_vector_store_file_batch_cancel_error())

      assert {:error, %Error{status: 400, reason: :api_error} = error} =
               VectorStores.cancel_file_batch(client(), @vector_store_id, "vsfb_test_123")

      assert error.message ==
               "Cannot cancel batch vsfb_test_123: it is not in progress"

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/vector_stores/vs_test_123/file_batches/vsfb_test_123/cancel"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # list_file_batch_files/4 — GET .../file_batches/{batch_id}/files
  # ---------------------------------------------------------------------------

  describe "list_file_batch_files/4 (GET .../file_batches/{batch_id}/files)" do
    test "lists the files of a running batch as in_progress" do
      stub_json(200, Fixtures.sample_vector_store_file_batch_files_list())

      assert {:ok, result} =
               VectorStores.list_file_batch_files(client(), @vector_store_id, "vsfb_test_123")

      assert [%{"id" => @file_id, "status" => "in_progress"}] = result["data"]

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/vector_stores/vs_test_123/file_batches/vsfb_test_123/files"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # search/4 — POST /vector_stores/{vector_store_id}/search
  # ---------------------------------------------------------------------------

  describe "search/4 (POST /vector_stores/{vector_store_id}/search)" do
    test "searches with an attribute filter, max_num_results, and ranking_options" do
      stub_json(200, Fixtures.sample_vector_store_search_results())

      params = %{
        "query" => "How do I reset my password?",
        "filters" => %{
          "type" => "equals",
          "key" => "department",
          "value" => "support"
        },
        "max_num_results" => 5,
        "ranking_options" => %{"ranker" => "score_threshold", "score_threshold" => 0.5}
      }

      assert {:ok, results} = VectorStores.search(client(), @vector_store_id, params)
      assert [%{"score" => score}] = results["results"]
      assert score > 0.9

      conn = assert_stubbed_request("POST", "/v1/vector_stores/vs_test_123/search")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 404 for an unknown store to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               VectorStores.search(client(), "vs_0", %{"query" => "hi"})

      conn = assert_stubbed_request("POST", "/v1/vector_stores/vs_0/search")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # Per-request options
  # ---------------------------------------------------------------------------

  describe "per-request options" do
    test "forwards :headers plus organization and project overrides" do
      stub_json(200, Fixtures.sample_vector_stores_list())

      opts = [
        headers: [{"x-trace", "1"}],
        organization: "org_per_request",
        project: "proj_per_request"
      ]

      assert {:ok, _stores} = VectorStores.list(client(), opts)

      conn = assert_stubbed_request("GET", "/v1/vector_stores")

      assert {"x-trace", "1"} in conn.req_headers
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
    end

    test "client-level organization and project headers are set per client" do
      stub_json(200, Fixtures.sample_vector_stores_list())

      client = client(organization: "org_client", project: "proj_client")

      assert {:ok, _stores} = VectorStores.list(client)

      conn = assert_stubbed_request("GET", "/v1/vector_stores")

      assert {"openai-organization", "org_client"} in conn.req_headers
      assert {"openai-project", "proj_client"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # Extraction helpers
  # ---------------------------------------------------------------------------

  describe "extract helpers" do
    test "extract_vector_stores reads data-keyed responses only" do
      assert [%{"id" => "vs_1"}] =
               VectorStores.extract_vector_stores(%{"data" => [%{"id" => "vs_1"}]})

      assert VectorStores.extract_vector_stores(%{}) == []
      assert VectorStores.extract_vector_stores(%{"data" => "not-a-list"}) == []
    end

    test "extract_vector_store_files reads files-keyed responses too" do
      assert [%{"id" => "vsfile_1"}] =
               VectorStores.extract_vector_store_files(%{"files" => [%{"id" => "vsfile_1"}]})

      assert VectorStores.extract_vector_store_files(%{}) == []
      assert VectorStores.extract_vector_store_files(%{"files" => "not-a-list"}) == []
    end
  end

  # The doctest examples cover the simple cases; this exercises the
  # guard-protected paths of every function with the exact path shapes.
  describe "path shapes" do
    test "every function builds its exact path" do
      calls = [
        {VectorStores, :list, [client()]},
        {VectorStores, :create, [client(), %{}]},
        {VectorStores, :get, [client(), "vs_x"]},
        {VectorStores, :update, [client(), "vs_x", %{}]},
        {VectorStores, :delete, [client(), "vs_x"]},
        {VectorStores, :list_files, [client(), "vs_x"]},
        {VectorStores, :create_file, [client(), "vs_x", %{}]},
        {VectorStores, :get_file, [client(), "vs_x", "f_y"]},
        {VectorStores, :update_file, [client(), "vs_x", "f_y", %{}]},
        {VectorStores, :delete_file, [client(), "vs_x", "f_y"]},
        {VectorStores, :content, [client(), "vs_x", "f_y"]},
        {VectorStores, :create_file_batch, [client(), "vs_x", %{}]},
        {VectorStores, :get_file_batch, [client(), "vs_x", "b_z"]},
        {VectorStores, :cancel_file_batch, [client(), "vs_x", "b_z"]},
        {VectorStores, :list_file_batch_files, [client(), "vs_x", "b_z"]},
        {VectorStores, :search, [client(), "vs_x", %{}]}
      ]

      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})
        Req.Test.json(conn, Fixtures.sample_vector_store())
      end)

      for {module, function, args} <- calls do
        assert {:ok, _body} = apply(module, function, args)
      end

      paths =
        for _ <- calls do
          assert_received {:stubbed_request, conn}
          "#{conn.method} #{conn.request_path}"
        end

      assert paths == [
               "GET /v1/vector_stores",
               "POST /v1/vector_stores",
               "GET /v1/vector_stores/vs_x",
               "POST /v1/vector_stores/vs_x",
               "DELETE /v1/vector_stores/vs_x",
               "GET /v1/vector_stores/vs_x/files",
               "POST /v1/vector_stores/vs_x/files",
               "GET /v1/vector_stores/vs_x/files/f_y",
               "POST /v1/vector_stores/vs_x/files/f_y",
               "DELETE /v1/vector_stores/vs_x/files/f_y",
               "GET /v1/vector_stores/vs_x/files/f_y/content",
               "POST /v1/vector_stores/vs_x/file_batches",
               "GET /v1/vector_stores/vs_x/file_batches/b_z",
               "POST /v1/vector_stores/vs_x/file_batches/b_z/cancel",
               "GET /v1/vector_stores/vs_x/file_batches/b_z/files",
               "POST /v1/vector_stores/vs_x/search"
             ]

      refute_received {:stubbed_request, _}
    end
  end
end

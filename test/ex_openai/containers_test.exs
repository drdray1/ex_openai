defmodule ExOpenAI.ContainersTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.{Containers, Error, Fixtures}

  @stub_name :containers_test_stub

  doctest Containers

  @container_id "container_test_123"
  @file_id "cfile_test_123"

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

  defp stub_raw(status, content_type, body) do
    Req.Test.stub(@stub_name, fn conn ->
      send(self(), {:stubbed_request, conn})

      conn
      |> Plug.Conn.put_resp_content_type(content_type)
      |> Plug.Conn.send_resp(status, body)
    end)
  end

  defp with_temp_file(fun) do
    path =
      Path.join(System.tmp_dir!(), "ex_openai_containers_test#{System.unique_integer()}.jsonl")

    try do
      File.write!(path, Fixtures.sample_container_file_content())
      fun.(path)
    after
      File.rm(path)
    end
  end

  # ---------------------------------------------------------------------------
  # list/2 — GET /containers
  # ---------------------------------------------------------------------------

  describe "list/2 (GET /containers)" do
    test "lists containers" do
      stub_json(200, Fixtures.sample_containers_list())

      assert {:ok, result} = Containers.list(client())
      assert result["object"] == "list"
      assert [%{"id" => @container_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/containers")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert conn.query_string == ""
    end

    test "forwards scalar and list query params" do
      stub_json(200, Fixtures.sample_containers_list())

      assert {:ok, _result} =
               Containers.list(client(),
                 params: [limit: 10, order: "desc", after: ["ctr_a", "ctr_b"]]
               )

      conn = assert_stubbed_request("GET", "/v1/containers")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert conn.query_string =~ "limit=10"
      assert conn.query_string =~ "order=desc"
      assert conn.query_string =~ "after=ctr_a"
      assert conn.query_string =~ "after=ctr_b"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} = Containers.list(client())

      _conn = assert_stubbed_request("GET", "/v1/containers")
    end
  end

  # ---------------------------------------------------------------------------
  # create/3 — POST /containers
  # ---------------------------------------------------------------------------

  describe "create/3 (POST /containers)" do
    test "creates a container" do
      stub_json(200, Fixtures.sample_container())

      params = %{"name" => "analysis sandbox"}

      assert {:ok, container} = Containers.create(client(), params)
      assert container["id"] == @container_id
      assert container["object"] == "container"

      conn = assert_stubbed_request("POST", "/v1/containers")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 400 for an invalid body to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_container_create_error())

      assert {:error, %Error{status: 400, reason: :api_error} = error} =
               Containers.create(client(), %{"template" => "tpl_x"})

      assert error.message == "Missing required parameter: name"

      conn = assert_stubbed_request("POST", "/v1/containers")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve/3 — GET /containers/{container_id}
  # ---------------------------------------------------------------------------

  describe "retrieve/3 (GET /containers/{container_id})" do
    test "retrieves a container" do
      stub_json(200, Fixtures.sample_container())

      assert {:ok, container} = Containers.retrieve(client(), @container_id)
      assert container["id"] == @container_id
      assert container["name"] == "analysis sandbox"

      conn = assert_stubbed_request("GET", "/v1/containers/container_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Containers.retrieve(client(), "ctr_0")

      conn = assert_stubbed_request("GET", "/v1/containers/ctr_0")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # delete/3 — DELETE /containers/{container_id}
  # ---------------------------------------------------------------------------

  describe "delete/3 (DELETE /containers/{container_id})" do
    test "deletes a container" do
      stub_json(200, Fixtures.sample_deleted_container())

      assert {:ok, deleted} = Containers.delete(client(), @container_id)
      assert deleted["object"] == "container.deleted"
      assert deleted["deleted"] == true

      conn = assert_stubbed_request("DELETE", "/v1/containers/container_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_body(conn) == ""
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = Containers.delete(client(), "ctr_0")

      conn = assert_stubbed_request("DELETE", "/v1/containers/ctr_0")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # create_file/4 — POST /containers/{container_id}/files
  # ---------------------------------------------------------------------------

  describe "create_file/4 (POST /containers/{container_id}/files)" do
    test "creates a container file from a JSON body" do
      stub_json(200, Fixtures.sample_container_file())

      params = %{"file_id" => "file_test_123", "path" => "input.jsonl"}

      assert {:ok, container_file} = Containers.create_file(client(), @container_id, params)
      assert container_file["id"] == @file_id

      conn = assert_stubbed_request("POST", "/v1/containers/container_test_123/files")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "uploads a container file as multipart with the params fields" do
      stub_json(200, Fixtures.sample_container_file())

      params = %{"path" => "input.jsonl", "unused" => nil}

      source = {:content, Fixtures.sample_container_file_content(), "input.jsonl"}

      assert {:ok, _container_file} =
               Containers.create_file(client(), @container_id, params, file: source)

      conn = assert_stubbed_request("POST", "/v1/containers/container_test_123/files")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert {"content-type", content_type} = List.keyfind(conn.req_headers, "content-type", 0)

      assert String.starts_with?(content_type, "multipart/form-data; boundary=")

      body = read_body(conn)
      assert body =~ ~s(name="file"; filename="input.jsonl")
      assert body =~ ~s(name="path")
      assert body =~ "input.jsonl"
      # The nil field is dropped, like ExOpenAI.Files.upload.
      refute body =~ ~s(name="unused")
    end

    test "accepts a {filename, contents} source" do
      stub_json(200, Fixtures.sample_container_file())

      assert {:ok, _container_file} =
               Containers.create_file(client(), @container_id, %{"path" => "input.jsonl"},
                 file: {"handpicked.jsonl", Fixtures.sample_container_file_content()}
               )

      conn = assert_stubbed_request("POST", "/v1/containers/container_test_123/files")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      body = read_body(conn)
      assert body =~ ~s(name="file"; filename="handpicked.jsonl")
    end

    test "reads a local file path and a {:file, path} source" do
      with_temp_file(fn path ->
        stub_json(200, Fixtures.sample_container_file())

        assert {:ok, _container_file} =
                 Containers.create_file(client(), @container_id, %{"path" => "input.jsonl"},
                   file: path
                 )

        conn = assert_stubbed_request("POST", "/v1/containers/container_test_123/files")

        assert {"content-type", content_type} = List.keyfind(conn.req_headers, "content-type", 0)

        assert String.starts_with?(content_type, "multipart/form-data; boundary=")

        body = read_body(conn)
        assert body =~ ~s(name="file"; filename=")
        assert body =~ ".jsonl"

        stub_json(200, Fixtures.sample_container_file())

        assert {:ok, _container_file} =
                 Containers.create_file(client(), @container_id, %{"path" => "input.jsonl"},
                   file: {:file, path}
                 )

        conn = assert_stubbed_request("POST", "/v1/containers/container_test_123/files")
        body = read_body(conn)
        assert body =~ ~s(name="file"; filename=")
      end)
    end

    test "raises File.Error for a missing local file" do
      missing = Path.join(System.tmp_dir!(), "ex_openai_containers_missing_test.jsonl")

      assert_raise File.Error, ~r/no.such.file/, fn ->
        Containers.create_file(client(), @container_id, %{"path" => "input.jsonl"},
          file: {:file, missing}
        )
      end
    end

    test "maps a 404 for an unknown container to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Containers.create_file(client(), "ctr_0", %{"file_id" => "file_x"})

      conn = assert_stubbed_request("POST", "/v1/containers/ctr_0/files")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # list_files/3 — GET /containers/{container_id}/files
  # ---------------------------------------------------------------------------

  describe "list_files/3 (GET /containers/{container_id}/files)" do
    test "lists the files in a container" do
      stub_json(200, Fixtures.sample_container_files_list())

      assert {:ok, result} = Containers.list_files(client(), @container_id)
      assert [%{"id" => @file_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/containers/container_test_123/files")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "forwards pagination query params" do
      stub_json(200, Fixtures.sample_container_files_list())

      assert {:ok, _result} =
               Containers.list_files(client(), @container_id, params: [limit: 10, order: "desc"])

      conn = assert_stubbed_request("GET", "/v1/containers/container_test_123/files")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert conn.query_string =~ "limit=10"
      assert conn.query_string =~ "order=desc"
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Containers.list_files(client(), "ctr_0")

      conn = assert_stubbed_request("GET", "/v1/containers/ctr_0/files")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_file/4 — GET /containers/{container_id}/files/{file_id}
  # ---------------------------------------------------------------------------

  describe "retrieve_file/4 (GET /containers/{container_id}/files/{file_id})" do
    test "retrieves a container file's metadata" do
      stub_json(200, Fixtures.sample_container_file())

      assert {:ok, container_file} =
               Containers.retrieve_file(client(), @container_id, @file_id)

      assert container_file["id"] == @file_id
      assert container_file["path"] == "input.jsonl"

      conn =
        assert_stubbed_request("GET", "/v1/containers/container_test_123/files/cfile_test_123")

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Containers.retrieve_file(client(), "ctr_0", "cfile_0")

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/containers/ctr_0/files/cfile_0"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # delete_file/4 — DELETE /containers/{container_id}/files/{file_id}
  # ---------------------------------------------------------------------------

  describe "delete_file/4 (DELETE /containers/{container_id}/files/{file_id})" do
    test "deletes a container file" do
      stub_json(200, Fixtures.sample_deleted_container_file())

      assert {:ok, deleted} = Containers.delete_file(client(), @container_id, @file_id)
      assert deleted["object"] == "container.file.deleted"
      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request("DELETE", "/v1/containers/container_test_123/files/cfile_test_123")

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_body(conn) == ""
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Containers.delete_file(client(), "ctr_0", "cfile_0")

      conn =
        assert_stubbed_request(
          "DELETE",
          "/v1/containers/ctr_0/files/cfile_0"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # content/4 — GET /containers/{container_id}/files/{file_id}/content
  # ---------------------------------------------------------------------------

  describe "content/4 (GET /containers/{container_id}/files/{file_id}/content)" do
    test "downloads the container file's content as raw bytes" do
      stub_raw(200, "application/jsonl", Fixtures.sample_container_file_content())

      assert {:ok, bytes} = Containers.content(client(), @container_id, @file_id)
      assert bytes == Fixtures.sample_container_file_content()

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/containers/container_test_123/files/cfile_test_123/content"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Containers.content(client(), "ctr_0", "cfile_0")

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/containers/ctr_0/files/cfile_0/content"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # Per-request options
  # ---------------------------------------------------------------------------

  describe "per-request options" do
    test "forwards :headers plus organization and project overrides" do
      stub_json(200, Fixtures.sample_containers_list())

      opts = [
        headers: [{"x-trace", "1"}],
        organization: "org_per_request",
        project: "proj_per_request"
      ]

      assert {:ok, _containers} = Containers.list(client(), opts)

      conn = assert_stubbed_request("GET", "/v1/containers")

      assert {"x-trace", "1"} in conn.req_headers
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
    end

    test "client-level organization and project headers are set per client" do
      stub_json(200, Fixtures.sample_containers_list())

      client = client(organization: "org_client", project: "proj_client")

      assert {:ok, _containers} = Containers.list(client)

      conn = assert_stubbed_request("GET", "/v1/containers")

      assert {"openai-organization", "org_client"} in conn.req_headers
      assert {"openai-project", "proj_client"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # ExOpenAI facade delegates — one call per endpoint, exact paths
  # ---------------------------------------------------------------------------

  describe "path shapes" do
    test "every ExOpenAI containers delegate hits its exact path" do
      client = client()

      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.send_resp(200, Jason.encode!(Fixtures.sample_container()))
      end)

      calls = [
        {ExOpenAI, :list_containers, [client]},
        {ExOpenAI, :create_container, [client, %{}]},
        {ExOpenAI, :retrieve_container, [client, "ctr_x"]},
        {ExOpenAI, :delete_container, [client, "ctr_x"]},
        {ExOpenAI, :create_container_file, [client, "ctr_x", %{}]},
        {ExOpenAI, :list_container_files, [client, "ctr_x"]},
        {ExOpenAI, :retrieve_container_file, [client, "ctr_x", "f_y"]},
        {ExOpenAI, :delete_container_file, [client, "ctr_x", "f_y"]},
        {ExOpenAI, :download_container_file, [client, "ctr_x", "f_y"]}
      ]

      for {module, function, args} <- calls do
        assert {:ok, _body} = apply(module, function, args)
      end

      paths =
        for _ <- calls do
          assert_received {:stubbed_request, conn}
          "#{conn.method} #{conn.request_path}"
        end

      assert paths == [
               "GET /v1/containers",
               "POST /v1/containers",
               "GET /v1/containers/ctr_x",
               "DELETE /v1/containers/ctr_x",
               "POST /v1/containers/ctr_x/files",
               "GET /v1/containers/ctr_x/files",
               "GET /v1/containers/ctr_x/files/f_y",
               "DELETE /v1/containers/ctr_x/files/f_y",
               "GET /v1/containers/ctr_x/files/f_y/content"
             ]

      refute_received {:stubbed_request, _}
    end
  end
end

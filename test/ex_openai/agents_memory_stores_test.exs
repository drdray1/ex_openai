defmodule ExOpenAI.Agents.MemoryStoresTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Agents.MemoryStores
  alias ExOpenAI.{Error, Fixtures}

  @stub_name :agents_memory_stores_test_stub

  doctest MemoryStores

  @store_id "mstore_test_123"
  @note_id "note_test_123"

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
  # create/3 — POST /agents/memory_stores
  # ---------------------------------------------------------------------------

  describe "create/3 (POST /agents/memory_stores)" do
    test "creates a memory store" do
      stub_json(200, Fixtures.sample_memory_store())

      params = %{"name" => "customer facts"}

      assert {:ok, store} = MemoryStores.create(client(), params)
      assert store["id"] == @store_id
      assert store["object"] == "agent.memory_store"

      conn = assert_stubbed_request("POST", "/v1/agents/memory_stores")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{reason: :unauthorized}} =
               MemoryStores.create(client(), %{"name" => "x"})
    end
  end

  # ---------------------------------------------------------------------------
  # list/2 — GET /agents/memory_stores
  # ---------------------------------------------------------------------------

  describe "list/2 (GET /agents/memory_stores)" do
    test "lists memory stores" do
      stub_json(200, Fixtures.sample_memory_stores_list())

      assert {:ok, result} = MemoryStores.list(client())
      assert result["object"] == "list"
      assert [%{"id" => @store_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/agents/memory_stores")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "forwards pagination params and list values" do
      stub_json(200, Fixtures.sample_memory_stores_list())

      assert {:ok, _result} =
               MemoryStores.list(client(),
                 params: [after: ["mstore_before_x", "mstore_before_y"], limit: 20]
               )

      conn = assert_stubbed_request("GET", "/v1/agents/memory_stores")
      assert conn.query_string =~ "after=mstore_before_x"
      assert conn.query_string =~ "after=mstore_before_y"
      assert conn.query_string =~ "limit=20"
    end

    test "maps a 404 error to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = MemoryStores.list(client())
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve/3 — GET /agents/memory_stores/{store_id}
  # ---------------------------------------------------------------------------

  describe "retrieve/3 (GET /agents/memory_stores/{store_id})" do
    test "retrieves a memory store" do
      stub_json(200, Fixtures.sample_memory_store())

      assert {:ok, store} = MemoryStores.retrieve(client(), @store_id)
      assert store["id"] == @store_id
      assert store["name"] == "customer facts"

      conn = assert_stubbed_request("GET", "/v1/agents/memory_stores/mstore_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               MemoryStores.retrieve(client(), "mstore_0")

      conn = assert_stubbed_request("GET", "/v1/agents/memory_stores/mstore_0")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # update/4 — POST /agents/memory_stores/{store_id}
  # ---------------------------------------------------------------------------

  describe "update/4 (POST /agents/memory_stores/{store_id})" do
    test "updates a memory store" do
      stub_json(200, Fixtures.sample_memory_store())

      params = %{"name" => "customer facts v2"}

      assert {:ok, store} = MemoryStores.update(client(), @store_id, params)
      assert store["id"] == @store_id

      conn = assert_stubbed_request("POST", "/v1/agents/memory_stores/mstore_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               MemoryStores.update(client(), "mstore_0", %{"name" => "x"})
    end
  end

  # ---------------------------------------------------------------------------
  # create_note/4 — POST /agents/memory_stores/{store_id}/notes
  # ---------------------------------------------------------------------------

  describe "create_note/4 (POST /agents/memory_stores/{store_id}/notes)" do
    test "creates a memory note" do
      stub_json(200, Fixtures.sample_memory_note())

      params = %{
        "content" => "The customer prefers email support.",
        "name" => "support-channel"
      }

      assert {:ok, note} = MemoryStores.create_note(client(), @store_id, params)
      assert note["id"] == @note_id

      conn = assert_stubbed_request("POST", "/v1/agents/memory_stores/mstore_test_123/notes")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               MemoryStores.create_note(client(), "mstore_0", %{"content" => "x"})
    end
  end

  # ---------------------------------------------------------------------------
  # list_notes/3 — GET /agents/memory_stores/{store_id}/notes
  # ---------------------------------------------------------------------------

  describe "list_notes/3 (GET /agents/memory_stores/{store_id}/notes)" do
    test "lists memory notes" do
      stub_json(200, Fixtures.sample_memory_notes_list())

      assert {:ok, result} = MemoryStores.list_notes(client(), @store_id)
      assert [%{"id" => @note_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/agents/memory_stores/mstore_test_123/notes")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "forwards pagination params" do
      stub_json(200, Fixtures.sample_memory_notes_list())

      assert {:ok, _result} =
               MemoryStores.list_notes(client(), @store_id,
                 params: [after: "note_before", limit: 20]
               )

      conn = assert_stubbed_request("GET", "/v1/agents/memory_stores/mstore_test_123/notes")
      assert conn.query_string =~ "after=note_before"
      assert conn.query_string =~ "limit=20"
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               MemoryStores.list_notes(client(), "mstore_0")
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_note/4 — GET /agents/memory_stores/{store_id}/notes/{note_id}
  # ---------------------------------------------------------------------------

  describe "retrieve_note/4 (GET /agents/memory_stores/{store_id}/notes/{note_id})" do
    test "retrieves a memory note" do
      stub_json(200, Fixtures.sample_memory_note())

      assert {:ok, note} = MemoryStores.retrieve_note(client(), @store_id, @note_id)
      assert note["id"] == @note_id

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/agents/memory_stores/mstore_test_123/notes/note_test_123"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               MemoryStores.retrieve_note(client(), "mstore_0", "note_0")
    end
  end

  # ---------------------------------------------------------------------------
  # update_note/5 — POST /agents/memory_stores/{store_id}/notes/{note_id}
  # ---------------------------------------------------------------------------

  describe "update_note/5 (POST /agents/memory_stores/{store_id}/notes/{note_id})" do
    test "updates a memory note" do
      stub_json(200, Fixtures.sample_memory_note())

      params = %{"content" => "The customer prefers phone support."}

      assert {:ok, note} = MemoryStores.update_note(client(), @store_id, @note_id, params)
      assert note["id"] == @note_id

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/agents/memory_stores/mstore_test_123/notes/note_test_123"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               MemoryStores.update_note(client(), "mstore_0", "note_0", %{"content" => "x"})
    end
  end

  # ---------------------------------------------------------------------------
  # delete_note/4 — DELETE /agents/memory_stores/{store_id}/notes/{note_id}
  # ---------------------------------------------------------------------------

  describe "delete_note/4 (DELETE /agents/memory_stores/{store_id}/notes/{note_id})" do
    test "deletes a memory note" do
      stub_json(200, Fixtures.sample_deleted_memory_note())

      assert {:ok, deleted} = MemoryStores.delete_note(client(), @store_id, @note_id)
      assert deleted["object"] == "agent.memory_note.deleted"
      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request(
          "DELETE",
          "/v1/agents/memory_stores/mstore_test_123/notes/note_test_123"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_body(conn) == ""
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               MemoryStores.delete_note(client(), "mstore_0", "note_0")
    end
  end

  # ---------------------------------------------------------------------------
  # Per-request options
  # ---------------------------------------------------------------------------

  describe "per-request options" do
    test "forwards :headers plus organization and project overrides" do
      stub_json(200, Fixtures.sample_memory_stores_list())

      opts = [
        headers: [{"x-trace", "1"}],
        organization: "org_per_request",
        project: "proj_per_request"
      ]

      assert {:ok, _stores} = MemoryStores.list(client(), opts)

      conn = assert_stubbed_request("GET", "/v1/agents/memory_stores")

      assert {"x-trace", "1"} in conn.req_headers
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
    end
  end
end

defmodule ExOpenAI.Agents.HistoryStoresTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Agents.HistoryStores
  alias ExOpenAI.{Error, Fixtures}

  @stub_name :agents_history_stores_test_stub

  doctest HistoryStores

  @store_id "hstore_test_123"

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
  # create/3 — POST /agents/history_stores
  # ---------------------------------------------------------------------------

  describe "create/3 (POST /agents/history_stores)" do
    test "creates a history store" do
      stub_json(200, Fixtures.sample_history_store())

      params = %{"name" => "support transcripts"}

      assert {:ok, store} = HistoryStores.create(client(), params)
      assert store["id"] == @store_id
      assert store["object"] == "agent.history_store"

      conn = assert_stubbed_request("POST", "/v1/agents/history_stores")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{reason: :unauthorized}} =
               HistoryStores.create(client(), %{"name" => "x"})
    end
  end

  # ---------------------------------------------------------------------------
  # list/2 — GET /agents/history_stores
  # ---------------------------------------------------------------------------

  describe "list/2 (GET /agents/history_stores)" do
    test "lists history stores" do
      stub_json(200, Fixtures.sample_history_stores_list())

      assert {:ok, result} = HistoryStores.list(client())
      assert result["object"] == "list"
      assert [%{"id" => @store_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/agents/history_stores")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "forwards pagination params and list values" do
      stub_json(200, Fixtures.sample_history_stores_list())

      assert {:ok, _result} =
               HistoryStores.list(client(),
                 params: [after: ["hstore_before_x", "hstore_before_y"], limit: 20]
               )

      conn = assert_stubbed_request("GET", "/v1/agents/history_stores")
      assert conn.query_string =~ "after=hstore_before_x"
      assert conn.query_string =~ "after=hstore_before_y"
      assert conn.query_string =~ "limit=20"
    end

    test "maps a 404 error to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = HistoryStores.list(client())
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve/3 — GET /agents/history_stores/{store_id}
  # ---------------------------------------------------------------------------

  describe "retrieve/3 (GET /agents/history_stores/{store_id})" do
    test "retrieves a history store" do
      stub_json(200, Fixtures.sample_history_store())

      assert {:ok, store} = HistoryStores.retrieve(client(), @store_id)
      assert store["id"] == @store_id
      assert store["name"] == "support transcripts"

      conn = assert_stubbed_request("GET", "/v1/agents/history_stores/hstore_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               HistoryStores.retrieve(client(), "hstore_0")

      conn = assert_stubbed_request("GET", "/v1/agents/history_stores/hstore_0")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # update/4 — POST /agents/history_stores/{store_id}
  # ---------------------------------------------------------------------------

  describe "update/4 (POST /agents/history_stores/{store_id})" do
    test "updates a history store" do
      stub_json(200, Fixtures.sample_history_store())

      params = %{"name" => "support transcripts v2"}

      assert {:ok, store} = HistoryStores.update(client(), @store_id, params)
      assert store["id"] == @store_id

      conn = assert_stubbed_request("POST", "/v1/agents/history_stores/hstore_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               HistoryStores.update(client(), "hstore_0", %{"name" => "x"})
    end
  end

  # ---------------------------------------------------------------------------
  # delete/3 — DELETE /agents/history_stores/{store_id}
  # ---------------------------------------------------------------------------

  describe "delete/3 (DELETE /agents/history_stores/{store_id})" do
    test "deletes a history store" do
      stub_json(200, Fixtures.sample_deleted_history_store())

      assert {:ok, deleted} = HistoryStores.delete(client(), @store_id)
      assert deleted["object"] == "agent.history_store.deleted"
      assert deleted["deleted"] == true

      conn = assert_stubbed_request("DELETE", "/v1/agents/history_stores/hstore_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_body(conn) == ""
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = HistoryStores.delete(client(), "hstore_0")
    end
  end

  # ---------------------------------------------------------------------------
  # list_sessions/3 — GET /agents/history_stores/{store_id}/sessions
  # ---------------------------------------------------------------------------

  describe "list_sessions/3 (GET /agents/history_stores/{store_id}/sessions)" do
    test "lists the store's sessions" do
      stub_json(200, Fixtures.sample_history_store_sessions())

      assert {:ok, result} = HistoryStores.list_sessions(client(), @store_id)
      assert [%{"id" => "sess_test_123"}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/agents/history_stores/hstore_test_123/sessions")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "forwards pagination params" do
      stub_json(200, Fixtures.sample_history_store_sessions())

      assert {:ok, _result} =
               HistoryStores.list_sessions(client(), @store_id,
                 params: [after: "sess_before", limit: 20]
               )

      conn = assert_stubbed_request("GET", "/v1/agents/history_stores/hstore_test_123/sessions")
      assert conn.query_string =~ "after=sess_before"
      assert conn.query_string =~ "limit=20"
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               HistoryStores.list_sessions(client(), "hstore_0")

      conn = assert_stubbed_request("GET", "/v1/agents/history_stores/hstore_0/sessions")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # Per-request options
  # ---------------------------------------------------------------------------

  describe "per-request options" do
    test "forwards :headers plus organization and project overrides" do
      stub_json(200, Fixtures.sample_history_stores_list())

      opts = [
        headers: [{"x-trace", "1"}],
        organization: "org_per_request",
        project: "proj_per_request"
      ]

      assert {:ok, _stores} = HistoryStores.list(client(), opts)

      conn = assert_stubbed_request("GET", "/v1/agents/history_stores")

      assert {"x-trace", "1"} in conn.req_headers
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
    end
  end
end

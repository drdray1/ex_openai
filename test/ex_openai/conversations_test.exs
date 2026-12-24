defmodule ExOpenAI.ConversationsTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.{Conversations, Error, Fixtures}

  @stub_name :conversations_test_stub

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

  defp stub_json(status, term) do
    Req.Test.stub(@stub_name, fn conn ->
      send(self(), {:stubbed_request, conn})

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.send_resp(status, Jason.encode!(term))
    end)
  end

  # ---------------------------------------------------------------------------
  # create/3 — POST /conversations
  # ---------------------------------------------------------------------------

  describe "create/3 (POST /conversations)" do
    test "creates a conversation with items and metadata" do
      stub_json(200, Fixtures.sample_conversation(%{"ticket" => "support-123"}))

      params = %{
        "items" => [%{"type" => "message", "role" => "user", "content" => "Say hi"}],
        "metadata" => %{"ticket" => "support-123"}
      }

      assert {:ok, conversation} = Conversations.create(client(), params)
      assert conversation["id"] == "conv_test_123"

      conn = assert_stubbed_request("POST", "/v1/conversations")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} =
               Conversations.create(client(), %{"metadata" => %{}})
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve/3 — GET /conversations/{conversation_id}
  # ---------------------------------------------------------------------------

  describe "retrieve/3 (GET /conversations/{conversation_id})" do
    test "retrieves a conversation by id" do
      stub_json(200, Fixtures.sample_conversation())

      assert {:ok, conversation} = Conversations.retrieve(client(), "conv_test_123")
      assert conversation == Fixtures.sample_conversation()

      conn = assert_stubbed_request("GET", "/v1/conversations/conv_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Conversations.retrieve(client(), "conv_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # update/4 — POST /conversations/{conversation_id}
  # ---------------------------------------------------------------------------

  describe "update/4 (POST /conversations/{conversation_id})" do
    test "updates a conversation and returns the updated object" do
      stub_json(200, Fixtures.sample_conversation(%{"ticket" => "support-456"}))

      params = %{"metadata" => %{"ticket" => "support-456"}}

      assert {:ok, conversation} = Conversations.update(client(), "conv_test_123", params)
      assert conversation["metadata"] == %{"ticket" => "support-456"}

      conn = assert_stubbed_request("POST", "/v1/conversations/conv_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Conversations.update(client(), "conv_missing", %{"metadata" => %{}})
    end
  end

  # ---------------------------------------------------------------------------
  # delete/3 — DELETE /conversations/{conversation_id}
  # ---------------------------------------------------------------------------

  describe "delete/3 (DELETE /conversations/{conversation_id})" do
    test "deletes a conversation by id" do
      stub_json(200, Fixtures.sample_deleted_conversation())

      assert {:ok, deleted} = Conversations.delete(client(), "conv_test_123")
      assert deleted["deleted"] == true

      conn = assert_stubbed_request("DELETE", "/v1/conversations/conv_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Conversations.delete(client(), "conv_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # create_items/4 — POST /conversations/{conversation_id}/items
  # ---------------------------------------------------------------------------

  describe "create_items/4 (POST /conversations/{conversation_id}/items)" do
    test "appends items to a conversation" do
      stub_json(200, Fixtures.sample_conversation_item())

      params = %{
        "items" => [%{"type" => "message", "role" => "user", "content" => "Say hi"}]
      }

      assert {:ok, item} = Conversations.create_items(client(), "conv_test_123", params)
      assert item["id"] == "item_test_123"

      conn = assert_stubbed_request("POST", "/v1/conversations/conv_test_123/items")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      params = %{"items" => [%{"type" => "message", "role" => "user", "content" => "Hi"}]}

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Conversations.create_items(client(), "conv_missing", params)
    end
  end

  # ---------------------------------------------------------------------------
  # list_items/3 — GET /conversations/{conversation_id}/items
  # ---------------------------------------------------------------------------

  describe "list_items/3 (GET /conversations/{conversation_id}/items)" do
    test "lists the items of a conversation" do
      stub_json(200, Fixtures.sample_conversation_items())

      assert {:ok, list} = Conversations.list_items(client(), "conv_test_123")
      assert list["object"] == "list"
      assert [%{"id" => "item_test_123"}] = list["data"]

      conn = assert_stubbed_request("GET", "/v1/conversations/conv_test_123/items")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "returns an empty item list for a conversation with no items" do
      stub_json(200, Fixtures.sample_empty_conversation_items())

      assert {:ok, list} = Conversations.list_items(client(), "conv_test_123")
      assert list["data"] == []
      assert list["has_more"] == false
      assert list["first_id"] == nil
      assert list["last_id"] == nil
    end

    test "forwards pagination cursors and the include picker" do
      stub_json(200, Fixtures.sample_conversation_items())

      assert {:ok, _list} =
               Conversations.list_items(client(), "conv_test_123",
                 params: [
                   after: "item_cursor_1",
                   limit: 10,
                   order: "desc",
                   include: ["message_input_items"]
                 ]
               )

      conn = assert_stubbed_request("GET", "/v1/conversations/conv_test_123/items")

      assert conn.query_string =~ "after=item_cursor_1"
      assert conn.query_string =~ "limit=10"
      assert conn.query_string =~ "order=desc"
      assert conn.query_string =~ "include=message_input_items"
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Conversations.list_items(client(), "conv_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # get_item/4 — GET /conversations/{conversation_id}/items/{item_id}
  # ---------------------------------------------------------------------------

  describe "get_item/4 (GET /conversations/{conversation_id}/items/{item_id})" do
    test "retrieves a conversation item" do
      stub_json(200, Fixtures.sample_conversation_item())

      assert {:ok, item} = Conversations.get_item(client(), "conv_test_123", "item_test_123")
      assert item["id"] == "item_test_123"

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/conversations/conv_test_123/items/item_test_123"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Conversations.get_item(client(), "conv_missing", "item_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # delete_item/4 — DELETE /conversations/{conversation_id}/items/{item_id}
  # ---------------------------------------------------------------------------

  describe "delete_item/4 (DELETE /conversations/{conversation_id}/items/{item_id})" do
    test "deletes a conversation item" do
      stub_json(200, Fixtures.sample_deleted_conversation_item())

      assert {:ok, deleted} =
               Conversations.delete_item(client(), "conv_test_123", "item_test_123")

      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request(
          "DELETE",
          "/v1/conversations/conv_test_123/items/item_test_123"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Conversations.delete_item(client(), "conv_missing", "item_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # Options: headers, per-request org/project overrides
  # ---------------------------------------------------------------------------

  describe "options" do
    test "forwards :headers and client-level organization/project headers" do
      stub_json(200, Fixtures.sample_conversation())

      client = client(organization: "org_client", project: "proj_client")

      assert {:ok, _conversation} =
               Conversations.list_items(client, "conv_test_123",
                 headers: [{"x-custom", "yes"}],
                 params: [limit: 5]
               )

      conn = assert_stubbed_request("GET", "/v1/conversations/conv_test_123/items")
      assert {"x-custom", "yes"} in conn.req_headers
      assert {"openai-organization", "org_client"} in conn.req_headers
      assert {"openai-project", "proj_client"} in conn.req_headers
      assert conn.query_string =~ "limit=5"
    end

    test "per-request :organization and :project override the client headers" do
      stub_json(200, Fixtures.sample_conversation())

      client = client(organization: "org_client", project: "proj_client")

      assert {:ok, _conversation} =
               Conversations.retrieve(client, "conv_test_123",
                 organization: "org_override",
                 project: "proj_override"
               )

      conn = assert_stubbed_request("GET", "/v1/conversations/conv_test_123")

      # The per-request options win over the client-level ones.
      assert {"openai-organization", "org_override"} in conn.req_headers
      assert {"openai-project", "proj_override"} in conn.req_headers

      refute Enum.any?(conn.req_headers, fn {name, value} ->
               name in ["openai-organization", "openai-project"] and
                 value in ["org_client", "proj_client"]
             end)
    end
  end
end

defmodule ExOpenAI.Agents.SessionsTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Agents.Sessions
  alias ExOpenAI.{Error, Fixtures}

  @stub_name :agents_sessions_test_stub

  doctest Sessions

  @session_id "sess_test_123"
  @artifact_id "artifact_test_123"
  @turn_id "turn_test_123"
  @subagent_id "subagent_test_123"
  @outcome_id "outcome_test_123"
  @evaluation_id "evaluation_test_123"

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

  # Responds with a raw body of the given content type (artifact content —
  # binaries, files...), bypassing JSON decoding.
  defp stub_raw(status, content_type, body) do
    Req.Test.stub(@stub_name, fn conn ->
      send(self(), {:stubbed_request, conn})

      conn
      |> Plug.Conn.put_resp_content_type(content_type)
      |> Plug.Conn.send_resp(status, body)
    end)
  end

  # Streams `events` as an SSE body (chunked, one `data:` frame per event
  # plus the terminal `[DONE]` frame).
  defp stub_sse(events) do
    stub_sse_wire(Fixtures.sample_agent_session_events_wire(events))
  end

  defp stub_sse_wire(wire) do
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

  defp has_idempotency_key?(conn) do
    Enum.any?(conn.req_headers, fn {name, _value} -> name == "idempotency-key" end)
  end

  # ---------------------------------------------------------------------------
  # list/2 — GET /agents/sessions
  # ---------------------------------------------------------------------------

  describe "list/2 (GET /agents/sessions)" do
    test "lists sessions" do
      stub_json(200, Fixtures.sample_agent_sessions_list())

      assert {:ok, result} = Sessions.list(client())
      assert result["object"] == "list"
      assert [%{"id" => @session_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/agents/sessions")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "forwards pagination params and list values" do
      stub_json(200, Fixtures.sample_agent_sessions_list())

      assert {:ok, _result} =
               Sessions.list(client(), params: [after: ["sess_a", "sess_b"], limit: 20])

      conn = assert_stubbed_request("GET", "/v1/agents/sessions")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert conn.query_string =~ "after=sess_a"
      assert conn.query_string =~ "after=sess_b"
      assert conn.query_string =~ "limit=20"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} = Sessions.list(client())

      _conn = assert_stubbed_request("GET", "/v1/agents/sessions")
    end
  end

  # ---------------------------------------------------------------------------
  # create/3 — POST /agents/sessions
  # ---------------------------------------------------------------------------

  describe "create/3 (POST /agents/sessions)" do
    test "creates a session" do
      stub_json(200, Fixtures.sample_agent_session())

      params = %{
        "agent" => "agent_test_123",
        "input" => "Summarize this chart note."
      }

      assert {:ok, session} = Sessions.create(client(), params)

      # A fresh session runs until it completes.
      assert session["status"] == "in_progress"

      conn = assert_stubbed_request("POST", "/v1/agents/sessions")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 400 for an invalid body to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_agent_create_error())

      assert {:error, %Error{status: 400, reason: :api_error} = error} =
               Sessions.create(client(), %{"input" => "hi"})

      assert error.message == "Missing required parameter: model"
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve/3 — GET /agents/sessions/{session_id}
  # ---------------------------------------------------------------------------

  describe "retrieve/3 (GET /agents/sessions/{session_id})" do
    test "retrieves a session" do
      stub_json(200, Fixtures.sample_agent_session())

      assert {:ok, session} = Sessions.retrieve(client(), @session_id)
      assert session["id"] == @session_id
      assert session["status"] == "in_progress"

      conn = assert_stubbed_request("GET", "/v1/agents/sessions/sess_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Sessions.retrieve(client(), "sess_0")

      conn = assert_stubbed_request("GET", "/v1/agents/sessions/sess_0")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # update/4 — POST /agents/sessions/{session_id}
  # ---------------------------------------------------------------------------

  describe "update/4 (POST /agents/sessions/{session_id})" do
    test "updates a session" do
      stub_json(200, Fixtures.sample_agent_session())

      params = %{"metadata" => %{"tag" => "x"}}

      assert {:ok, session} = Sessions.update(client(), @session_id, params)
      assert session["id"] == @session_id

      conn = assert_stubbed_request("POST", "/v1/agents/sessions/sess_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Sessions.update(client(), "sess_0", %{"metadata" => %{}})
    end
  end

  # ---------------------------------------------------------------------------
  # delete/3 — DELETE /agents/sessions/{session_id}
  # ---------------------------------------------------------------------------

  describe "delete/3 (DELETE /agents/sessions/{session_id})" do
    test "deletes a session" do
      stub_json(200, Fixtures.sample_deleted_agent_session())

      assert {:ok, deleted} = Sessions.delete(client(), @session_id)
      assert deleted["object"] == "agent.session.deleted"
      assert deleted["deleted"] == true

      conn = assert_stubbed_request("DELETE", "/v1/agents/sessions/sess_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_body(conn) == ""
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = Sessions.delete(client(), "sess_0")
    end
  end

  # ---------------------------------------------------------------------------
  # list_artifacts/3 — GET /agents/sessions/{session_id}/artifacts
  # ---------------------------------------------------------------------------

  describe "list_artifacts/3 (GET /agents/sessions/{session_id}/artifacts)" do
    test "lists session artifacts" do
      stub_json(200, Fixtures.sample_agent_session_artifacts_list())

      assert {:ok, result} = Sessions.list_artifacts(client(), @session_id)
      assert [%{"id" => @artifact_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/agents/sessions/sess_test_123/artifacts")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = Sessions.list_artifacts(client(), "sess_0")
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_artifact/4 — GET .../artifacts/{artifact_id}
  # ---------------------------------------------------------------------------

  describe "retrieve_artifact/4 (GET /agents/sessions/{session_id}/artifacts/{artifact_id})" do
    test "retrieves an artifact" do
      stub_json(200, Fixtures.sample_agent_session_artifact())

      assert {:ok, artifact} = Sessions.retrieve_artifact(client(), @session_id, @artifact_id)
      assert artifact["filename"] == "report.png"
      assert artifact["content_type"] == "image/png"

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/agents/sessions/sess_test_123/artifacts/artifact_test_123"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Sessions.retrieve_artifact(client(), "sess_0", "artifact_0")
    end
  end

  # ---------------------------------------------------------------------------
  # delete_artifact/4 — DELETE .../artifacts/{artifact_id}
  # ---------------------------------------------------------------------------

  describe "delete_artifact/4 (DELETE /agents/sessions/{session_id}/artifacts/{artifact_id})" do
    test "deletes an artifact" do
      stub_json(200, Fixtures.sample_deleted_agent_session_artifact())

      assert {:ok, deleted} = Sessions.delete_artifact(client(), @session_id, @artifact_id)
      assert deleted["object"] == "agent.session.artifact.deleted"
      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request(
          "DELETE",
          "/v1/agents/sessions/sess_test_123/artifacts/artifact_test_123"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_body(conn) == ""
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Sessions.delete_artifact(client(), "sess_0", "artifact_0")
    end
  end

  # ---------------------------------------------------------------------------
  # artifact_content/4 — GET .../artifacts/{artifact_id}/content (raw bytes)
  # ---------------------------------------------------------------------------

  describe "artifact_content/4 (GET .../artifacts/{artifact_id}/content)" do
    test "returns the artifact content as raw bytes, undecoded" do
      stub_raw(200, "image/png", Fixtures.sample_agent_artifact_content())

      assert {:ok, bytes} = Sessions.artifact_content(client(), @session_id, @artifact_id)

      # Raw bytes come back exactly as sent — never JSON-decoded.
      assert bytes == <<0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A>>

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/agents/sessions/sess_test_123/artifacts/artifact_test_123/content"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Sessions.artifact_content(client(), "sess_0", "artifact_0")

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/agents/sessions/sess_0/artifacts/artifact_0/content"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # list_events/3 — GET /agents/sessions/{session_id}/events (SSE)
  # ---------------------------------------------------------------------------

  describe "list_events/3 (GET /agents/sessions/{session_id}/events)" do
    test "delivers each SSE event to the callback and returns :ok" do
      stub_sse([
        Fixtures.sample_agent_session_event("session.created"),
        Fixtures.sample_agent_session_event("session.message.delta"),
        Fixtures.sample_agent_session_event("session.completed")
      ])

      parent = self()

      assert :ok =
               Sessions.list_events(client(), @session_id,
                 callback: fn event -> send(parent, {:event, event}) end
               )

      assert_receive {:event, %{"type" => "session.created"}}
      assert_receive {:event, %{"type" => "session.message.delta"}}
      assert_receive {:event, %{"type" => "session.completed"}}

      conn = assert_stubbed_request("GET", "/v1/agents/sessions/sess_test_123/events")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "buffers and returns all events without a callback" do
      stub_sse([
        Fixtures.sample_agent_session_event("session.created"),
        Fixtures.sample_agent_session_event("session.completed")
      ])

      assert {:ok, events} = Sessions.list_events(client(), @session_id)

      assert Enum.map(events, & &1["type"]) == ["session.created", "session.completed"]

      conn = assert_stubbed_request("GET", "/v1/agents/sessions/sess_test_123/events")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "merges extra query parameters into the streaming request" do
      stub_sse([Fixtures.sample_agent_session_event("session.created")])

      parent = self()

      assert :ok =
               Sessions.list_events(client(), @session_id,
                 callback: fn event -> send(parent, {:event, event}) end,
                 params: [include: ["session.snapshot"]]
               )

      assert_receive {:event, %{"type" => "session.created"}}

      conn = assert_stubbed_request("GET", "/v1/agents/sessions/sess_test_123/events")
      assert conn.query_string =~ "include=session.snapshot"
    end

    test "maps an HTTP error status before the stream starts" do
      stub_json(429, Fixtures.sample_rate_limit_error())

      assert {:error, %Error{status: 429, reason: :rate_limited}} =
               Sessions.list_events(client(), @session_id, callback: fn _event -> :ok end)
    end

    test "maps an HTTP error in the buffered form too" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Sessions.list_events(client(), "sess_0")
    end

    test "propagates transport errors as {:error, reason}" do
      Req.Test.stub(@stub_name, fn conn ->
        Req.Test.transport_error(conn, :timeout)
      end)

      assert {:error, %Req.TransportError{reason: :timeout}} =
               Sessions.list_events(client(), @session_id, callback: fn _event -> :ok end)
    end

    test "raises when :callback is not a function of arity 1" do
      assert_raise ArgumentError, ~r/arity 1/, fn ->
        Sessions.list_events(client(), @session_id, callback: :not_a_function)
      end
    end
  end

  # ---------------------------------------------------------------------------
  # create_events/4 — POST /agents/sessions/{session_id}/events (Idempotency-Key)
  # ---------------------------------------------------------------------------

  describe "create_events/4 (POST /agents/sessions/{session_id}/events)" do
    test "creates input events" do
      stub_json(200, Fixtures.sample_agent_session_events_result())

      params = %{
        "events" => [%{"type" => "message", "text" => "And a follow-up?"}]
      }

      assert {:ok, result} = Sessions.create_events(client(), @session_id, params)
      assert [%{"accepted" => true}] = result["data"]

      conn = assert_stubbed_request("POST", "/v1/agents/sessions/sess_test_123/events")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "sends the Idempotency-Key header when one is provided" do
      stub_json(200, Fixtures.sample_agent_session_events_result())

      assert {:ok, _result} =
               Sessions.create_events(client(), @session_id, %{"events" => []},
                 idempotency_key: "sess-events-0001"
               )

      conn = assert_stubbed_request("POST", "/v1/agents/sessions/sess_test_123/events")

      assert {"idempotency-key", "sess-events-0001"} in conn.req_headers
      assert has_idempotency_key?(conn)
    end

    test "omits the Idempotency-Key header when none is provided" do
      stub_json(200, Fixtures.sample_agent_session_events_result())

      assert {:ok, _result} = Sessions.create_events(client(), @session_id, %{"events" => []})

      conn = assert_stubbed_request("POST", "/v1/agents/sessions/sess_test_123/events")
      refute has_idempotency_key?(conn)
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Sessions.create_events(client(), "sess_0", %{"events" => []})
    end
  end

  # ---------------------------------------------------------------------------
  # list_items/3 — GET /agents/sessions/{session_id}/items
  # ---------------------------------------------------------------------------

  describe "list_items/3 (GET /agents/sessions/{session_id}/items)" do
    test "lists session items" do
      stub_json(200, Fixtures.sample_agent_session_items_list())

      assert {:ok, result} = Sessions.list_items(client(), @session_id)
      assert [%{"id" => "item_test_123"}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/agents/sessions/sess_test_123/items")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = Sessions.list_items(client(), "sess_0")
    end
  end

  # ---------------------------------------------------------------------------
  # list_outcome_evaluations/4 — GET .../outcomes/{outcome_id}/evaluations
  # ---------------------------------------------------------------------------

  describe "list_outcome_evaluations/4 (GET .../outcomes/{outcome_id}/evaluations)" do
    test "lists outcome evaluations" do
      stub_json(200, Fixtures.sample_agent_session_outcome_evaluations_list())

      assert {:ok, result} = Sessions.list_outcome_evaluations(client(), @session_id, @outcome_id)
      assert [%{"id" => "evaluation_test_123"}] = result["data"]

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/agents/sessions/sess_test_123/outcomes/outcome_test_123/evaluations"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Sessions.list_outcome_evaluations(client(), "sess_0", "outcome_0")
    end
  end

  # ---------------------------------------------------------------------------
  # get_outcome_evaluation/5 — GET .../evaluations/{evaluation_id}
  # ---------------------------------------------------------------------------

  describe "get_outcome_evaluation/5 (GET .../evaluations/{evaluation_id})" do
    test "gets an outcome evaluation" do
      stub_json(200, Fixtures.sample_agent_session_outcome_evaluation())

      assert {:ok, evaluation} =
               Sessions.get_outcome_evaluation(client(), @session_id, @outcome_id, @evaluation_id)

      assert evaluation["passed"] == true
      assert evaluation["score"] == 0.92

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/agents/sessions/sess_test_123/outcomes/outcome_test_123/evaluations/evaluation_test_123"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Sessions.get_outcome_evaluation(client(), "sess_0", "outcome_0", "evaluation_0")
    end
  end

  # ---------------------------------------------------------------------------
  # list_traces/3 — GET /agents/sessions/{session_id}/traces
  # ---------------------------------------------------------------------------

  describe "list_traces/3 (GET /agents/sessions/{session_id}/traces)" do
    test "lists session traces" do
      stub_json(200, Fixtures.sample_agent_session_traces_list())

      assert {:ok, result} = Sessions.list_traces(client(), @session_id)
      assert [%{"id" => "trace_test_123"}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/agents/sessions/sess_test_123/traces")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = Sessions.list_traces(client(), "sess_0")
    end
  end

  # ---------------------------------------------------------------------------
  # list_turns/3 — GET /agents/sessions/{session_id}/turns
  # ---------------------------------------------------------------------------

  describe "list_turns/3 (GET /agents/sessions/{session_id}/turns)" do
    test "lists session turns" do
      stub_json(200, Fixtures.sample_agent_session_turns_list())

      assert {:ok, result} = Sessions.list_turns(client(), @session_id)
      assert [%{"id" => "turn_test_123"}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/agents/sessions/sess_test_123/turns")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = Sessions.list_turns(client(), "sess_0")
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_turn/4 — GET .../turns/{turn_id}
  # ---------------------------------------------------------------------------

  describe "retrieve_turn/4 (GET /agents/sessions/{session_id}/turns/{turn_id})" do
    test "retrieves a turn" do
      stub_json(200, Fixtures.sample_agent_session_turn())

      assert {:ok, turn} = Sessions.retrieve_turn(client(), @session_id, @turn_id)
      assert turn["id"] == @turn_id

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/agents/sessions/sess_test_123/turns/turn_test_123"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Sessions.retrieve_turn(client(), "sess_0", "turn_0")
    end
  end

  # ---------------------------------------------------------------------------
  # list_turn_items/4 — GET .../turns/{turn_id}/items
  # ---------------------------------------------------------------------------

  describe "list_turn_items/4 (GET .../turns/{turn_id}/items)" do
    test "lists turn items" do
      stub_json(200, Fixtures.sample_agent_session_items_list())

      assert {:ok, result} = Sessions.list_turn_items(client(), @session_id, @turn_id)
      assert [%{"id" => "item_test_123"}] = result["data"]

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/agents/sessions/sess_test_123/turns/turn_test_123/items"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Sessions.list_turn_items(client(), "sess_0", "turn_0")
    end
  end

  # ---------------------------------------------------------------------------
  # list_subagents/3 — GET /agents/sessions/{session_id}/subagents
  # ---------------------------------------------------------------------------

  describe "list_subagents/3 (GET /agents/sessions/{session_id}/subagents)" do
    test "lists session subagents" do
      stub_json(200, Fixtures.sample_agent_subagents_list())

      assert {:ok, result} = Sessions.list_subagents(client(), @session_id)
      assert [%{"id" => "subagent_test_123"}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/agents/sessions/sess_test_123/subagents")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = Sessions.list_subagents(client(), "sess_0")
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_subagent/4 — GET .../subagents/{subagent_id}
  # ---------------------------------------------------------------------------

  describe "retrieve_subagent/4 (GET .../subagents/{subagent_id})" do
    test "retrieves a subagent" do
      stub_json(200, Fixtures.sample_agent_subagent())

      assert {:ok, subagent} = Sessions.retrieve_subagent(client(), @session_id, @subagent_id)
      assert subagent["id"] == @subagent_id
      assert subagent["status"] == "running"

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/agents/sessions/sess_test_123/subagents/subagent_test_123"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Sessions.retrieve_subagent(client(), "sess_0", "subagent_0")
    end
  end

  # ---------------------------------------------------------------------------
  # list_subagent_items/4 — GET .../subagents/{subagent_id}/items
  # ---------------------------------------------------------------------------

  describe "list_subagent_items/4 (GET .../subagents/{subagent_id}/items)" do
    test "lists subagent items" do
      stub_json(200, Fixtures.sample_agent_session_items_list())

      assert {:ok, result} = Sessions.list_subagent_items(client(), @session_id, @subagent_id)
      assert [%{"id" => "item_test_123"}] = result["data"]

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/agents/sessions/sess_test_123/subagents/subagent_test_123/items"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Sessions.list_subagent_items(client(), "sess_0", "subagent_0")
    end
  end

  # ---------------------------------------------------------------------------
  # list_subagent_turns/4 — GET .../subagents/{subagent_id}/turns
  # ---------------------------------------------------------------------------

  describe "list_subagent_turns/4 (GET .../subagents/{subagent_id}/turns)" do
    test "lists subagent turns" do
      stub_json(200, Fixtures.sample_agent_subagent_turns_list())

      assert {:ok, result} = Sessions.list_subagent_turns(client(), @session_id, @subagent_id)
      assert [%{"id" => "turn_test_456"}] = result["data"]

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/agents/sessions/sess_test_123/subagents/subagent_test_123/turns"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Sessions.list_subagent_turns(client(), "sess_0", "subagent_0")
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_subagent_turn/5 — GET .../turns/{turn_id}
  # ---------------------------------------------------------------------------

  describe "retrieve_subagent_turn/5 (GET .../subagents/{subagent_id}/turns/{turn_id})" do
    test "retrieves a subagent turn" do
      stub_json(200, Fixtures.sample_agent_subagent_turn())

      assert {:ok, turn} =
               Sessions.retrieve_subagent_turn(
                 client(),
                 @session_id,
                 @subagent_id,
                 "turn_test_456"
               )

      assert turn["id"] == "turn_test_456"

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/agents/sessions/sess_test_123/subagents/subagent_test_123/turns/turn_test_456"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Sessions.retrieve_subagent_turn(client(), "sess_0", "subagent_0", "turn_0")
    end
  end

  # ---------------------------------------------------------------------------
  # list_subagent_turn_items/5 — GET .../turns/{turn_id}/items
  # ---------------------------------------------------------------------------

  describe "list_subagent_turn_items/5 (GET .../turns/{turn_id}/items)" do
    test "lists subagent turn items" do
      stub_json(200, Fixtures.sample_agent_session_items_list())

      assert {:ok, result} =
               Sessions.list_subagent_turn_items(client(), @session_id, @subagent_id, @turn_id)

      assert [%{"id" => "item_test_123"}] = result["data"]

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/agents/sessions/sess_test_123/subagents/subagent_test_123/turns/turn_test_123/items"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Sessions.list_subagent_turn_items(client(), "sess_0", "subagent_0", "turn_0")
    end
  end

  # ---------------------------------------------------------------------------
  # Per-request options
  # ---------------------------------------------------------------------------

  describe "per-request options" do
    test "forwards :headers plus organization and project overrides" do
      stub_json(200, Fixtures.sample_agent_sessions_list())

      opts = [
        headers: [{"x-trace", "1"}],
        organization: "org_per_request",
        project: "proj_per_request"
      ]

      assert {:ok, _sessions} = Sessions.list(client(), opts)

      conn = assert_stubbed_request("GET", "/v1/agents/sessions")

      assert {"x-trace", "1"} in conn.req_headers
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
    end
  end
end

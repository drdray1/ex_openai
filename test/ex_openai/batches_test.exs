defmodule ExOpenAI.BatchesTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.{Batches, Error, Fixtures}

  @stub_name :batches_test_stub

  doctest Batches

  @batch_id "batch_test_123"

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
  # create/3 — POST /batches
  # ---------------------------------------------------------------------------

  describe "create/3 (POST /batches)" do
    test "creates a batch" do
      stub_json(200, Fixtures.sample_batch("in_progress"))

      params = %{
        "input_file_id" => "file_test_456",
        "endpoint" => "/v1/chat/completions",
        "completion_window" => "24h",
        "metadata" => %{"team" => "evals"}
      }

      assert {:ok, batch} = Batches.create(client(), params)

      # The batch runs asynchronously: a new batch is "in_progress".
      assert batch["status"] == "in_progress"
      assert batch["endpoint"] == "/v1/chat/completions"

      conn = assert_stubbed_request("POST", "/v1/batches")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 400 for an invalid body to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_batch_create_error())

      assert {:error, %Error{status: 400, reason: :api_error} = error} =
               Batches.create(client(), %{"input_file_id" => "file_x"})

      assert error.message == "Missing required parameter: completion_window"

      conn = assert_stubbed_request("POST", "/v1/batches")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{reason: :unauthorized}} =
               Batches.create(client(), %{
                 "input_file_id" => "file_x",
                 "endpoint" => "/v1/chat/completions",
                 "completion_window" => "24h"
               })
    end
  end

  # ---------------------------------------------------------------------------
  # list/2 — GET /batches
  # ---------------------------------------------------------------------------

  describe "list/2 (GET /batches)" do
    test "lists batches" do
      stub_json(200, Fixtures.sample_batches_list())

      assert {:ok, result} = Batches.list(client())
      assert result["object"] == "list"
      assert [%{"id" => @batch_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/batches")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert conn.query_string == ""
    end

    test "forwards after and limit pagination params" do
      stub_json(200, Fixtures.sample_batches_page())

      assert {:ok, result} = Batches.list(client(), params: [after: "batch_before", limit: 20])

      assert [%{"id" => "batch_test_456"}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/batches")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert conn.query_string =~ "after=batch_before"
      assert conn.query_string =~ "limit=20"
    end

    test "expands list-valued params into repeated query keys" do
      stub_json(200, Fixtures.sample_batches_list())

      assert {:ok, _result} = Batches.list(client(), params: [after: ["batch_a", "batch_b"]])

      conn = assert_stubbed_request("GET", "/v1/batches")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert conn.query_string =~ "after=batch_a"
      assert conn.query_string =~ "after=batch_b"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} = Batches.list(client())

      _conn = assert_stubbed_request("GET", "/v1/batches")
    end
  end

  # ---------------------------------------------------------------------------
  # get/3 — GET /batches/{batch_id}
  # ---------------------------------------------------------------------------

  describe "get/3 (GET /batches/{batch_id})" do
    test "retrieves a batch" do
      stub_json(200, Fixtures.sample_completed_batch())

      assert {:ok, batch} = Batches.get(client(), @batch_id)
      assert batch["id"] == @batch_id
      assert batch["status"] == "completed"
      assert batch["result_file_id"] == "file_test_789"

      conn = assert_stubbed_request("GET", "/v1/batches/batch_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "polls an in-progress batch until it completes" do
      client = client()

      # First poll: the batch is still running.
      stub_json(200, Fixtures.sample_batch("in_progress"))
      assert {:ok, batch} = Batches.get(client, @batch_id)
      assert batch["status"] == "in_progress"

      conn = assert_stubbed_request("GET", "/v1/batches/batch_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      # Second poll: the batch finished.
      stub_json(200, Fixtures.sample_completed_batch())
      assert {:ok, batch} = Batches.get(client, @batch_id)
      assert batch["status"] == "completed"
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} = Batches.get(client(), "batch_0")

      conn = assert_stubbed_request("GET", "/v1/batches/batch_0")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # cancel/3 — POST /batches/{batch_id}/cancel
  # ---------------------------------------------------------------------------

  describe "cancel/3 (POST /batches/{batch_id}/cancel)" do
    test "cancels an in-progress batch" do
      stub_json(200, Fixtures.sample_batch("cancelled"))

      assert {:ok, batch} = Batches.cancel(client(), @batch_id)
      assert batch["status"] == "cancelled"

      conn = assert_stubbed_request("POST", "/v1/batches/batch_test_123/cancel")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      # The cancel endpoint takes no body.
      assert read_body(conn) == ""
    end

    test "maps a 400 for a batch that already completed" do
      stub_json(400, Fixtures.sample_batch_cancel_error())

      assert {:error, %Error{status: 400, reason: :api_error} = error} =
               Batches.cancel(client(), @batch_id)

      assert error.message =~ "already in a terminal state"

      conn = assert_stubbed_request("POST", "/v1/batches/batch_test_123/cancel")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = Batches.cancel(client(), "batch_0")

      conn = assert_stubbed_request("POST", "/v1/batches/batch_0/cancel")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # await/3 — polling helper
  # ---------------------------------------------------------------------------

  describe "await/3 (polling helper)" do
    test "polls until the batch reaches a terminal status" do
      client = client()

      # The stub runs in the test process: serve "in_progress" on the
      # first poll and a completed batch on every poll after.
      Process.put(:batch_poll_count, 0)

      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})
        count = Process.get(:batch_poll_count) + 1
        Process.put(:batch_poll_count, count)

        if count == 1 do
          Req.Test.json(conn, Fixtures.sample_batch("in_progress"))
        else
          Req.Test.json(conn, Fixtures.sample_completed_batch())
        end
      end)

      assert {:ok, batch} = Batches.await(client, @batch_id, poll_interval: 0)
      assert batch["status"] == "completed"
      assert batch["result_file_id"] == "file_test_789"

      assert Process.get(:batch_poll_count) == 2

      conn = assert_stubbed_request("GET", "/v1/batches/batch_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "stops at other terminal statuses (failed, expired, cancelled)" do
      for status <- ~w(failed expired cancelled) do
        stub_json(200, Fixtures.sample_batch(status))

        assert {:ok, batch} = Batches.await(client(), @batch_id, poll_interval: 0, timeout: 0)
        assert batch["status"] == status
      end
    end

    test "returns the last non-terminal batch when the timeout elapses" do
      stub_json(200, Fixtures.sample_batch("in_progress"))

      assert {:ok, batch} = Batches.await(client(), @batch_id, poll_interval: 0, timeout: 0)
      assert batch["status"] == "in_progress"

      _conn = assert_stubbed_request("GET", "/v1/batches/batch_test_123")
    end

    test "returns the API error from the poll that failed" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = Batches.await(client(), "batch_0")
    end
  end

  # ---------------------------------------------------------------------------
  # Per-request options
  # ---------------------------------------------------------------------------

  describe "per-request options" do
    test "forwards :headers plus organization and project overrides" do
      stub_json(200, Fixtures.sample_batches_list())

      opts = [
        headers: [{"x-trace", "1"}],
        organization: "org_per_request",
        project: "proj_per_request"
      ]

      assert {:ok, _batches} = Batches.list(client(), opts)

      conn = assert_stubbed_request("GET", "/v1/batches")

      assert {"x-trace", "1"} in conn.req_headers
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
    end

    test "client-level organization and project headers are set per client" do
      stub_json(200, Fixtures.sample_batches_list())

      client = client(organization: "org_client", project: "proj_client")

      assert {:ok, _batches} = Batches.list(client)

      conn = assert_stubbed_request("GET", "/v1/batches")

      assert {"openai-organization", "org_client"} in conn.req_headers
      assert {"openai-project", "proj_client"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # Extraction helper
  # ---------------------------------------------------------------------------

  describe "extract_batches/1" do
    test "reads data-keyed responses only" do
      assert [%{"id" => "batch_1"}] = Batches.extract_batches(%{"data" => [%{"id" => "batch_1"}]})

      assert Batches.extract_batches(%{}) == []
      assert Batches.extract_batches(%{"data" => "not-a-list"}) == []
    end
  end

  # The doctest examples cover the simple cases; this exercises the
  # guard-protected paths of every endpoint with the exact path shapes.
  describe "path shapes" do
    test "every function builds its exact path" do
      calls = [
        {Batches, :create, [client(), %{}]},
        {Batches, :list, [client()]},
        {Batches, :get, [client(), "batch_x"]},
        {Batches, :cancel, [client(), "batch_x"]}
      ]

      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.send_resp(200, Jason.encode!(Fixtures.sample_batch()))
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
               "POST /v1/batches",
               "GET /v1/batches",
               "GET /v1/batches/batch_x",
               "POST /v1/batches/batch_x/cancel"
             ]

      refute_received {:stubbed_request, _}
    end
  end
end

defmodule ExOpenAI.Agents.EnvironmentsTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Agents.Environments
  alias ExOpenAI.{Error, Fixtures}

  @stub_name :agents_environments_test_stub

  doctest Environments

  @environment_id "env_test_123"
  @template_id "env_tpl_test_123"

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

  defp has_idempotency_key?(conn) do
    Enum.any?(conn.req_headers, fn {name, _value} -> name == "idempotency-key" end)
  end

  # ---------------------------------------------------------------------------
  # list/2 — GET /agents/environments
  # ---------------------------------------------------------------------------

  describe "list/2 (GET /agents/environments)" do
    test "lists environments" do
      stub_json(200, Fixtures.sample_agent_environments_list())

      assert {:ok, result} = Environments.list(client())
      assert result["object"] == "list"
      assert [%{"id" => @environment_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/agents/environments")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "forwards pagination params and list values" do
      stub_json(200, Fixtures.sample_agent_environments_list())

      assert {:ok, _result} =
               Environments.list(client(),
                 params: [after: ["env_before_x", "env_before_y"], limit: 20]
               )

      conn = assert_stubbed_request("GET", "/v1/agents/environments")
      assert conn.query_string =~ "after=env_before_x"
      assert conn.query_string =~ "after=env_before_y"
      assert conn.query_string =~ "limit=20"
    end

    test "maps a 404 error to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = Environments.list(client())
    end
  end

  # ---------------------------------------------------------------------------
  # create/3 — POST /agents/environments (Idempotency-Key)
  # ---------------------------------------------------------------------------

  describe "create/3 (POST /agents/environments)" do
    test "creates an environment" do
      stub_json(200, Fixtures.sample_agent_environment())

      params = %{"name" => "research-sandbox"}

      assert {:ok, environment} = Environments.create(client(), params)
      assert environment["id"] == @environment_id

      conn = assert_stubbed_request("POST", "/v1/agents/environments")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "sends the Idempotency-Key header when one is provided" do
      stub_json(200, Fixtures.sample_agent_environment())

      assert {:ok, _environment} =
               Environments.create(client(), %{"name" => "research-sandbox"},
                 idempotency_key: "create-env-0001"
               )

      conn = assert_stubbed_request("POST", "/v1/agents/environments")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"idempotency-key", "create-env-0001"} in conn.req_headers
      assert has_idempotency_key?(conn)
    end

    test "omits the Idempotency-Key header when none is provided" do
      stub_json(200, Fixtures.sample_agent_environment())

      assert {:ok, _environment} = Environments.create(client(), %{"name" => "research-sandbox"})

      conn = assert_stubbed_request("POST", "/v1/agents/environments")
      refute has_idempotency_key?(conn)
    end

    test "maps a 400 for an invalid body to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_agent_create_error())

      assert {:error, %Error{status: 400, reason: :api_error} = error} =
               Environments.create(client(), %{})

      assert error.message =~ "Missing required parameter"

      conn = assert_stubbed_request("POST", "/v1/agents/environments")
      assert has_idempotency_key?(conn) == false
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve/3 — GET /agents/environments/{environment_id}
  # ---------------------------------------------------------------------------

  describe "retrieve/3 (GET /agents/environments/{environment_id})" do
    test "retrieves an environment" do
      stub_json(200, Fixtures.sample_agent_environment())

      assert {:ok, environment} = Environments.retrieve(client(), @environment_id)
      assert environment["id"] == @environment_id
      assert environment["name"] == "research-sandbox"

      conn = assert_stubbed_request("GET", "/v1/agents/environments/env_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Environments.retrieve(client(), "env_0")

      conn = assert_stubbed_request("GET", "/v1/agents/environments/env_0")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # list_files/3 — GET /agents/environments/{environment_id}/files
  # ---------------------------------------------------------------------------

  describe "list_files/3 (GET /agents/environments/{environment_id}/files)" do
    test "lists environment files" do
      stub_json(200, Fixtures.sample_agent_environment_files_list())

      assert {:ok, result} = Environments.list_files(client(), @environment_id)
      assert [%{"id" => "env_file_test_123"}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/agents/environments/env_test_123/files")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = Environments.list_files(client(), "env_0")

      conn = assert_stubbed_request("GET", "/v1/agents/environments/env_0/files")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # create_file/4 — POST /agents/environments/{environment_id}/files
  # ---------------------------------------------------------------------------

  describe "create_file/4 (POST /agents/environments/{environment_id}/files)" do
    test "writes an environment file" do
      stub_json(200, Fixtures.sample_agent_environment_file())

      params = %{"path" => "notes.txt", "content" => "hello"}

      assert {:ok, file} = Environments.create_file(client(), @environment_id, params)
      assert file["path"] == "notes.txt"

      conn = assert_stubbed_request("POST", "/v1/agents/environments/env_test_123/files")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Environments.create_file(client(), "env_0", %{"path" => "notes.txt"})
    end
  end

  # ---------------------------------------------------------------------------
  # list_templates/2 — GET /agents/environments/templates
  #
  # The static `templates` segment must not be confused with
  # {environment_id}: these paths never contain one.
  # ---------------------------------------------------------------------------

  describe "list_templates/2 (GET /agents/environments/templates)" do
    test "lists templates under the static templates segment" do
      stub_json(200, Fixtures.sample_agent_environment_templates_list())

      assert {:ok, result} = Environments.list_templates(client())
      assert [%{"id" => @template_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/agents/environments/templates")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 error to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = Environments.list_templates(client())
    end
  end

  # ---------------------------------------------------------------------------
  # create_template/3 — POST /agents/environments/templates
  # ---------------------------------------------------------------------------

  describe "create_template/3 (POST /agents/environments/templates)" do
    test "creates a template" do
      stub_json(200, Fixtures.sample_agent_environment_template())

      params = %{"name" => "python-sandbox", "runtime" => %{"image" => "python:3.12"}}

      assert {:ok, template} = Environments.create_template(client(), params)
      assert template["id"] == @template_id

      conn = assert_stubbed_request("POST", "/v1/agents/environments/templates")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{reason: :unauthorized}} =
               Environments.create_template(client(), %{"name" => "x"})
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_template/3 — GET /agents/environments/templates/{environment_template_id}
  # ---------------------------------------------------------------------------

  describe "retrieve_template/3 (GET /agents/environments/templates/{environment_template_id})" do
    test "retrieves a template under the static templates segment" do
      stub_json(200, Fixtures.sample_agent_environment_template())

      assert {:ok, template} = Environments.retrieve_template(client(), @template_id)
      assert template["id"] == @template_id

      conn = assert_stubbed_request("GET", "/v1/agents/environments/templates/env_tpl_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Environments.retrieve_template(client(), "env_tpl_0")

      conn =
        assert_stubbed_request("GET", "/v1/agents/environments/templates/env_tpl_0")

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # update_template/4 — POST /agents/environments/templates/{environment_template_id}
  # ---------------------------------------------------------------------------

  describe "update_template/4 (POST /agents/environments/templates/{environment_template_id})" do
    test "updates a template" do
      stub_json(200, Fixtures.sample_agent_environment_template())

      params = %{"runtime" => %{"image" => "python:3.13"}}

      assert {:ok, template} = Environments.update_template(client(), @template_id, params)
      assert template["id"] == @template_id

      conn =
        assert_stubbed_request(
          "POST",
          "/v1/agents/environments/templates/env_tpl_test_123"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Environments.update_template(client(), "env_tpl_0", %{"name" => "x"})
    end
  end

  # ---------------------------------------------------------------------------
  # delete_template/3 — DELETE /agents/environments/templates/{environment_template_id}
  # ---------------------------------------------------------------------------

  describe "delete_template/3 (DELETE /agents/environments/templates/{environment_template_id})" do
    test "deletes a template under the static templates segment" do
      stub_json(200, Fixtures.sample_deleted_agent_environment_template())

      assert {:ok, deleted} = Environments.delete_template(client(), @template_id)
      assert deleted["object"] == "agent.environment.template.deleted"
      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request("DELETE", "/v1/agents/environments/templates/env_tpl_test_123")

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Environments.delete_template(client(), "env_tpl_0")
    end
  end

  # ---------------------------------------------------------------------------
  # Per-request options
  # ---------------------------------------------------------------------------

  describe "per-request options" do
    test "forwards :headers plus organization and project overrides" do
      stub_json(200, Fixtures.sample_agent_environments_list())

      opts = [
        headers: [{"x-trace", "1"}],
        organization: "org_per_request",
        project: "proj_per_request"
      ]

      assert {:ok, _environments} = Environments.list(client(), opts)

      conn = assert_stubbed_request("GET", "/v1/agents/environments")

      assert {"x-trace", "1"} in conn.req_headers
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
    end
  end
end

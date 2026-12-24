defmodule ExOpenAI.SkillsTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.{Error, Fixtures, Skills}

  @stub_name :skills_test_stub

  doctest Skills

  @skill_id "skill_test_123"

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
    path = Path.join(System.tmp_dir!(), "ex_openai_skills_test.md")

    try do
      File.write!(path, Fixtures.sample_skill_content())
      fun.(path)
    after
      File.rm(path)
    end
  end

  # ---------------------------------------------------------------------------
  # create/3 — POST /skills
  # ---------------------------------------------------------------------------

  describe "create/3 (POST /skills)" do
    test "creates a skill from a JSON body" do
      stub_json(200, Fixtures.sample_skill())

      params = %{"name" => "invoice-parser"}

      assert {:ok, skill} = Skills.create(client(), params)
      assert skill["id"] == @skill_id
      assert skill["object"] == "skill"

      conn = assert_stubbed_request("POST", "/v1/skills")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "creates a skill from a multipart file upload" do
      stub_json(200, Fixtures.sample_skill())

      params = %{"name" => "invoice-parser", "unused" => nil}

      source = {:content, Fixtures.sample_skill_content(), "SKILL.md"}

      assert {:ok, _skill} = Skills.create(client(), params, file: source)

      conn = assert_stubbed_request("POST", "/v1/skills")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert {"content-type", content_type} = List.keyfind(conn.req_headers, "content-type", 0)

      assert String.starts_with?(content_type, "multipart/form-data; boundary=")

      body = read_body(conn)
      assert body =~ ~s(name="file"; filename="SKILL.md")
      assert body =~ ~s(name="name")
      # The nil field is dropped, like ExOpenAI.Files.upload.
      refute body =~ ~s(name="unused")
    end

    test "accepts a {filename, contents} source" do
      stub_json(200, Fixtures.sample_skill())

      assert {:ok, _skill} =
               Skills.create(client(), %{"name" => "invoice-parser"},
                 file: {"handpicked.md", Fixtures.sample_skill_content()}
               )

      conn = assert_stubbed_request("POST", "/v1/skills")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      body = read_body(conn)
      assert body =~ ~s(name="file"; filename="handpicked.md")
    end

    test "reads a local file path and a {:file, path} source" do
      with_temp_file(fn path ->
        stub_json(200, Fixtures.sample_skill())

        assert {:ok, _skill} =
                 Skills.create(client(), %{"name" => "invoice-parser"}, file: path)

        conn = assert_stubbed_request("POST", "/v1/skills")

        assert {"content-type", content_type} = List.keyfind(conn.req_headers, "content-type", 0)

        assert String.starts_with?(content_type, "multipart/form-data; boundary=")

        body = read_body(conn)
        assert body =~ ~s(name="file"; filename=)

        stub_json(200, Fixtures.sample_skill())

        assert {:ok, _skill} =
                 Skills.create(client(), %{"name" => "invoice-parser"}, file: {:file, path})

        conn = assert_stubbed_request("POST", "/v1/skills")
        body = read_body(conn)
        assert body =~ ~s(name="file"; filename=)
      end)
    end

    test "maps a 400 for an invalid body to ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_skill_create_error())

      assert {:error, %Error{status: 400, reason: :api_error} = error} =
               Skills.create(client(), %{:name => nil})

      assert error.message == "Missing required parameter: name"

      conn = assert_stubbed_request("POST", "/v1/skills")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # list/2 — GET /skills
  # ---------------------------------------------------------------------------

  describe "list/2 (GET /skills)" do
    test "lists skills" do
      stub_json(200, Fixtures.sample_skills_list())

      assert {:ok, result} = Skills.list(client())
      assert result["object"] == "list"
      assert [%{"id" => @skill_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/skills")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert conn.query_string == ""
    end

    test "forwards query params" do
      stub_json(200, Fixtures.sample_skills_list())

      assert {:ok, _result} =
               Skills.list(client(), params: [limit: 10, order: "desc", after: ["skl_a"]])

      conn = assert_stubbed_request("GET", "/v1/skills")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert conn.query_string =~ "limit=10"
      assert conn.query_string =~ "order=desc"
      assert conn.query_string =~ "after=skl_a"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} = Skills.list(client())

      _conn = assert_stubbed_request("GET", "/v1/skills")
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve/3 — GET /skills/{skill_id}
  # ---------------------------------------------------------------------------

  describe "retrieve/3 (GET /skills/{skill_id})" do
    test "retrieves a skill" do
      stub_json(200, Fixtures.sample_skill())

      assert {:ok, skill} = Skills.retrieve(client(), @skill_id)
      assert skill["id"] == @skill_id
      assert skill["name"] == "invoice-parser"

      conn = assert_stubbed_request("GET", "/v1/skills/skill_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Skills.retrieve(client(), "skl_0")

      conn = assert_stubbed_request("GET", "/v1/skills/skl_0")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # delete/3 — DELETE /skills/{skill_id}
  # ---------------------------------------------------------------------------

  describe "delete/3 (DELETE /skills/{skill_id})" do
    test "deletes a skill" do
      stub_json(200, Fixtures.sample_deleted_skill())

      assert {:ok, deleted} = Skills.delete(client(), @skill_id)
      assert deleted["object"] == "skill.deleted"
      assert deleted["deleted"] == true

      conn = assert_stubbed_request("DELETE", "/v1/skills/skill_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_body(conn) == ""
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = Skills.delete(client(), "skl_0")

      conn = assert_stubbed_request("DELETE", "/v1/skills/skl_0")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # update_default_version/4 — POST /skills/{skill_id}
  # ---------------------------------------------------------------------------

  describe "update_default_version/4 (POST /skills/{skill_id})" do
    test "updates a skill's default version" do
      stub_json(200, Fixtures.sample_skill())

      params = %{"default_version" => "2"}

      assert {:ok, skill} = Skills.update_default_version(client(), @skill_id, params)
      assert skill["id"] == @skill_id

      conn = assert_stubbed_request("POST", "/v1/skills/skill_test_123")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Skills.update_default_version(client(), "skl_0", %{"default_version" => "1"})

      conn = assert_stubbed_request("POST", "/v1/skills/skl_0")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # content/3 — GET /skills/{skill_id}/content
  # ---------------------------------------------------------------------------

  describe "content/3 (GET /skills/{skill_id}/content)" do
    test "downloads the skill's content as raw bytes" do
      stub_raw(200, "text/markdown", Fixtures.sample_skill_content())

      assert {:ok, bytes} = Skills.content(client(), @skill_id)
      assert bytes == Fixtures.sample_skill_content()

      conn = assert_stubbed_request("GET", "/v1/skills/skill_test_123/content")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Skills.content(client(), "skl_0")

      conn = assert_stubbed_request("GET", "/v1/skills/skl_0/content")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # create_version/4 — POST /skills/{skill_id}/versions
  # ---------------------------------------------------------------------------

  describe "create_version/4 (POST /skills/{skill_id}/versions)" do
    test "creates a skill version from a JSON body" do
      stub_json(200, Fixtures.sample_skill_version("2"))

      params = %{"files" => [%{"name" => "SKILL.md"}]}

      assert {:ok, version} = Skills.create_version(client(), @skill_id, params)
      assert version["version"] == "2"

      conn = assert_stubbed_request("POST", "/v1/skills/skill_test_123/versions")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert {"content-type", "application/json"} in conn.req_headers

      assert read_json_body(conn) == params
    end

    test "creates a skill version from a multipart file upload" do
      stub_json(200, Fixtures.sample_skill_version("2"))

      source = {:content, Fixtures.sample_skill_version_content(), "SKILL.md"}

      assert {:ok, _version} = Skills.create_version(client(), @skill_id, %{}, file: source)

      conn = assert_stubbed_request("POST", "/v1/skills/skill_test_123/versions")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      assert {"content-type", content_type} = List.keyfind(conn.req_headers, "content-type", 0)

      assert String.starts_with?(content_type, "multipart/form-data; boundary=")

      body = read_body(conn)
      assert body =~ ~s(name="file"; filename="SKILL.md")
    end

    test "maps a 404 for an unknown skill to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Skills.create_version(client(), "skl_0", %{})

      conn = assert_stubbed_request("POST", "/v1/skills/skl_0/versions")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # list_versions/3 — GET /skills/{skill_id}/versions
  # ---------------------------------------------------------------------------

  describe "list_versions/3 (GET /skills/{skill_id}/versions)" do
    test "lists a skill's versions" do
      stub_json(200, Fixtures.sample_skill_versions_list())

      assert {:ok, result} = Skills.list_versions(client(), @skill_id)
      assert [%{"version" => "1"}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/skills/skill_test_123/versions")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "forwards pagination query params" do
      stub_json(200, Fixtures.sample_skill_versions_list())

      assert {:ok, _result} =
               Skills.list_versions(client(), @skill_id, params: [limit: 5])

      conn = assert_stubbed_request("GET", "/v1/skills/skill_test_123/versions")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert conn.query_string =~ "limit=5"
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} = Skills.list_versions(client(), "skl_0")

      conn = assert_stubbed_request("GET", "/v1/skills/skl_0/versions")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve_version/4 — GET /skills/{skill_id}/versions/{version}
  # ---------------------------------------------------------------------------

  describe "retrieve_version/4 (GET /skills/{skill_id}/versions/{version})" do
    test "retrieves a skill version" do
      stub_json(200, Fixtures.sample_skill_version("1"))

      assert {:ok, version} = Skills.retrieve_version(client(), @skill_id, "1")
      assert version["version"] == "1"
      assert version["object"] == "skill.version"

      conn =
        assert_stubbed_request("GET", "/v1/skills/skill_test_123/versions/1")

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Skills.retrieve_version(client(), "skl_0", "99")

      conn = assert_stubbed_request("GET", "/v1/skills/skl_0/versions/99")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # delete_version/4 — DELETE /skills/{skill_id}/versions/{version}
  # ---------------------------------------------------------------------------

  describe "delete_version/4 (DELETE /skills/{skill_id}/versions/{version})" do
    test "deletes a skill version" do
      stub_json(200, Fixtures.sample_deleted_skill_version())

      assert {:ok, deleted} = Skills.delete_version(client(), @skill_id, "1")
      assert deleted["object"] == "skill.version.deleted"
      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request("DELETE", "/v1/skills/skill_test_123/versions/1")

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
      assert read_body(conn) == ""
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Skills.delete_version(client(), "skl_0", "99")

      conn = assert_stubbed_request("DELETE", "/v1/skills/skl_0/versions/99")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # version_content/4 — GET /skills/{skill_id}/versions/{version}/content
  # ---------------------------------------------------------------------------

  describe "version_content/4 (GET /skills/{skill_id}/versions/{version}/content)" do
    test "downloads a skill version's content as raw bytes" do
      stub_raw(200, "text/markdown", Fixtures.sample_skill_version_content())

      assert {:ok, bytes} = Skills.version_content(client(), @skill_id, "1")
      assert bytes == Fixtures.sample_skill_version_content()

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/skills/skill_test_123/versions/1/content"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} =
               Skills.version_content(client(), "skl_0", "99")

      conn =
        assert_stubbed_request(
          "GET",
          "/v1/skills/skl_0/versions/99/content"
        )

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # Per-request options
  # ---------------------------------------------------------------------------

  describe "per-request options" do
    test "forwards :headers plus organization and project overrides" do
      stub_json(200, Fixtures.sample_skills_list())

      opts = [
        headers: [{"x-trace", "1"}],
        organization: "org_per_request",
        project: "proj_per_request"
      ]

      assert {:ok, _skills} = Skills.list(client(), opts)

      conn = assert_stubbed_request("GET", "/v1/skills")

      assert {"x-trace", "1"} in conn.req_headers
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
    end

    test "client-level organization and project headers are set per client" do
      stub_json(200, Fixtures.sample_skills_list())

      client = client(organization: "org_client", project: "proj_client")

      assert {:ok, _skills} = Skills.list(client)

      conn = assert_stubbed_request("GET", "/v1/skills")

      assert {"openai-organization", "org_client"} in conn.req_headers
      assert {"openai-project", "proj_client"} in conn.req_headers
    end
  end

  # ---------------------------------------------------------------------------
  # ExOpenAI facade delegates — one call per endpoint, exact paths
  # ---------------------------------------------------------------------------

  describe "path shapes" do
    test "every ExOpenAI skills delegate hits its exact path" do
      client = client()

      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.send_resp(200, Jason.encode!(Fixtures.sample_skill()))
      end)

      calls = [
        {ExOpenAI, :create_skill, [client, %{}]},
        {ExOpenAI, :list_skills, [client]},
        {ExOpenAI, :retrieve_skill, [client, "skl_x"]},
        {ExOpenAI, :delete_skill, [client, "skl_x"]},
        {ExOpenAI, :update_skill_default_version, [client, "skl_x", %{"default_version" => "1"}]},
        {ExOpenAI, :get_skill_content, [client, "skl_x"]},
        {ExOpenAI, :create_skill_version, [client, "skl_x", %{}]},
        {ExOpenAI, :list_skill_versions, [client, "skl_x"]},
        {ExOpenAI, :get_skill_version, [client, "skl_x", "1"]},
        {ExOpenAI, :delete_skill_version, [client, "skl_x", "1"]},
        {ExOpenAI, :get_skill_version_content, [client, "skl_x", "1"]}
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
               "POST /v1/skills",
               "GET /v1/skills",
               "GET /v1/skills/skl_x",
               "DELETE /v1/skills/skl_x",
               "POST /v1/skills/skl_x",
               "GET /v1/skills/skl_x/content",
               "POST /v1/skills/skl_x/versions",
               "GET /v1/skills/skl_x/versions",
               "GET /v1/skills/skl_x/versions/1",
               "DELETE /v1/skills/skl_x/versions/1",
               "GET /v1/skills/skl_x/versions/1/content"
             ]

      refute_received {:stubbed_request, _}
    end
  end
end

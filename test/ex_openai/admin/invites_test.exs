defmodule ExOpenAI.Admin.InvitesTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.Admin.Invites
  alias ExOpenAI.{Error, Fixtures}

  doctest ExOpenAI.Admin.Invites

  @stub_name :admin_invites_test_stub

  @invite_id "invite_test_123"

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp client(opts \\ []), do: Fixtures.test_admin_client(@stub_name, opts)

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
  # list/2 — GET /organization/invites
  # ---------------------------------------------------------------------------

  describe "list/2 (GET /organization/invites)" do
    test "lists invites" do
      stub_json(200, Fixtures.sample_invites_list())

      assert {:ok, result} = ExOpenAI.list_invites(client())
      assert [%{"id" => @invite_id}] = result["data"]

      conn = assert_stubbed_request("GET", "/v1/organization/invites")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "expands list query params and overrides the org/project headers per request" do
      stub_json(200, Fixtures.sample_invites_list())

      assert {:ok, _result} =
               Invites.list(client(),
                 organization: "org_per_request",
                 project: "proj_per_request",
                 params: [limit: 25, after: ["inv_a", "inv_b"]]
               )

      conn = assert_stubbed_request("GET", "/v1/organization/invites")
      assert {"openai-organization", "org_per_request"} in conn.req_headers
      assert {"openai-project", "proj_per_request"} in conn.req_headers
      assert conn.query_string =~ "limit=25"
      assert conn.query_string =~ "after=inv_a"
      assert conn.query_string =~ "after=inv_b"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} =
               Invites.list(client())
    end
  end

  # ---------------------------------------------------------------------------
  # create/3 — POST /organization/invites
  # ---------------------------------------------------------------------------

  describe "create/3 (POST /organization/invites)" do
    test "creates an invite" do
      stub_json(200, Fixtures.sample_invite())

      params = %{"email" => "newmember@example.com"}

      assert {:ok, invite} = ExOpenAI.create_invite(client(), params)
      assert invite["id"] == @invite_id
      assert invite["email"] == "newmember@example.com"

      conn = assert_stubbed_request("POST", "/v1/organization/invites")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
      assert read_json_body(conn) == params
    end

    test "maps a 400 error to an ExOpenAI.Error" do
      stub_json(400, Fixtures.sample_error_response())

      assert {:error, %Error{status: 400, reason: :api_error}} =
               Invites.create(client(), %{})
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve/3 — GET /organization/invites/{invite_id}
  # ---------------------------------------------------------------------------

  describe "retrieve/3 (GET /organization/invites/{invite_id})" do
    test "retrieves an invite" do
      stub_json(200, Fixtures.sample_invite())

      assert {:ok, invite} = ExOpenAI.retrieve_invite(client(), @invite_id)
      assert invite["id"] == @invite_id

      conn = assert_stubbed_request("GET", "/v1/organization/invites/invite_test_123")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Invites.retrieve(client(), "invite_missing")
    end
  end

  # ---------------------------------------------------------------------------
  # delete/3 — DELETE /organization/invites/{invite_id}
  # ---------------------------------------------------------------------------

  describe "delete/3 (DELETE /organization/invites/{invite_id})" do
    test "deletes an invite" do
      stub_json(200, Fixtures.sample_deleted_invite())

      assert {:ok, deleted} = ExOpenAI.delete_invite(client(), @invite_id)
      assert deleted["deleted"] == true

      conn = assert_stubbed_request("DELETE", "/v1/organization/invites/invite_test_123")
      assert {"authorization", "Bearer sk-admin-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{reason: :not_found}} =
               Invites.delete(client(), "invite_missing")
    end
  end
end

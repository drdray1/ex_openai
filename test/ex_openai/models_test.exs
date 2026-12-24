defmodule ExOpenAI.ModelsTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.{Error, Fixtures, Models}

  @stub_name :models_test_stub

  doctest ExOpenAI.Models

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

  defp stub_json(status, term) do
    Req.Test.stub(@stub_name, fn conn ->
      send(self(), {:stubbed_request, conn})

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.send_resp(status, Jason.encode!(term))
    end)
  end

  # ---------------------------------------------------------------------------
  # list/2 — GET /models
  # ---------------------------------------------------------------------------

  describe "list/2 (GET /models)" do
    test "lists the available models" do
      stub_json(200, Fixtures.sample_models_response())

      assert {:ok, list} = Models.list(client())
      assert list["object"] == "list"
      assert [%{"id" => "gpt-4o-mini"}, %{"id" => "gpt-4o"}] = list["data"]

      conn = assert_stubbed_request("GET", "/v1/models")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "forwards query parameters, expanding list values" do
      stub_json(200, Fixtures.sample_models_response())

      assert {:ok, _list} =
               Models.list(client(), params: [after: "gpt-4o", limit: 10, tag: ["a", "b"]])

      conn = assert_stubbed_request("GET", "/v1/models")
      assert conn.query_string =~ "after=gpt-4o"
      assert conn.query_string =~ "limit=10"
      assert conn.query_string =~ "tag=a&tag=b"
    end

    test "maps a 401 error to :unauthorized" do
      stub_json(401, Fixtures.sample_error_response())

      assert {:error, %Error{status: 401, reason: :unauthorized}} = Models.list(client())
    end
  end

  # ---------------------------------------------------------------------------
  # retrieve/3 — GET /models/{model}
  # ---------------------------------------------------------------------------

  describe "retrieve/3 (GET /models/{model})" do
    test "retrieves a model by id" do
      stub_json(200, Fixtures.sample_model())

      assert {:ok, %{"id" => "gpt-4o"}} = Models.retrieve(client(), "gpt-4o")

      conn = assert_stubbed_request("GET", "/v1/models/gpt-4o")
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "maps a 404 to :not_found" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found} = error} =
               Models.retrieve(client(), "gpt-7")

      assert error.message == "The model `gpt-7` does not exist"
    end
  end

  # ---------------------------------------------------------------------------
  # delete/3 — DELETE /models/{model}
  # ---------------------------------------------------------------------------

  describe "delete/3 (DELETE /models/{model})" do
    test "deletes a fine-tuned model owned by the organization" do
      stub_json(200, Fixtures.sample_deleted_model())

      assert {:ok, deleted} =
               Models.delete(client(), "ft:gpt-4o-mini:openai:my-project:abc123")

      assert deleted["deleted"] == true

      conn =
        assert_stubbed_request("DELETE", "/v1/models/ft:gpt-4o-mini:openai:my-project:abc123")

      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers
    end

    test "the API rejects non-fine-tuned models with 404" do
      stub_json(404, Fixtures.sample_not_found_error())

      assert {:error, %Error{status: 404, reason: :not_found}} = Models.delete(client(), "gpt-4o")
    end
  end

  # ---------------------------------------------------------------------------
  # Options
  # ---------------------------------------------------------------------------

  describe "options" do
    test "per-request :organization and :project override headers" do
      stub_json(200, Fixtures.sample_models_response())

      client = client(organization: "org_client")

      assert {:ok, _list} = Models.list(client, organization: "org_override", project: "proj_x")

      conn = assert_stubbed_request("GET", "/v1/models")
      assert {"openai-organization", "org_override"} in conn.req_headers
      assert {"openai-project", "proj_x"} in conn.req_headers

      refute Enum.any?(conn.req_headers, fn {name, value} ->
               name == "openai-organization" and value == "org_client"
             end)
    end
  end

  # ---------------------------------------------------------------------------
  # Extraction helpers
  # ---------------------------------------------------------------------------

  describe "extraction helpers" do
    test "extract_models/1 pulls the data list" do
      assert [%{"id" => "gpt-4o"}] =
               Models.extract_models(%{"data" => [%{"id" => "gpt-4o"}]})

      assert Models.extract_models(%{}) == []
    end

    test "extract_model_ids/1 pulls the id strings and skips entries without one" do
      assert Models.extract_model_ids(Fixtures.sample_models_response()) ==
               ["gpt-4o-mini", "gpt-4o"]

      assert Models.extract_model_ids(%{"data" => [%{"owned_by" => "system"}]}) == []
      assert Models.extract_model_ids(%{}) == []
    end
  end
end

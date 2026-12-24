defmodule ExOpenAI.AuthTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.{Auth, Fixtures}

  @stub_name :auth_test_stub

  setup do
    Req.Test.stub(@stub_name, fn conn ->
      send(self(), {:stubbed_request, conn})
      Req.Test.json(conn, Fixtures.sample_models_response())
    end)

    :ok
  end

  test "attach/2 registers the auth options and request step" do
    request =
      Req.new()
      |> Auth.attach("sk-test")

    assert Keyword.has_key?(request.request_steps, :openai_auth)
    assert request.options[:openai_api_key] == "sk-test"
    assert request.options[:openai_organization] == nil
    assert request.options[:openai_project] == nil
  end

  test "attach/3 stores org and project options" do
    request =
      Req.new()
      |> Auth.attach("sk-test", organization: "org_1", project: "proj_1")

    assert request.options[:openai_organization] == "org_1"
    assert request.options[:openai_project] == "proj_1"
  end

  test "signs requests with a bearer token and org/project headers" do
    client =
      Req.new(base_url: "https://api.openai.com/v1", plug: {Req.Test, @stub_name}, retry: false)
      |> Auth.attach("sk-test", organization: "org_1", project: "proj_1")

    assert {:ok, _body} = Req.get(client, url: "/models")

    assert_received {:stubbed_request, conn}
    assert {"authorization", "Bearer sk-test"} in conn.req_headers
    assert {"openai-organization", "org_1"} in conn.req_headers
    assert {"openai-project", "proj_1"} in conn.req_headers
  end

  test "omits headers when no key or optional headers are configured" do
    client = Req.new(plug: {Req.Test, @stub_name}, retry: false) |> Auth.attach(nil)

    assert {:ok, _body} = Req.get(client, url: "https://example.com/models")

    assert_received {:stubbed_request, conn}
    refute Enum.any?(conn.req_headers, &match?({"authorization", _}, &1))
    refute Enum.any?(conn.req_headers, &match?({"openai-organization", _}, &1))
    refute Enum.any?(conn.req_headers, &match?({"openai-project", _}, &1))
  end
end

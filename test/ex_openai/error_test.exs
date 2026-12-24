defmodule ExOpenAI.ErrorTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.{Error, Fixtures}

  doctest ExOpenAI.Error

  describe "from_response/1" do
    test "captures the full OpenAI error payload and request id" do
      response =
        Req.Response.new(
          status: 400,
          body: Fixtures.sample_error_response(),
          headers: [{"x-request-id", "req_abc123"}]
        )

      error = Error.from_response(response)

      assert error.status == 400
      assert error.reason == :api_error
      assert error.type == "invalid_request_error"
      assert error.code == "invalid_api_key"
      assert error.param == "api_key"
      assert error.message == "Incorrect API key provided"
      assert error.request_id == "req_abc123"
    end

    test "finds the x-request-id header regardless of case" do
      response =
        Req.Response.new(
          status: 429,
          body: Fixtures.sample_rate_limit_error(),
          headers: [{"X-Request-Id", "req_upper"}]
        )

      assert Error.from_response(response).request_id == "req_upper"
    end

    test "request_id is nil when the header is absent" do
      response = Req.Response.new(status: 500, body: Fixtures.sample_error_response())

      assert Error.from_response(response).request_id == nil
    end

    test "request_id is nil when the header value is empty" do
      response =
        Req.Response.new(
          status: 500,
          body: Fixtures.sample_error_response(),
          headers: [{"x-request-id", []}]
        )

      assert Error.from_response(response).request_id == nil
    end

    test "preserves a string error field" do
      response = Req.Response.new(status: 500, body: %{"error" => "boom"})

      error = Error.from_response(response)
      assert error.message == "boom"
      assert error.type == nil
    end

    test "falls back to a top-level message field" do
      response = Req.Response.new(status: 503, body: %{"message" => "Service Unavailable"})

      assert Error.from_response(response).message == "Service Unavailable"
    end

    test "preserves a non-JSON body as the message" do
      response = Req.Response.new(status: 502, body: "<html>Bad Gateway</html>")

      error = Error.from_response(response)
      assert error.message == "<html>Bad Gateway</html>"
      assert error.status == 502
      assert error.reason == :api_error
    end

    test "blank non-JSON bodies become Unknown error" do
      response = Req.Response.new(status: 502, body: "   ")

      assert Error.from_response(response).message == "Unknown error"
    end

    test "nil bodies become Unknown error" do
      response = Req.Response.new(status: 500, body: nil)

      error = Error.from_response(response)
      assert error.message == "Unknown error"
      assert error.reason == :api_error
    end
  end

  describe "reason_for_status/1" do
    test "maps the documented statuses" do
      assert Error.reason_for_status(401) == :unauthorized
      assert Error.reason_for_status(403) == :forbidden
      assert Error.reason_for_status(404) == :not_found
      assert Error.reason_for_status(429) == :rate_limited
    end

    test "everything else is an api_error" do
      assert Error.reason_for_status(400) == :api_error
      assert Error.reason_for_status(418) == :api_error
      assert Error.reason_for_status(500) == :api_error
      assert Error.reason_for_status(503) == :api_error
    end
  end

  test "is an exception and can be raised" do
    error =
      Error.from_response(Req.Response.new(status: 401, body: Fixtures.sample_error_response()))

    assert_raise ExOpenAI.Error, "Incorrect API key provided", fn ->
      raise error
    end

    assert Exception.message(error) == "Incorrect API key provided"
  end
end

defmodule ExOpenAI.Fixtures do
  @moduledoc """
  Test fixtures for ExOpenAI API testing.
  """

  # ===========================================================================
  # Credentials
  # ===========================================================================

  def sample_api_key, do: "sk-test-123"

  def sample_admin_api_key, do: "sk-admin-test-123"

  # ===========================================================================
  # Test Client Factory
  # ===========================================================================

  def test_client(stub_name, opts \\ []) do
    sample_api_key()
    |> ExOpenAI.new(Keyword.merge([plug: {Req.Test, stub_name}], opts))
    |> Req.Request.merge_options(retry: false)
  end

  def test_admin_client(stub_name) do
    sample_admin_api_key()
    |> ExOpenAI.admin_client(plug: {Req.Test, stub_name})
    |> Req.Request.merge_options(retry: false)
  end

  # ===========================================================================
  # Models
  # ===========================================================================

  def sample_models_response do
    %{
      "object" => "list",
      "data" => [
        %{
          "id" => "gpt-4o-mini",
          "object" => "model",
          "created" => 1_234_567_890,
          "owned_by" => "system"
        },
        %{
          "id" => "gpt-4o",
          "object" => "model",
          "created" => 1_234_567_000,
          "owned_by" => "openai"
        }
      ]
    }
  end

  # ===========================================================================
  # Chat Completions
  # ===========================================================================

  def sample_chat_completion do
    %{
      "id" => "chatcmpl-test-123",
      "object" => "chat.completion",
      "created" => 1_234_567_890,
      "model" => "gpt-4o-mini",
      "choices" => [
        %{
          "index" => 0,
          "message" => %{
            "role" => "assistant",
            "content" => "Hello from a stubbed OpenAI."
          },
          "finish_reason" => "stop"
        }
      ],
      "usage" => %{
        "prompt_tokens" => 9,
        "completion_tokens" => 7,
        "total_tokens" => 16
      }
    }
  end

  def sample_stream_chunk_role do
    %{
      "id" => "chatcmpl-stream",
      "object" => "chat.completion.chunk",
      "created" => 1_234_567_890,
      "model" => "gpt-4o-mini",
      "choices" => [
        %{"delta" => %{"role" => "assistant"}, "index" => 0, "finish_reason" => nil}
      ]
    }
  end

  def sample_stream_chunk_content(content) do
    %{
      "id" => "chatcmpl-stream",
      "object" => "chat.completion.chunk",
      "created" => 1_234_567_890,
      "model" => "gpt-4o-mini",
      "choices" => [
        %{"delta" => %{"content" => content}, "index" => 0, "finish_reason" => nil}
      ]
    }
  end

  def sample_stream_chunk_done do
    %{
      "id" => "chatcmpl-stream",
      "object" => "chat.completion.chunk",
      "created" => 1_234_567_890,
      "model" => "gpt-4o-mini",
      "choices" => [
        %{"delta" => %{}, "index" => 0, "finish_reason" => "stop"}
      ]
    }
  end

  def sample_sse_data do
    [
      "data: #{Jason.encode!(sample_stream_chunk_role())}\n\n",
      "data: #{Jason.encode!(sample_stream_chunk_content("Hello"))}\n\n",
      "data: #{Jason.encode!(sample_stream_chunk_content(" world"))}\n\n",
      "data: #{Jason.encode!(sample_stream_chunk_done())}\n\n",
      "data: [DONE]\n\n"
    ]
    |> Enum.join()
  end

  # ===========================================================================
  # Error Responses
  # ===========================================================================

  def sample_error_response do
    %{
      "error" => %{
        "message" => "Incorrect API key provided",
        "type" => "invalid_request_error",
        "param" => "api_key",
        "code" => "invalid_api_key"
      }
    }
  end

  def sample_rate_limit_error do
    %{
      "error" => %{
        "message" => "Rate limit reached for gpt-4o in organization",
        "type" => "tokens",
        "param" => nil,
        "code" => "rate_limit_exceeded"
      }
    }
  end

  def sample_not_found_error do
    %{
      "error" => %{
        "message" => "The model `gpt-7` does not exist",
        "type" => "invalid_request_error",
        "param" => "model",
        "code" => "model_not_found"
      }
    }
  end
end

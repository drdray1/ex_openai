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
  # Responses API
  # ===========================================================================

  def sample_response do
    %{
      "id" => "resp_test_123",
      "object" => "response",
      "created_at" => 1_234_567_890,
      "status" => "completed",
      "error" => nil,
      "model" => "gpt-6-luna",
      "output" => [
        %{
          "id" => "msg_test_123",
          "type" => "message",
          "role" => "assistant",
          "content" => [
            %{
              "type" => "output_text",
              "text" => "Hello from a stubbed OpenAI.",
              "annotations" => []
            }
          ]
        }
      ],
      "usage" => %{
        "input_tokens" => 11,
        "output_tokens" => 7,
        "total_tokens" => 18
      },
      "store" => false
    }
  end

  # A `background: true` response that has not finished yet: status is
  # "queued" or "in_progress" until the model produces output.
  def sample_background_response(status \\ "queued") do
    sample_response()
    |> Map.put("status", status)
    |> Map.put("background", true)
    |> Map.put("output", [])
  end

  def sample_cancelled_response do
    %{sample_response() | "status" => "cancelled", "output" => []}
  end

  def sample_deleted_response do
    %{
      "id" => "resp_test_123",
      "object" => "response.deleted",
      "deleted" => true
    }
  end

  def sample_input_items do
    %{
      "object" => "list",
      "first_id" => "msg_test_123",
      "last_id" => "msg_test_123",
      "has_more" => false,
      "data" => [
        %{
          "id" => "msg_test_123",
          "type" => "message",
          "role" => "user",
          "content" => [%{"type" => "input_text", "text" => "Say hi"}]
        }
      ]
    }
  end

  def sample_input_tokens do
    %{
      "object" => "response.input_tokens",
      "input_tokens" => 11,
      "model" => "gpt-6-luna"
    }
  end

  def sample_compact_response do
    %{
      "id" => "resp_compacted_123",
      "object" => "response",
      "status" => "completed",
      "output" => []
    }
  end

  # -- Responses streaming events (semantic events with "type" keys) --

  def sample_response_created_event(response) do
    %{"type" => "response.created", "response" => response}
  end

  def sample_output_text_delta_event(delta) do
    %{
      "type" => "response.output_text.delta",
      "item_id" => "msg_test_123",
      "output_index" => 0,
      "content_index" => 0,
      "delta" => delta
    }
  end

  def sample_response_completed_event(response) do
    %{"type" => "response.completed", "response" => response}
  end

  # An error that arrives as an SSE event mid-stream (the API also uses
  # "response.failed" for the same thing).
  def sample_response_error_event(message) do
    %{
      "type" => "response.failed",
      "response" => %{
        "id" => "resp_test_123",
        "object" => "response",
        "status" => "failed",
        "error" => %{
          "code" => "server_error",
          "message" => message
        }
      }
    }
  end

  # SSE wire format for a Responses stream: one `event:`/`data:` pair per
  # event, terminated by the `done` / `[DONE]` sentinel.
  def sample_responses_sse_wire(events) do
    body =
      Enum.map_join(events, fn event ->
        "event: #{event["type"]}\ndata: #{Jason.encode!(event)}\n\n"
      end)

    body <> "event: done\ndata: [DONE]\n\n"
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

  # POST /responses/{id}/cancel rejects responses that were not created
  # with "background" => true.
  def sample_not_cancellable_error do
    %{
      "error" => %{
        "message" => "Cannot cancel response resp_test_123: it is not running in the background",
        "type" => "invalid_request_error",
        "param" => "id",
        "code" => "response_not_cancellable"
      }
    }
  end
end

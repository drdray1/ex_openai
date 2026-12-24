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

  # A final usage-only chunk: with "stream_options" => %{"include_usage" => true}
  # the API sends token usage in a chunk whose "choices" is empty.
  def sample_stream_chunk_usage(
        usage \\ %{
          "prompt_tokens" => 9,
          "completion_tokens" => 7,
          "total_tokens" => 16
        }
      ) do
    %{
      "id" => "chatcmpl-stream",
      "object" => "chat.completion.chunk",
      "created" => 1_234_567_890,
      "model" => "gpt-4o-mini",
      "choices" => [],
      "usage" => usage
    }
  end

  # A tool-call delta chunk: tool-call fragments stream in as
  # "delta" => %{"tool_calls" => [%{"function" => %{"name" => ..., "arguments" => ...}}]}.
  def sample_stream_chunk_tool_call(name, arguments) do
    %{
      "id" => "chatcmpl-stream",
      "object" => "chat.completion.chunk",
      "created" => 1_234_567_890,
      "model" => "gpt-4o-mini",
      "choices" => [
        %{
          "delta" => %{
            "tool_calls" => [
              %{
                "index" => 0,
                "id" => "call_test_123",
                "type" => "function",
                "function" => %{"name" => name, "arguments" => arguments}
              }
            ]
          },
          "index" => 0,
          "finish_reason" => nil
        }
      ]
    }
  end

  # An error frame sent mid-stream (the API sends "error" payloads as SSE
  # data too, not just HTTP error statuses).
  def sample_stream_error_event(message) do
    %{
      "error" => %{
        "message" => message,
        "type" => "server_error",
        "code" => "server_error",
        "param" => nil
      }
    }
  end

  # SSE wire format for a Chat Completions stream: plain `data:` frames
  # (no `event:` lines) terminated by the `[DONE]` sentinel.
  def sample_chat_sse_wire(chunks) do
    body = Enum.map_join(chunks, fn chunk -> "data: #{Jason.encode!(chunk)}\n\n" end)
    body <> "data: [DONE]\n\n"
  end

  # Stored-completions payloads (GET/list/POST/DELETE /chat/completions*).

  def sample_chat_completions_list do
    %{"object" => "list", "data" => [sample_chat_completion()]}
  end

  def sample_chat_completion_messages do
    %{
      "object" => "list",
      "data" => [
        %{"role" => "user", "content" => "Say hi"},
        %{"role" => "assistant", "content" => "Hello from a stubbed OpenAI."}
      ]
    }
  end

  def sample_deleted_chat_completion do
    %{
      "id" => "chatcmpl-test-123",
      "object" => "chat.completion.deleted",
      "deleted" => true
    }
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
  # Conversations
  # ===========================================================================

  def sample_conversation(metadata \\ %{}) do
    %{
      "id" => "conv_test_123",
      "object" => "conversation",
      "created_at" => 1_234_567_890,
      "metadata" => metadata
    }
  end

  def sample_conversation_item do
    %{
      "id" => "item_test_123",
      "object" => "conversation.item",
      "type" => "message",
      "role" => "user",
      "content" => "Say hi"
    }
  end

  def sample_conversation_items do
    %{
      "object" => "list",
      "first_id" => "item_test_123",
      "last_id" => "item_test_123",
      "has_more" => false,
      "data" => [sample_conversation_item()]
    }
  end

  # A conversation with no items (for example right after delete_item/4
  # removed the only item): "data" is empty and the cursor fields are nil.
  def sample_empty_conversation_items do
    %{
      "object" => "list",
      "first_id" => nil,
      "last_id" => nil,
      "has_more" => false,
      "data" => []
    }
  end

  def sample_deleted_conversation do
    %{
      "id" => "conv_test_123",
      "object" => "conversation.deleted",
      "deleted" => true
    }
  end

  def sample_deleted_conversation_item do
    %{
      "id" => "item_test_123",
      "object" => "conversation.item.deleted",
      "deleted" => true
    }
  end

  # ===========================================================================
  # Models (fine-tuned deletion)
  # ===========================================================================

  def sample_model do
    %{
      "id" => "gpt-4o",
      "object" => "model",
      "created" => 1_234_567_000,
      "owned_by" => "openai"
    }
  end

  # DELETE /models/{model} only deletes fine-tuned models owned by the
  # organization, like "ft:gpt-4o-mini:openai:my-project:abc123".
  def sample_fine_tuned_model do
    %{
      "id" => "ft:gpt-4o-mini:openai:my-project:abc123",
      "object" => "model",
      "created" => 1_234_567_000,
      "owned_by" => "openai"
    }
  end

  def sample_deleted_model do
    %{
      "id" => "ft:gpt-4o-mini:openai:my-project:abc123",
      "object" => "model",
      "deleted" => true
    }
  end

  # ===========================================================================
  # Embeddings
  # ===========================================================================

  def sample_embedding do
    %{
      "object" => "list",
      "data" => [
        %{
          "object" => "embedding",
          "index" => 0,
          "embedding" => [0.0023, -0.0091, 0.0154]
        }
      ],
      "model" => "text-embedding-3-small",
      "usage" => %{
        "prompt_tokens" => 4,
        "total_tokens" => 4
      }
    }
  end

  # With "encoding_format" => "base64" the API returns each "embedding" as
  # a base64 string; ExOpenAI hands it back unchanged (the caller decodes).
  def sample_embedding_base64 do
    %{
      "object" => "list",
      "data" => [
        %{
          "object" => "embedding",
          "index" => 0,
          "embedding" => Base.encode64(<<1, 2, 3, 4, 5, 6, 7, 8>>)
        }
      ],
      "model" => "text-embedding-3-small",
      "usage" => %{
        "prompt_tokens" => 4,
        "total_tokens" => 4
      }
    }
  end

  # ===========================================================================
  # Moderations
  # ===========================================================================

  def sample_moderation do
    %{
      "id" => "modr_test_123",
      "model" => "omni-moderation-latest",
      "results" => [
        %{
          "flagged" => true,
          "categories" => %{
            "harassment" => true,
            "hate" => false,
            "self_harm" => false,
            "sexual" => false,
            "violence" => false
          },
          "category_scores" => %{
            "harassment" => 0.9912,
            "hate" => 0.0021,
            "self_harm" => 0.0008,
            "sexual" => 0.0131,
            "violence" => 0.3244
          }
        }
      ]
    }
  end

  # Moderation of an image input (multimodal omni-moderation models): the
  # response has the same shape, with each category unflagged.
  def sample_image_moderation do
    %{
      "id" => "modr_test_456",
      "model" => "omni-moderation-latest",
      "results" => [
        %{
          "flagged" => false,
          "categories" => %{
            "harassment" => false,
            "hate" => false,
            "self_harm" => false,
            "sexual" => false,
            "violence" => false
          },
          "category_scores" => %{
            "harassment" => 0.0004,
            "hate" => 0.0002,
            "self_harm" => 0.0001,
            "sexual" => 0.0003,
            "violence" => 0.0005
          }
        }
      ]
    }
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

  # ===========================================================================
  # Audio
  # ===========================================================================

  # Raw audio bytes as returned by POST /audio/speech (opaque to the client;
  # shaped like a small MP3 frame).
  def sample_speech_audio, do: <<0xFF, 0xFB, 0x90, 0x00, 0x4B, 0xE0, 0x1C, 0x8A>>

  # -- Speech streaming events (SSE, "stream" => true) --

  def sample_speech_delta_event(audio) do
    %{"type" => "speech.audio.delta", "audio" => audio}
  end

  def sample_speech_done_event do
    %{
      "type" => "speech.audio.done",
      "usage" => %{
        "input_tokens" => 5,
        "input_token_details" => %{"text_tokens" => 5},
        "output_tokens" => 24,
        "output_token_details" => %{"audio_tokens" => 24},
        "total_tokens" => 29
      }
    }
  end

  # SSE wire format for a speech stream: one `data:` frame per event,
  # terminated by the `[DONE]` sentinel. Speech events carry their type in
  # the JSON body, so no `event:` prefix is sent.
  def sample_speech_sse_wire(events) do
    body = Enum.map_join(events, fn event -> "data: #{Jason.encode!(event)}\n\n" end)
    body <> "data: [DONE]\n\n"
  end

  # -- Transcriptions --

  def sample_transcription_text do
    "Imagine the wildest idea that you've ever had."
  end

  def sample_transcription do
    %{
      "text" => sample_transcription_text(),
      "usage" => %{
        "type" => "tokens",
        "input_tokens" => 14,
        "input_token_details" => %{"text_tokens" => 10, "audio_tokens" => 4},
        "output_tokens" => 16,
        "total_tokens" => 30
      }
    }
  end

  # Diarized transcription ("response_format" => "diarized_json"):
  # verbose_json-style segments and words, each labeled with a speaker.
  def sample_diarized_transcription do
    %{
      "task" => "transcribe",
      "language" => "en",
      "duration" => 2.4,
      "text" => sample_transcription_text(),
      "segments" => [
        %{
          "id" => "seg_0",
          "seek" => 0,
          "start" => 0.0,
          "end" => 2.4,
          "text" => sample_transcription_text(),
          "type" => "speaker",
          "speaker" => "SPEAKER_00",
          "confidence" => 0.98
        }
      ],
      "words" => []
    }
  end

  def sample_transcript_text_delta_event(delta) do
    %{"type" => "transcript.text.delta", "delta" => delta}
  end

  def sample_transcript_text_done_event do
    %{
      "type" => "transcript.text.done",
      "text" => sample_transcription_text(),
      "usage" => %{
        "type" => "tokens",
        "input_tokens" => 14,
        "input_token_details" => %{"text_tokens" => 10, "audio_tokens" => 4},
        "output_tokens" => 31,
        "total_tokens" => 45
      }
    }
  end

  # SSE wire format for a transcription stream: one `data:` frame per event,
  # terminated by the `[DONE]` sentinel.
  def sample_transcription_sse_wire(events) do
    body = Enum.map_join(events, fn event -> "data: #{Jason.encode!(event)}\n\n" end)
    body <> "data: [DONE]\n\n"
  end

  # POST /audio/transcriptions rejects undecodable or missing audio (400).
  def sample_audio_file_error do
    %{
      "error" => %{
        "message" => "The audio file could not be decoded",
        "type" => "invalid_request_error",
        "code" => "invalid_file"
      }
    }
  end

  # -- Voice consents --

  def sample_voice_consent do
    %{
      "object" => "audio.voice_consent",
      "id" => "cons_test_1234",
      "name" => "Jane Doe consent",
      "language" => "en-US",
      "created_at" => 1_734_220_800
    }
  end

  def sample_voice_consent_list do
    %{
      "object" => "list",
      "data" => [sample_voice_consent()],
      "first_id" => "cons_test_1234",
      "last_id" => "cons_test_1234",
      "has_more" => false
    }
  end

  def sample_deleted_voice_consent do
    %{
      "object" => "audio.voice_consent",
      "id" => "cons_test_1234",
      "deleted" => true
    }
  end

  # -- Voices --

  def sample_voice do
    %{
      "object" => "audio.voice",
      "id" => "voice_test_1234",
      "type" => "prompt",
      "name" => "Warm narrator",
      "created_at" => 1_734_220_800
    }
  end

  def sample_deleted_voice do
    %{
      "id" => "voice_test_1234",
      "object" => "audio.voice.deleted",
      "deleted" => true
    }
  end

  # ===========================================================================
  # Files & Uploads
  # ===========================================================================

  # File object as returned by POST /files, GET /files/{id}, and a
  # completed chunked upload.
  def sample_file do
    %{
      "id" => "file_test_123",
      "object" => "file",
      "bytes" => 1_823,
      "created_at" => 1_734_220_800,
      "filename" => "training_examples.jsonl",
      "purpose" => "fine-tune"
    }
  end

  # A second file for GET /files list responses.
  def sample_batch_file do
    %{
      "id" => "file_test_456",
      "object" => "file",
      "bytes" => 512,
      "created_at" => 1_734_220_900,
      "filename" => "batch_inputs.jsonl",
      "purpose" => "batch"
    }
  end

  def sample_files_list do
    %{
      "object" => "list",
      "data" => [sample_file(), sample_batch_file()]
    }
  end

  def sample_deleted_file do
    %{
      "id" => "file_test_123",
      "object" => "file",
      "deleted" => true
    }
  end

  # Raw content of an uploaded file (GET /files/{id}/content). A
  # fine-tuning file is JSONL; the client must return these bytes
  # unchanged, never JSON-decoded.
  def sample_file_content do
    ~s|{"prompt":"Say hi","completion":"Hello"}\n{"prompt":"Bye","completion":"Goodbye"}\n|
  end

  # Chunked-upload flow (POST /uploads): the created upload.
  def sample_upload do
    %{
      "id" => "upload_test_123",
      "object" => "upload"
    }
  end

  # Part receipt returned by POST /uploads/{upload_id}/parts; its "id" is
  # what complete needs in "part_ids".
  def sample_upload_part(id \\ "part_test_123") do
    %{
      "id" => id,
      "object" => "part"
    }
  end

  # POST /uploads/{upload_id}/cancel on an upload that is not in progress
  # (already completed, or already cancelled): a 400 state error.
  def sample_upload_cancel_error do
    %{
      "error" => %{
        "message" => "Cannot cancel upload upload_test_123: it is already completed",
        "type" => "invalid_request_error",
        "param" => "upload_id",
        "code" => "invalid_state"
      }
    }
  end

  # POST /uploads/{upload_id}/complete on an upload that cannot be
  # completed (already cancelled, or missing parts): a 400 state error.
  def sample_upload_complete_error do
    %{
      "error" => %{
        "message" => "Cannot complete upload upload_test_123: it is already cancelled",
        "type" => "invalid_request_error",
        "param" => "part_ids",
        "code" => "invalid_state"
      }
    }
  end

  # POST /uploads/{upload_id}/parts on an upload in the wrong state, or a
  # part the API rejects (for example one below the 512 KB minimum): a
  # 400 state error.
  def sample_upload_part_error do
    %{
      "error" => %{
        "message" => "Cannot add a part to upload upload_test_123: it is already completed",
        "type" => "invalid_request_error",
        "param" => "data",
        "code" => "invalid_state"
      }
    }
  end

  # A response missing the "id" the chunked-upload flow needs (neither an
  # upload nor a part receipt carries one).
  def sample_id_less_response do
    %{"object" => "upload"}
  end
end

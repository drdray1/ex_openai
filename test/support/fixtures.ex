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

  def test_admin_client(stub_name, opts \\ []) do
    sample_admin_api_key()
    |> ExOpenAI.admin_client(Keyword.merge([plug: {Req.Test, stub_name}], opts))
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

  # ===========================================================================
  # Images
  # ===========================================================================

  # Generated image bytes (the "b64_json" field decodes to these; shaped
  # like the start of a small PNG).
  def sample_image_bytes, do: <<0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A>>

  # The base64 form the API returns for GPT image models.
  def sample_image_b64, do: Base.encode64(sample_image_bytes())

  # A generated image asset as returned in "data" (GPT image models always
  # return base64 "b64_json").
  def sample_image_asset(b64 \\ sample_image_b64()) do
    %{"b64_json" => b64}
  end

  def sample_image_usage do
    %{
      "total_tokens" => 100,
      "input_tokens" => 50,
      "output_tokens" => 50,
      "input_tokens_details" => %{"text_tokens" => 10, "image_tokens" => 40}
    }
  end

  # ImagesResponse from POST /images/generations and POST /images/edits.
  def sample_images_response do
    %{
      "created" => 1_734_220_800,
      "data" => [sample_image_asset()],
      "output_format" => "png",
      "size" => "1024x1024",
      "usage" => sample_image_usage()
    }
  end

  # The same response shape with a "url" asset (extract_image_urls/1).
  def sample_image_url_response do
    %{
      "created" => 1_734_220_800,
      "data" => [%{"url" => "https://example.com/img.png"}]
    }
  end

  # -- Streaming (partial image) events --

  def sample_image_gen_partial_event(index \\ 0) do
    %{
      "type" => "image_generation.partial_image",
      "b64_json" => sample_image_b64(),
      "created_at" => 1_620_000_000,
      "size" => "1024x1024",
      "quality" => "high",
      "background" => "transparent",
      "output_format" => "png",
      "partial_image_index" => index
    }
  end

  def sample_image_gen_completed_event do
    %{
      "type" => "image_generation.completed",
      "b64_json" => sample_image_b64(),
      "created_at" => 1_620_000_000,
      "size" => "1024x1024",
      "quality" => "high",
      "background" => "transparent",
      "output_format" => "png",
      "usage" => sample_image_usage()
    }
  end

  def sample_image_edit_partial_event(index \\ 0) do
    Map.put(sample_image_gen_partial_event(index), "type", "image_edit.partial_image")
  end

  def sample_image_edit_completed_event do
    %{
      "type" => "image_edit.completed",
      "b64_json" => sample_image_b64(),
      "created_at" => 1_620_000_000,
      "size" => "1024x1024",
      "quality" => "high",
      "background" => "transparent",
      "output_format" => "png",
      "usage" => sample_image_usage()
    }
  end

  # SSE wire format for an image stream: one `event:`/`data:` pair per
  # event, terminated by the `[DONE]` sentinel. Partial images arrive as
  # image_generation.partial_image / image_edit.partial_image events, then
  # the final image as the .completed event.
  def sample_image_sse_wire(events) do
    body =
      Enum.map_join(events, fn event ->
        "event: #{event["type"]}\ndata: #{Jason.encode!(event)}\n\n"
      end)

    body <> "data: [DONE]\n\n"
  end

  # POST /images/edits rejects an undecodable or missing input image (400).
  def sample_image_file_error do
    %{
      "error" => %{
        "message" => "The image could not be decoded",
        "type" => "invalid_request_error",
        "code" => "invalid_image"
      }
    }
  end

  # ===========================================================================
  # Vector Stores
  # ===========================================================================

  # Vector store object as returned by POST /vector_stores,
  # GET /vector_stores/{id}, and POST /vector_stores/{id} (modify).
  def sample_vector_store do
    %{
      "id" => "vs_test_123",
      "object" => "vector_store",
      "created_at" => 1_734_220_800,
      "name" => "Support docs",
      "description" => nil,
      "metadata" => %{"team" => "support"},
      "usage_bytes" => 1_823,
      "file_counts" => %{
        "in_progress" => 0,
        "completed" => 1,
        "failed" => 0,
        "cancelled" => 0,
        "total" => 1
      },
      "status" => "completed"
    }
  end

  def sample_vector_stores_list do
    %{
      "object" => "list",
      "data" => [sample_vector_store()],
      "first_id" => "vs_test_123",
      "last_id" => "vs_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_vector_store do
    %{
      "id" => "vs_test_123",
      "object" => "vector_store.deleted",
      "deleted" => true
    }
  end

  # Vector store file object as returned by
  # POST /vector_stores/{id}/files, GET .../files and
  # GET .../files/{file_id}. A freshly attached file is still indexing:
  # its "status" is "in_progress" until the API finishes chunking and
  # embedding it, then becomes "completed" (or "failed").
  def sample_vector_store_file(status \\ "completed") do
    %{
      "id" => "vsfile_test_123",
      "object" => "vector_store.file",
      "created_at" => 1_734_220_800,
      "usage_bytes" => 1_823,
      "origin_files_count" => 1,
      "last_active_at" => 1_734_220_800,
      "status" => status
    }
  end

  def sample_vector_store_files_list do
    %{
      "object" => "list",
      "data" => [sample_vector_store_file()],
      "first_id" => "vsfile_test_123",
      "last_id" => "vsfile_test_123",
      "has_more" => false
    }
  end

  # A vector store file that has been given searchable attributes
  # (create_file/4 "attributes" or update_file/5).
  def sample_vector_store_file_with_attributes do
    sample_vector_store_file()
    |> Map.put("attributes", %{"department" => "support"})
  end

  def sample_deleted_vector_store_file do
    %{
      "id" => "vsfile_test_123",
      "object" => "vector_store.file.deleted",
      "deleted" => true
    }
  end

  # Raw content of an attached file (GET
  # /vector_stores/{id}/files/{file_id}/content): the client must return
  # these bytes unchanged, never JSON-decoded.
  def sample_vector_store_file_content do
    ~s|{"text":"How do I reset my password? Go to Settings > Security."}\n|
  end

  # Vector store file batch object (POST
  # /vector_stores/{id}/file_batches and GET
  # .../file_batches/{batch_id}): the batch runs asynchronously, so a
  # freshly created batch has "status" => "in_progress" until every file
  # in it finishes (or the batch is cancelled).
  def sample_vector_store_file_batch(status \\ "in_progress") do
    %{
      "id" => "vsfb_test_123",
      "object" => "vector_store.file_batch",
      "created_at" => 1_734_220_800,
      "file_counts" => %{
        "in_progress" => 1,
        "completed" => 0,
        "failed" => 0,
        "cancelled" => 0,
        "total" => 1
      },
      "status" => status
    }
  end

  # Files listed within a batch
  # (GET .../file_batches/{batch_id}/files): a running batch lists its
  # files with "status" => "in_progress".
  def sample_vector_store_file_batch_files_list do
    %{
      "object" => "list",
      "data" => [sample_vector_store_file("in_progress")],
      "first_id" => "vsfile_test_123",
      "last_id" => "vsfile_test_123",
      "has_more" => false
    }
  end

  # POST .../file_batches/{batch_id}/cancel on a batch that already
  # finished: a 400 state error.
  def sample_vector_store_file_batch_cancel_error do
    %{
      "error" => %{
        "message" => "Cannot cancel batch vsfb_test_123: it is not in progress",
        "type" => "invalid_request_error",
        "param" => "batch_id",
        "code" => "invalid_state"
      }
    }
  end

  # Search results (POST /vector_stores/{id}/search), including a
  # result set filtered by the "attributes" the files were tagged with.
  def sample_vector_store_search_results do
    %{
      "model" => "text-embedding-3-small",
      "vector_store_id" => "vs_test_123",
      "search_query" => "How do I reset my password?",
      "results" => [
        %{
          "score" => 0.92,
          "file_id" => "file_test_123",
          "filename" => "training_examples.jsonl",
          "attributes" => %{"department" => "support"},
          "text" => "How do I reset my password? Go to Settings > Security.",
          "ranked_from_position" => 0
        }
      ]
    }
  end

  # ===========================================================================
  # Batches
  # ===========================================================================

  # Batch object as returned by POST /batches, GET /batches/{id}, and
  # POST /batches/{id}/cancel: the batch runs asynchronously, so a
  # freshly created batch has "status" => "in_progress" until it
  # completes, fails, expires, or is cancelled.
  def sample_batch(status \\ "in_progress") do
    %{
      "id" => "batch_test_123",
      "object" => "batch",
      "completion_window" => "24h",
      "created_at" => 1_734_220_800,
      "endpoint" => "/v1/chat/completions",
      "input_file_id" => "file_test_456",
      "metadata" => %{"team" => "evals"},
      "status" => status,
      "request_counts" => %{"canceled" => 0, "completed" => 0, "failed" => 0, "total" => 1},
      "errors" => nil
    }
  end

  # A completed batch carries the "result_file_id" to download.
  def sample_completed_batch do
    sample_batch("completed")
    |> Map.put("result_file_id", "file_test_789")
    |> Map.put("request_counts", %{
      "canceled" => 0,
      "completed" => 1,
      "failed" => 0,
      "total" => 1
    })
  end

  def sample_batches_list do
    %{
      "object" => "list",
      "data" => [sample_batch()],
      "first_id" => "batch_test_123",
      "last_id" => "batch_test_123",
      "has_more" => false
    }
  end

  # A second page of batch objects for the "after"/"limit" pagination
  # params of GET /batches.
  def sample_batches_page do
    %{
      "object" => "list",
      "data" => [sample_batch() |> Map.put("id", "batch_test_456")],
      "first_id" => "batch_test_456",
      "last_id" => "batch_test_456",
      "has_more" => false
    }
  end

  # POST /batches/{batch_id}/cancel on a batch that already reached a
  # terminal status: a 400 state error.
  def sample_batch_cancel_error do
    %{
      "error" => %{
        "message" =>
          "Cannot cancel batch batch_test_123: it is already in a terminal state (completed)",
        "type" => "invalid_request_error",
        "param" => "batch_id",
        "code" => "invalid_state"
      }
    }
  end

  # POST /batches with a body the API rejects (for example a missing
  # "completion_window"): a 400 validation error.
  def sample_batch_create_error do
    %{
      "error" => %{
        "message" => "Missing required parameter: completion_window",
        "type" => "invalid_request_error",
        "param" => "completion_window",
        "code" => "missing_required_param"
      }
    }
  end

  # ===========================================================================
  # Realtime (ExOpenAI.Realtime)
  # ===========================================================================

  # The SDP offer posted to POST /realtime/calls (body/`sdp` part content).
  def sample_sdp_offer do
    """
    v=0
    o=- 123456789 123456789 IN IP4 127.0.0.1
    s=-
    t=0 0
    a=group:BUNDLE 0
    m=audio 9 UDP/TLS/RTP/SAVPF 111
    c=IN IP4 0.0.0.0
    a=rtcp-mux
    a=rtpmap:111 opus/48000/2
    a=sendrecv
    """
  end

  # The SDP answer body an application/sdp response to
  # POST /realtime/calls carries.
  def sample_sdp_answer do
    """
    v=0
    o=- 987654321 987654321 IN IP4 127.0.0.1
    s=-
    t=0 0
    a=group:BUNDLE 0
    m=audio 9 UDP/TLS/RTP/SAVPF 111
    c=IN IP4 0.0.0.0
    a=rtcp-mux
    a=rtpmap:111 opus/48000/2
    a=recvonly
    """
  end

  # POST /realtime/calls/{call_id}/accept — the accepted call object.
  def sample_realtime_call(status \\ "in_progress") do
    %{
      "object" => "realtime.call",
      "id" => "call_test_123",
      "status" => status,
      "created_at" => 1_734_220_800
    }
  end

  # 400 state error from the realtime call endpoints (for example hanging
  # up a call that already ended).
  def sample_realtime_call_state_error do
    %{
      "error" => %{
        "message" => "Cannot hang up call call_test_123: it is no longer active",
        "type" => "invalid_request_error",
        "param" => "call_id",
        "code" => "invalid_state"
      }
    }
  end

  # 404 from the realtime call endpoints for an unknown call id.
  def sample_realtime_call_not_found do
    %{
      "error" => %{
        "message" => "No such realtime call: call_missing",
        "type" => "invalid_request_error",
        "param" => "call_id",
        "code" => "not_found"
      }
    }
  end

  # POST /realtime/client_secrets — the short-lived secret clients present
  # when connecting to the realtime WebSocket.
  def sample_realtime_client_secret do
    %{
      "client_secret" => %{
        "value" => "cs_sk_test_realtime_secret_123",
        "expires_at" => 1_734_224_400
      },
      "session" => %{
        "object" => "realtime.session",
        "id" => "sess_test_123",
        "model" => "gpt-realtime"
      }
    }
  end

  # POST /realtime/sessions — the created realtime session.
  def sample_realtime_session do
    %{
      "object" => "realtime.session",
      "id" => "sess_test_456",
      "model" => "gpt-realtime",
      "modalities" => ["audio", "text"]
    }
  end

  # POST /realtime/transcription_sessions — the created session with
  # transcription-only audio input.
  def sample_realtime_transcription_session do
    %{
      "object" => "realtime.session",
      "id" => "sess_test_789",
      "model" => "gpt-realtime-whisper",
      "modalities" => ["text"]
    }
  end

  # A `session.updated` server event from the realtime WebSocket stream.
  def sample_realtime_session_updated_event do
    %{
      "type" => "session.updated",
      "event_id" => "event_test_123",
      "session" => %{
        "object" => "realtime.session",
        "id" => "sess_test_123",
        "model" => "gpt-realtime"
      }
    }
  end

  # A `response.output_audio.delta` server event (base64 PCM audio).
  def sample_realtime_audio_delta_event do
    %{
      "type" => "response.output_audio.delta",
      "event_id" => "event_test_456",
      "item_id" => "item_test_123",
      "response_id" => "resp_test_123",
      "output_index" => 0,
      "content_index" => 0,
      "delta" => Base.encode64("rawpcm")
    }
  end

  # A `response.done` server event terminating a model response.
  def sample_realtime_response_done_event do
    %{
      "type" => "response.done",
      "event_id" => "event_test_789",
      "response" => %{
        "object" => "realtime.response",
        "id" => "resp_test_123",
        "status" => "completed"
      }
    }
  end

  # ===========================================================================
  # Live (ExOpenAI.Live)
  # ===========================================================================

  # POST /live/sessions — an agent phone-call session.
  def sample_live_session(status \\ "active") do
    %{
      "object" => "realtime.session",
      "id" => "live_test_123",
      "status" => status,
      "model" => "gpt-realtime",
      "created_at" => 1_734_220_800
    }
  end

  # 400 state error from the Live session endpoints (for example forking
  # a session that already ended).
  def sample_live_session_state_error do
    %{
      "error" => %{
        "message" => "Cannot fork live session live_test_123: it is no longer active",
        "type" => "invalid_request_error",
        "param" => "session_id",
        "code" => "invalid_state"
      }
    }
  end

  # GET /live/sessions/{session_id}/content — the call recording as raw
  # WAV bytes (a minimal 44-byte RIFF/WAVE header plus a few samples).
  def sample_live_recording_content do
    <<"RIFF", 36::little-32, "WAVE", "fmt ", 16::little-32, 1::little-16, 1::little-16,
      8_000::little-32, 16_000::little-32, 2::little-16, 16::little-16, "data", 4::little-32,
      0::little-16, 0::little-16>>
  end

  # ===========================================================================
  # Webhooks (ExOpenAI.Webhooks)
  # ===========================================================================

  # A signing secret in the form OpenAI returns it: the "whsec_" prefix
  # plus base64-encoded key bytes (POST /webhook_endpoints and
  # POST /webhook_endpoints/{id}/rotate_secret).
  def webhook_signing_secret, do: "whsec_" <> Base.encode64("samplekey")

  # The signing secret from *before* a rotation: during the rotation
  # window a webhook may present either secret's signature in the
  # webhook-signature header.
  def rotated_webhook_signing_secret, do: "whsec_" <> Base.encode64("previouskey!")

  # Webhook endpoint object (GET /webhook_endpoints/{id}). The one-time
  # "secret" only appears in the create and rotate responses.
  def sample_webhook_endpoint do
    %{
      "id" => "whsec_ep_test_123",
      "object" => "webhook.endpoint",
      "url" => "https://example.com/webhooks/openai",
      "description" => "Production endpoint",
      "events" => ["response.completed", "batch.completed"],
      "status" => "enabled",
      "created_at" => 1_734_220_800
    }
  end

  # The create/rotate response shape: the endpoint plus the "secret"
  # shown exactly once.
  def sample_created_webhook_endpoint(secret \\ webhook_signing_secret()) do
    sample_webhook_endpoint() |> Map.put("secret", secret)
  end

  def sample_webhook_endpoints_list do
    %{
      "object" => "list",
      "data" => [sample_webhook_endpoint()],
      "first_id" => "whsec_ep_test_123",
      "last_id" => "whsec_ep_test_123",
      "has_more" => false
    }
  end

  # One event type entry for GET /webhook_event_types (the full list is
  # in the webhooks section of docs/openapi-surface.md).
  def sample_webhook_event_type(event \\ "response.completed") do
    %{"event" => event, "description" => "#{event} was emitted"}
  end

  def sample_webhook_event_types_list do
    %{
      "object" => "list",
      "data" => [sample_webhook_event_type(), sample_webhook_event_type("batch.completed")],
      "first_id" => "response.completed",
      "last_id" => "batch.completed",
      "has_more" => false
    }
  end

  # The raw webhook event body the API POSTs to a subscriber endpoint —
  # exactly what verify_signature/4 is given (the raw bytes, not a
  # re-encoded map).
  def sample_webhook_event_body do
    Jason.encode!(%{
      "id" => "msg_evt_test_123",
      "type" => "response.completed",
      "created_at" => 1_734_220_800,
      "data" => %{
        "id" => "resp_test_123",
        "object" => "response",
        "status" => "completed"
      }
    })
  end

  # Standard Webhooks signature for tests: HMAC-SHA256 over
  # "<webhook-id>.<webhook-timestamp>.<body>", base64-encoded. A
  # "whsec_"-prefixed secret is base64-decoded after the prefix; a
  # secret without the prefix is used as-is.
  def webhook_signature(body, webhook_id, timestamp, secret) do
    key =
      case secret do
        "whsec_" <> encoded -> Base.decode64!(encoded)
        raw -> raw
      end

    digest = :crypto.mac(:hmac, :sha256, key, "#{webhook_id}.#{timestamp}.#{body}")
    Base.encode64(digest)
  end

  # The Standard Webhooks headers as a list of {name, value} tuples
  # (the shape Plug.Conn.req_headers/1 returns).
  def webhook_headers(webhook_id, timestamp, signature_value) do
    [
      {"webhook-id", webhook_id},
      {"webhook-timestamp", timestamp},
      {"webhook-signature", signature_value}
    ]
  end

  # ===========================================================================
  # Agents (ExOpenAI.Agents)
  # ===========================================================================

  # Agent object as returned by POST /agents, GET /agents/{id}, and
  # POST /agents/{id} (update).
  def sample_agent do
    %{
      "id" => "agent_test_123",
      "object" => "agent",
      "created_at" => 1_734_220_800,
      "name" => "Support triage",
      "model" => "gpt-6-luna",
      "instructions" => "Triage incoming support tickets.",
      "tools" => []
    }
  end

  def sample_agents_list do
    %{
      "object" => "list",
      "data" => [sample_agent()],
      "first_id" => "agent_test_123",
      "last_id" => "agent_test_123",
      "has_more" => false
    }
  end

  # A second page of agent objects for the after/limit pagination.
  def sample_agents_page do
    %{
      "object" => "list",
      "data" => [sample_agent() |> Map.put("id", "agent_test_456")],
      "first_id" => "agent_test_456",
      "last_id" => "agent_test_456",
      "has_more" => false
    }
  end

  def sample_deleted_agent do
    %{
      "id" => "agent_test_123",
      "object" => "agent.deleted",
      "deleted" => true
    }
  end

  # POST /agents with a body the API rejects (for example a missing
  # "model"): a 400 validation error.
  def sample_agent_create_error do
    %{
      "error" => %{
        "message" => "Missing required parameter: model",
        "type" => "invalid_request_error",
        "param" => "model",
        "code" => "missing_required_param"
      }
    }
  end

  # ===========================================================================
  # Agents — Automations (ExOpenAI.Agents.Automations)
  # ===========================================================================

  # Automation object (POST /agents/automations and the read/update
  # endpoints): a freshly created automation is active until paused.
  def sample_automation(status \\ "active") do
    %{
      "id" => "automation_test_123",
      "object" => "agent.automation",
      "created_at" => 1_734_220_800,
      "agent" => "agent_test_123",
      "trigger" => %{"type" => "schedule", "cron" => "0 9 * * *"},
      "status" => status
    }
  end

  def sample_automations_list do
    %{
      "object" => "list",
      "data" => [sample_automation()],
      "first_id" => "automation_test_123",
      "last_id" => "automation_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_automation do
    %{
      "id" => "automation_test_123",
      "object" => "agent.automation.deleted",
      "deleted" => true
    }
  end

  # A paused/resumed automation carries the matching "status".
  def sample_paused_automation, do: sample_automation("paused")

  # One run of an automation (POST .../invocations); it runs
  # asynchronously, so a fresh invocation is "queued" or "in_progress".
  def sample_automation_invocation(status \\ "queued") do
    %{
      "id" => "invocation_test_123",
      "object" => "agent.automation.invocation",
      "automation" => "automation_test_123",
      "created_at" => 1_734_220_800,
      "status" => status
    }
  end

  def sample_automation_invocations_list do
    %{
      "object" => "list",
      "data" => [sample_automation_invocation()],
      "first_id" => "invocation_test_123",
      "last_id" => "invocation_test_123",
      "has_more" => false
    }
  end

  # Pausing an automation that is already paused (or resuming one that is
  # not paused): a 400 state error.
  def sample_automation_state_error do
    %{
      "error" => %{
        "message" => "Cannot pause automation automation_test_123: it is already paused",
        "type" => "invalid_request_error",
        "param" => "automation_id",
        "code" => "invalid_state"
      }
    }
  end

  # ===========================================================================
  # Agents — Environments (ExOpenAI.Agents.Environments)
  # ===========================================================================

  # Agent environment object (POST /agents/environments and the
  # retrieve endpoint).
  def sample_agent_environment do
    %{
      "id" => "env_test_123",
      "object" => "agent.environment",
      "created_at" => 1_734_220_800,
      "name" => "research-sandbox",
      "template" => "env_tpl_test_123"
    }
  end

  def sample_agent_environments_list do
    %{
      "object" => "list",
      "data" => [sample_agent_environment()],
      "first_id" => "env_test_123",
      "last_id" => "env_test_123",
      "has_more" => false
    }
  end

  # A file written into / listed from an environment
  # (POST/GET /agents/environments/{id}/files).
  def sample_agent_environment_file do
    %{
      "id" => "env_file_test_123",
      "object" => "agent.environment.file",
      "path" => "notes.txt",
      "content" => "hello"
    }
  end

  def sample_agent_environment_files_list do
    %{
      "object" => "list",
      "data" => [sample_agent_environment_file()],
      "first_id" => "env_file_test_123",
      "last_id" => "env_file_test_123",
      "has_more" => false
    }
  end

  # Agent environment template object (POST
  # /agents/environments/templates and the template endpoints).
  def sample_agent_environment_template do
    %{
      "id" => "env_tpl_test_123",
      "object" => "agent.environment.template",
      "created_at" => 1_734_220_800,
      "name" => "python-sandbox",
      "runtime" => %{"image" => "python:3.12"}
    }
  end

  def sample_agent_environment_templates_list do
    %{
      "object" => "list",
      "data" => [sample_agent_environment_template()],
      "first_id" => "env_tpl_test_123",
      "last_id" => "env_tpl_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_agent_environment_template do
    %{
      "id" => "env_tpl_test_123",
      "object" => "agent.environment.template.deleted",
      "deleted" => true
    }
  end

  # ===========================================================================
  # Agents — History stores (ExOpenAI.Agents.HistoryStores)
  # ===========================================================================

  # History store object (POST /agents/history_stores and the
  # retrieve/update endpoints).
  def sample_history_store do
    %{
      "id" => "hstore_test_123",
      "object" => "agent.history_store",
      "created_at" => 1_734_220_800,
      "name" => "support transcripts"
    }
  end

  def sample_history_stores_list do
    %{
      "object" => "list",
      "data" => [sample_history_store()],
      "first_id" => "hstore_test_123",
      "last_id" => "hstore_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_history_store do
    %{
      "id" => "hstore_test_123",
      "object" => "agent.history_store.deleted",
      "deleted" => true
    }
  end

  # GET /agents/history_stores/{id}/sessions: the sessions recorded in the
  # store.
  def sample_history_store_sessions do
    %{
      "object" => "list",
      "data" => [sample_agent_session()],
      "first_id" => "sess_test_123",
      "last_id" => "sess_test_123",
      "has_more" => false
    }
  end

  # ===========================================================================
  # Agents — Memory stores (ExOpenAI.Agents.MemoryStores)
  # ===========================================================================

  # Memory store object (POST /agents/memory_stores and the
  # retrieve/update endpoints).
  def sample_memory_store do
    %{
      "id" => "mstore_test_123",
      "object" => "agent.memory_store",
      "created_at" => 1_734_220_800,
      "name" => "customer facts"
    }
  end

  def sample_memory_stores_list do
    %{
      "object" => "list",
      "data" => [sample_memory_store()],
      "first_id" => "mstore_test_123",
      "last_id" => "mstore_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_memory_store do
    %{
      "id" => "mstore_test_123",
      "object" => "agent.memory_store.deleted",
      "deleted" => true
    }
  end

  # Memory note object (POST/GET /agents/memory_stores/{id}/notes and the
  # note endpoints).
  def sample_memory_note do
    %{
      "id" => "note_test_123",
      "object" => "agent.memory_note",
      "created_at" => 1_734_220_800,
      "content" => "The customer prefers email support."
    }
  end

  def sample_memory_notes_list do
    %{
      "object" => "list",
      "data" => [sample_memory_note()],
      "first_id" => "note_test_123",
      "last_id" => "note_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_memory_note do
    %{
      "id" => "note_test_123",
      "object" => "agent.memory_note.deleted",
      "deleted" => true
    }
  end

  # ===========================================================================
  # Agents — Sessions (ExOpenAI.Agents.Sessions)
  # ===========================================================================

  # Agent session object (POST /agents/sessions and the retrieve/update
  # endpoints): a fresh session is running until it completes.
  def sample_agent_session(status \\ "in_progress") do
    %{
      "id" => "sess_test_123",
      "object" => "agent.session",
      "created_at" => 1_734_220_800,
      "agent" => "agent_test_123",
      "status" => status
    }
  end

  def sample_agent_sessions_list do
    %{
      "object" => "list",
      "data" => [sample_agent_session()],
      "first_id" => "sess_test_123",
      "last_id" => "sess_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_agent_session do
    %{
      "id" => "sess_test_123",
      "object" => "agent.session.deleted",
      "deleted" => true
    }
  end

  # Session artifact metadata (GET /agents/sessions/{id}/artifacts and
  # .../artifacts/{artifact_id}); its bytes come from
  # sample_agent_artifact_content/0.
  def sample_agent_session_artifact do
    %{
      "id" => "artifact_test_123",
      "object" => "agent.session.artifact",
      "created_at" => 1_734_220_800,
      "filename" => "report.png",
      "content_type" => "image/png"
    }
  end

  def sample_agent_session_artifacts_list do
    %{
      "object" => "list",
      "data" => [sample_agent_session_artifact()],
      "first_id" => "artifact_test_123",
      "last_id" => "artifact_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_agent_session_artifact do
    %{
      "id" => "artifact_test_123",
      "object" => "agent.session.artifact.deleted",
      "deleted" => true
    }
  end

  # Raw artifact bytes (GET .../artifacts/{artifact_id}/content): shaped
  # like the start of a small PNG; the client must return them unchanged,
  # never JSON-decoded.
  def sample_agent_artifact_content, do: <<0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A>>

  # A session turn (GET /agents/sessions/{id}/turns and
  # .../turns/{turn_id}).
  def sample_agent_session_turn do
    %{
      "id" => "turn_test_123",
      "object" => "agent.session.turn",
      "session" => "sess_test_123",
      "created_at" => 1_734_220_800
    }
  end

  def sample_agent_session_turns_list do
    %{
      "object" => "list",
      "data" => [sample_agent_session_turn()],
      "first_id" => "turn_test_123",
      "last_id" => "turn_test_123",
      "has_more" => false
    }
  end

  # An item (message) within a session or a turn (GET .../items).
  def sample_agent_session_item do
    %{
      "id" => "item_test_123",
      "object" => "agent.session.item",
      "type" => "message",
      "role" => "user",
      "content" => "Summarize this chart note."
    }
  end

  def sample_agent_session_items_list do
    %{
      "object" => "list",
      "data" => [sample_agent_session_item()],
      "first_id" => "item_test_123",
      "last_id" => "item_test_123",
      "has_more" => false
    }
  end

  # An outcome evaluation (GET .../outcomes/{outcome_id}/evaluations and
  # .../evaluations/{evaluation_id}).
  def sample_agent_session_outcome_evaluation do
    %{
      "id" => "evaluation_test_123",
      "object" => "agent.session.evaluation",
      "outcome" => "outcome_test_123",
      "created_at" => 1_734_220_800,
      "score" => 0.92,
      "passed" => true
    }
  end

  def sample_agent_session_outcome_evaluations_list do
    %{
      "object" => "list",
      "data" => [sample_agent_session_outcome_evaluation()],
      "first_id" => "evaluation_test_123",
      "last_id" => "evaluation_test_123",
      "has_more" => false
    }
  end

  # A session trace (GET .../traces): the instrumentation record of one
  # run.
  def sample_agent_session_trace do
    %{
      "id" => "trace_test_123",
      "object" => "agent.session.trace",
      "session" => "sess_test_123",
      "created_at" => 1_734_220_800
    }
  end

  def sample_agent_session_traces_list do
    %{
      "object" => "list",
      "data" => [sample_agent_session_trace()],
      "first_id" => "trace_test_123",
      "last_id" => "trace_test_123",
      "has_more" => false
    }
  end

  # A subagent spawned within a session (GET .../subagents and
  # .../subagents/{subagent_id}).
  def sample_agent_subagent do
    %{
      "id" => "subagent_test_123",
      "object" => "agent.session.subagent",
      "session" => "sess_test_123",
      "agent" => "agent_test_456",
      "created_at" => 1_734_220_800,
      "status" => "running"
    }
  end

  def sample_agent_subagents_list do
    %{
      "object" => "list",
      "data" => [sample_agent_subagent()],
      "first_id" => "subagent_test_123",
      "last_id" => "subagent_test_123",
      "has_more" => false
    }
  end

  # A turn recorded within a subagent's run.
  def sample_agent_subagent_turn do
    %{
      "id" => "turn_test_456",
      "object" => "agent.session.subagent.turn",
      "subagent" => "subagent_test_123",
      "created_at" => 1_734_220_800
    }
  end

  def sample_agent_subagent_turns_list do
    %{
      "object" => "list",
      "data" => [sample_agent_subagent_turn()],
      "first_id" => "turn_test_456",
      "last_id" => "turn_test_456",
      "has_more" => false
    }
  end

  # POST .../sessions/{id}/events — the input events were accepted.
  def sample_agent_session_events_result do
    %{
      "object" => "list",
      "data" => [
        %{
          "id" => "event_test_123",
          "object" => "agent.session.input_event",
          "accepted" => true
        }
      ]
    }
  end

  # A session event as delivered on the GET .../events SSE stream. The
  # event type lives in the JSON body ("type"), so no `event:` line is
  # needed.
  def sample_agent_session_event(type \\ "session.message.delta") do
    %{
      "type" => type,
      "session" => "sess_test_123",
      "created_at" => 1_734_220_800
    }
  end

  # SSE wire format for a session events stream: one `data:` frame per
  # event, terminated by the `[DONE]` sentinel.
  def sample_agent_session_events_wire(events) do
    body = Enum.map_join(events, fn event -> "data: #{Jason.encode!(event)}\n\n" end)
    body <> "data: [DONE]\n\n"
  end

  # ===========================================================================
  # Containers (ExOpenAI.Containers)
  # ===========================================================================

  # Container object as returned by POST /containers and
  # GET /containers/{id}: an idle container between runs.
  def sample_container do
    %{
      "id" => "container_test_123",
      "object" => "container",
      "created_at" => 1_734_220_800,
      "name" => "analysis sandbox",
      "status" => "idle",
      "expires_after" => %{"anchor" => "last_active_at", "minutes" => 60},
      "template" => nil
    }
  end

  def sample_containers_list do
    %{
      "object" => "list",
      "data" => [sample_container()],
      "first_id" => "container_test_123",
      "last_id" => "container_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_container do
    %{
      "id" => "container_test_123",
      "object" => "container.deleted",
      "deleted" => true
    }
  end

  # Container file object as returned by POST /containers/{id}/files,
  # GET .../files and GET .../files/{file_id}.
  def sample_container_file do
    %{
      "id" => "cfile_test_123",
      "object" => "container.file",
      "container" => "container_test_123",
      "created_at" => 1_734_220_800,
      "path" => "input.jsonl"
    }
  end

  def sample_container_files_list do
    %{
      "object" => "list",
      "data" => [sample_container_file()],
      "first_id" => "cfile_test_123",
      "last_id" => "cfile_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_container_file do
    %{
      "id" => "cfile_test_123",
      "object" => "container.file.deleted",
      "deleted" => true
    }
  end

  # Raw content of a container file (GET
  # /containers/{id}/files/{file_id}/content): a fine-tuning-style
  # JSONL file; the client must return these bytes unchanged, never
  # JSON-decoded.
  def sample_container_file_content do
    ~s|{"prompt":"Say hi","completion":"Hello"}\n|
  end

  # POST /containers with a body the API rejects (for example a missing
  # "name"): a 400 validation error.
  def sample_container_create_error do
    %{
      "error" => %{
        "message" => "Missing required parameter: name",
        "type" => "invalid_request_error",
        "param" => "name",
        "code" => "missing_required_param"
      }
    }
  end

  # ===========================================================================
  # Skills (ExOpenAI.Skills)
  # ===========================================================================

  # Skill object as returned by POST /skills, GET /skills/{id} and
  # POST /skills/{id} (update default version).
  def sample_skill do
    %{
      "id" => "skill_test_123",
      "object" => "skill",
      "created_at" => 1_734_220_800,
      "name" => "invoice-parser",
      "default_version" => "1"
    }
  end

  def sample_skills_list do
    %{
      "object" => "list",
      "data" => [sample_skill()],
      "first_id" => "skill_test_123",
      "last_id" => "skill_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_skill do
    %{
      "id" => "skill_test_123",
      "object" => "skill.deleted",
      "deleted" => true
    }
  end

  # Raw content of a skill (GET /skills/{id}/content) — its default
  # version's files (here, a markdown skill file). The client must return
  # these bytes unchanged.
  def sample_skill_content do
    "# Invoice parser\n\nExtract invoice fields from attached PDFs.\n"
  end

  # Skill version object (POST /skills/{id}/versions and the version
  # read/delete endpoints); versions are immutable snapshots of a skill.
  def sample_skill_version(version \\ "1") do
    %{
      "skill" => "skill_test_123",
      "version" => version,
      "object" => "skill.version",
      "created_at" => 1_734_220_800,
      "status" => "ready"
    }
  end

  def sample_skill_versions_list do
    %{
      "object" => "list",
      "data" => [sample_skill_version()],
      "first_id" => "1",
      "last_id" => "1",
      "has_more" => false
    }
  end

  def sample_deleted_skill_version do
    %{
      "skill" => "skill_test_123",
      "version" => "1",
      "object" => "skill.version.deleted",
      "deleted" => true
    }
  end

  # Raw content of a specific version (GET
  # /skills/{id}/versions/{version}/content).
  def sample_skill_version_content do
    "# Invoice parser\n\nAlso extract totals and due dates.\n"
  end

  # POST /skills with a body the API rejects (for example a missing
  # "name"): a 400 validation error.
  def sample_skill_create_error do
    %{
      "error" => %{
        "message" => "Missing required parameter: name",
        "type" => "invalid_request_error",
        "param" => "name",
        "code" => "missing_required_param"
      }
    }
  end

  # ===========================================================================
  # ChatKit (ExOpenAI.ChatKit)
  # ===========================================================================

  # ChatKit session object (POST /chatkit/sessions): "client_secret" is
  # what the hosted ChatKit frontend presents when it connects.
  def sample_chatkit_session do
    %{
      "id" => "chatkit_sess_test_123",
      "object" => "chatkit.session",
      "created_at" => 1_734_220_800,
      "workflow" => "chatkit_workflow_test_123",
      "status" => "active",
      "client_secret" => %{
        "value" => "csk_test_secret_123",
        "expires_at" => 1_734_224_400
      }
    }
  end

  # The session as the cancel endpoint returns it
  # (POST /chatkit/sessions/{id}/cancel).
  def sample_cancelled_chatkit_session do
    sample_chatkit_session()
    |> Map.put("status", "cancelled")
    |> Map.delete("client_secret")
  end

  # A ChatKit thread (GET /chatkit/threads/{id}).
  def sample_chatkit_thread do
    %{
      "id" => "chatkit_thread_test_123",
      "object" => "chatkit.thread",
      "created_at" => 1_734_220_800,
      "session" => "chatkit_sess_test_123",
      "status" => "active"
    }
  end

  def sample_chatkit_threads_list do
    %{
      "object" => "list",
      "data" => [sample_chatkit_thread()],
      "first_id" => "chatkit_thread_test_123",
      "last_id" => "chatkit_thread_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_chatkit_thread do
    %{
      "id" => "chatkit_thread_test_123",
      "object" => "chatkit.thread.deleted",
      "deleted" => true
    }
  end

  # One item (message) in a ChatKit thread (GET
  # /chatkit/threads/{id}/items).
  def sample_chatkit_thread_item do
    %{
      "id" => "chatkit_item_test_123",
      "object" => "chatkit.thread.item",
      "thread" => "chatkit_thread_test_123",
      "type" => "message",
      "role" => "user",
      "content" => "Hello from ChatKit"
    }
  end

  def sample_chatkit_thread_items_list do
    %{
      "object" => "list",
      "data" => [sample_chatkit_thread_item()],
      "first_id" => "chatkit_item_test_123",
      "last_id" => "chatkit_item_test_123",
      "has_more" => false
    }
  end

  # POST /chatkit/sessions/{id}/cancel on a session that already ended
  # (or was never running): a 400 state error.
  def sample_chatkit_session_state_error do
    %{
      "error" => %{
        "message" => "Cannot cancel session chatkit_sess_test_123: it is already cancelled",
        "type" => "invalid_request_error",
        "param" => "session_id",
        "code" => "invalid_state"
      }
    }
  end

  # ===========================================================================
  # Vaults (ExOpenAI.Vaults)
  # ===========================================================================

  # Vault object as returned by POST /vaults, GET /vaults/{id} and
  # POST /vaults/{id} (update).
  def sample_vault do
    %{
      "id" => "vault_test_123",
      "object" => "vault",
      "created_at" => 1_734_220_800,
      "name" => "prod integrations"
    }
  end

  def sample_vaults_list do
    %{
      "object" => "list",
      "data" => [sample_vault()],
      "first_id" => "vault_test_123",
      "last_id" => "vault_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_vault do
    %{
      "id" => "vault_test_123",
      "object" => "vault.deleted",
      "deleted" => true
    }
  end

  # Vault credential object (POST /vaults/{id}/credentials and the
  # credential read endpoints): listing/retrieval never echoes the
  # secret "value" back.
  def sample_vault_credential do
    %{
      "id" => "vcred_test_123",
      "object" => "vault.credential",
      "vault" => "vault_test_123",
      "created_at" => 1_734_220_800,
      "name" => "github-token"
    }
  end

  def sample_vault_credentials_list do
    %{
      "object" => "list",
      "data" => [sample_vault_credential()],
      "first_id" => "vcred_test_123",
      "last_id" => "vcred_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_vault_credential do
    %{
      "id" => "vcred_test_123",
      "object" => "vault.credential.deleted",
      "deleted" => true
    }
  end

  # The credential as the rotation endpoint returns it
  # (POST /vaults/{id}/credentials/{credential_id}): the updated
  # credential carries the replacement "value".
  def sample_rotated_vault_credential do
    sample_vault_credential()
    |> Map.put("value", "ghp_rotated_secret")
    |> Map.put("updated_at", 1_734_307_200)
  end

  # POST /vaults/{id}/credentials/{credential_id} on a credential that
  # cannot be rotated (for example an unknown one): a 404 error.
  def sample_vault_credential_not_found do
    %{
      "error" => %{
        "message" => "No such vault credential: vcred_missing",
        "type" => "invalid_request_error",
        "param" => "credential_id",
        "code" => "not_found"
      }
    }
  end

  # ===========================================================================
  # Organization administration (ExOpenAI.Admin and Admin.* sub-modules)
  # ===========================================================================

  def sample_organization do
    %{
      "id" => "org_test_123",
      "object" => "organization",
      "title" => "Test Organization",
      "settings" => %{}
    }
  end

  def sample_admin_api_key_record do
    %{
      "id" => "ak_test_123",
      "object" => "admin.api_key",
      "name" => "Admin key",
      "owner" => %{"type" => "organization", "id" => "org_test_123"},
      "redacted_value" => "sk-admin-...test",
      "created_at" => 1_734_307_200
    }
  end

  def sample_admin_api_keys_list do
    %{
      "object" => "list",
      "data" => [sample_admin_api_key_record()],
      "first_id" => "ak_test_123",
      "last_id" => "ak_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_admin_api_key do
    %{
      "id" => "ak_test_123",
      "object" => "admin.api_key.deleted",
      "deleted" => true
    }
  end

  def sample_project_api_key_record do
    %{
      "id" => "pak_test_123",
      "object" => "admin.api_key",
      "name" => "Project key",
      "owner" => %{"type" => "project", "id" => "proj_test_123"},
      "redacted_value" => "sk-proj-...test",
      "created_at" => 1_734_307_200
    }
  end

  def sample_project_api_keys_list do
    %{
      "object" => "list",
      "data" => [sample_project_api_key_record()],
      "first_id" => "pak_test_123",
      "last_id" => "pak_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_project_api_key do
    %{
      "id" => "pak_test_123",
      "object" => "admin.api_key.deleted",
      "deleted" => true
    }
  end

  def sample_audit_log do
    %{
      "id" => "auditlog_test_123",
      "object" => "audit_log",
      "event_type" => "api_key.created",
      "actor" => %{"type" => "api_key", "id" => "ak_test_123"},
      "created_at" => 1_734_307_200
    }
  end

  def sample_audit_logs_list do
    %{
      "object" => "list",
      "data" => [sample_audit_log()],
      "first_id" => "auditlog_test_123",
      "last_id" => "auditlog_test_123",
      "has_more" => false
    }
  end

  def sample_certificate do
    %{
      "id" => "cert_test_123",
      "object" => "certificate",
      "filename" => "cert_test.pem",
      "active" => false,
      "created_at" => 1_734_307_200
    }
  end

  def sample_certificates_list do
    %{
      "object" => "list",
      "data" => [sample_certificate()],
      "first_id" => "cert_test_123",
      "last_id" => "cert_test_123",
      "has_more" => false
    }
  end

  def sample_certificate_activation do
    %{
      "object" => "certificate.activation",
      "ids" => ["cert_test_123"],
      "active" => true
    }
  end

  def sample_certificate_deactivation do
    %{
      "object" => "certificate.deactivation",
      "ids" => ["cert_test_123"],
      "active" => false
    }
  end

  def sample_deleted_certificate do
    %{
      "id" => "cert_test_123",
      "object" => "certificate.deleted",
      "deleted" => true
    }
  end

  def sample_data_retention do
    %{
      "object" => "data_retention",
      "retention_days" => 30,
      "zero_data_retention" => false
    }
  end

  def sample_external_key do
    %{
      "id" => "extkey_test_123",
      "object" => "external_key",
      "provider" => "azure",
      "created_at" => 1_734_307_200
    }
  end

  def sample_external_keys_list do
    %{
      "object" => "list",
      "data" => [sample_external_key()],
      "first_id" => "extkey_test_123",
      "last_id" => "extkey_test_123",
      "has_more" => false
    }
  end

  def sample_external_key_validation do
    %{
      "object" => "external_key.validation",
      "valid" => true
    }
  end

  def sample_deleted_external_key do
    %{
      "id" => "extkey_test_123",
      "object" => "external_key.deleted",
      "deleted" => true
    }
  end

  def sample_external_storage_configuration do
    %{
      "id" => "extstore_test_123",
      "object" => "external_storage",
      "bucket" => "ex-openai-test",
      "created_at" => 1_734_307_200
    }
  end

  def sample_external_storage_configurations_list do
    %{
      "object" => "list",
      "data" => [sample_external_storage_configuration()],
      "first_id" => "extstore_test_123",
      "last_id" => "extstore_test_123",
      "has_more" => false
    }
  end

  def sample_external_storage_validation do
    %{
      "object" => "external_storage.validation",
      "valid" => true
    }
  end

  def sample_deleted_external_storage_configuration do
    %{
      "id" => "extstore_test_123",
      "object" => "external_storage.deleted",
      "deleted" => true
    }
  end

  def sample_group do
    %{
      "id" => "group_test_123",
      "object" => "group",
      "name" => "platform",
      "created_at" => 1_734_307_200
    }
  end

  def sample_groups_list do
    %{
      "object" => "list",
      "data" => [sample_group()],
      "first_id" => "group_test_123",
      "last_id" => "group_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_group do
    %{
      "id" => "group_test_123",
      "object" => "group.deleted",
      "deleted" => true
    }
  end

  def sample_group_role_assignment do
    %{
      "id" => "grasgn_test_123",
      "object" => "group.role_assignment",
      "group_id" => "group_test_123",
      "role_id" => "role_test_123"
    }
  end

  def sample_group_role_assignments_list do
    %{
      "object" => "list",
      "data" => [sample_group_role_assignment()],
      "first_id" => "grasgn_test_123",
      "last_id" => "grasgn_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_group_role_assignment do
    %{
      "id" => "grasgn_test_123",
      "object" => "group.role_assignment.deleted",
      "deleted" => true
    }
  end

  def sample_group_member do
    %{
      "id" => "grpusr_test_123",
      "object" => "group.user",
      "group_id" => "group_test_123",
      "user_id" => "user_test_123"
    }
  end

  def sample_group_users_list do
    %{
      "object" => "list",
      "data" => [sample_group_member()],
      "first_id" => "grpusr_test_123",
      "last_id" => "grpusr_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_group_member do
    %{
      "id" => "grpusr_test_123",
      "object" => "group.user.deleted",
      "deleted" => true
    }
  end

  def sample_health_alert do
    %{
      "id" => "halert_test_123",
      "object" => "health.alert",
      "status" => "active",
      "created_at" => 1_734_307_200
    }
  end

  def sample_health_alert_rule do
    %{
      "id" => "hrule_test_123",
      "object" => "health.alert_rule",
      "metric" => "error_rate",
      "threshold" => 0.05
    }
  end

  def sample_health_alert_rules_list do
    %{
      "object" => "list",
      "data" => [sample_health_alert_rule()],
      "first_id" => "hrule_test_123",
      "last_id" => "hrule_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_health_alert_rule do
    %{
      "id" => "hrule_test_123",
      "object" => "health.alert_rule.deleted",
      "deleted" => true
    }
  end

  def sample_invite do
    %{
      "id" => "invite_test_123",
      "object" => "invite",
      "email" => "newmember@example.com",
      "status" => "pending",
      "created_at" => 1_734_307_200
    }
  end

  def sample_invites_list do
    %{
      "object" => "list",
      "data" => [sample_invite()],
      "first_id" => "invite_test_123",
      "last_id" => "invite_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_invite do
    %{
      "id" => "invite_test_123",
      "object" => "invite.deleted",
      "deleted" => true
    }
  end

  def sample_hosted_tool_permissions do
    %{
      "object" => "project.hosted_tool_permissions",
      "project_id" => "proj_test_123",
      "tools" => ["web_search"]
    }
  end

  def sample_model_permissions do
    %{
      "object" => "project.model_permissions",
      "project_id" => "proj_test_123",
      "models" => ["gpt-4o-mini"]
    }
  end

  def sample_deleted_model_permissions do
    %{
      "object" => "project.model_permissions.deleted",
      "project_id" => "proj_test_123",
      "deleted" => true
    }
  end

  def sample_rate_limit do
    %{
      "id" => "rlimit_test_123",
      "object" => "project.rate_limit",
      "max_requests_per_minute" => 500
    }
  end

  def sample_project_rate_limits_list do
    %{
      "object" => "list",
      "data" => [sample_rate_limit()],
      "first_id" => "rlimit_test_123",
      "last_id" => "rlimit_test_123",
      "has_more" => false
    }
  end

  def sample_project do
    %{
      "id" => "proj_test_123",
      "object" => "project",
      "name" => "staging",
      "description" => "Staging project",
      "status" => "active",
      "created_at" => 1_734_307_200
    }
  end

  def sample_projects_list do
    %{
      "object" => "list",
      "data" => [sample_project()],
      "first_id" => "proj_test_123",
      "last_id" => "proj_test_123",
      "has_more" => false
    }
  end

  def sample_archived_project do
    sample_project() |> Map.put("status", "archived")
  end

  def sample_role do
    %{
      "id" => "role_test_123",
      "object" => "role",
      "name" => "deployer",
      "created_at" => 1_734_307_200
    }
  end

  def sample_roles_list do
    %{
      "object" => "list",
      "data" => [sample_role()],
      "first_id" => "role_test_123",
      "last_id" => "role_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_role do
    %{
      "id" => "role_test_123",
      "object" => "role.deleted",
      "deleted" => true
    }
  end

  def sample_service_account do
    %{
      "id" => "sa_test_123",
      "object" => "service_account",
      "name" => "batch-runner",
      "project_id" => "proj_test_123",
      "created_at" => 1_734_307_200
    }
  end

  def sample_project_service_accounts_list do
    %{
      "object" => "list",
      "data" => [sample_service_account()],
      "first_id" => "sa_test_123",
      "last_id" => "sa_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_service_account do
    %{
      "id" => "sa_test_123",
      "object" => "service_account.deleted",
      "deleted" => true
    }
  end

  def sample_service_account_api_key do
    %{
      "id" => "sak_test_123",
      "object" => "service_account.api_key",
      "name" => "key",
      "service_account_id" => "sa_test_123"
    }
  end

  def sample_service_tier_settings do
    %{
      "object" => "organization.service_tier_settings",
      "default_service_tier" => "default",
      "overrides" => []
    }
  end

  def sample_api_key_settings do
    %{
      "object" => "organization.api_key_settings",
      "expiry_days" => 90
    }
  end

  def sample_api_key_expiry_policy do
    %{
      "object" => "organization.api_key_expiry_policy",
      "max_expiry_days" => 366
    }
  end

  def sample_spend_alert do
    %{
      "id" => "spalert_test_123",
      "object" => "spend_alert",
      "threshold" => 1000.0,
      "actions" => []
    }
  end

  def sample_spend_alerts_list do
    %{
      "object" => "list",
      "data" => [sample_spend_alert()],
      "first_id" => "spalert_test_123",
      "last_id" => "spalert_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_spend_alert do
    %{
      "id" => "spalert_test_123",
      "object" => "spend_alert.deleted",
      "deleted" => true
    }
  end

  def sample_spend_limit do
    %{
      "id" => "splimit_test_123",
      "object" => "spend_limit",
      "hard_limit" => 1000.0,
      "soft_limit" => 800.0
    }
  end

  def sample_deleted_spend_limit do
    %{
      "id" => "splimit_test_123",
      "object" => "spend_limit.deleted",
      "deleted" => true
    }
  end

  def sample_text_watermarking_settings do
    %{
      "object" => "organization.text_watermarking",
      "enabled" => false
    }
  end

  def sample_usage_costs do
    %{
      "object" => "usage.costs",
      "currency" => "usd",
      "total_cost" => 12.34
    }
  end

  # One usage bucket page for any /organization/usage/* endpoint.
  def sample_usage_page do
    %{
      "object" => "page",
      "data" => [
        %{
          "bucket_time" => 1_734_307_200,
          "model" => "gpt-4o",
          "num_requests" => 5,
          "total_tokens" => 1000
        }
      ],
      "next_page" => nil
    }
  end

  def sample_user do
    %{
      "id" => "user_test_123",
      "object" => "user",
      "email" => "member@example.com",
      "role" => "member"
    }
  end

  def sample_users_list do
    %{
      "object" => "list",
      "data" => [sample_user()],
      "first_id" => "user_test_123",
      "last_id" => "user_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_user do
    %{
      "id" => "user_test_123",
      "object" => "user.deleted",
      "deleted" => true
    }
  end

  def sample_user_role_assignment do
    %{
      "id" => "urole_test_123",
      "object" => "user.role_assignment",
      "user_id" => "user_test_123",
      "role_id" => "role_test_123"
    }
  end

  def sample_user_role_assignments_list do
    %{
      "object" => "list",
      "data" => [sample_user_role_assignment()],
      "first_id" => "urole_test_123",
      "last_id" => "urole_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_user_role_assignment do
    %{
      "id" => "urole_test_123",
      "object" => "user.role_assignment.deleted",
      "deleted" => true
    }
  end

  def sample_organization_webhook_endpoint do
    %{
      "id" => "orgwhce_test_123",
      "object" => "organization.webhook_endpoint",
      "url" => "https://example.com/webhook",
      "events" => ["response.completed"],
      "status" => "enabled",
      "secret" => "whsec_org_test_123"
    }
  end

  def sample_organization_webhook_endpoints_list do
    %{
      "object" => "list",
      "data" => [sample_organization_webhook_endpoint()],
      "first_id" => "orgwhce_test_123",
      "last_id" => "orgwhce_test_123",
      "has_more" => false
    }
  end

  # The endpoint as the rotate_secret endpoint returns it: the updated
  # endpoint carries the new signing secret.
  def sample_rotated_organization_webhook_endpoint do
    sample_organization_webhook_endpoint()
    |> Map.put("secret", "whsec_org_rotated_456")
  end

  def sample_organization_webhook_endpoint_test do
    %{
      "object" => "organization.webhook_endpoint.test",
      "status_code" => 200,
      "delivered" => true
    }
  end

  def sample_organization_webhook_event_types_list do
    %{
      "object" => "list",
      "data" => [
        %{
          "event_type" => "response.completed",
          "description" => "Fires when a response completes."
        }
      ]
    }
  end

  def sample_deleted_organization_webhook_endpoint do
    %{
      "id" => "orgwhce_test_123",
      "object" => "organization.webhook_endpoint.deleted",
      "deleted" => true
    }
  end

  def sample_workload_identity_provider do
    %{
      "id" => "wip_test_123",
      "object" => "workload_identity_provider",
      "display_name" => "GitHub Actions",
      "issuer" => "https://token.actions.githubusercontent.com"
    }
  end

  def sample_workload_identity_providers_list do
    %{
      "object" => "list",
      "data" => [sample_workload_identity_provider()],
      "first_id" => "wip_test_123",
      "last_id" => "wip_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_workload_identity_provider do
    %{
      "id" => "wip_test_123",
      "object" => "workload_identity_provider.deleted",
      "deleted" => true
    }
  end

  def sample_workload_identity_federation_rule do
    %{
      "id" => "wir_test_123",
      "object" => "workload_identity_federation_rule",
      "name" => "deploy",
      "enabled" => true
    }
  end

  def sample_workload_identity_federation_rules_list do
    %{
      "object" => "list",
      "data" => [sample_workload_identity_federation_rule()],
      "first_id" => "wir_test_123",
      "last_id" => "wir_test_123",
      "has_more" => false
    }
  end

  def sample_deleted_workload_identity_federation_rule do
    %{
      "id" => "wir_test_123",
      "object" => "workload_identity_federation_rule.deleted",
      "deleted" => true
    }
  end

  # ===========================================================================
  # Safety (ExOpenAI.Safety)
  # ===========================================================================

  def sample_safety_case do
    %{
      "id" => "case_test_123",
      "object" => "safety.case",
      "status" => "open",
      "created_at" => 1_734_307_200
    }
  end

  def sample_project_safety_alert do
    %{
      "id" => "salert_test_123",
      "object" => "safety.alert",
      "project_id" => "proj_test_123",
      "status" => "active"
    }
  end

  def sample_decision do
    %{
      "id" => "decision_test_123",
      "object" => "decision",
      "status" => "recorded",
      "created_at" => 1_734_307_200
    }
  end

  def sample_content_provenance_check do
    %{
      "id" => "cprov_test_123",
      "object" => "content_provenance_check",
      "status" => "completed"
    }
  end
end

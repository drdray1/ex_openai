# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- Responses API (Refs #2, Phase 1): `ExOpenAI.Responses` with `create/3` (`POST /responses`), `retrieve/3` (`GET /responses/{id}`), `delete/3`, `cancel/3` (`POST /responses/{id}/cancel`), `list_input_items/3` (`GET /responses/{id}/input_items`), `input_tokens/3` (`POST /responses/input_tokens`), and `compact/3` (`POST /responses/compact`), plus `stream/4` for SSE streaming and `extract_output_text/1` to concatenate `output_text` from a response. Every operation accepts `:headers`, `:beta` (sends `openai-beta: responses_multi_agent=v1` for `true`, the given value for a string), and per-request `:params`/`:recv_timeout`/`:retry`/`:max_retries` options; `retrieve/3` also supports streaming via `stream: true` with a `:callback` per SSE event (or buffering all events without one). Matching `ExOpenAI` facade delegates (`create_response/3`, `stream_response/4`, `get_response/3`, `delete_response/3`, `cancel_response/3`, `list_input_items/3`, `input_tokens/3`, `compact_response/3`, `extract_output_text/1`).
- Initial project scaffold mirroring `ex_grok`: Mix project, CI (format, credo, coverage-gated tests), factory issue template, and `docs/openapi-surface.md` generated from the OpenAI OpenAPI 3.1 spec.
- Core HTTP plumbing (Refs #1, Phase 0): `ExOpenAI.Client` (API-key auth client with base URL, timeout, transient retries, and JSON `get`/`post`/`post_multipart`/`delete` helpers), `ExOpenAI.Auth` (Req plugin adding the `Authorization`, `OpenAI-Organization`, and `OpenAI-Project` headers with per-request overrides), and `ExOpenAI.Error` (exception struct mapping API error responses to `:unauthorized`, `:forbidden`, `:not_found`, `:rate_limited`, and `:api_error` reasons, preserving `x-request-id`).
- `ExOpenAI.Streaming` for Server-Sent Events: chunk-tolerant SSE parsing (`parse_sse/1`, `parse_sse/2`, `parse_chunk/2`, `done?/1`), `stream/3` that invokes a callback per event and stops at the `[DONE]` sentinel, plus `extract_delta_content/1` and `extract_finish_reason/1` helpers.
- `ExOpenAI.Multipart` part builders (`field/2`, `file/2`, `file/3`, `repeated/2`) for `multipart/form-data` uploads.
- Top-level `ExOpenAI.new/2` (plus `admin_client/2` for organization Admin API keys) and facade delegates for the client helpers.
- HIPAA/ZDR-friendly default: clients created with `store: false` (or `config :ex_openai, config: [store: false]`) automatically add `"store" => false` to `POST /responses` and `POST /chat/completions` unless the caller sets it explicitly; `retry: false` opts out of Req's built-in retries for callers that own them.
- Opt-in live smoke tests against the real API (`mix test --only live`, excluded by default).

# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- Initial project scaffold mirroring `ex_grok`: Mix project, CI (format, credo, coverage-gated tests), factory issue template, and `docs/openapi-surface.md` generated from the OpenAI OpenAPI 3.1 spec.
- Core HTTP plumbing (Refs #1, Phase 0): `ExOpenAI.Client` (API-key auth client with base URL, timeout, transient retries, and JSON `get`/`post`/`post_multipart`/`delete` helpers), `ExOpenAI.Auth` (Req plugin adding the `Authorization`, `OpenAI-Organization`, and `OpenAI-Project` headers with per-request overrides), and `ExOpenAI.Error` (exception struct mapping API error responses to `:unauthorized`, `:forbidden`, `:not_found`, `:rate_limited`, and `:api_error` reasons, preserving `x-request-id`).
- `ExOpenAI.Streaming` for Server-Sent Events: chunk-tolerant SSE parsing (`parse_sse/1`, `parse_sse/2`, `parse_chunk/2`, `done?/1`), `stream/3` that invokes a callback per event and stops at the `[DONE]` sentinel, plus `extract_delta_content/1` and `extract_finish_reason/1` helpers.
- `ExOpenAI.Multipart` part builders (`field/2`, `file/2`, `file/3`, `repeated/2`) for `multipart/form-data` uploads.
- Top-level `ExOpenAI.new/2` (plus `admin_client/2` for organization Admin API keys) and facade delegates for the client helpers.
- HIPAA/ZDR-friendly default: clients created with `store: false` (or `config :ex_openai, config: [store: false]`) automatically add `"store" => false` to `POST /responses` and `POST /chat/completions` unless the caller sets it explicitly; `retry: false` opts out of Req's built-in retries for callers that own them.
- Opt-in live smoke tests against the real API (`mix test --only live`, excluded by default).

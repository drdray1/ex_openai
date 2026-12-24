# ExOpenAI

Elixir client for the [OpenAI API](https://platform.openai.com/docs/api-reference), built on [`Req`](https://hex.pm/packages/req) and modeled on [`ex_grok`](https://github.com/drdray1/ex_grok).

> **Status:** early scaffold (0.1.0). The endpoint modules are being built phase by phase by the dark code factory; see the [issues](https://github.com/drdray1/ex_openai/issues) and the roadmap below.

The full active API surface, generated from OpenAI's official OpenAPI 3.1 spec, is checked in at [`docs/openapi-surface.md`](docs/openapi-surface.md) as an offline reference.

## Installation

`ex_openai` is distributed from GitHub:

```elixir
def deps do
  [
    {:ex_openai, github: "drdray1/ex_openai"}
  ]
end
```

## Configuration

```elixir
# config/runtime.exs
config :ex_openai,
  config: [
    base_url: "https://api.openai.com/v1",
    timeout: 60_000
  ]
```

The API key is passed when creating a client and sent as `Authorization: Bearer <key>`. Optional `OpenAI-Organization` and `OpenAI-Project` headers select an organization or project.

## HIPAA / Zero Data Retention

For workloads that handle PHI or other sensitive data, prefer `store: false` on `POST /v1/responses` and `POST /v1/chat/completions`, and use project-scoped API keys so sensitive traffic is isolated per project. `ex_openai` will expose a client-level default that sends `store: false` unless the caller overrides it. Eligibility still depends on your OpenAI agreement (BAA) and organization retention settings.

## Roadmap

| Phase | Scope |
|---|---|
| 0 | Core client, auth, error handling, SSE streaming, multipart, HIPAA/ZDR `store: false` defaults |
| 1 | Responses, Chat Completions, Conversations, Models, Embeddings, Moderations |
| 2 | Audio, Files & Uploads, Vector Stores, Images |
| 3 | Batches, Realtime & Live (incl. `Mint.WebSocket` connection), Webhooks & signature verification |
| 4 | Agents, Containers, Skills, ChatKit, Vaults, Organization Admin & Safety |

Deprecated or retired endpoints (Assistants, Threads, legacy Completions, Evals, Fine-tuning, Videos, audio translations, image variations) are out of scope.

## Development

```bash
mix deps.get
mix format --check-formatted
mix compile --warnings-as-errors
mix credo --strict
mix test --cover   # enforces the 88% coverage threshold in mix.exs
```

Tests use `Req.Test` stubs and never call the network; live tests are tagged `:live` and excluded by default.

## License

MIT. See [LICENSE](LICENSE).

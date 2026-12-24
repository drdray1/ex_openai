# Contributing

Thanks for working on `ex_openai`! Every change — human or dark-factory job —
must pass the same local gates CI enforces (`.github/workflows/ci.yml`).

## Setup

Requires Elixir `~> 1.15` (CI runs Elixir 1.18 / OTP 27).

```bash
mix deps.get
```

## Verification gates

Run all four from the repo root before opening a pull request:

```bash
mix format --check-formatted
mix compile --warnings-as-errors
MIX_ENV=test mix credo --strict
mix test --cover
```

`mix test --cover` is the gate that matters for coverage: `--cover` is what
activates the project coverage threshold — **88%** — set in `mix.exs`
(`test_coverage: [summary: [threshold: 88]]`). Plain `mix test` ignores the
threshold entirely, so never report coverage from a bare `mix test` run.

The same commands, in the same order, run on every push and pull request via
GitHub Actions; there is no separate CI-only check to remember.

## Test conventions

- **No network in tests.** Every test must run offline against `Req.Test`
  stubs. Build clients with `ExOpenAI.Fixtures.test_client/2` (it wires
  `plug: {Req.Test, stub_name}`) and define the canned responses inside the
  test with `Req.Test.stub(@stub_name, fn conn -> ... end)` — see any file
  under `test/` for the pattern. Only `test/ex_openai/live_test.exs` talks to
  the real API.
- **`async: true` by default.** Every test module uses
  `use ExUnit.Case, async: true`. The one documented exception is
  `test/ex_openai/live_test.exs` (`async: false`): it hits the real OpenAI
  API, carries `@moduletag :live`, requires `OPENAI_API_KEY`, and is excluded
  by default via `ExUnit.start(exclude: [:live])` in `test/test_helper.exs`.
  Run it explicitly with `OPENAI_API_KEY=sk-... mix test --only live`.
- **New modules need tests.** Add a matching `*_test.exs` for every new module
  and keep overall coverage at or above the 88% threshold. `test_coverage`
  in `mix.exs` also lists the modules deliberately ignored
  (`ExOpenAI.Fixtures`, `ExOpenAI.Application`, `ExOpenAI.Realtime.Connection`);
  only add to that list with a comment explaining why.
- **Style.** `mix credo --strict` must be clean (tabs-or-spaces consistency,
  max line length 120, per `.credo.exs`); `mix format` output is what CI
  accepts.
- **Changelog.** Note notable changes under `## [Unreleased]` in
  `CHANGELOG.md` (Keep a Changelog format), referencing the issue, e.g.
  `Refs #30`.

## Submitting

Open a pull request against `main` targeting ready-for-review, describe the
checks you ran and their results, and reference the issue with `Refs #<n>` so
the issue is not auto-closed. Never push to `main` directly.

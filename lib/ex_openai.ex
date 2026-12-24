defmodule ExOpenAI do
  @moduledoc """
  Elixir client for the OpenAI API.

  `ex_openai` is a thin, `Req`-based client for the OpenAI REST API, built
  against the official OpenAI OpenAPI 3.1 spec (see `docs/openapi-surface.md`
  for the full list of active endpoints) and following the same conventions as
  [`ex_grok`](https://github.com/drdray1/ex_grok).

  This is the initial scaffold. Endpoint modules are added phase by phase
  (see the README roadmap), and each phase adds its top-level delegates here.

  ## Planned usage

      client = ExOpenAI.new("sk-...")

      {:ok, response} =
        ExOpenAI.Responses.create(client, %{
          "model" => "gpt-6-luna",
          "input" => "Summarize this chart note",
          "store" => false
        })

  ## Configuration

  All configuration is optional; sensible defaults are provided:

      config :ex_openai,
        config: [
          base_url: "https://api.openai.com/v1",
          timeout: 60_000
        ]
  """

  @version Mix.Project.config()[:version]

  @doc """
  Returns the library version.

  ## Examples

      iex> is_binary(ExOpenAI.version())
      true
  """
  @spec version() :: String.t()
  def version, do: @version
end

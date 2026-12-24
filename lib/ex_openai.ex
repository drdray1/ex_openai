defmodule ExOpenAI do
  @moduledoc """
  Elixir client for the OpenAI API.

  `ex_openai` is a thin, `Req`-based client for the OpenAI REST API, built
  against the official OpenAI OpenAPI 3.1 spec (see `docs/openapi-surface.md`
  for the full list of active endpoints) and following the same conventions as
  [`ex_grok`](https://github.com/drdray1/ex_grok).

  This is the initial scaffold. Endpoint modules are added phase by phase
  (see the README roadmap), and each phase adds its top-level delegates here.

  ## Usage

      client = ExOpenAI.new("sk-...")

      # HIPAA / Zero Data Retention friendly: store nothing server-side.
      client = ExOpenAI.new("sk-...", store: false)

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

  alias ExOpenAI.Client

  @doc """
  Returns the library version.

  ## Examples

      iex> is_binary(ExOpenAI.version())
      true
  """
  @spec version() :: String.t()
  def version, do: @version

  @doc """
  Creates a new OpenAI API client with Bearer token authentication.

  See `ExOpenAI.Client.new/2` for all options (`plug`, `organization`,
  `project`, `store`, `retry`, `base_url`, ...).

  ## Examples

      client = ExOpenAI.new("sk-...")

      # HIPAA / ZDR friendly:
      client = ExOpenAI.new("sk-...", store: false)

      # Testing with Req.Test
      client = ExOpenAI.new("sk-test", plug: {Req.Test, MyStub})
  """
  @spec new(String.t(), keyword()) :: Client.client()
  def new(api_key, opts \\ []) do
    Client.new(api_key, opts)
  end

  @doc """
  Creates a client authenticated with an organization Admin API key.

  Needed for the admin endpoints (`GET /organization/*` and friends) in
  Phase 4. See `ExOpenAI.Client.admin_client/2`.
  """
  @spec admin_client(String.t(), keyword()) :: Client.client()
  def admin_client(admin_api_key, opts \\ []) do
    Client.admin_client(admin_api_key, opts)
  end

  @doc """
  Performs a health check (`GET /models`) on the client.

  See `ExOpenAI.Client.healthcheck/1`.
  """
  defdelegate healthcheck(client), to: Client

  @doc """
  Performs a `GET` request against the API.

  See `ExOpenAI.Client.get/3`.
  """
  @spec get(Client.client(), String.t(), keyword()) :: Client.response()
  def get(client, path, opts \\ []) do
    Client.get(client, path, opts)
  end

  @doc """
  Performs a JSON `POST` request against the API.

  See `ExOpenAI.Client.post/4`.
  """
  @spec post(Client.client(), String.t(), map(), keyword()) :: Client.response()
  def post(client, path, params, opts \\ []) do
    Client.post(client, path, params, opts)
  end

  @doc """
  Performs a `multipart/form-data` `POST` against the API.

  See `ExOpenAI.Client.post_multipart/4`.
  """
  @spec post_multipart(Client.client(), String.t(), [Client.multipart_part()], keyword()) ::
          Client.response()
  def post_multipart(client, path, parts, opts \\ []) do
    Client.post_multipart(client, path, parts, opts)
  end

  @doc """
  Performs a `DELETE` request against the API.

  See `ExOpenAI.Client.delete/3`.
  """
  @spec delete(Client.client(), String.t(), keyword()) :: Client.response()
  def delete(client, path, opts \\ []) do
    Client.delete(client, path, opts)
  end
end

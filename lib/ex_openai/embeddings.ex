defmodule ExOpenAI.Embeddings do
  @moduledoc """
  OpenAI Embeddings API (`/embeddings`) operations.

  This module implements the single active `/embeddings` operation from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `create/3` | `POST /embeddings` |

  Request bodies are passed through to the API unchanged, so any parameter
  the API accepts (`model`, `input`, `encoding_format`, `dimensions`) works
  without a library change.

  `create/3` is also available as the top-level delegate `ExOpenAI.create_embedding/3`.

  ## Basic usage

      client = ExOpenAI.new("sk-...")

      {:ok, response} =
        ExOpenAI.Embeddings.create(client, %{
          "model" => "text-embedding-3-small",
          "input" => "The quick brown fox"
        })

      [first | _] = response["data"]
      vector = first["embedding"]

  ## Base64-encoded embeddings

  With `"encoding_format" => "base64"` the API returns each `"embedding"`
  as a base64-encoded string instead of a list of floats. The string is
  returned **unchanged** — decode it yourself when you need the bytes:

      {:ok, response} =
        ExOpenAI.Embeddings.create(client, %{
          "model" => "text-embedding-3-small",
          "input" => ["a", "b"],
          "encoding_format" => "base64"
        })

      [first | _] = response["data"]
      Base.decode64!(first["embedding"])

  ## Options

  `create/3` accepts request options as its last argument:

    * `:headers` - extra request headers as `{name, value}` pairs, e.g.
      `[{"x-custom", "1"}]`
    * `:organization` - overrides the client's `OpenAI-Organization` header
      for this request
    * `:project` - overrides the client's `OpenAI-Project` header for this
      request
    * `:params` - query parameters
    * `:recv_timeout`, `:retry`, `:max_retries` - passed through to `Req`
  """

  alias ExOpenAI.Client

  @type client :: Client.client()
  @type response :: Client.response()

  @base_path "/embeddings"

  # Request options forwarded to Req by every function.
  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @doc """
  Creates embeddings (`POST /embeddings`).

  `params` is passed through to the API unchanged: `"model"` (for example
  `"text-embedding-3-small"`) and `"input"` (a string, a list of strings, or
  a list of token integer lists) are required; `"encoding_format"`
  (`"float"` or `"base64"`) and `"dimensions"` are optional. With
  `"encoding_format" => "base64"` the base64 string in each `"embedding"`
  field is returned exactly as the API sent it.

  ## Examples

      {:ok, response} =
        ExOpenAI.Embeddings.create(client, %{
          "model" => "text-embedding-3-small",
          "input" => "The quick brown fox"
        })

  Returns `{:ok, %{"object" => "list", "data" => [...], "usage" => ...}}`
  or `{:error, %ExOpenAI.Error{}}`.
  """
  @spec create(client(), map(), keyword()) :: response()
  def create(client, params, opts \\ []) do
    Client.post(client, @base_path, params, request_opts(opts))
  end

  # ---------------------------------------------------------------------------

  defp request_opts(opts) do
    opts
    |> Keyword.take(@forwarded_opts)
    |> flatten_list_params()
    |> put_org_project(Keyword.get(opts, :organization), Keyword.get(opts, :project))
  end

  # Per-request overrides of the client-level OpenAI-Organization and
  # OpenAI-Project headers (ExOpenAI.Auth reads these registered options).
  defp put_org_project(req_opts, organization, project) do
    req_opts
    |> maybe_put(:openai_organization, organization)
    |> maybe_put(:openai_project, project)
  end

  defp maybe_put(opts, _key, nil), do: opts
  defp maybe_put(opts, key, value), do: Keyword.put(opts, key, value)

  # List values expand into repeated query keys, since Req's query encoder
  # rejects raw lists (same handling as ExOpenAI.Chat).
  defp flatten_list_params(req_opts) do
    case Keyword.fetch(req_opts, :params) do
      {:ok, params} ->
        Keyword.put(req_opts, :params, Enum.flat_map(params, &expand_param/1))

      :error ->
        req_opts
    end
  end

  defp expand_param({key, values}) when is_list(values) do
    Enum.map(values, &{key, &1})
  end

  defp expand_param({key, value}) do
    [{key, value}]
  end
end

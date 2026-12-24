defmodule ExOpenAI.Moderations do
  @moduledoc """
  OpenAI Moderations API (`/moderations`) operations.

  This module implements the single active `/moderations` operation from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `create/3` | `POST /moderations` |

  Request bodies are passed through to the API unchanged, so both text and
  multimodal image inputs work without a library change, along with any
  parameter the API accepts (`input`, `model`).

  `create/3` is also available as the top-level delegate
  `ExOpenAI.create_moderation/3`.

  ## Basic usage

      client = ExOpenAI.new("sk-...")

      {:ok, moderation} =
        ExOpenAI.Moderations.create(client, %{
          "input" => "Having a bad day!"
        })

      [result | _] = moderation["results"]
      result["flagged"]

  ## Image inputs

  The omni-moderation models also accept image inputs. `"input"` then
  carries the mixed text/image parts, as documented by the API:

      {:ok, moderation} =
        ExOpenAI.Moderations.create(client, %{
          "model" => "omni-moderation-latest",
          "input" => [
            %{"type" => "text", "text" => "What kind of animal is this?"},
            %{
              "type" => "image_url",
              "image_url" => %{"url" => "https://example.com/cat.png"}
            }
          ]
        })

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

  @base_path "/moderations"

  # Request options forwarded to Req by every function.
  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @doc """
  Classifies the input with the moderation model (`POST /moderations`).

  `params` is passed through to the API unchanged: `"input"` (a string, a
  list of strings, or a list of text/image input parts) is required;
  `"model"` is optional (`"omni-moderation-latest"`,
  `"omni-moderation-2024-09-26"`, or the legacy `"text-moderation-stable"`
  / `"text-moderation-latest"` for text-only moderation).

  ## Examples

      {:ok, moderation} =
        ExOpenAI.Moderations.create(client, %{"input" => "Having a bad day!"})

  Returns `{:ok, %{"id" => "modr_...", "model" => ..., "results" => [...]}}`
  (each result has `"flagged"`, `"categories"` and `"category_scores"`) or
  `{:error, %ExOpenAI.Error{}}`.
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

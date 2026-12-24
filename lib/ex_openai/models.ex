defmodule ExOpenAI.Models do
  @moduledoc """
  OpenAI Models API (`/models`) operations.

  This module implements the three active `/models` operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `list/2` | `GET /models` |
  | `retrieve/3` | `GET /models/{model}` |
  | `delete/3` | `DELETE /models/{model}` |

  `delete/3` deletes a **fine-tuned model** owned by the organization (only
  fine-tuned models such as `ft:gpt-4o-mini:...` can be deleted; the API
  rejects anything else). There is no `create/3`: fine-tuned models are
  produced by the fine-tuning jobs, not by a POST here.

  Every function is also available as a top-level delegate on `ExOpenAI`
  (`list_models/2`, `get_model/3`, `delete_model/3`, `extract_models/1`,
  `extract_model_ids/1`).

  ## Basic usage

      client = ExOpenAI.new("sk-...")

      {:ok, response} = ExOpenAI.Models.list(client)

      response
      |> ExOpenAI.Models.extract_model_ids()
      |> Enum.filter(&String.starts_with?(&1, "gpt-"))

  ## Options

  Every function accepts request options as its last argument:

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

  @base_path "/models"

  # Request options forwarded to Req by every function.
  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @doc """
  Lists the available models (`GET /models`).

  ## Options

    * `:params` - query parameters, e.g. `[after: "gpt-4o-mini",
      limit: 20, order: "asc"]`
    * Plus the shared request options (`:headers`, ...)

  Returns `{:ok, %{"object" => "list", "data" => [...]}}` or
  `{:error, %ExOpenAI.Error{}}`. Use
  `ExOpenAI.Models.extract_models/1` / `extract_model_ids/1` on the body.
  """
  @spec list(client(), keyword()) :: response()
  def list(client, opts \\ []) do
    Client.get(client, @base_path, request_opts(opts))
  end

  @doc """
  Retrieves a model (`GET /models/{model}`).

  Returns `{:ok, %{"id" => ..., "object" => "model", ...}}` or
  `{:error, %ExOpenAI.Error{}}`.
  """
  @spec retrieve(client(), String.t(), keyword()) :: response()
  def retrieve(client, model, opts \\ []) when is_binary(model) do
    Client.get(client, model_path(model), request_opts(opts))
  end

  @doc """
  Deletes a fine-tuned model (`DELETE /models/{model}`).

  Only fine-tuned models owned by the organization can be deleted; other
  model ids (like `"gpt-4o"`) are rejected by the API with a 404, returned
  as `{:error, %ExOpenAI.Error{reason: :not_found}}`.

  On success returns the deleted model, e.g.
  `{:ok, %{"id" => "ft:gpt-4o-mini:...", "deleted" => true}}`.
  """
  @spec delete(client(), String.t(), keyword()) :: response()
  def delete(client, model, opts \\ []) when is_binary(model) do
    Client.delete(client, model_path(model), request_opts(opts))
  end

  @doc """
  Extracts the models list from a `list/2` response.

  ## Examples

      iex> ExOpenAI.Models.extract_models(%{"data" => [%{"id" => "gpt-4o"}]})
      [%{"id" => "gpt-4o"}]

      iex> ExOpenAI.Models.extract_models(%{})
      []
  """
  @spec extract_models(map()) :: [map()]
  def extract_models(%{"data" => data}) when is_list(data), do: data
  def extract_models(_), do: []

  @doc """
  Extracts model id strings from a `list/2` response.

  ## Examples

      iex> ids = ExOpenAI.Models.extract_model_ids(%{"data" => [%{"id" => "gpt-4o"}]})
      iex> ids
      ["gpt-4o"]

      iex> ExOpenAI.Models.extract_model_ids(%{})
      []
  """
  @spec extract_model_ids(map()) :: [String.t()]
  def extract_model_ids(response) do
    response
    |> extract_models()
    |> Enum.map(& &1["id"])
    |> Enum.reject(&is_nil/1)
  end

  # ---------------------------------------------------------------------------

  defp model_path(model), do: @base_path <> "/" <> model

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

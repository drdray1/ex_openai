defmodule ExOpenAI.Conversations do
  @moduledoc """
  OpenAI Conversations API (`/conversations`) operations.

  Conversations are server-side chat state: a conversation holds an ordered
  list of items (messages, tool calls, tool results) that the Responses and
  Chat Completions APIs can continue (`"conversation"` parameter). This
  module implements the eight active `/conversations` operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `create/3` | `POST /conversations` |
  | `retrieve/3` | `GET /conversations/{conversation_id}` |
  | `update/4` | `POST /conversations/{conversation_id}` |
  | `delete/3` | `DELETE /conversations/{conversation_id}` |
  | `create_items/4` | `POST /conversations/{conversation_id}/items` |
  | `list_items/3` | `GET /conversations/{conversation_id}/items` |
  | `get_item/4` | `GET /conversations/{conversation_id}/items/{item_id}` |
  | `delete_item/4` | `DELETE /conversations/{conversation_id}/items/{item_id}` |

  Request bodies are passed through to the API unchanged, so any parameter
  the API accepts (`items`, `metadata`, ...) works without a library change.

  Every function is also available as a top-level delegate on `ExOpenAI`
  (`create_conversation/3`, `get_conversation/3`,
  `create_conversation_items/4`, `list_conversation_items/3`, ...).

  ## Basic usage

      client = ExOpenAI.new("sk-...")

      {:ok, conversation} =
        ExOpenAI.Conversations.create(client, %{
          "metadata" => %{"ticket" => "support-123"}
        })

      {:ok, _item} =
        ExOpenAI.Conversations.create_items(client, conversation["id"], %{
          "items" => [%{"type" => "message", "role" => "user", "content" => "Say hi"}]
        })

  ## Pagination

  `list_items/3` takes cursor pagination parameters via `:params`, plus the
  API's `include` picker; list values expand into repeated query keys:

      {:ok, page} =
        ExOpenAI.Conversations.list_items(client, conversation_id,
          params: [limit: 100, order: "desc", after: "item_...", include: ["message_input_items"]]
        )

  ## Options

  Every function accepts request options as its last argument:

    * `:headers` - extra request headers as `{name, value}` pairs, e.g.
      `[{"x-custom", "1"}]`
    * `:organization` - overrides the client's `OpenAI-Organization` header
      for this request
    * `:project` - overrides the client's `OpenAI-Project` header for this
      request
    * `:params` - query parameters (for `list_items/3`)
    * `:recv_timeout`, `:retry`, `:max_retries` - passed through to `Req`
  """

  alias ExOpenAI.Client

  @type client :: Client.client()
  @type response :: Client.response()

  @base_path "/conversations"

  # Request options forwarded to Req by every function.
  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @doc """
  Creates a conversation (`POST /conversations`).

  `params` is passed through to the API unchanged: `"items"` is an optional
  list of initial items (for example
  `%{"type" => "message", "role" => "user", "content" => "Hi"}`) and
  `"metadata"` an optional map of key-value pairs attached to the
  conversation.

  ## Examples

      {:ok, conversation} =
        ExOpenAI.Conversations.create(client, %{"metadata" => %{"ticket" => "support-1"}})

  Returns `{:ok, conversation}` or `{:error, %ExOpenAI.Error{}}`.
  """
  @spec create(client(), map(), keyword()) :: response()
  def create(client, params, opts \\ []) do
    Client.post(client, @base_path, params, request_opts(opts))
  end

  @doc """
  Retrieves a conversation (`GET /conversations/{conversation_id}`).

  Returns `{:ok, conversation}` or `{:error, %ExOpenAI.Error{}}`.
  """
  @spec retrieve(client(), String.t(), keyword()) :: response()
  def retrieve(client, conversation_id, opts \\ []) when is_binary(conversation_id) do
    Client.get(client, conversation_path(conversation_id), request_opts(opts))
  end

  @doc """
  Updates a conversation (`POST /conversations/{conversation_id}`).

  `params` is passed through as the JSON body (for example a new
  `"metadata"` map). Returns the updated conversation or
  `{:error, %ExOpenAI.Error{}}`.
  """
  @spec update(client(), String.t(), map(), keyword()) :: response()
  def update(client, conversation_id, params, opts \\ []) when is_binary(conversation_id) do
    Client.post(client, conversation_path(conversation_id), params, request_opts(opts))
  end

  @doc """
  Deletes a conversation (`DELETE /conversations/{conversation_id}`).

  Returns `{:ok, %{"id" => ..., "object" => "conversation.deleted",
  "deleted" => true}}` or `{:error, %ExOpenAI.Error{}}`.
  """
  @spec delete(client(), String.t(), keyword()) :: response()
  def delete(client, conversation_id, opts \\ []) when is_binary(conversation_id) do
    Client.delete(client, conversation_path(conversation_id), request_opts(opts))
  end

  @doc """
  Appends items to a conversation
  (`POST /conversations/{conversation_id}/items`).

  `params` carries `"items"`: a list of item descriptors, for example
  `%{"items" => [%{"type" => "message", "role" => "user", "content" => "Hi"}]}`.
  Returns the created items or `{:error, %ExOpenAI.Error{}}`.
  """
  @spec create_items(client(), String.t(), map(), keyword()) :: response()
  def create_items(client, conversation_id, params, opts \\ [])
      when is_binary(conversation_id) do
    Client.post(client, items_path(conversation_id), params, request_opts(opts))
  end

  @doc """
  Lists the items of a conversation
  (`GET /conversations/{conversation_id}/items`).

  ## Options

    * `:params` - query parameters for pagination and filtering, e.g.
      `[after: "item_...", limit: 100, order: "desc",
      include: ["message_input_items"]]`
    * Plus the shared request options (`:headers`, `:organization`, ...)

  Returns `{:ok, %{"object" => "list", "data" => [...], "has_more" => ...}}`
  or `{:error, %ExOpenAI.Error{}}`. A conversation with no items returns an
  empty `"data"` list with `"first_id"`/`"last_id"` set to `nil`.
  """
  @spec list_items(client(), String.t(), keyword()) :: response()
  def list_items(client, conversation_id, opts \\ []) when is_binary(conversation_id) do
    Client.get(client, items_path(conversation_id), request_opts(opts))
  end

  @doc """
  Retrieves a conversation item
  (`GET /conversations/{conversation_id}/items/{item_id}`).

  Returns `{:ok, item}` or `{:error, %ExOpenAI.Error{}}`.
  """
  @spec get_item(client(), String.t(), String.t(), keyword()) :: response()
  def get_item(client, conversation_id, item_id, opts \\ [])
      when is_binary(conversation_id) and is_binary(item_id) do
    Client.get(client, item_path(conversation_id, item_id), request_opts(opts))
  end

  @doc """
  Deletes a conversation item
  (`DELETE /conversations/{conversation_id}/items/{item_id}`).

  Returns `{:ok, %{"id" => ..., "object" => "conversation.item.deleted",
  "deleted" => true}}` or `{:error, %ExOpenAI.Error{}}`.
  """
  @spec delete_item(client(), String.t(), String.t(), keyword()) :: response()
  def delete_item(client, conversation_id, item_id, opts \\ [])
      when is_binary(conversation_id) and is_binary(item_id) do
    Client.delete(client, item_path(conversation_id, item_id), request_opts(opts))
  end

  # ---------------------------------------------------------------------------

  defp conversation_path(conversation_id), do: @base_path <> "/" <> conversation_id

  defp items_path(conversation_id), do: conversation_path(conversation_id) <> "/items"

  defp item_path(conversation_id, item_id), do: items_path(conversation_id) <> "/" <> item_id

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

  # List values (like the `include` picker) expand into repeated query keys,
  # since Req's query encoder rejects raw lists (same handling as
  # ExOpenAI.Chat).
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

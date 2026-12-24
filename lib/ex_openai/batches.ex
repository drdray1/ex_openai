defmodule ExOpenAI.Batches do
  @moduledoc """
  OpenAI Batches API (`/batches`) operations: create, list, retrieve, and
  cancel batches.

  This module implements the four active `/batches` operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `create/3` | `POST /batches` |
  | `list/2` | `GET /batches` |
  | `get/3` | `GET /batches/{batch_id}` |
  | `cancel/3` | `POST /batches/{batch_id}/cancel` |

  plus the `extract_batches/1` helper (like `ExOpenAI.Files`) and the
  `await/3` polling helper. Uploading the input file itself is
  `ExOpenAI.Files.upload/4` (the `"purpose": "batch"` files).

  ## Workflow

      client = ExOpenAI.new("sk-...")

      # Upload a JSONL file of batch requests first (ExOpenAI.Files).
      {:ok, file} =
        ExOpenAI.upload_file(client, {"batch.jsonl", jsonl}, %{"purpose" => "batch"})

      {:ok, %{"id" => batch_id}} =
        ExOpenAI.Batches.create(client, %{
          "input_file_id" => file["id"],
          "endpoint" => "/v1/chat/completions",
          "completion_window" => "24h"
        })

      # Wait for a terminal status, or poll get/3 yourself:
      {:ok, batch} = ExOpenAI.Batches.await(client, batch_id)

      # batch["status"] is one of "completed", "failed", "expired", or
      # "cancelled"; a completed batch carries "result_file_id" (download
      # it with ExOpenAI.Files.content/3).

  `create/3` passes the body through unchanged: the API requires
  `"input_file_id"`, `"endpoint"`, and `"completion_window"`
  (`"24h"` or `"22h"` today); `"metadata"` is optional and echoed back.

  `list/2` accepts the `after` and `limit` query parameters through
  `opts` (`params: [after: "batch_...", limit: 20]`).

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}`; successes return
  `{:ok, body}`. Only batches that have not finished yet can be
  cancelled: cancelling an already completed, failed, expired, or
  cancelled batch is a 400 from the API, returned as
  `{:error, %ExOpenAI.Error{}}`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @batches_path "/batches"

  # Batch statuses that no longer change: await/3 stops polling at these.
  @terminal_statuses ~w(completed failed expired cancelled)

  @default_poll_interval 5_000
  @default_poll_timeout 60 * 60_000

  @doc """
  Creates a batch (`POST /batches`).

  `params` is passed through as the JSON body; the API requires
  `"input_file_id"` (a `"purpose" => "batch"` file from the Files API),
  `"endpoint"` (for example `"/v1/chat/completions"`), and
  `"completion_window"` (`"24h"` or `"22h"`), and accepts optional
  `"metadata"`.

  Returns the batch object — `{"id" => "batch_...", "status" =>
  "in_progress", ...}` — which runs asynchronously: poll it with
  `get/3` or wait with `await/3`.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, batch} =
        ExOpenAI.Batches.create(client, %{
          "input_file_id" => "file-abc123",
          "endpoint" => "/v1/chat/completions",
          "completion_window" => "24h"
        })
  """
  @spec create(client(), map(), keyword()) :: response()
  def create(client, params, opts \\ []) do
    Client.post(client, @batches_path, params, request_opts(opts))
  end

  @doc """
  Lists batches (`GET /batches`).

  The API's query parameters pass through `opts`: `params:
  [after: "batch_...", limit: 20]`. List values expand into repeated
  query keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, batches} = ExOpenAI.Batches.list(client, params: [limit: 20])

      ExOpenAI.Batches.extract_batches(batches)
  """
  @spec list(client(), keyword()) :: response()
  def list(client, opts \\ []) do
    Client.get(client, @batches_path, request_opts(opts))
  end

  @doc """
  Retrieves a batch (`GET /batches/{batch_id}`).

  A batch that is still running comes back with `"status" =>
  "in_progress"`.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, batch} = ExOpenAI.Batches.get(client, "batch_abc123")
  """
  @spec get(client(), String.t(), keyword()) :: response()
  def get(client, batch_id, opts \\ []) when is_binary(batch_id) do
    Client.get(client, batch_path(batch_id), request_opts(opts))
  end

  @doc """
  Cancels a batch (`POST /batches/{batch_id}/cancel`).

  Only batches that have not finished yet can be cancelled; cancelling an
  already completed, failed, expired, or cancelled batch is a 400 from
  the API and maps to `{:error, %ExOpenAI.Error{}}`.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, batch} = ExOpenAI.Batches.cancel(client, "batch_abc123")
  """
  @spec cancel(client(), String.t(), keyword()) :: response()
  def cancel(client, batch_id, opts \\ []) when is_binary(batch_id) do
    client
    |> Req.post(Keyword.put(request_opts(opts), :url, batch_path(batch_id) <> "/cancel"))
    |> Client.handle_response()
  end

  @doc """
  Polls a batch with `get/3` until it reaches a terminal status
  (`"completed"`, `"failed"`, `"expired"`, or `"cancelled"`).

  Returns the final batch as `{:ok, batch}`, or the API error from the
  poll that failed. If `:timeout` elapses first with the batch still
  running, the last non-terminal batch is returned as-is — check
  `batch["status"]` to tell.

  Besides the per-request options of `get/3`, accepts:

    - `:poll_interval` — milliseconds between polls
      (default: #{@default_poll_interval})
    - `:timeout` — maximum polling time in milliseconds
      (default: #{@default_poll_timeout})

  ## Examples

      {:ok, batch} = ExOpenAI.Batches.await(client, "batch_abc123", poll_interval: 1_000)
  """
  @spec await(client(), String.t(), keyword()) :: response()
  def await(client, batch_id, opts \\ []) when is_binary(batch_id) do
    poll_interval = Keyword.get(opts, :poll_interval, @default_poll_interval)

    deadline =
      System.monotonic_time(:millisecond) + Keyword.get(opts, :timeout, @default_poll_timeout)

    do_await(client, batch_id, request_opts(opts), poll_interval, deadline)
  end

  @doc """
  The list of batch maps from a `list/2` response, or `[]`.

  ## Examples

      iex> ExOpenAI.Batches.extract_batches(%{"data" => [%{"id" => "batch_1"}]})
      [%{"id" => "batch_1"}]

      iex> ExOpenAI.Batches.extract_batches(%{})
      []
  """
  @spec extract_batches(map()) :: [map()]
  def extract_batches(%{"data" => data}) when is_list(data), do: data
  def extract_batches(_), do: []

  # ---------------------------------------------------------------------------
  # Internals.

  defp do_await(client, batch_id, req_opts, poll_interval, deadline) do
    case get(client, batch_id, req_opts) do
      {:ok, batch} ->
        if terminal?(batch) or System.monotonic_time(:millisecond) >= deadline do
          {:ok, batch}
        else
          Process.sleep(poll_interval)
          do_await(client, batch_id, req_opts, poll_interval, deadline)
        end

      {:error, _} = error ->
        error
    end
  end

  defp terminal?(batch), do: batch["status"] in @terminal_statuses

  defp batch_path(batch_id), do: @batches_path <> "/" <> batch_id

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
  # rejects raw lists (same handling as ExOpenAI.Files).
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

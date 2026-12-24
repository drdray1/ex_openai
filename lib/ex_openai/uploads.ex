defmodule ExOpenAI.Uploads do
  @moduledoc """
  OpenAI Uploads API (`/uploads`) operations for chunked (large) file
  uploads.

  This module implements the four active `/uploads` operations from
  `docs/openapi-surface.md`, the low-level pieces behind
  `ExOpenAI.Files.upload_large/4`:

  | Function | Operation |
  |---|---|
  | `create/3` | `POST /uploads` (JSON) |
  | `add_part/4` | `POST /uploads/{upload_id}/parts` (multipart) |
  | `complete/4` | `POST /uploads/{upload_id}/complete` (JSON) |
  | `cancel/3` | `POST /uploads/{upload_id}/cancel` |

  Upload large files by creating an upload (`create/3` with the
  `"filename"` and `"purpose"` fields), uploading each part with
  `add_part/4` (the part bytes go in the `data` file part; every part
  except possibly the last must be at least 512 KB, like the API's
  `data` field), then finishing with `complete/4` passing
  `"part_ids" => [...]` — the part ids returned by `add_part/4`, in
  order. An upload that turns out to be unneeded can be released with
  `cancel/3`.

  State errors come back as `{:error, %ExOpenAI.Error{}}` like any other
  API error: cancelling or completing an upload in the wrong state (for
  example completing an already-completed or cancelled upload) is a 400
  from the API and maps to an `ExOpenAI.Error`.

  ## Example

      client = ExOpenAI.new("sk-...")

      {:ok, upload} =
        ExOpenAI.Uploads.create(client, %{
          "filename" => "big.jsonl",
          "purpose" => "fine-tune"
        })

      {:ok, %{"id" => upload_id}} = upload

      {:ok, %{"id" => first_id}} =
        ExOpenAI.Uploads.add_part(client, upload_id, part_one)

      {:ok, %{"id" => second_id}} =
        ExOpenAI.Uploads.add_part(client, upload_id, part_two)

      {:ok, file} =
        ExOpenAI.Uploads.complete(client, upload_id, %{
          "part_ids" => [first_id, second_id]
        })

  `ExOpenAI.Files.upload_large/4` wraps this whole flow for a single
  binary.
  """

  alias ExOpenAI.{Client, Multipart}

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @uploads_path "/uploads"

  @doc """
  Creates an in-progress upload (`POST /uploads`).

  `params` is passed through as a JSON body; the API requires
  `"filename"` and `"purpose"`. The response carries the upload's
  `"id"`, which `add_part/4`, `complete/4`, and `cancel/3` address.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`recv_timeout`, ...)

  ## Examples

      {:ok, upload} =
        ExOpenAI.Uploads.create(client, %{
          "filename" => "examples.jsonl",
          "purpose" => "fine-tune"
        })
  """
  @spec create(client(), map(), keyword()) :: response()
  def create(client, params, opts \\ []) do
    Client.post(client, @uploads_path, params, request_opts(opts))
  end

  @doc """
  Uploads one part of an in-progress upload
  (`POST /uploads/{upload_id}/parts`, multipart).

  `data` is the raw bytes of the part; it is sent as the `data` file
  part. Every part except possibly the last must be at least 512 KB,
  like the API's `data` field. The response carries the part's `"id"`,
  needed by `complete/4`.

  ## Options

  Same per-request options as `create/3`.

  ## Examples

      {:ok, part} = ExOpenAI.Uploads.add_part(client, upload_id, chunk)
  """
  @spec add_part(client(), String.t(), binary(), keyword()) :: response()
  def add_part(client, upload_id, data, opts \\ [])
      when is_binary(upload_id) and is_binary(data) do
    Client.post_multipart(
      client,
      parts_path(upload_id),
      [Multipart.file("data", {"part.bin", data})],
      request_opts(opts)
    )
  end

  @doc """
  Completes an in-progress upload
  (`POST /uploads/{upload_id}/complete`).

  `params` is passed through as a JSON body; it carries
  `"part_ids" => [id, ...]` — the part ids returned by `add_part/4`, in
  order. The response is the completed file object, in the same shape
  `ExOpenAI.Files.upload/4` returns.

  Completing an upload that cannot be completed (already completed,
  previously cancelled, or with missing parts) is a 400 from the API and
  maps to `{:error, %ExOpenAI.Error{}}`.

  ## Options

  Same per-request options as `create/3`.

  ## Examples

      {:ok, file} =
        ExOpenAI.Uploads.complete(client, upload_id, %{
          "part_ids" => [first_id, second_id]
        })
  """
  @spec complete(client(), String.t(), map(), keyword()) :: response()
  def complete(client, upload_id, params, opts \\ []) when is_binary(upload_id) do
    Client.post(client, complete_path(upload_id), params, request_opts(opts))
  end

  @doc """
  Cancels an in-progress upload (`POST /uploads/{upload_id}/cancel`).

  Cancelling an upload that is not in progress (already completed or
  already cancelled) is a 400 from the API and maps to
  `{:error, %ExOpenAI.Error{}}`.

  ## Options

  Same per-request options as `create/3`.

  ## Examples

      {:ok, _upload} = ExOpenAI.Uploads.cancel(client, upload_id)
  """
  @spec cancel(client(), String.t(), keyword()) :: response()
  def cancel(client, upload_id, opts \\ []) when is_binary(upload_id) do
    client
    |> Req.post(Keyword.put(request_opts(opts), :url, cancel_path(upload_id)))
    |> Client.handle_response()
  end

  # ---------------------------------------------------------------------------

  defp parts_path(upload_id), do: upload_path(upload_id) <> "/parts"

  defp complete_path(upload_id), do: upload_path(upload_id) <> "/complete"

  defp cancel_path(upload_id), do: upload_path(upload_id) <> "/cancel"

  defp upload_path(upload_id), do: @uploads_path <> "/" <> upload_id

  defp request_opts(opts) do
    opts
    |> Keyword.take(@forwarded_opts)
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
end

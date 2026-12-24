defmodule ExOpenAI.Webhooks do
  @moduledoc """
  OpenAI Webhooks API (`/webhook_endpoints`, `/webhook_event_types`) plus
  verification of incoming webhook signatures.

  This module implements the eight active project-level webhook operations
  from `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `list/2` | `GET /webhook_endpoints` |
  | `create/3` | `POST /webhook_endpoints` |
  | `get/3` | `GET /webhook_endpoints/{webhook_endpoint_id}` |
  | `update/4` | `POST /webhook_endpoints/{webhook_endpoint_id}` |
  | `delete/3` | `DELETE /webhook_endpoints/{webhook_endpoint_id}` |
  | `rotate_secret/4` | `POST /webhook_endpoints/{webhook_endpoint_id}/rotate_secret` |
  | `test/4` | `POST /webhook_endpoints/{webhook_endpoint_id}/test` |
  | `list_event_types/2` | `GET /webhook_event_types` |

  plus the `extract_webhook_endpoints/1` and `extract_webhook_event_types/1`
  helpers (like `ExOpenAI.Files`) and `verify_signature/4` for incoming
  webhook payloads. Organization-level webhook endpoints
  (`/organization/webhook_endpoints...`) are the Phase 4 admin issue.

  ## Workflow

      client = ExOpenAI.new("sk-...")

      {:ok, endpoint} =
        ExOpenAI.Webhooks.create(client, %{
          "url" => "https://example.com/webhooks/openai",
          "description" => "Production endpoint",
          "events" => ["response.completed"]
        })

      # The new signing secret is returned exactly once, in "secret":
      secret = endpoint["secret"]

      # Verify incoming payloads with verify_signature/4 (see below).

      # Rotate the secret when it leaks: the response carries the new
      # secret; signatures over the rotation window may present either.
      {:ok, rotated} = ExOpenAI.Webhooks.rotate_secret(client, endpoint["id"])

      # Send a test event through the endpoint:
      {:ok, _result} =
        ExOpenAI.Webhooks.test(client, endpoint["id"], %{"event" => "response.completed"})

  ## Verifying signatures

  Incoming webhooks carry the Standard Webhooks headers `webhook-id`,
  `webhook-timestamp`, and `webhook-signature` (one `v1,<sig>` entry per
  current signing secret; during secret rotation a webhook can present
  both). `verify_signature/4` recomputes the HMAC-SHA256 signature over
  `<webhook-id>.<webhook-timestamp>.<raw body>` and compares it, in
  constant time, against every `v1,<sig>` entry. A secret prefixed
  `whsec_` is base64-decoded after the prefix; a secret without the
  prefix is used as-is as the HMAC key.

      iex> body = ~s|{"type":"response.completed"}|
      iex> timestamp = to_string(System.system_time(:second))
      iex> secret = "whsec_" <> Base.encode64("samplekey")
      iex> expected =
      ...>   :crypto.mac(:hmac, :sha256, "samplekey", "msg_test_123.\#{timestamp}.\#{body}")
      ...>   |> Base.encode64()
      iex> headers = [
      ...>   {"webhook-id", "msg_test_123"},
      ...>   {"webhook-timestamp", timestamp},
      ...>   {"webhook-signature", "v1," <> expected}
      ...> ]
      iex> ExOpenAI.Webhooks.verify_signature(body, headers, secret)
      :ok

      iex> body = ~s|{"type":"response.completed"}|
      iex> ExOpenAI.Webhooks.verify_signature(body, [], "whsec_c2FtcGxla2V5")
      {:error, :missing_webhook_id}

  Pass the raw request body (not a re-encoded map), and read the headers
  from the request: a list of `{name, value}` tuples (the shape of the
  `req_headers` field on a `Plug.Conn`) or a map — header names are
  matched case-insensitively either way.

  Timestamps older (or newer) than `:tolerance` seconds (default: 300 —
  five minutes) are rejected, which limits replay of stale deliveries.

  ## Event types

  The event types the API delivers to subscribers are listed in the
  `webhooks` section of `docs/openapi-surface.md` (`response.completed`,
  `batch.completed`, `health_alert_triggered`, and the rest);
  `list_event_types/2` returns them from the API too.

  ## Errors

  Endpoint functions return `{:error, %ExOpenAI.Error{}}`; successes
  return `{:ok, body}`. `verify_signature/4` returns `:ok` or
  `{:error, reason}` where the reason is one of
  `:missing_webhook_id`, `:missing_webhook_timestamp`,
  `:missing_webhook_signature`, `:invalid_timestamp`,
  `:timestamp_out_of_tolerance`, `:invalid_secret`, or
  `:no_matching_signature`.
  """

  alias ExOpenAI.Client

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @type headers :: [{String.t() | atom(), String.t()}] | %{(String.t() | atom()) => String.t()}

  @type verify_error ::
          :missing_webhook_id
          | :missing_webhook_timestamp
          | :missing_webhook_signature
          | :invalid_timestamp
          | :timestamp_out_of_tolerance
          | :invalid_secret
          | :no_matching_signature

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @webhook_endpoints_path "/webhook_endpoints"
  @webhook_event_types_path "/webhook_event_types"

  @default_tolerance 300

  @doc """
  Lists webhook endpoints (`GET /webhook_endpoints`).

  The API's query parameters pass through `opts` (for example
  `params: [after: "whsec_...", limit: 20]`). List values expand into
  repeated query keys.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, endpoints} = ExOpenAI.Webhooks.list(client, params: [limit: 20])

      ExOpenAI.Webhooks.extract_webhook_endpoints(endpoints)
  """
  @spec list(client(), keyword()) :: response()
  def list(client, opts \\ []) do
    Client.get(client, @webhook_endpoints_path, request_opts(opts))
  end

  @doc """
  Creates a webhook endpoint (`POST /webhook_endpoints`).

  `params` is passed through as the JSON body; the API takes `"url"`
  (the HTTPS endpoint that receives events), `"description"`, and
  `"events"` (the event types to subscribe to — see
  `list_event_types/2`).

  The response carries the endpoint's signing secret in `"secret"`; it is
  shown exactly once, so persist it before discarding the response.

  Returns the webhook endpoint object, or `{:error, %ExOpenAI.Error{}}`.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, endpoint} =
        ExOpenAI.Webhooks.create(client, %{
          "url" => "https://example.com/webhooks/openai",
          "events" => ["response.completed"]
        })
  """
  @spec create(client(), map(), keyword()) :: response()
  def create(client, params, opts \\ []) do
    Client.post(client, @webhook_endpoints_path, params, request_opts(opts))
  end

  @doc """
  Retrieves a webhook endpoint
  (`GET /webhook_endpoints/{webhook_endpoint_id}`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, endpoint} = ExOpenAI.Webhooks.get(client, "whsec_endpoint_123")
  """
  @spec get(client(), String.t(), keyword()) :: response()
  def get(client, webhook_endpoint_id, opts \\ []) when is_binary(webhook_endpoint_id) do
    Client.get(client, endpoint_path(webhook_endpoint_id), request_opts(opts))
  end

  @doc """
  Updates a webhook endpoint
  (`POST /webhook_endpoints/{webhook_endpoint_id}`).

  `params` is passed through as the JSON body (`"url"`, `"description"`,
  `"events"`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, updated} =
        ExOpenAI.Webhooks.update(client, "whsec_endpoint_123", %{
          "events" => ["response.completed", "batch.completed"]
        })
  """
  @spec update(client(), String.t(), map(), keyword()) :: response()
  def update(client, webhook_endpoint_id, params, opts \\ [])
      when is_binary(webhook_endpoint_id) do
    Client.post(client, endpoint_path(webhook_endpoint_id), params, request_opts(opts))
  end

  @doc """
  Deletes a webhook endpoint
  (`DELETE /webhook_endpoints/{webhook_endpoint_id}`).

  Events stop being delivered to the endpoint; its signing secret stops
  verifying new signatures.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, deleted} = ExOpenAI.Webhooks.delete(client, "whsec_endpoint_123")
  """
  @spec delete(client(), String.t(), keyword()) :: response()
  def delete(client, webhook_endpoint_id, opts \\ []) when is_binary(webhook_endpoint_id) do
    Client.delete(client, endpoint_path(webhook_endpoint_id), request_opts(opts))
  end

  @doc """
  Rotates the endpoint's signing secret
  (`POST /webhook_endpoints/{webhook_endpoint_id}/rotate_secret`).

  `params` is passed through as the JSON body (defaults to `%{}`). The
  response carries the new signing secret in `"secret"`; it is shown
  exactly once. Signatures over the rotation window may present either
  the old or the new secret's signature — `verify_signature/4` accepts
  any valid `v1,<sig>` entry in the `webhook-signature` header.

  Returns the webhook endpoint object, or `{:error, %ExOpenAI.Error{}}`.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, rotated} = ExOpenAI.Webhooks.rotate_secret(client, "whsec_endpoint_123")
  """
  @spec rotate_secret(client(), String.t(), map(), keyword()) :: response()
  def rotate_secret(client, webhook_endpoint_id, params \\ %{}, opts \\ [])
      when is_binary(webhook_endpoint_id) do
    Client.post(
      client,
      endpoint_path(webhook_endpoint_id) <> "/rotate_secret",
      params,
      request_opts(opts)
    )
  end

  @doc """
  Sends a test event through the endpoint
  (`POST /webhook_endpoints/{webhook_endpoint_id}/test`).

  `params` is passed through as the JSON body and carries the event the
  endpoint should receive (for example `%{"event" => "response.completed"}`).
  Useful right after `create/3` / `rotate_secret/4` to confirm the
  subscriber accepts deliveries with the new secret.

  Returns the API's test result, or `{:error, %ExOpenAI.Error{}}`.

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, _result} =
        ExOpenAI.Webhooks.test(client, "whsec_endpoint_123", %{
          "event" => "response.completed"
        })
  """
  @spec test(client(), String.t(), map(), keyword()) :: response()
  def test(client, webhook_endpoint_id, params \\ %{}, opts \\ [])
      when is_binary(webhook_endpoint_id) do
    Client.post(client, endpoint_path(webhook_endpoint_id) <> "/test", params, request_opts(opts))
  end

  @doc """
  Lists the webhook event types (`GET /webhook_event_types`).

  The event types the API can deliver to subscribers (for example
  `"response.completed"`, `"batch.completed"`, `"health_alert_triggered"`
  — the full list is in the `webhooks` section of
  `docs/openapi-surface.md`).

  ## Options

  Same per-request options as `list/2`.

  ## Examples

      {:ok, event_types} = ExOpenAI.Webhooks.list_event_types(client)

      ExOpenAI.Webhooks.extract_webhook_event_types(event_types)
  """
  @spec list_event_types(client(), keyword()) :: response()
  def list_event_types(client, opts \\ []) do
    Client.get(client, @webhook_event_types_path, request_opts(opts))
  end

  # =========================================================================
  # Signature verification.
  # =========================================================================

  @doc """
  Verifies the Standard Webhooks signature of an incoming webhook payload.

  `body` is the raw request body — pass the bytes exactly as they arrived,
  not a map you re-encoded (JSON encoding is not stable across layers, and
  the signature covers the exact bytes). `headers` is either a list of
  `{name, value}` tuples (the shape of the `req_headers` field on a
  `Plug.Conn`) or a map; header names are matched case-insensitively.
  `secret` is the endpoint's signing secret: a secret prefixed `whsec_` is
  base64-decoded after the prefix, a secret without the prefix is used
  as-is as the HMAC key.

  The signature is recomputed as HMAC-SHA256 over
  `"<webhook-id>.<webhook-timestamp>.<body>"` and compared, in constant
  time, against every `v1,<sig>` entry in the `webhook-signature` header
  (space-separated; during secret rotation a webhook can present both the
  old and the new secret's signature). Timestamps outside `:tolerance`
  seconds of now are rejected.

  Returns `:ok` when at least one `v1` signature matches, otherwise
  `{:error, reason}`:

    - `:missing_webhook_id` / `:missing_webhook_timestamp` /
      `:missing_webhook_signature` — a required header is absent
    - `:invalid_timestamp` — the timestamp is not an integer
    - `:timestamp_out_of_tolerance` — the timestamp is outside the
      tolerance window
    - `:invalid_secret` — a `whsec_`-prefixed secret is not valid base64
    - `:no_matching_signature` — no `v1,<sig>` entry matches the payload

  ## Options

    - `:tolerance` — maximum clock skew in seconds, both directions
      (default: #{@default_tolerance} — five minutes)

  ## Examples

      iex> body = ~s|{"type":"health_alert_triggered"}|
      iex> timestamp = to_string(System.system_time(:second))
      iex> key = "raw-key-without-prefix!"
      iex> expected =
      ...>   :crypto.mac(:hmac, :sha256, key, "msg_test_123.\#{timestamp}.\#{body}")
      ...>   |> Base.encode64()
      iex> headers = %{
      ...>   "Webhook-Id" => "msg_test_123",
      ...>   "Webhook-Timestamp" => timestamp,
      ...>   "Webhook-Signature" => "v1," <> expected
      ...> }
      iex> ExOpenAI.Webhooks.verify_signature(body, headers, key)
      :ok

  A tampered payload fails:

      iex> body = ~s|{"type":"health_alert_triggered"}|
      iex> timestamp = to_string(System.system_time(:second))
      iex> key = "raw-key-without-prefix!"
      iex> expected =
      ...>   :crypto.mac(:hmac, :sha256, key, "msg_test_456.\#{timestamp}.\#{body}")
      ...>   |> Base.encode64()
      iex> headers = [
      ...>   {"webhook-id", "msg_test_456"},
      ...>   {"webhook-timestamp", timestamp},
      ...>   {"webhook-signature", "v1," <> expected}
      ...> ]
      iex> ExOpenAI.Webhooks.verify_signature(~s|{"type":"other"}|, headers, key)
      {:error, :no_matching_signature}
  """
  @spec verify_signature(binary(), headers(), String.t(), keyword()) ::
          :ok | {:error, verify_error()}
  def verify_signature(body, headers, secret, opts \\ [])
      when is_binary(body) and is_binary(secret) do
    with {:ok, webhook_id} <- fetch_header(headers, "webhook-id", :missing_webhook_id),
         {:ok, timestamp} <-
           fetch_header(headers, "webhook-timestamp", :missing_webhook_timestamp),
         {:ok, signatures} <-
           fetch_header(headers, "webhook-signature", :missing_webhook_signature),
         {:ok, key} <- decoding_key(secret) do
      tolerance = Keyword.get(opts, :tolerance, @default_tolerance)

      case parse_timestamp(timestamp) do
        {:ok, value} ->
          if stale?(value, tolerance) do
            {:error, :timestamp_out_of_tolerance}
          else
            verify_signatures(body, webhook_id, timestamp, key, signatures)
          end

        :invalid ->
          {:error, :invalid_timestamp}
      end
    end
  end

  @doc """
  The list of webhook endpoint maps from a `list/2` response, or `[]`.

  ## Examples

      iex> ExOpenAI.Webhooks.extract_webhook_endpoints(%{"data" => [%{"id" => "whsec_1"}]})
      [%{"id" => "whsec_1"}]

      iex> ExOpenAI.Webhooks.extract_webhook_endpoints(%{})
      []
  """
  @spec extract_webhook_endpoints(map()) :: [map()]
  def extract_webhook_endpoints(%{"data" => data}) when is_list(data), do: data
  def extract_webhook_endpoints(_), do: []

  @doc """
  The list of webhook event type maps from a `list_event_types/2`
  response, or `[]`.

  ## Examples

      iex> ExOpenAI.Webhooks.extract_webhook_event_types(
      ...>   %{"data" => [%{"event" => "batch.completed"}]}
      ...> )
      [%{"event" => "batch.completed"}]

      iex> ExOpenAI.Webhooks.extract_webhook_event_types(%{})
      []
  """
  @spec extract_webhook_event_types(map()) :: [map()]
  def extract_webhook_event_types(%{"data" => data}) when is_list(data), do: data
  def extract_webhook_event_types(_), do: []

  # ---------------------------------------------------------------------------
  # Internals.

  defp endpoint_path(webhook_endpoint_id),
    do: @webhook_endpoints_path <> "/" <> webhook_endpoint_id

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

  # Header lookup tolerant of both wire shapes and casing: a list of
  # {name, value} tuples (the shape of the req_headers field on a
  # Plug.Conn) or a map, with case-insensitive names.
  defp fetch_header(headers, name, missing_reason) when is_list(headers) do
    find_header(headers, name) || {:error, missing_reason}
  end

  defp fetch_header(headers, name, missing_reason) when is_map(headers) do
    find_header(headers, name) || {:error, missing_reason}
  end

  defp find_header(headers, name) do
    Enum.find_value(headers, fn {key, value} ->
      if to_string(key) |> String.downcase() == name and is_binary(value) do
        {:ok, value}
      end
    end)
  end

  defp parse_timestamp(timestamp) do
    case Integer.parse(timestamp) do
      {value, ""} -> {:ok, value}
      _ -> :invalid
    end
  end

  defp stale?(timestamp, tolerance) do
    abs(System.system_time(:second) - timestamp) > tolerance
  end

  defp decoding_key("whsec_" <> encoded) do
    case Base.decode64(encoded) do
      {:ok, key} -> {:ok, key}
      :error -> {:error, :invalid_secret}
    end
  end

  defp decoding_key(secret), do: {:ok, secret}

  defp verify_signatures(body, webhook_id, timestamp, key, signatures) do
    expected = compute_signature(body, webhook_id, timestamp, key)

    if Enum.any?(String.split(signatures), &matches_signature?(&1, expected)) do
      :ok
    else
      {:error, :no_matching_signature}
    end
  end

  # One `v1,<sig>` entry of the webhook-signature header, compared in
  # constant time; entries of other schemes (for example `v0`) never match.
  defp matches_signature?(entry, expected) do
    case String.split(entry, ",", parts: 2) do
      ["v1", signature] ->
        byte_size(expected) == byte_size(signature) and
          :crypto.hash_equals(expected, signature)

      _ ->
        false
    end
  end

  defp compute_signature(body, webhook_id, timestamp, key) do
    signed_payload = webhook_id <> "." <> timestamp <> "." <> body
    digest = :crypto.mac(:hmac, :sha256, key, signed_payload)
    Base.encode64(digest)
  end
end

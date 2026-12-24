defmodule ExOpenAI.Error do
  @moduledoc """
  Normalized representation of an OpenAI API error.

  OpenAI error bodies have the shape:

      %{"error" => %{"message" => "...", "type" => "...", "param" => "...", "code" => "..."}}

  `ExOpenAI.Error` captures that shape, adds the `:reason` atom that
  `ExOpenAI.Client.handle_response/1` maps the HTTP status to
  (`:unauthorized`, `:forbidden`, `:not_found`, `:rate_limited`, `:api_error`,
  or `:connection_error` for transport failures), and records the
  `x-request-id` response header when present.

  It is a `defexception`, so it can also be raised.

  ## Examples

      iex> alias ExOpenAI.Error
      iex> response = %Req.Response{
      ...>   status: 429,
      ...>   body: %{
      ...>     "error" => %{
      ...>       "message" => "Rate limit reached",
      ...>       "type" => "tokens",
      ...>       "param" => "max_tokens",
      ...>       "code" => "rate_limit_exceeded"
      ...>     }
      ...>   },
      ...>   headers: %{"x-request-id" => ["req_abc123"]}
      ...> }
      iex> error = Error.from_response(response)
      iex> {error.status, error.reason, error.message, error.request_id}
      {429, :rate_limited, "Rate limit reached", "req_abc123"}
  """

  defexception status: nil,
               reason: nil,
               type: nil,
               code: nil,
               param: nil,
               message: nil,
               request_id: nil

  @type reason ::
          :unauthorized
          | :forbidden
          | :not_found
          | :rate_limited
          | :api_error
          | :connection_error

  @type t :: %__MODULE__{
          status: pos_integer() | nil,
          reason: reason() | nil,
          type: String.t() | nil,
          code: String.t() | nil,
          param: String.t() | nil,
          message: String.t() | nil,
          request_id: String.t() | nil
        }

  @doc """
  Builds an `ExOpenAI.Error` from an HTTP response.

  Maps the status to a `:reason` atom (same mapping as
  `ExOpenAI.Client.handle_response/1`), extracts the OpenAI error payload
  (`message`, `type`, `code`, `param`) when the body is a JSON error map,
  and preserves the raw body as the message when it is not JSON (for
  example an HTML or plain-text gateway error page). The `x-request-id`
  response header is recorded as `:request_id` when present.
  """
  @spec from_response(Req.Response.t()) :: t()
  def from_response(%Req.Response{} = response) do
    %__MODULE__{
      status: response.status,
      reason: reason_for_status(response.status),
      type: fetch_in_error(response.body, "type"),
      code: fetch_in_error(response.body, "code"),
      param: fetch_in_error(response.body, "param"),
      message: extract_message(response),
      request_id: request_id(response)
    }
  end

  @doc """
  The `:reason` atom for an HTTP status.

  Statuses without a dedicated atom map to `:api_error`; anything that is
  not an HTTP response (already handled elsewhere) is also `:api_error`.

  ## Examples

      iex> ExOpenAI.Error.reason_for_status(404)
      :not_found

      iex> ExOpenAI.Error.reason_for_status(503)
      :api_error
  """
  @spec reason_for_status(pos_integer()) :: reason()
  def reason_for_status(status)

  def reason_for_status(401), do: :unauthorized
  def reason_for_status(403), do: :forbidden
  def reason_for_status(404), do: :not_found
  def reason_for_status(429), do: :rate_limited

  def reason_for_status(_status), do: :api_error

  # ---------------------------------------------------------------------------

  defp extract_message(%Req.Response{} = response) do
    case response.body do
      %{"error" => %{"message" => message}} when is_binary(message) ->
        message

      %{"error" => error} when is_binary(error) ->
        error

      %{"message" => message} when is_binary(message) ->
        message

      # Not JSON (or not the expected shape): preserve whatever the API sent
      # instead of discarding it.
      body when is_binary(body) ->
        case String.trim(body) do
          "" -> "Unknown error"
          trimmed -> trimmed
        end

      _ ->
        "Unknown error"
    end
  end

  defp fetch_in_error(%{"error" => error}, key) when is_map(error) do
    case Map.fetch(error, key) do
      {:ok, value} when is_binary(value) -> value
      _ -> nil
    end
  end

  defp fetch_in_error(_body, _key), do: nil

  defp request_id(%Req.Response{headers: headers}) do
    Enum.find_value(headers, fn {name, values} ->
      if String.downcase(name) == "x-request-id" do
        case List.wrap(values) do
          [value | _] -> value
          [] -> nil
        end
      end
    end)
  end
end

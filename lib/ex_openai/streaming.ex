defmodule ExOpenAI.Streaming do
  @moduledoc """
  SSE (Server-Sent Events) parsing utilities for streaming OpenAI responses.

  Parses the raw SSE text format used by the Chat Completions and Responses
  APIs into decoded JSON maps:

      data: {"id":"chatcmpl-...","choices":[{"delta":{"content":"Hello"}}]}

      data: {"id":"chatcmpl-...","choices":[{"delta":{"content":" world"}}]}

      data: [DONE]

  Each event is separated by a blank line. The parser is incremental:
  transport chunks and SSE event boundaries are unrelated, so events split
  across chunks (or several events packed into one chunk) are handled
  correctly by carrying the partial trailing event across calls (see
  `parse_sse/2`). Comment lines (starting with `:`), `event:`/`id:`/`retry:`
  lines, and the `[DONE]` terminator are handled per the SSE specification.

  When a frame carries an `event:` name, the event name is attached to the
  decoded payload under the `"__event__"` key.
  """

  @done_sentinel "[DONE]"
  @event_key "__event__"

  @doc """
  Parses SSE text data into a list of decoded JSON events.

  Handles multiple events in a single chunk, skips comment and non-data
  lines, joins multi-line `data:` payloads, and filters out the `[DONE]`
  sentinel.

  > #### Only safe for whole events {: .warning}
  >
  > This arity assumes `data` contains only complete events. An HTTP chunk is
  > not an event boundary, so a streaming caller must use `parse_sse/2`, which
  > carries the partial trailing event over to the next chunk. See its docs.

  ## Examples

      iex> parse_sse("data: {\\"id\\":\\"123\\"}\\n\\ndata: [DONE]\\n\\n")
      [%{"id" => "123"}]
  """
  @spec parse_sse(binary()) :: [map()]
  def parse_sse(data) when is_binary(data) do
    {events, _rest} = parse_sse(data, "")
    events
  end

  @doc """
  Parses one chunk of an SSE stream, given the leftover from the previous chunk.

  Returns `{events, rest}` — decoded events, and the trailing bytes that do
  not yet form a complete event. Feed `rest` back in as `buffer` on the next
  chunk.

  ## Why this exists

  Transport chunks and SSE events are unrelated boundaries: an event can be
  split across two chunks, and often is. Parsing each chunk on its own means
  such an event decodes as invalid JSON and is silently dropped — the stream
  simply appears to be missing one event, usually a large terminal one.

  ## Examples

      iex> {events, rest} = parse_sse(~s(data: {"a": 1}\\n\\ndata: {"b":), "")
      iex> events
      [%{"a" => 1}]
      iex> parse_sse(~s( 2}\\n\\n), rest)
      {[%{"b" => 2}], ""}
  """
  @spec parse_sse(binary(), binary()) :: {[map()], binary()}
  def parse_sse(data, buffer) when is_binary(data) and is_binary(buffer) do
    # Events are separated by a blank line. Anything after the last separator is
    # incomplete by definition — it is either a partial event or empty — so it
    # goes back into the buffer rather than being parsed and thrown away.
    {frames, [rest]} =
      (buffer <> normalize_newlines(data))
      |> String.split("\n\n")
      |> Enum.split(-1)

    {Enum.flat_map(frames, &decode_frame/1), rest}
  end

  @doc """
  Returns true if the SSE data contains the Chat Completions `[DONE]` sentinel.

  ## Examples

      iex> done?("data: [DONE]\\n\\n")
      true

      iex> done?("data: {\\"id\\":\\"123\\"}\\n\\n")
      false
  """
  @spec done?(binary()) :: boolean()
  def done?(data) when is_binary(data) do
    String.contains?(data, "data: #{@done_sentinel}") or
      String.contains?(data, "data:[#{@done_sentinel}]")
  end

  @doc """
  Streams an SSE response, invoking `callback` for each parsed event.

  `request_opts` is a keyword list passed to `Req.post/2` (it must include
  `:url`; add `:json` for the request body). The request is sent with
  Req's `into:` so events are delivered as they arrive; the stream stops at
  the `[DONE]` sentinel.

  ## Examples

      ExOpenAI.Streaming.stream(client,
        url: "/chat/completions",
        json: %{"model" => "gpt-4o-mini", "messages" => messages, "stream" => true}
      )
      |> case do
        :ok -> :ok
        {:error, error} -> IO.inspect(error)
      end
  """
  @spec stream(Req.Request.t(), keyword(), (map() -> any())) :: :ok | {:error, term()}
  def stream(client, request_opts, callback)
      when is_list(request_opts) and is_function(callback, 1) do
    into_fn = fn {:data, data}, {req, resp} ->
      {events, rest, done?} = parse_chunk(data, req.private[:sse_buffer] || "")
      Enum.each(events, callback)
      req = Req.Request.put_private(req, :sse_buffer, rest)

      if done?, do: {:halt, {req, resp}}, else: {:cont, {req, resp}}
    end

    result = Req.post(client, Keyword.put(request_opts, :into, into_fn))

    case result do
      {:ok, %Req.Response{status: status}} when status in 200..299 ->
        :ok

      {:error, _} = error ->
        error

      other ->
        ExOpenAI.Client.handle_response(other)
    end
  end

  @doc """
  Like `parse_sse/2`, but also reports whether a `[DONE]` sentinel was seen.

  Returns `{events, rest, done?}`. Frames after the `[DONE]` sentinel in the
  same chunk are discarded, since the stream is over.
  """
  @spec parse_chunk(binary(), binary()) :: {[map()], binary(), boolean()}
  def parse_chunk(data, buffer) when is_binary(data) and is_binary(buffer) do
    {frames, [rest]} =
      (buffer <> normalize_newlines(data))
      |> String.split("\n\n")
      |> Enum.split(-1)

    {complete, dropped} = Enum.split_while(frames, &(!done_frame?(&1)))

    {Enum.flat_map(complete, &decode_frame/1), rest, dropped != []}
  end

  @doc """
  Extracts delta content from a Chat Completions streaming chunk.

  ## Examples

      iex> extract_delta_content(%{"choices" => [%{"delta" => %{"content" => "Hi"}}]})
      "Hi"

      iex> extract_delta_content(%{"choices" => [%{"delta" => %{}}]})
      nil
  """
  @spec extract_delta_content(map()) :: String.t() | nil
  def extract_delta_content(%{"choices" => [%{"delta" => %{"content" => content}} | _]}),
    do: content

  def extract_delta_content(_), do: nil

  @doc """
  Extracts the finish reason from a Chat Completions streaming chunk.

  ## Examples

      iex> extract_finish_reason(%{"choices" => [%{"finish_reason" => "stop"}]})
      "stop"
  """
  @spec extract_finish_reason(map()) :: String.t() | nil
  def extract_finish_reason(%{"choices" => [%{"finish_reason" => reason} | _]}), do: reason
  def extract_finish_reason(_), do: nil

  # ---------------------------------------------------------------------------

  defp normalize_newlines(data), do: String.replace(data, "\r\n", "\n")

  defp decode_frame(frame) do
    {event_name, data_lines} =
      frame
      |> String.split("\n")
      |> Enum.reduce({nil, []}, fn raw_line, {event_name, acc} ->
        line = String.trim_trailing(raw_line, "\r")

        cond do
          # SSE comments start with a colon.
          String.starts_with?(line, ":") ->
            {event_name, acc}

          String.starts_with?(line, "event:") ->
            {String.trim(String.replace_prefix(line, "event:", "")), acc}

          String.starts_with?(line, "data:") ->
            # Per the SSE spec, exactly one leading space after the colon is
            # part of the delimiter, not the payload.
            data = line |> String.replace_prefix("data:", "") |> String.trim_leading(" ")
            {event_name, [data | acc]}

          true ->
            {event_name, acc}
        end
      end)

    case Enum.reverse(data_lines) do
      [] ->
        []

      parts ->
        data = Enum.join(parts, "\n")

        cond do
          data == @done_sentinel ->
            []

          true ->
            case Jason.decode(data) do
              {:ok, decoded} when is_map(decoded) ->
                if event_name, do: [Map.put(decoded, @event_key, event_name)], else: [decoded]

              _ ->
                []
            end
        end
    end
  end

  defp done_frame?(frame) do
    Enum.any?(String.split(frame, "\n"), fn raw ->
      line = String.trim_trailing(raw, "\r")

      String.starts_with?(line, "data:") and
        line
        |> String.replace_prefix("data:", "")
        |> String.trim_leading(" ")
        |> String.trim() == @done_sentinel
    end)
  end
end

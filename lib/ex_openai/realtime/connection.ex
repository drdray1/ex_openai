defmodule ExOpenAI.Realtime.Connection do
  @moduledoc """
  Live WebSocket connection for the OpenAI **Realtime** API, built on
  `Mint.WebSocket`.

  This is the integration counterpart to the pure `ExOpenAI.Realtime` codec:
  it opens `wss://api.openai.com/v1/realtime` — with `?model=<model>` for a
  model session, or `?call_id=<call_id>` to join an existing realtime call —
  streams client events up, and invokes an `on_event` callback for each
  decoded server event. Build the event maps with `ExOpenAI.Realtime` and send
  them with `send_event/2` (or the `append_audio/2` / `commit/1` /
  `create_response/2` conveniences).

  Malformed frames — WebSocket text that is not valid JSON — are dropped with
  a warning, as are frames `Mint.WebSocket` cannot decode; the session keeps
  running.

  A refused endpoint or failed upgrade does not exit the caller: the
  GenServer is started unlinked and `connect/1` returns
  `{:error, {:connect_failed, reason}}` or `{:error, {:upgrade_failed,
  reason}}` instead; a successful session is linked to the caller so its
  later crashes propagate.

  Events are JSON text frames with a `"type"` field (client and server
  events alike). See `ExOpenAI.Realtime` for a full usage example.

  This module is excluded from test coverage in `mix.exs`: it is a live
  `Mint.WebSocket` GenServer that cannot run without a socket server, and its
  codec (`ExOpenAI.Realtime`) is unit-tested instead — the same split
  `ex_grok` makes between `ExGrok.Realtime` and `ExGrok.Realtime.Connection`.
  """

  use GenServer
  require Logger

  alias ExOpenAI.Realtime

  @default_host "api.openai.com"
  @default_port 443
  @default_path "/v1/realtime"
  @default_model "gpt-realtime"

  @doc """
  Opens a realtime WebSocket session.

  Returns `{:ok, pid}` for a started session process, or
  `{:error, {:connect_failed, reason}}` / `{:error, {:upgrade_failed,
  reason}}` when the WebSocket cannot be established. On success the
  caller is linked to the session process (unless `:name` is given, in
  which case the session survives the caller).

  ## Options

    - `:api_key` (required) — OpenAI API key
    - `:on_event` (required) — `(map -> any)` callback invoked per server
      event
    - `:model` — realtime model (default `"gpt-realtime"`); ignored when
      `:call_id` is given
    - `:call_id` — join the realtime call with this id (`?call_id=` query
      param) instead of opening a model session (`?model=`)
    - `:host`, `:port`, `:path` — override the endpoint (for testing)
    - `:name` — optional GenServer name
  """
  @spec connect(keyword()) :: GenServer.on_start()
  def connect(opts) do
    {name, opts} = Keyword.pop(opts, :name)
    gen_opts = if name, do: [name: name], else: []

    # GenServer.start/3 (not start_link/3) so a refused endpoint surfaces
    # as {:error, {:connect_failed, reason}} instead of exiting the caller;
    # the session process is linked afterwards so unexpected crashes still
    # propagate to the caller (unless it is named).
    case GenServer.start(__MODULE__, Map.new(opts), gen_opts) do
      {:ok, pid} when is_nil(name) ->
        Process.link(pid)
        {:ok, pid}

      result ->
        result
    end
  end

  @doc "Sends a client event map (see `ExOpenAI.Realtime` builders) over the socket."
  @spec send_event(GenServer.server(), map()) :: :ok | {:error, term()}
  def send_event(server, event) when is_map(event),
    do: GenServer.call(server, {:send, Realtime.encode(event)})

  @doc "Streams a chunk of PCM audio to the input buffer."
  @spec append_audio(GenServer.server(), binary()) :: :ok | {:error, term()}
  def append_audio(server, pcm), do: send_event(server, Realtime.append_audio_event(pcm))

  @doc "Commits the input audio buffer (manual turn end)."
  @spec commit(GenServer.server()) :: :ok | {:error, term()}
  def commit(server), do: send_event(server, Realtime.commit_event())

  @doc "Asks the model to generate a response."
  @spec create_response(GenServer.server(), map()) :: :ok | {:error, term()}
  def create_response(server, config \\ %{}),
    do: send_event(server, Realtime.create_response_event(config))

  @doc "Closes the WebSocket session."
  @spec close(GenServer.server()) :: :ok
  def close(server), do: GenServer.stop(server, :normal)

  @impl true
  def init(%{api_key: api_key, on_event: on_event} = opts) do
    host = Map.get(opts, :host, @default_host)
    port = Map.get(opts, :port, @default_port)
    path = Map.get(opts, :path, @default_path)

    query =
      case Map.fetch(opts, :call_id) do
        {:ok, call_id} -> URI.encode_query(%{"call_id" => call_id})
        :error -> URI.encode_query(%{"model" => Map.get(opts, :model, @default_model)})
      end

    headers = [{"authorization", "Bearer #{api_key}"}]

    with {:ok, conn} <- Mint.HTTP.connect(:https, host, port, protocols: [:http1]),
         {:ok, conn, ref} <- Mint.WebSocket.upgrade(:wss, conn, "#{path}?#{query}", headers) do
      {:ok, %{conn: conn, ref: ref, websocket: nil, status: :connecting, on_event: on_event}}
    else
      {:error, reason} -> {:stop, {:connect_failed, reason}}
      {:error, _conn, reason} -> {:stop, {:upgrade_failed, reason}}
    end
  end

  @impl true
  def handle_call({:send, _text}, _from, %{status: status} = state) when status != :connected do
    {:reply, {:error, :not_connected}, state}
  end

  def handle_call({:send, text}, _from, %{conn: conn, websocket: ws, ref: ref} = state) do
    with {:ok, ws, data} <- Mint.WebSocket.encode(ws, {:text, text}),
         {:ok, conn} <- Mint.WebSocket.stream_request_body(conn, ref, data) do
      {:reply, :ok, %{state | conn: conn, websocket: ws}}
    else
      {:error, ws_or_conn, reason} -> {:reply, {:error, reason}, put_conn(state, ws_or_conn)}
    end
  end

  @impl true
  def handle_info(message, %{conn: conn} = state) do
    case Mint.WebSocket.stream(conn, message) do
      {:ok, conn, responses} ->
        {:noreply, Enum.reduce(responses, %{state | conn: conn}, &handle_frame_response/2)}

      {:error, conn, reason, _responses} ->
        Logger.warning("ExOpenAI.Realtime stream error: #{inspect(reason)}")
        {:noreply, %{state | conn: conn}}

      :unknown ->
        {:noreply, state}
    end
  end

  # Complete the WebSocket handshake once we have status + headers.
  defp handle_frame_response({:status, ref, status}, %{ref: ref} = state),
    do: Map.put(state, :handshake_status, status)

  defp handle_frame_response({:headers, ref, headers}, %{ref: ref, conn: conn} = state) do
    case Mint.WebSocket.new(conn, ref, state.handshake_status, headers) do
      {:ok, conn, websocket} ->
        %{state | conn: conn, websocket: websocket, status: :connected}

      {:error, conn, reason} ->
        Logger.warning("ExOpenAI.Realtime handshake failed: #{inspect(reason)}")
        %{state | conn: conn, status: :error}
    end
  end

  defp handle_frame_response({:data, ref, data}, %{ref: ref, websocket: ws} = state)
       when not is_nil(ws) do
    case Mint.WebSocket.decode(ws, data) do
      {:ok, ws, frames} ->
        Enum.each(frames, &dispatch_frame(&1, state.on_event))
        %{state | websocket: ws}

      {:error, ws, reason} ->
        Logger.warning("ExOpenAI.Realtime decode error: #{inspect(reason)}")
        %{state | websocket: ws}
    end
  end

  defp handle_frame_response(_other, state), do: state

  # Malformed frames (text that is not valid JSON) are dropped with a warning;
  # parse_event/1 surfaces the decode error instead of crashing the session.
  defp dispatch_frame({:text, text}, on_event) do
    case Realtime.parse_event(text) do
      {:ok, event} -> on_event.(event)
      {:error, reason} -> Logger.warning("ExOpenAI.Realtime malformed frame: #{inspect(reason)}")
    end
  end

  defp dispatch_frame(_frame, _on_event), do: :ok

  defp put_conn(state, %Mint.WebSocket{} = ws), do: %{state | websocket: ws}
  defp put_conn(state, conn), do: %{state | conn: conn}
end

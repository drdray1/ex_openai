defmodule ExOpenAI.Audio do
  @moduledoc """
  OpenAI Audio API (`/audio`) operations: text-to-speech, transcriptions,
  custom voices, and voice consents.

  This module implements the nine active `/audio` operations from
  `docs/openapi-surface.md`:

  | Function | Operation |
  |---|---|
  | `create_speech/3` | `POST /audio/speech` (returns raw audio bytes) |
  | `stream_speech/4` | `POST /audio/speech` with SSE events via callback |
  | `create_transcription/4` | `POST /audio/transcriptions` (audio in, text out) |
  | `create_voice_consent/4` | `POST /audio/voice_consents` |
  | `list_voice_consents/2` | `GET /audio/voice_consents` |
  | `get_voice_consent/3` | `GET /audio/voice_consents/{consent_id}` |
  | `update_voice_consent/4` | `POST /audio/voice_consents/{consent_id}` |
  | `delete_voice_consent/3` | `DELETE /audio/voice_consents/{consent_id}` |
  | `create_voice/3` | `POST /audio/voices` (prompt voices or consent voices) |
  | `delete_voice/3` | `DELETE /audio/voices/{voice_id}` |

  plus two helpers, `save/2` and `extract_transcript/1`, like `ExGrok.Audio`.
  `POST /audio/translations` is deprecated and intentionally not implemented.

  ## Text to speech

      client = ExOpenAI.new("sk-...")

      {:ok, mp3} =
        ExOpenAI.Audio.create_speech(client, %{
          "model" => "gpt-4o-mini-tts",
          "input" => "Hello from OpenAI",
          "voice" => "alloy"
        })

      :ok = ExOpenAI.Audio.save(mp3, "hello.mp3")

  The response is raw audio bytes for binary response formats (the default
  `mp3`, or `wav`, `flac`, `opus`, `pcm`). Pass `"stream" => true` for
  `text/event-stream` responses of `speech.audio.delta` / `speech.audio.done`
  events; those come back as parsed event maps. Use `stream_speech/4` to
  deliver each event to a callback as it arrives.

  ## Transcriptions

      {:ok, result} =
        ExOpenAI.Audio.create_transcription(
          client,
          {:file, "meeting.wav"},
          %{"model" => "gpt-transcribe", "response_format" => "verbose_json"}
        )

      ExOpenAI.Audio.extract_transcript(result)

  Audio sources are `path`, `{:file, path}`, `{filename, contents}`,
  `{:content, bytes, filename}`, or `{:url, url}` (a plain `url` field, no
  file part). Multipart fields mirror the API's parameters: `"model"`,
  `"response_format"`, `"language"`, `"timestamp_granularities" => ["word",
  "segment"]` (sent as repeated `"timestamp_granularities[]"` parts, the
  OpenAI multipart-array convention), and any parameter the endpoint accepts —
  request bodies pass through unchanged.

  With `callback: fn event -> ... end` the request forces `"stream" => true`
  and each `transcript.text.delta` / `_segment` / `_done` event is delivered
  to the callback (SSE); it returns `:ok`. Without a callback the streamed
  events are collected and returned as `{:ok, [events]}`.

  ## Voices and consents

  Voice consents require an uploaded recording; `create_voice_consent/4`
  sends it as the `recording` file part with `"name"` and `"language"`
  fields. Custom voices are created either from a text description
  (`create_voice/3` with a plain JSON body, e.g. the `"prompt"` voice type)
  or from a consented sample: pass the sample as `audio_sample:` and the
  consent recording ID in `params` (multipart, `"audio_sample"` file part).

  ## Errors

  Endpoints return `{:error, %ExOpenAI.Error{}}` — including an unsupported
  upload (e.g. a missing local file raises from `File.read!/1`, like
  `ExGrok`).
  """

  alias ExOpenAI.{Client, Error, Multipart, Streaming}

  @type client :: Req.Request.t()
  @type response :: Client.response()

  @type audio_source ::
          Path.t()
          | {:file, Path.t()}
          | {String.t(), binary()}
          | {:content, binary(), String.t()}
          | {:url, String.t()}

  @forwarded_opts ~w(headers params recv_timeout retry max_retries)a

  @speech_path "/audio/speech"
  @transcriptions_path "/audio/transcriptions"
  @voice_consents_path "/audio/voice_consents"
  @voices_path "/audio/voices"

  @doc """
  Synthesizes speech from `input` (`POST /audio/speech`).

  `params` is passed through as a JSON body: `"model"`, `"input"`,
  `"voice"` (`"alloy"`, `"echo"`, ...), `"response_format"` (`"mp3"`,
  `"wav"`, `"flac"`, `"opus"`, `"pcm"` — default `"mp3"`), `"instructions"`,
  `"speed"`, and any other parameter the endpoint accepts.

  Returns `{:ok, binary}` of raw audio bytes for binary response formats, or
  `{:ok, [events]}` of parsed SSE maps when `"stream" => true` requests
  `text/event-stream` (`speech.audio.delta` / `speech.audio.done` events).
  Use `stream_speech/4` for callback streaming.

  ## Options

    - `:headers` — extra request headers
    - `:organization` / `:project` — per-request `OpenAI-Organization` /
      `OpenAI-Project` header overrides
    - plus `ExOpenAI.Client` request options (`params`, `recv_timeout`, ...)

  ## Examples

      {:ok, mp3} =
        ExOpenAI.Audio.create_speech(client, %{
          "model" => "gpt-4o-mini-tts",
          "input" => "Hello world",
          "voice" => "alloy"
        })

      ExOpenAI.Audio.save(mp3, "hello.mp3")
  """
  @spec create_speech(client(), map(), keyword()) ::
          {:ok, binary()} | {:ok, [map()]} | {:error, term()}
  def create_speech(client, params, opts \\ []) do
    client
    |> Req.post(Keyword.merge(request_opts(opts), url: @speech_path, json: params))
    |> handle_audio_response()
  end

  @doc """
  Streams speech synthesis, invoking `callback` for each SSE event
  (`POST /audio/speech` with `"stream" => true`; a caller-supplied `"stream"`
  value is overridden with `true`, like `ExOpenAI.Chat.stream/4`).

  Each event is a map such as `%{"type" => "speech.audio.delta",
  "audio" => base64}` or `%{"type" => "speech.audio.done", "usage" => ...}`.
  Returns `:ok` when the stream completes.

  ## Options

  Same per-request options as `create_speech/3`.

  ## Examples

      :ok =
        ExOpenAI.Audio.stream_speech(client, %{"model" => "gpt-4o-mini-tts", "input" => "hi"},
          fn event -> IO.inspect(event["type"]) end
        )
  """
  @spec stream_speech(client(), map(), (map() -> any()), keyword()) :: :ok | {:error, term()}
  def stream_speech(client, params, callback, opts \\ []) when is_function(callback, 1) do
    params = Map.put(params, "stream", true)

    Streaming.stream(
      client,
      request_opts(opts) ++ [url: @speech_path, json: params],
      callback
    )
  end

  @doc """
  Transcribes audio to text (`POST /audio/transcriptions`, multipart).

  `source` is one of:

    - `path` — read and upload a local file
    - `{:file, path}` — read and upload a local file
    - `{filename, contents}` — upload in-memory bytes
    - `{:content, bytes, filename}` — upload in-memory bytes
    - `{:url, url}` — transcribe a remote audio URL (plain `url` field)

  `params` is passed through as multipart fields: `"model"`,
  `"response_format"` (`"json"`, `"text"`, `"srt"`, `"verbose_json"`,
  `"vtt"`, `"diarized_json"`), `"language"`, `"prompt"`,
  `"timestamp_granularities" => ["word", "segment"]`, and any other
  parameter the endpoint accepts. List values become repeated
  `"key[]"` parts, the OpenAI multipart-array convention.

  Without `:callback` the complete response comes back as `{:ok, body}`:
  a decoded map for JSON formats, or a raw string for `"text"` (and other
  plain-text formats). With `callback: fun` the request forces
  `"stream" => true`; each `transcript.text.delta` / `_segment` / `_done`
  event is delivered to the callback and the call returns `:ok`. A missing
  local file raises from `File.read!/1`, like `ExGrok`.

  ## Options

  Same per-request options as `create_speech/3`, plus `:callback` —
  a `function/1` invoked per SSE event.

  ## Examples

      {:ok, result} =
        ExOpenAI.Audio.create_transcription(client, {:file, "meeting.wav"}, %{
          "model" => "gpt-transcribe"
        })

      text = ExOpenAI.Audio.extract_transcript(result)
  """
  @spec create_transcription(client(), audio_source(), map(), keyword()) :: response()
  def create_transcription(client, source, params \\ %{}, opts \\ []) do
    req_opts = request_opts(opts)

    case Keyword.get(opts, :callback) do
      callback when is_function(callback, 1) ->
        params = Map.put(params, "stream", true)

        Streaming.stream(
          client,
          req_opts ++
            [
              url: @transcriptions_path,
              form_multipart: multipart_source("file", source, params)
            ],
          callback
        )

      _ ->
        client
        |> Req.post(
          req_opts ++
            [url: @transcriptions_path, form_multipart: multipart_source("file", source, params)]
        )
        |> handle_audio_response()
    end
  end

  @doc """
  Creates a voice consent from an uploaded recording (`POST
  /audio/voice_consents`, multipart).

  `source` is the consent recording upload (see `create_transcription/4`
  for the accepted shapes); it is sent as the `recording` file part.
  `params` carries the remaining fields — the API requires `"name"` (the
  label for the recording) and `"language"` (the BCP 47 tag of the consent
  phrase, e.g. `"en-US"`).

  ## Options

  Same per-request options as `create_speech/3`.

  ## Examples

      {:ok, consent} =
        ExOpenAI.Audio.create_voice_consent(
          client,
          {:file, "consent.wav"},
          %{"name" => "OpenAI consent", "language" => "en-US"}
        )
  """
  @spec create_voice_consent(client(), audio_source(), map(), keyword()) :: response()
  def create_voice_consent(client, source, params \\ %{}, opts \\ []) do
    parts = field_parts(params) ++ [upload_part("recording", source)]

    Client.post_multipart(client, @voice_consents_path, parts, request_opts(opts))
  end

  @doc """
  Lists voice consents (`GET /audio/voice_consents`).

  ## Options

  Same per-request options as `create_speech/3`; list-valued `:params`
  (e.g. `after`, `limit`) expand into repeated query keys.
  """
  @spec list_voice_consents(client(), keyword()) :: response()
  def list_voice_consents(client, opts \\ []) do
    Client.get(client, @voice_consents_path, request_opts(opts))
  end

  @doc """
  Retrieves a voice consent (`GET /audio/voice_consents/{consent_id}`).

  ## Options

  Same per-request options as `create_speech/3`.
  """
  @spec get_voice_consent(client(), String.t(), keyword()) :: response()
  def get_voice_consent(client, consent_id, opts \\ []) when is_binary(consent_id) do
    Client.get(client, consent_path(consent_id), request_opts(opts))
  end

  @doc """
  Updates a voice consent's label (`POST /audio/voice_consents/{consent_id}`).

  The API's update body accepts only `"name"`; pass any other parameter
  through as-is.

  ## Options

  Same per-request options as `create_speech/3`.
  """
  @spec update_voice_consent(client(), String.t(), map(), keyword()) :: response()
  def update_voice_consent(client, consent_id, params, opts \\ [])
      when is_binary(consent_id) do
    Client.post(client, consent_path(consent_id), params, request_opts(opts))
  end

  @doc """
  Deletes a voice consent (`DELETE /audio/voice_consents/{consent_id}`).

  ## Options

  Same per-request options as `create_speech/3`.
  """
  @spec delete_voice_consent(client(), String.t(), keyword()) :: response()
  def delete_voice_consent(client, consent_id, opts \\ []) when is_binary(consent_id) do
    Client.delete(client, consent_path(consent_id), request_opts(opts))
  end

  @doc """
  Creates a custom voice (`POST /audio/voices`).

  Two creation methods, selected by how you call it:

    - **Prompt voices** — pass a plain JSON body as `params` (the
      `"prompt"` voice type: `"type"`, `"name"`, `"prompt"`, optionally
      `"script_hint"` and `"model"`).
    - **Consent voices** — pass the sample recording as `audio_sample:`
      (see `create_transcription/4` for source shapes). The request becomes
      multipart with an `"audio_sample"` file part plus the `params` fields
      (`"name"` and `"consent"` — the consent recording ID — are required).

  Returns `{:ok, voice}` describing the new voice, or `{:error,
  %ExOpenAI.Error{}}`.

  ## Options

  Same per-request options as `create_speech/3`, plus `:audio_sample` —
  the sample recording source for consent voices.

  ## Examples

      {:ok, voice} =
        ExOpenAI.Audio.create_voice(client, %{
          "type" => "prompt",
          "name" => "Warm narrator",
          "prompt" => "A warm, mid-Atlantic late-night radio voice"
        })
  """
  @spec create_voice(client(), map(), keyword()) :: response()
  def create_voice(client, params, opts \\ []) do
    req_opts = request_opts(opts)

    case Keyword.fetch(opts, :audio_sample) do
      {:ok, source} ->
        parts = field_parts(params) ++ [upload_part("audio_sample", source)]
        Client.post_multipart(client, @voices_path, parts, req_opts)

      :error ->
        Client.post(client, @voices_path, params, req_opts)
    end
  end

  @doc """
  Deletes a custom voice (`DELETE /audio/voices/{voice_id}`).

  ## Options

  Same per-request options as `create_speech/3`.
  """
  @spec delete_voice(client(), String.t(), keyword()) :: response()
  def delete_voice(client, voice_id, opts \\ []) when is_binary(voice_id) do
    Client.delete(client, voice_path(voice_id), request_opts(opts))
  end

  @doc """
  Writes raw audio bytes (e.g. from `create_speech/3`) to `path`.

  Returns `:ok` or `{:error, reason}` from `File.write/2`, like `ExGrok`.

  ## Examples

      :ok = ExOpenAI.Audio.save(mp3, "hello.mp3")
  """
  @spec save(binary(), Path.t()) :: :ok | {:error, term()}
  def save(audio, path) when is_binary(audio), do: File.write(path, audio)

  @doc """
  Extracts the transcript text from a `create_transcription/4` response,
  or `nil` when it carries none.

  ## Examples

      iex> ExOpenAI.Audio.extract_transcript(%{"text" => "hello"})
      "hello"

      iex> ExOpenAI.Audio.extract_transcript(%{})
      nil
  """
  @spec extract_transcript(map()) :: String.t() | nil
  def extract_transcript(%{"text" => text}) when is_binary(text), do: text
  def extract_transcript(_), do: nil

  # ---------------------------------------------------------------------------
  # Response handling. Binary audio (mp3/wav/...) and text formats come back
  # as raw bodies because Req only decodes JSON-family content types;
  # text/event-stream (streamed speech, streamed transcriptions) is parsed
  # into event maps (Req `into:` streaming inside Streaming.stream/3).

  @doc """
  Maps an audio API result to `{:ok, body}` on 2xx — raw bytes for audio and
  plain-text formats, parsed SSE event maps for `text/event-stream` — or
  `{:error, %ExOpenAI.Error{}}`, like `ExOpenAI.Client.handle_response/1`.
  """
  @spec handle_audio_response({:ok, Req.Response.t()} | {:error, term()}) :: response()
  def handle_audio_response({:ok, %Req.Response{status: status} = response})
      when status in 200..299 do
    if event_stream?(response) do
      {:ok, Streaming.parse_sse(response.body)}
    else
      {:ok, response.body}
    end
  end

  def handle_audio_response({:ok, %Req.Response{} = response}) do
    {:error, Error.from_response(response)}
  end

  def handle_audio_response({:error, reason}) do
    {:error, %Error{reason: :connection_error, message: transport_message(reason)}}
  end

  defp event_stream?(response) do
    response
    |> Req.Response.get_header("content-type")
    |> Enum.any?(fn value ->
      String.contains?(String.downcase(value), "text/event-stream")
    end)
  end

  defp transport_message(%{__exception__: true} = reason), do: Exception.message(reason)
  defp transport_message(reason), do: inspect(reason)

  # ---------------------------------------------------------------------------

  defp consent_path(consent_id), do: @voice_consents_path <> "/" <> consent_id

  defp voice_path(voice_id), do: @voices_path <> "/" <> voice_id

  # Params as multipart fields. Multipart carries strings, so values are
  # stringified here rather than at each call site (ExGrok does the same).
  # List values become repeated `key[]` parts — the OpenAI multipart-array
  # convention (`timestamp_granularities[]=word`, `include[]=logprobs`).
  defp field_parts(params) do
    Enum.flat_map(params, fn
      {_key, nil} ->
        []

      {key, values} when is_list(values) and not is_binary(values) ->
        Enum.map(values, &{to_string(key) <> "[]", to_string(&1)})

      {key, value} ->
        [Multipart.field(key, value)]
    end)
  end

  # Upload sources are the ones ExGrok uses: a path, `{:file, path}`,
  # `{filename, contents}`, `{:content, bytes, filename}`, or `{:url, url}`
  # (a plain field for remote-audio endpoints).
  defp upload_part(name, path) when is_binary(path), do: Multipart.file(name, path)

  defp upload_part(name, {:file, path}) when is_binary(path), do: Multipart.file(name, path)

  defp upload_part(name, {:content, bytes, filename}) when is_binary(bytes),
    do: Multipart.file(name, {filename, bytes})

  defp upload_part(name, {filename, contents}) when is_binary(filename) and is_binary(contents),
    do: Multipart.file(name, {filename, contents})

  defp upload_part(_name, {:url, url}) when is_binary(url), do: {"url", url}

  defp multipart_source(name, source, params),
    do: field_parts(params) ++ [upload_part(name, source)]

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

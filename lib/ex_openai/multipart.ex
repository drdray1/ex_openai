defmodule ExOpenAI.Multipart do
  @moduledoc """
  Helpers to build `form_multipart` parts for OpenAI upload endpoints
  (`POST /files`, `POST /audio/transcriptions`, `POST /images/edits`, ...).

  Parts are `{name, value}` tuples ready to pass to Req (`form_multipart:`),
  `ExOpenAI.Client.post_multipart/4`, or any `ExOpenAI` endpoint module.

  ## Examples

      parts = [
        ExOpenAI.Multipart.field("purpose", "vision"),
        ExOpenAI.Multipart.file("image", {"cat.png", png_bytes}),
        ExOpenAI.Multipart.file("image", "/tmp/dog.png")
      ]

      # Repeated fields (OpenAI's `image[]` array convention):
      parts =
        ["/tmp/cat.png", "/tmp/dog.png"]
        |> ExOpenAI.Multipart.repeated("image")

      ExOpenAI.Client.post_multipart(client, "/images/edits", parts)

  File parts carry a filename and a content type (guessed from the file
  extension with `MIME`, or given explicitly via `:content_type`).
  """

  @doc """
  Builds a plain form field part.

  Map/list values are JSON-encoded; everything else is stringified.

  ## Examples

      iex> ExOpenAI.Multipart.field("purpose", "vision")
      {"purpose", "vision"}

      iex> ExOpenAI.Multipart.field("prompt", %{"text" => "hi"})
      {"prompt", "{\\"text\\":\\"hi\\"}"}
  """
  @spec field(String.t() | atom(), term()) :: {String.t(), String.t()}
  def field(name, value) when is_map(value) or is_list(value),
    do: {to_string(name), Jason.encode!(value)}

  def field(name, value), do: {to_string(name), to_string(value)}

  @doc """
  Builds a file part from a file path.

  The filename is the file's basename and the content type is guessed from
  the extension.

  ## Examples

      path = Path.join(System.tmp_dir!(), "note.txt")
      File.write!(path, "hello")

      {_name, {bytes, opts}} = ExOpenAI.Multipart.file("file", path)
      bytes
      # => "hello"

      opts[:content_type]
      # => "text/plain"
  """
  @spec file(String.t(), Path.t()) :: {String.t(), {binary(), keyword()}}
  def file(name, path) when is_binary(path) do
    file(name, {Path.basename(path), File.read!(path)}, content_type: content_type(path))
  end

  @doc """
  Builds a file part from a `{filename, contents}` tuple.

  ## Options

    - `:content_type` - MIME type of the contents; guessed from the filename
      extension when omitted.

  ## Examples

      ExOpenAI.Multipart.file("file", {"note.txt", "hello"}, content_type: "text/plain")
      # => {"file", {"hello", [filename: "note.txt", content_type: "text/plain"]}}
  """
  @spec file(String.t(), {String.t(), binary()}, keyword()) :: {String.t(), {binary(), keyword()}}
  def file(name, {filename, contents}, opts \\ [])
      when is_binary(filename) and is_binary(contents) do
    content_type = Keyword.get(opts, :content_type) || content_type(filename)
    {to_string(name), {contents, filename: filename, content_type: content_type}}
  end

  @doc """
  Builds repeated form parts for array fields such as `image[]`.

  Each element of `sources` is a file path or a `{filename, contents}`
  tuple. The parts are named `name` plus `"[]"` (unless `name` already
  ends in `[]`), matching OpenAI's repeated-field convention.

  ## Examples

      parts =
        ExOpenAI.Multipart.repeated("image", [{"a.png", <<1>>}, {"b.png", <<2>>}])

      length(parts)
      # => 2

      {key, _part} = hd(parts)
      key
      # => "image[]"
  """
  @spec repeated(String.t(), [Path.t() | {String.t(), binary()}]) :: [
          {String.t(), {binary(), keyword()}}
        ]
  def repeated(name, sources) when is_binary(name) do
    key = if String.ends_with?(name, "[]"), do: name, else: name <> "[]"
    Enum.map(sources, &file(key, &1))
  end

  # ---------------------------------------------------------------------------

  defp content_type(path), do: MIME.from_path(path)
end

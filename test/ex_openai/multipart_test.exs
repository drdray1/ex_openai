defmodule ExOpenAI.MultipartTest do
  use ExUnit.Case, async: true

  alias ExOpenAI.{Client, Fixtures, Multipart}

  @stub_name :multipart_test_stub

  describe "field/2" do
    test "stringifies plain values" do
      assert Multipart.field("purpose", "vision") == {"purpose", "vision"}
      assert Multipart.field(:purpose, 42) == {"purpose", "42"}
    end

    test "JSON-encodes maps and lists" do
      assert Multipart.field("prompt", %{"text" => "hi"}) == {"prompt", ~s({"text":"hi"})}
      assert Multipart.field("tags", ["a", "b"]) == {"tags", ~s(["a","b"])}
    end
  end

  describe "file/3" do
    test "uses the given content type" do
      part = Multipart.file("file", {"note.txt", "hello"}, content_type: "text/plain")

      assert part ==
               {"file", {"hello", filename: "note.txt", content_type: "text/plain"}}
    end

    test "guesses the content type from the filename extension" do
      {"file", {<<1>>, opts}} = Multipart.file("file", {"cat.png", <<1>>})
      assert opts[:filename] == "cat.png"
      assert opts[:content_type] == "image/png"
    end

    test "falls back to application/octet-stream for unknown extensions" do
      {"file", {_bytes, opts}} = Multipart.file("file", {"mystery.qqq", <<1>>})
      assert opts[:content_type] == "application/octet-stream"
    end
  end

  describe "file/2 (from a path)" do
    setup do
      dir = Path.join(System.tmp_dir!(), "ex_openai_multipart_test")
      File.mkdir_p!(dir)
      path = Path.join(dir, "cat.png")
      File.write!(path, <<137, 80, 78, 71>>)
      on_exit(fn -> File.rm_rf!(dir) end)
      %{path: path}
    end

    test "reads the file, names the part after the basename, sets the content type", %{
      path: path
    } do
      part = Multipart.file("image", path)

      assert {"image", {<<137, 80, 78, 71>>, opts}} = part
      assert opts[:filename] == "cat.png"
      assert opts[:content_type] == "image/png"
    end
  end

  describe "repeated/2" do
    test "names every part name[] and keeps each file's contents" do
      parts = Multipart.repeated("image", [{"a.png", <<1>>}, {"b.png", <<2>>}])

      assert [
               {"image[]", {<<1>>, a_opts}},
               {"image[]", {<<2>>, b_opts}}
             ] = parts

      assert a_opts[:filename] == "a.png"
      assert b_opts[:filename] == "b.png"
      assert a_opts[:content_type] == "image/png"
    end

    test "does not double-append [] when the name already ends in it" do
      parts = Multipart.repeated("image[]", [{"a.png", <<1>>}])
      assert [{"image[]", _part}] = parts
    end
  end

  describe "end-to-end with Client.post_multipart/4" do
    test "sends multipart/form-data with filename and content type" do
      client = Fixtures.test_client(@stub_name)

      Req.Test.stub(@stub_name, fn conn ->
        send(self(), {:stubbed_request, conn})

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.send_resp(200, Jason.encode!(%{"id" => "file-abc123"}))
      end)

      parts = [
        Multipart.field("purpose", "vision"),
        Multipart.file("image", {"cat.png", <<137, 80, 78, 71>>})
      ]

      assert {:ok, %{"id" => "file-abc123"}} =
               Client.post_multipart(client, "/images/edits", parts)

      assert_received {:stubbed_request, conn}
      assert conn.method == "POST"
      assert conn.request_path == "/v1/images/edits"
      assert {"authorization", "Bearer sk-test-123"} in conn.req_headers

      content_type =
        Enum.find_value(conn.req_headers, fn {k, v} -> if k == "content-type", do: v end)

      assert content_type =~ "multipart/form-data"

      {:ok, body, _conn} = Plug.Conn.read_body(conn)
      assert body =~ ~s(name="purpose")
      assert body =~ "vision"
      assert body =~ ~s(name="image")
      assert body =~ ~s(filename="cat.png")
      assert body =~ "image/png"
    end
  end
end

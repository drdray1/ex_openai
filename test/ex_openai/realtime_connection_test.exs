defmodule ExOpenAI.Realtime.ConnectionTest do
  @moduledoc """
  Unit tests for `ExOpenAI.Realtime.Connection`.

  The module is a `Mint.WebSocket` GenServer and cannot complete a real
  handshake without a live server, so — like `ex_grok`'s realtime
  connection suite — this exercises the failure path of `connect/1` only.
  The event codec it drives (`ExOpenAI.Realtime`) is unit-tested in
  `test/ex_openai/realtime_test.exs`, and the module is excluded from
  test coverage in `mix.exs`.
  """
  use ExUnit.Case, async: true

  alias ExOpenAI.Realtime.Connection

  # Finds a port nothing is listening on: opens a TCP listener, reads its
  # port, then closes it — so connecting to it is refused.
  defp closed_port do
    {:ok, socket} = :gen_tcp.listen(0, [])
    {:ok, port} = :inet.port(socket)
    :ok = :gen_tcp.close(socket)
    port
  end

  describe "connect/1" do
    test "fails with {:connect_failed, _} when the endpoint refuses connections" do
      port = closed_port()

      assert {:error, {:connect_failed, %Mint.TransportError{reason: :econnrefused}}} =
               Connection.connect(
                 api_key: "sk-test",
                 on_event: fn _event -> :ok end,
                 host: "127.0.0.1",
                 port: port
               )
    end

    test "surfaces the transport-level reason from a failed connect" do
      port = closed_port()

      # The reason from a failed connect surfaces verbatim to the caller.
      assert {:error, {:connect_failed, reason}} =
               Connection.connect(
                 api_key: "sk-test",
                 on_event: fn _event -> :ok end,
                 host: "localhost",
                 port: port
               )

      assert reason.__struct__ == Mint.TransportError
    end
  end
end

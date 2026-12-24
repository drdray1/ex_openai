defmodule ExOpenAITest do
  @moduledoc "Smoke test for the top-level ExOpenAI facade."
  use ExUnit.Case, async: true

  doctest ExOpenAI

  test "version/0 returns the project version" do
    assert ExOpenAI.version() == Mix.Project.config()[:version]
  end

  test "the OTP application starts its supervisor" do
    assert is_pid(Process.whereis(ExOpenAI.Supervisor))
  end
end

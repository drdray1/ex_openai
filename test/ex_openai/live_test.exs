defmodule ExOpenAI.LiveTest do
  @moduledoc """
  Live smoke tests against the real OpenAI API.

  Excluded by default (`ExUnit.start(exclude: [:live])` in test_helper); run
  with `OPENAI_API_KEY=sk-... mix test --only live`. Nothing else in the
  suite hits the network.
  """
  use ExUnit.Case, async: false

  @moduletag :live

  setup do
    api_key = System.get_env("OPENAI_API_KEY")

    if is_nil(api_key) do
      raise "OPENAI_API_KEY is not set; live tests need a real key"
    end

    %{client: ExOpenAI.new(api_key, retry: false), api_key: api_key}
  end

  test "lists models", %{client: client} do
    assert {:ok, %{"object" => "list", "data" => models}} = ExOpenAI.get(client, "/models")
    assert is_list(models)
    assert Enum.any?(models, & &1["id"])
  end

  test "creates a chat completion with store: false (HIPAA/ZDR path)", %{client: client} do
    params = %{
      "model" => "gpt-4o-mini",
      "messages" => [%{"role" => "user", "content" => "Reply with the single word: ok"}],
      "store" => false,
      "max_completion_tokens" => 10
    }

    assert {:ok, completion} = ExOpenAI.post(client, "/chat/completions", params)
    assert completion["id"]
    assert [%{"message" => %{"role" => "assistant"}}] = completion["choices"]
  end
end

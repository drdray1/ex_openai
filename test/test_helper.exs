# Live tests hit the real OpenAI API and need OPENAI_API_KEY. Excluded by default;
# run them with `mix test --only live`. Every other test must use Req.Test stubs
# and never touch the network.
ExUnit.start(exclude: [:live])

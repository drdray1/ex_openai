defmodule ExOpenAI.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://github.com/drdray1/ex_openai"

  def project do
    [
      app: :ex_openai,
      version: @version,
      elixir: "~> 1.15",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      elixirc_paths: elixirc_paths(Mix.env()),
      test_coverage: [
        # ExOpenAI.Realtime.Connection will be a live Mint.WebSocket GenServer that
        # cannot run without a socket server; its pure codec (ExOpenAI.Realtime)
        # is unit-tested instead.
        ignore_modules: [
          ExOpenAI.Fixtures,
          ExOpenAI.Application,
          ExOpenAI.Realtime.Connection
        ],
        summary: [threshold: 88]
      ],

      # Hex
      description: "Elixir client for the OpenAI API",
      package: package(),

      # Docs
      name: "ExOpenAI",
      source_url: @source_url,
      docs: docs()
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {ExOpenAI.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      {:req, "~> 0.5"},
      {:jason, "~> 1.4"},
      {:plug, "~> 1.14"},
      {:mint_web_socket, "~> 1.0"},
      {:ex_doc, "~> 0.34", only: :dev, runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false}
    ]
  end

  defp package do
    [
      licenses: ["MIT"],
      links: %{"GitHub" => @source_url},
      files: ~w(lib .formatter.exs mix.exs README.md CHANGELOG.md LICENSE)
    ]
  end

  defp docs do
    [
      main: "ExOpenAI",
      extras: ["README.md", "CHANGELOG.md", "LICENSE", "docs/openapi-surface.md"],
      groups_for_modules: [
        "REST API": [
          ExOpenAI.Responses,
          ExOpenAI.Chat,
          ExOpenAI.Conversations,
          ExOpenAI.Models,
          ExOpenAI.Embeddings,
          ExOpenAI.Moderations,
          ExOpenAI.Audio,
          ExOpenAI.Files,
          ExOpenAI.Uploads,
          ExOpenAI.VectorStores,
          ExOpenAI.Images,
          ExOpenAI.Batches
        ],
        Authentication: [
          ExOpenAI.Auth
        ],
        Streaming: [
          ExOpenAI.Streaming
        ],
        Realtime: [
          ExOpenAI.Realtime,
          ExOpenAI.Realtime.Connection,
          ExOpenAI.Live
        ],
        Webhooks: [
          ExOpenAI.Webhooks
        ],
        "Agents & Tools": [
          ExOpenAI.Agents,
          ExOpenAI.Agents.Automations,
          ExOpenAI.Agents.Environments,
          ExOpenAI.Agents.HistoryStores,
          ExOpenAI.Agents.MemoryStores,
          ExOpenAI.Agents.Sessions,
          ExOpenAI.Containers,
          ExOpenAI.Skills,
          ExOpenAI.ChatKit,
          ExOpenAI.Vaults
        ],
        "Admin & Safety": [
          ExOpenAI.Admin,
          ExOpenAI.Admin.ApiKeys,
          ExOpenAI.Admin.AuditLogs,
          ExOpenAI.Admin.Certificates,
          ExOpenAI.Admin.DataRetention,
          ExOpenAI.Admin.ExternalKeys,
          ExOpenAI.Admin.ExternalStorage,
          ExOpenAI.Admin.Groups,
          ExOpenAI.Admin.HealthAlerts,
          ExOpenAI.Admin.Invites,
          ExOpenAI.Admin.Permissions,
          ExOpenAI.Admin.Projects,
          ExOpenAI.Admin.Roles,
          ExOpenAI.Admin.ServiceAccounts,
          ExOpenAI.Admin.Settings,
          ExOpenAI.Admin.SpendAlerts,
          ExOpenAI.Admin.SpendLimits,
          ExOpenAI.Admin.TextWatermarking,
          ExOpenAI.Admin.Usage,
          ExOpenAI.Admin.Users,
          ExOpenAI.Admin.WebhookEndpoints,
          ExOpenAI.Admin.WorkloadIdentity,
          ExOpenAI.Safety
        ],
        Client: [
          ExOpenAI.Client,
          ExOpenAI.Multipart,
          ExOpenAI.Error
        ]
      ]
    ]
  end
end

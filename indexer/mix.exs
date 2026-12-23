defmodule ChainpulseIndexer.MixProject do
  use Mix.Project

  def project do
    [
      app: :chainpulse_indexer,
      version: "0.1.0",
      elixir: "~> 1.20",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases()
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {ChainpulseIndexer.Application, []}
    ]
  end

  defp aliases do
    [
      "ecto.setup": ["ecto.create", "ecto.migrate"],
      test: ["ecto.create --quiet", "ecto.migrate --quiet", "test"]
    ]
  end

  defp deps do
    [
      {:ethereumex, "~> 0.10"},
      {:ex_abi, "~> 0.8"},
      {:ecto_sql, "~> 3.11"},
      {:postgrex, "~> 0.19"},
      {:jason, "~> 1.4"},
      {:websockex, "~> 0.4"},
      {:broadway, "~> 1.2"},
      {:mox, "~> 1.2", only: :test},
      {:dotenv, "~> 3.1", only: [:dev, :test], runtime: false}
    ]
  end
end

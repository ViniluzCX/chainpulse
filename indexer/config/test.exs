import Config

config :chainpulse_indexer, ChainpulseIndexer.Repo,
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: 10

config :logger, level: :warning

import Config

config :chainpulse_indexer, ChainpulseIndexer.Repo,
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: 10

config :chainpulse_indexer,
  start_indexer: false,
  rpc: ChainPulse.Indexer.RPCMock,
  pulse_token_address: "0x0000000000000000000000000000000000000000"

config :logger, level: :warning

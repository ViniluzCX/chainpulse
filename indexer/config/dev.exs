import Config

config :chainpulse_indexer, ChainpulseIndexer.Repo,
  pool_size: 10,
  stacktrace: true,
  show_sensitive_data_on_connection_error: true

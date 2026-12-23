import Config

config :chainpulse_indexer, ChainpulseIndexer.Repo,
  pool_size: 10,
  stacktrace: true,
  show_sensitive_data_on_connection_error: true

# Defaults, overridden by CONTRACT_ADDRESS and PULSE_TOKEN_START_BLOCK
# (see config/runtime.exs).
config :chainpulse_indexer, :pulse_token_address, "0x0000000000000000000000000000000000000000"

# Block of the contract deployment. Balances are only right when indexing starts
# there; with nil, it starts at the current block.
config :chainpulse_indexer, :pulse_token_start_block, nil

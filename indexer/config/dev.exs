import Config

config :chainpulse_indexer, ChainpulseIndexer.Repo,
  pool_size: 10,
  stacktrace: true,
  show_sensitive_data_on_connection_error: true

# Replace with the deployed PulseToken address.
config :chainpulse_indexer, :pulse_token_address, "0x0000000000000000000000000000000000000000"

# Block of the contract deployment. Balances are only right when indexing starts
# there; with nil, it starts at the current block.
config :chainpulse_indexer, :pulse_token_start_block, nil

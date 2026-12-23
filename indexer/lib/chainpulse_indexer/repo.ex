defmodule ChainpulseIndexer.Repo do
  use Ecto.Repo,
    otp_app: :chainpulse_indexer,
    adapter: Ecto.Adapters.Postgres
end

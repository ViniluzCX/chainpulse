import Config

config :chainpulse_indexer, ecto_repos: [ChainpulseIndexer.Repo]

import_config "#{config_env()}.exs"

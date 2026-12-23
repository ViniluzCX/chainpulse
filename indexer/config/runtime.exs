import Config

# Load the project's .env without overriding variables that are already set.
if config_env() in [:dev, :test] and File.exists?(".env") do
  Dotenv.load(".env").values
  |> Enum.reject(fn {name, _value} -> System.get_env(name) end)
  |> System.put_env()
end

# Tests use their own database so they never touch development data.
database_url =
  if config_env() == :test do
    System.get_env("TEST_DATABASE_URL", "ecto://postgres:postgres@localhost/chainpulse_test")
  else
    System.fetch_env!("DATABASE_URL")
  end

config :chainpulse_indexer, ChainpulseIndexer.Repo, url: database_url

config :chainpulse_indexer, ethereum_ws_url: System.get_env("ETHEREUM_WS_URL")

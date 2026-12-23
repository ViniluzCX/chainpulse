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

# An empty variable counts as unset.
env = fn name ->
  case System.get_env(name) do
    "" -> nil
    value -> value
  end
end

config :chainpulse_indexer, ethereum_ws_url: env.("RPC_URL") || env.("ETHEREUM_WS_URL")

# Tests keep the values from config/test.exs.
if config_env() != :test do
  # Docker Compose shares the address of the local deployment through a file.
  address =
    env.("CONTRACT_ADDRESS") ||
      with path when is_binary(path) <- env.("CONTRACT_ADDRESS_FILE"),
           do: path |> File.read!() |> String.trim()

  if address do
    unless address =~ ~r/\A0x[0-9a-fA-F]{40}\z/ do
      raise "invalid contract address: #{inspect(address)}"
    end

    config :chainpulse_indexer, :pulse_token_address, address
  end

  if start_block = env.("PULSE_TOKEN_START_BLOCK") do
    config :chainpulse_indexer, :pulse_token_start_block, String.to_integer(start_block)
  end
end

defmodule ChainPulse.Indexer.RPC.Ethereumex do
  @moduledoc """
  `ChainPulse.Indexer.RPC` over the Ethereumex WebSocket client.
  """

  @behaviour ChainPulse.Indexer.RPC

  alias Ethereumex.{WebsocketClient, WebsocketServer}

  @impl true
  def connect(url) do
    # Ethereumex logs the full URL at info level, and it usually holds an API key.
    Logger.put_module_level(WebsocketServer, :warning)
    # Ethereumex reads this setting even when the URL is passed as an option.
    Application.put_env(:ethereumex, :websocket_url, url)
    WebsocketServer.start_link(url: url)
  end

  @impl true
  def disconnect(connection) do
    # The process may be asleep in its own retry loop, so it is killed. Waiting
    # for it to exit frees its registered name before the next connection.
    reference = Process.monitor(connection)
    Process.unlink(connection)
    Process.exit(connection, :kill)

    receive do
      {:DOWN, ^reference, :process, _pid, _reason} -> :ok
    end
  end

  @impl true
  def subscribe_new_heads, do: WebsocketClient.subscribe(:newHeads)

  @impl true
  def get_block(number) do
    WebsocketClient.eth_get_block_by_number("0x" <> Integer.to_string(number, 16), false)
  end

  @impl true
  def get_logs(filter), do: WebsocketClient.eth_get_logs(filter)
end

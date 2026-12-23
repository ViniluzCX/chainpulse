defmodule ChainPulse.Indexer.ChainState do
  @moduledoc """
  In-memory view of the indexer: last indexed block and connection status.

  The last block is loaded from the database on start.
  """

  use GenServer

  alias ChainPulse.Indexer.Store

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "The highest indexed block, or `nil` when nothing was indexed."
  @spec last_block() :: non_neg_integer() | nil
  def last_block, do: GenServer.call(__MODULE__, :last_block)

  @doc "Records an indexed block. Lower numbers than the current one are ignored."
  @spec set_last_block(non_neg_integer()) :: :ok
  def set_last_block(number), do: GenServer.cast(__MODULE__, {:set_last_block, number})

  @spec connected?() :: boolean()
  def connected?, do: GenServer.call(__MODULE__, :connected?)

  @spec set_connected(boolean()) :: :ok
  def set_connected(connected?), do: GenServer.cast(__MODULE__, {:set_connected, connected?})

  @impl true
  def init(_opts) do
    start_block = Application.get_env(:chainpulse_indexer, :pulse_token_start_block)
    {:ok, %{last_block: Store.last_contiguous_block(start_block), connected?: false}}
  end

  @impl true
  def handle_call(:last_block, _from, state), do: {:reply, state.last_block, state}
  def handle_call(:connected?, _from, state), do: {:reply, state.connected?, state}

  @impl true
  def handle_cast({:set_last_block, number}, state) do
    {:noreply, %{state | last_block: max(number, state.last_block || number)}}
  end

  def handle_cast({:set_connected, connected?}, state) do
    {:noreply, %{state | connected?: connected?}}
  end
end

defmodule ChainPulse.Indexer.BlockWatcher do
  @moduledoc """
  Keeps the `newHeads` subscription open and publishes blocks to index.

  * Reconnects with exponential backoff: 1s, 2s, 4s, up to 30s.
  * Reconnects when no header arrives for a while, which catches connections
    that died silently.
  * Publishes every block since the last one, so gaps are filled.
  * When the pipeline restarts, its queue is lost, so publishing resumes from
    the last block saved without gaps.
  """

  use GenServer

  require Logger

  alias ChainPulse.Indexer.{ChainState, EventProcessor, RPC, Store}

  @max_backoff 30_000

  @typedoc """
  Options: `:url` (required), `:producer` (function returning the pid to publish
  to), `:base_backoff` and `:head_timeout`, both in milliseconds.
  """
  @type option ::
          {:url, String.t()}
          | {:producer, (-> pid() | nil)}
          | {:base_backoff, pos_integer()}
          | {:head_timeout, pos_integer()}

  @spec start_link([option()]) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Delay before the reconnection that follows `attempts` failed ones."
  @spec backoff(non_neg_integer(), pos_integer()) :: pos_integer()
  def backoff(attempts, base \\ 1_000) do
    min(base * Integer.pow(2, min(attempts, 16)), @max_backoff)
  end

  @impl true
  def init(opts) do
    Process.flag(:trap_exit, true)

    state = %{
      url: Keyword.fetch!(opts, :url),
      producer_fun: Keyword.get(opts, :producer, &EventProcessor.producer/0),
      base_backoff: Keyword.get(opts, :base_backoff, 1_000),
      head_timeout: Keyword.get(opts, :head_timeout, 60_000),
      connection: nil,
      attempts: 0,
      watchdog: nil,
      # Last published block, and the producer it was published to.
      last_block: nil,
      producer: nil
    }

    {:ok, state, {:continue, :connect}}
  end

  # Keeps the URL, and the API key in it, out of crash reports.
  @impl true
  def format_status(status) do
    Map.update(status, :state, nil, &%{&1 | url: "[redacted]"})
  end

  @impl true
  def handle_continue(:connect, state), do: {:noreply, connect(state)}

  @impl true
  def handle_info(:connect, state), do: {:noreply, connect(state)}

  def handle_info(
        %{"method" => "eth_subscription", "params" => %{"result" => %{"number" => "0x" <> hex}}},
        state
      ) do
    state = publish(state, String.to_integer(hex, 16))
    {:noreply, restart_watchdog(state)}
  end

  # Ethereumex reconnected on its own, which drops the subscriptions.
  def handle_info(:reconnected, state) do
    case RPC.impl().subscribe_new_heads() do
      {:ok, _subscription} -> {:noreply, restart_watchdog(state)}
      {:error, reason} -> {:noreply, reconnect(state, reason)}
    end
  end

  def handle_info(:head_timeout, state), do: {:noreply, reconnect(state, :no_new_blocks)}

  def handle_info({:EXIT, pid, reason}, %{connection: pid} = state) do
    {:noreply, reconnect(%{state | connection: nil}, reason)}
  end

  # Exit of a connection already replaced, or notification of an unknown shape.
  def handle_info(_message, state), do: {:noreply, state}

  defp connect(state) do
    case RPC.impl().connect(state.url) do
      {:ok, connection} -> subscribe(%{state | connection: connection})
      {:error, reason} -> reconnect(state, reason)
    end
  end

  defp subscribe(state) do
    case RPC.impl().subscribe_new_heads() do
      {:ok, _subscription} ->
        ChainState.set_connected(true)
        restart_watchdog(%{state | attempts: 0})

      {:error, reason} ->
        reconnect(state, reason)
    end
  end

  defp reconnect(state, reason) do
    ChainState.set_connected(false)
    cancel_watchdog(state)
    if state.connection, do: RPC.impl().disconnect(state.connection)

    delay = backoff(state.attempts, state.base_backoff)
    Logger.warning("Node connection lost (#{describe(reason)}), retrying in #{delay}ms")
    Process.send_after(self(), :connect, delay)

    %{state | connection: nil, watchdog: nil, attempts: state.attempts + 1}
  end

  # Error structs may hold the URL, and with it the API key: log only their name.
  defp describe(%module{}), do: inspect(module)
  defp describe(reason) when is_atom(reason), do: inspect(reason)
  defp describe(_reason), do: "unexpected error"

  defp restart_watchdog(state) do
    cancel_watchdog(state)
    %{state | watchdog: Process.send_after(self(), :head_timeout, state.head_timeout)}
  end

  defp cancel_watchdog(%{watchdog: nil}), do: :ok
  defp cancel_watchdog(%{watchdog: timer}), do: Process.cancel_timer(timer)

  defp publish(state, head) do
    case state.producer_fun.() do
      nil ->
        state

      producer ->
        last_block = if producer == state.producer, do: state.last_block, else: saved_block()
        send(producer, {:publish, blocks_to_index(last_block, head)})
        %{state | producer: producer, last_block: head}
    end
  end

  defp saved_block do
    :chainpulse_indexer
    |> Application.get_env(:pulse_token_start_block)
    |> Store.last_contiguous_block()
  end

  # A head at or below the last one replaces a block (reorg): index it again.
  defp blocks_to_index(last_block, head) when is_integer(last_block) and head > last_block do
    (last_block + 1)..head
  end

  defp blocks_to_index(_last_block, head), do: head..head
end

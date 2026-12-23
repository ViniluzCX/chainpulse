defmodule ChainPulse.Indexer.EventProcessor do
  @moduledoc """
  Broadway pipeline that indexes one block per message.

  It fetches the block and its PulseToken `Transfer` logs and saves them.
  Blocks are processed one at a time, in the order they were published.
  """

  use Broadway

  require Logger

  alias Broadway.Message
  alias ChainPulse.Indexer.{BlockProducer, ChainState, RPC, Store, TransferLog}

  @doc "Starts the pipeline. Accepts `:retry_delay` in milliseconds."
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    retry_delay = Keyword.get(opts, :retry_delay, 5_000)

    Broadway.start_link(__MODULE__,
      name: __MODULE__,
      producer: [module: {BlockProducer, retry_delay: retry_delay}, concurrency: 1],
      processors: [default: [concurrency: 1, max_demand: 1]]
    )
  end

  @doc "The process that receives `{:publish, block_numbers}`, or `nil` if not running."
  @spec producer() :: pid() | nil
  def producer do
    if Process.whereis(__MODULE__) do
      __MODULE__ |> Broadway.producer_names() |> hd() |> Process.whereis()
    end
  end

  @impl Broadway
  def handle_message(_processor, %Message{data: number} = message, _context) do
    case index_block(number) do
      :ok -> message
      {:error, reason} -> Message.failed(message, reason)
    end
  end

  @impl Broadway
  def handle_failed(messages, _context) do
    Enum.each(messages, fn message ->
      Logger.warning("Block #{message.data} failed, will retry: #{inspect(message.status)}")
    end)

    messages
  end

  defp index_block(number) do
    with {:ok, %{"hash" => hash, "timestamp" => timestamp}} <- RPC.impl().get_block(number),
         {:ok, logs} <- RPC.impl().get_logs(log_filter(hash)),
         {:ok, transfers} <- decode_all(logs),
         block = %{number: number, hash: hash, timestamp: to_datetime(timestamp)},
         {:ok, _} <- Store.save_block(block, transfers) do
      ChainState.set_last_block(number)
    else
      {:ok, nil} -> {:error, :block_not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  # Filtering by hash keeps the logs consistent with the block just read.
  defp log_filter(block_hash) do
    %{
      blockHash: block_hash,
      address: Application.fetch_env!(:chainpulse_indexer, :pulse_token_address),
      topics: [TransferLog.topic()]
    }
  end

  # A log that cannot be decoded fails the block instead of being dropped.
  defp decode_all(logs) do
    results = Enum.map(logs, &TransferLog.decode/1)

    case Enum.find(results, &match?({:error, _}, &1)) do
      nil -> {:ok, Enum.map(results, fn {:ok, transfer} -> transfer end)}
      error -> error
    end
  end

  defp to_datetime("0x" <> seconds) do
    DateTime.from_unix!(String.to_integer(seconds, 16) * 1_000_000, :microsecond)
  end
end

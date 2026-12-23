defmodule ChainPulse.Indexer.BlockProducer do
  @moduledoc """
  Broadway producer holding the queue of block numbers to index.

  It is also the acknowledger: a failed block goes back to the queue after a
  delay, so it is not lost.
  """

  use GenStage

  @behaviour Broadway.Acknowledger

  @impl GenStage
  def init(opts) do
    {:producer,
     %{queue: :queue.new(), demand: 0, retry_delay: Keyword.fetch!(opts, :retry_delay)}}
  end

  @impl GenStage
  def handle_demand(demand, state), do: dispatch(%{state | demand: state.demand + demand})

  @impl GenStage
  def handle_info({:publish, numbers}, state) do
    dispatch(%{state | queue: Enum.reduce(numbers, state.queue, &:queue.in/2)})
  end

  def handle_info({:retry_later, numbers}, state) do
    Process.send_after(self(), {:publish, numbers}, state.retry_delay)
    {:noreply, [], state}
  end

  @impl Broadway.Acknowledger
  def ack(_producer, _successful, []), do: :ok

  def ack(producer, _successful, failed) do
    send(producer, {:retry_later, Enum.map(failed, & &1.data)})
    :ok
  end

  defp dispatch(state) do
    count = min(state.demand, :queue.len(state.queue))
    {taken, queue} = :queue.split(count, state.queue)

    messages =
      Enum.map(:queue.to_list(taken), fn number ->
        %Broadway.Message{data: number, acknowledger: {__MODULE__, self(), nil}}
      end)

    {:noreply, messages, %{state | queue: queue, demand: state.demand - count}}
  end
end

defmodule ChainPulse.Indexer.Supervisor do
  @moduledoc """
  Supervises `ChainState`, `BlockWatcher` and `EventProcessor`, in this order.

  With `:rest_for_one`, a `BlockWatcher` crash also restarts the pipeline.
  """

  use Supervisor

  alias ChainPulse.Indexer.{BlockWatcher, ChainState, EventProcessor}

  @doc "Starts the indexer. Requires `:url`, the node WebSocket endpoint."
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(opts) do
    children = [ChainState, {BlockWatcher, url: Keyword.fetch!(opts, :url)}, EventProcessor]
    Supervisor.init(children, strategy: :rest_for_one)
  end
end

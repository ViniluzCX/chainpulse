defmodule ChainpulseIndexer.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [ChainpulseIndexer.Repo]

    opts = [strategy: :rest_for_one, name: ChainpulseIndexer.Supervisor]
    Supervisor.start_link(children, opts)
  end
end

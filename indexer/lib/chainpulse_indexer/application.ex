defmodule ChainpulseIndexer.Application do
  @moduledoc false

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    children = [ChainpulseIndexer.Repo | indexer_children()]

    opts = [strategy: :rest_for_one, name: ChainpulseIndexer.Supervisor]
    Supervisor.start_link(children, opts)
  end

  defp indexer_children do
    url = Application.get_env(:chainpulse_indexer, :ethereum_ws_url)

    cond do
      not Application.get_env(:chainpulse_indexer, :start_indexer, true) ->
        []

      url in [nil, ""] ->
        Logger.warning("ETHEREUM_WS_URL is not set, the indexer was not started")
        []

      true ->
        [{ChainPulse.Indexer.Supervisor, url: url}]
    end
  end
end

ExUnit.start()
Ecto.Adapters.SQL.Sandbox.mode(ChainpulseIndexer.Repo, :manual)
Mox.defmock(ChainPulse.Indexer.RPCMock, for: ChainPulse.Indexer.RPC)

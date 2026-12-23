defmodule ChainPulse.Indexer.RPC do
  @moduledoc """
  Boundary with the Ethereum node. Tests replace it with a Mox mock.
  """

  @doc "Opens the connection. The connection process is linked to the caller."
  @callback connect(url :: String.t()) :: {:ok, pid()} | {:error, term()}

  @callback disconnect(connection :: pid()) :: :ok

  @doc "Subscribes the calling process to new block headers."
  @callback subscribe_new_heads() :: {:ok, String.t()} | {:error, term()}

  @callback get_block(number :: non_neg_integer()) :: {:ok, map() | nil} | {:error, term()}

  @callback get_logs(filter :: map()) :: {:ok, [map()]} | {:error, term()}

  @doc "The configured implementation."
  @spec impl() :: module()
  def impl do
    Application.get_env(:chainpulse_indexer, :rpc, ChainPulse.Indexer.RPC.Ethereumex)
  end
end

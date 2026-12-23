defmodule ChainPulse.Indexer.TransferLog do
  @moduledoc """
  Decodes ERC-20 `Transfer(address,address,uint256)` logs.

  `from` and `to` are indexed, so they arrive as topics; `value` is the data.
  """

  # keccak256("Transfer(address,address,uint256)")
  @topic "0xddf252ad1be2c89b69c2b068fc378daa952ba7f163c4a11628f55a4df523b3ef"

  @type t :: %{
          tx_hash: String.t(),
          log_index: non_neg_integer(),
          from_address: String.t(),
          to_address: String.t(),
          value: non_neg_integer()
        }

  @doc "The event signature topic used to filter logs."
  @spec topic() :: String.t()
  def topic, do: @topic

  @doc "Decodes one log as returned by `eth_getLogs`."
  @spec decode(map()) :: {:ok, t()} | {:error, :not_a_transfer}
  def decode(%{
        "topics" => [@topic, "0x" <> from, "0x" <> to],
        "data" => "0x" <> value,
        "transactionHash" => tx_hash,
        "logIndex" => "0x" <> log_index
      })
      when byte_size(value) == 64 do
    {:ok,
     %{
       tx_hash: tx_hash,
       log_index: String.to_integer(log_index, 16),
       from_address: address(from),
       to_address: address(to),
       value: String.to_integer(value, 16)
     }}
  end

  def decode(_log), do: {:error, :not_a_transfer}

  # An address topic is left padded to 32 bytes.
  defp address(<<_padding::binary-size(24), address::binary-size(40)>>) do
    "0x" <> String.downcase(address)
  end
end

defmodule ChainpulseIndexer.SchemasTest do
  use ExUnit.Case, async: true

  alias ChainpulseIndexer.{Balance, Block, Repo, Transfer}
  alias Ecto.Adapters.SQL.Sandbox

  # Largest value an ERC-20 Transfer can carry. ABI decoding yields integers.
  @max_uint256 Decimal.new(Integer.pow(2, 256) - 1)

  @address "0x" <> String.duplicate("a", 40)

  setup do
    :ok = Sandbox.checkout(Repo)
  end

  defp insert_block do
    %Block{}
    |> Block.changeset(%{
      number: 1,
      hash: "0x" <> String.duplicate("b", 64),
      timestamp: DateTime.utc_now()
    })
    |> Repo.insert!()
  end

  defp transfer_changeset(block_number) do
    Transfer.changeset(%Transfer{}, %{
      tx_hash: "0x" <> String.duplicate("c", 64),
      block_number: block_number,
      log_index: 0,
      from_address: @address,
      to_address: @address,
      value: @max_uint256,
      timestamp: DateTime.utc_now()
    })
  end

  test "stores a block and a transfer with a uint256 value" do
    block = insert_block()
    transfer = Repo.insert!(transfer_changeset(block.number))

    assert block.indexed_at
    assert Repo.get!(Transfer, transfer.id).value == @max_uint256
  end

  test "rejects the same log twice" do
    block = insert_block()
    Repo.insert!(transfer_changeset(block.number))

    assert {:error, changeset} = Repo.insert(transfer_changeset(block.number))
    assert changeset.errors[:tx_hash]
  end

  test "rejects a transfer from an unknown block" do
    assert {:error, changeset} = Repo.insert(transfer_changeset(999))
    assert changeset.errors[:block_number]
  end

  test "defaults a new balance to zero" do
    balance = %Balance{} |> Balance.changeset(%{address: @address}) |> Repo.insert!()

    assert Decimal.equal?(balance.balance, 0)
    assert balance.updated_at
  end
end

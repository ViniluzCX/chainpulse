defmodule ChainPulse.Indexer.Store do
  @moduledoc """
  Database reads and writes of the indexer.

  Balances are only changed by arithmetic in SQL, and only for transfers that
  were actually inserted, so saving the same block twice is safe.
  """

  import Ecto.Query

  alias ChainpulseIndexer.{Block, Repo, Transfer}

  # Mints come from, and burns go to, the zero address, which holds no balance.
  @zero_address "0x" <> String.duplicate("0", 40)

  @credit """
  INSERT INTO balances AS b (address, balance, updated_at)
  VALUES ($1, $2::numeric, NOW())
  ON CONFLICT (address)
  DO UPDATE SET balance = b.balance + $2::numeric, updated_at = NOW()
  """

  @debit """
  INSERT INTO balances AS b (address, balance, updated_at)
  VALUES ($1, -($2::numeric), NOW())
  ON CONFLICT (address)
  DO UPDATE SET balance = b.balance - $2::numeric, updated_at = NOW()
  """

  @doc """
  Saves a block, its transfers and the balance changes in one transaction.

  If a different block was saved at the same height (a chain reorganization),
  its transfers are removed and their balance changes undone first.
  """
  @spec save_block(map(), [ChainPulse.Indexer.TransferLog.t()]) ::
          {:ok, term()} | {:error, term()}
  def save_block(block, transfers) do
    Repo.transaction(fn ->
      revert_replaced_block(block)

      Repo.insert!(struct!(Block, block),
        on_conflict: {:replace, [:hash, :timestamp]},
        conflict_target: :number
      )

      rows =
        Enum.map(transfers, fn transfer ->
          Map.merge(transfer, %{
            # From an integer, so no precision is lost.
            value: Decimal.new(transfer.value),
            block_number: block.number,
            timestamp: block.timestamp
          })
        end)

      {_count, inserted} =
        Repo.insert_all(Transfer, rows,
          on_conflict: :nothing,
          conflict_target: [:tx_hash, :log_index],
          returning: [:from_address, :to_address, :value]
        )

      Enum.each(inserted, fn transfer ->
        change_balance(@debit, transfer.from_address, transfer.value)
        change_balance(@credit, transfer.to_address, transfer.value)
      end)
    end)
  end

  @doc """
  The last block of the unbroken sequence of saved blocks, or `nil`.

  Resuming from it, rather than from the highest block, never skips a block that
  failed while later ones succeeded. With `start_block`, the sequence has to
  begin there.
  """
  @spec last_contiguous_block(non_neg_integer() | nil) :: non_neg_integer() | nil
  def last_contiguous_block(nil), do: end_of_sequence(Block)

  def last_contiguous_block(start_block) do
    if Repo.exists?(where(Block, number: ^start_block)) do
      end_of_sequence(where(Block, [b], b.number >= ^start_block))
    else
      start_block - 1
    end
  end

  defp end_of_sequence(blocks) do
    query =
      from b in blocks,
        as: :block,
        where:
          not exists(from n in Block, where: n.number == parent_as(:block).number + 1, select: 1),
        select: min(b.number)

    Repo.one(query)
  end

  defp revert_replaced_block(%{number: number, hash: hash}) do
    replaced = from b in Block, where: b.number == ^number and b.hash != ^hash

    if Repo.exists?(replaced) do
      query =
        from t in Transfer,
          where: t.block_number == ^number,
          select: map(t, [:from_address, :to_address, :value])

      {_count, removed} = Repo.delete_all(query)

      Enum.each(removed, fn transfer ->
        change_balance(@credit, transfer.from_address, transfer.value)
        change_balance(@debit, transfer.to_address, transfer.value)
      end)
    end
  end

  defp change_balance(_statement, @zero_address, _value), do: :ok

  defp change_balance(statement, address, value) do
    Repo.query!(statement, [address, value])
  end
end

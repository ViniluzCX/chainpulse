defmodule ChainpulseIndexer.Repo.Migrations.CreateTransfers do
  use Ecto.Migration

  def change do
    create table(:transfers) do
      add :tx_hash, :string, size: 66, null: false
      add :block_number, references(:blocks, column: :number, type: :bigint)
      add :log_index, :integer, null: false
      add :from_address, :string, size: 42, null: false
      add :to_address, :string, size: 42, null: false
      add :value, :decimal, null: false
      add :timestamp, :naive_datetime_usec, null: false
    end

    create unique_index(:transfers, [:tx_hash, :log_index])
    create index(:transfers, [:from_address], name: :idx_transfers_from)
    create index(:transfers, [:to_address], name: :idx_transfers_to)
    create index(:transfers, [:block_number], name: :idx_transfers_block)
    create index(:transfers, [:timestamp], name: :idx_transfers_timestamp)
  end
end

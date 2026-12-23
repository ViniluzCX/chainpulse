defmodule ChainpulseIndexer.Repo.Migrations.CreateBlocks do
  use Ecto.Migration

  def change do
    create table(:blocks, primary_key: false) do
      add :number, :bigint, primary_key: true
      add :hash, :string, size: 66, null: false
      add :timestamp, :naive_datetime_usec, null: false
      add :indexed_at, :naive_datetime_usec, default: fragment("NOW()")
    end
  end
end

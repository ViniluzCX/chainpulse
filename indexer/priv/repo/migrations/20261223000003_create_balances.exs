defmodule ChainpulseIndexer.Repo.Migrations.CreateBalances do
  use Ecto.Migration

  def change do
    create table(:balances, primary_key: false) do
      add :address, :string, size: 42, primary_key: true
      add :balance, :decimal, null: false, default: 0
      add :updated_at, :naive_datetime_usec, default: fragment("NOW()")
    end
  end
end

defmodule ChainpulseIndexer.Balance do
  @moduledoc """
  Current token balance of an address, in the token's smallest unit.

  Update balances with arithmetic in SQL: `Decimal` operations in Elixir round
  to 34 digits by default, which is not enough for uint256 values.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:address, :string, autogenerate: false}

  schema "balances" do
    field :balance, :decimal, read_after_writes: true
    field :updated_at, :utc_datetime_usec, read_after_writes: true
  end

  def changeset(balance, attrs) do
    balance
    |> cast(attrs, [:address, :balance])
    |> validate_required([:address])
    |> unique_constraint(:address, name: :balances_pkey)
  end
end

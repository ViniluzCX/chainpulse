defmodule ChainpulseIndexer.Transfer do
  use Ecto.Schema

  import Ecto.Changeset

  @fields [:tx_hash, :block_number, :log_index, :from_address, :to_address, :value, :timestamp]

  schema "transfers" do
    field :tx_hash, :string
    field :block_number, :integer
    field :log_index, :integer
    field :from_address, :string
    field :to_address, :string
    field :value, :decimal
    field :timestamp, :utc_datetime_usec
  end

  def changeset(transfer, attrs) do
    transfer
    |> cast(attrs, @fields)
    |> validate_required(@fields)
    |> unique_constraint([:tx_hash, :log_index])
    |> foreign_key_constraint(:block_number)
  end
end

defmodule ChainpulseIndexer.Block do
  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:number, :integer, autogenerate: false}

  schema "blocks" do
    field :hash, :string
    field :timestamp, :utc_datetime_usec
    field :indexed_at, :utc_datetime_usec, read_after_writes: true
  end

  def changeset(block, attrs) do
    block
    |> cast(attrs, [:number, :hash, :timestamp])
    |> validate_required([:number, :hash, :timestamp])
    |> unique_constraint(:number, name: :blocks_pkey)
  end
end

defmodule Ferrylane.Ferries.Vessel do
  @moduledoc "A ferry operated on a Ferrylane crossing. Capacity is display only."

  use Ecto.Schema
  import Ecto.Changeset

  schema "vessels" do
    field :name, :string
    field :operator, :string
    field :passenger_capacity, :integer, default: 0
    field :active, :boolean, default: true

    has_many :sailings, Ferrylane.Ferries.Sailing

    timestamps(type: :utc_datetime)
  end

  def changeset(vessel, attrs) do
    vessel
    |> cast(attrs, [:name, :operator, :passenger_capacity, :active])
    |> validate_required([:name, :operator, :passenger_capacity])
    |> validate_number(:passenger_capacity,
      greater_than_or_equal_to: 1,
      less_than_or_equal_to: 5_000
    )
    |> unique_constraint(:name)
  end
end

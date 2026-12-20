defmodule Ferrylane.Ferries.Harbour do
  @moduledoc "A harbour served by Ferrylane, with the terminals on its board."

  use Ecto.Schema
  import Ecto.Changeset

  @code_format ~r/^[A-Z]{3}$/

  schema "harbours" do
    field :code, :string
    field :name, :string
    field :city, :string
    field :region, :string
    field :description, :string
    field :timezone, :string, default: "UTC"
    field :utc_offset_minutes, :integer, default: 0
    field :active, :boolean, default: true

    has_many :sailings, Ferrylane.Ferries.Sailing
    has_many :delay_notices, Ferrylane.Notifications.DelayNotice
    has_many :subscriptions, Ferrylane.Notifications.Subscription

    timestamps(type: :utc_datetime)
  end

  def changeset(harbour, attrs) do
    harbour
    |> cast(attrs, [
      :code,
      :name,
      :city,
      :region,
      :description,
      :timezone,
      :utc_offset_minutes,
      :active
    ])
    |> update_change(:code, fn code -> code |> to_string() |> String.trim() |> String.upcase() end)
    |> validate_required([:code, :name, :city, :region])
    |> validate_format(:code, @code_format, message: "must be three letters, for example HRB")
    |> unique_constraint(:code)
  end
end

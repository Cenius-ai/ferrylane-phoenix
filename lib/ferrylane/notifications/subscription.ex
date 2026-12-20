defmodule Ferrylane.Notifications.Subscription do
  @moduledoc "A commuter following one harbour's board and delay notices."

  use Ecto.Schema
  import Ecto.Changeset

  schema "subscriptions" do
    belongs_to :user, Ferrylane.Accounts.User
    belongs_to :harbour, Ferrylane.Ferries.Harbour

    timestamps(type: :utc_datetime, updated_at: false)
  end

  def changeset(subscription, attrs) do
    subscription
    |> cast(attrs, [:user_id, :harbour_id])
    |> validate_required([:user_id, :harbour_id])
    |> unique_constraint([:user_id, :harbour_id],
      name: :subscriptions_user_id_harbour_id_index,
      message: "already follows this harbour"
    )
    |> assoc_constraint(:user)
    |> assoc_constraint(:harbour)
  end
end

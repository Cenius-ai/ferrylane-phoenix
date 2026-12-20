defmodule Ferrylane.Notifications.NoticeDelivery do
  @moduledoc """
  One delay notice delivered to one subscribed commuter.

  Ferrylane renders the email locally instead of sending it: the subject and
  plain-text body are stored on this row and shown in the commuter's inbox.
  """

  use Ecto.Schema
  import Ecto.Changeset

  schema "notice_deliveries" do
    field :email_subject, :string
    field :email_body, :string
    field :emailed_at, :utc_datetime
    field :read_at, :utc_datetime

    belongs_to :notice, Ferrylane.Notifications.DelayNotice
    belongs_to :user, Ferrylane.Accounts.User
    belongs_to :subscription, Ferrylane.Notifications.Subscription

    timestamps(type: :utc_datetime)
  end

  def changeset(delivery, attrs) do
    delivery
    |> cast(attrs, [
      :notice_id,
      :user_id,
      :subscription_id,
      :email_subject,
      :email_body,
      :emailed_at
    ])
    |> validate_required([:notice_id, :user_id, :email_subject, :email_body])
    |> unique_constraint([:notice_id, :user_id], name: :notice_deliveries_notice_id_user_id_index)
    |> assoc_constraint(:notice)
    |> assoc_constraint(:user)
  end

  @doc "Only ever used to stamp the read state of the owner's own delivery."
  def read_changeset(%__MODULE__{} = delivery, %DateTime{} = read_at) do
    change(delivery, read_at: read_at)
  end

  def read?(%__MODULE__{read_at: nil}), do: false
  def read?(%__MODULE__{}), do: true

  def unread?(delivery), do: not read?(delivery)
end

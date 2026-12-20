defmodule Ferrylane.Accounts.User do
  @moduledoc """
  A Ferrylane account: commuters read boards and receive notices, admins
  maintain the timetable and publish delay notices.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @roles [:commuter, :admin]
  @email_format ~r/^[^\s@]+@[^\s@]+\.[A-Za-z]{2,}$/
  @username_format ~r/^[A-Za-z0-9_.-]{3,30}$/
  @min_password_length 6

  schema "users" do
    field :email, :string
    field :username, :string
    field :display_name, :string
    field :hashed_password, :string
    field :role, Ecto.Enum, values: @roles, default: :commuter
    field :password, :string, virtual: true
    field :password_confirmation, :string, virtual: true

    has_many :subscriptions, Ferrylane.Notifications.Subscription
    has_many :notice_deliveries, Ferrylane.Notifications.NoticeDelivery

    timestamps(type: :utc_datetime)
  end

  def roles, do: @roles
  def min_password_length, do: @min_password_length

  @doc """
  Changeset used by the public registration form. `role` is deliberately not
  castable from request params — elevation happens through `Ferrylane.Accounts`.
  """
  def registration_changeset(user, attrs) do
    user
    |> cast(attrs, [:email, :username, :display_name, :password, :password_confirmation])
    |> update_change(:email, &normalise_email/1)
    |> update_change(:username, &normalise_username/1)
    |> validate_required([:email, :username, :password])
    |> validate_format(:email, @email_format, message: "must look like name@example.com")
    |> validate_format(
      :username,
      @username_format,
      message: "may only use letters, numbers, dot, dash and underscore (3-30 characters)"
    )
    |> validate_length(:password,
      min: @min_password_length,
      max: 72,
      message: "must be at least #{@min_password_length} characters"
    )
    |> validate_confirmation(:password, message: "does not match the password")
    |> unique_constraint(:email, name: :users_email_index, message: "is already registered")
    |> unique_constraint(:username, name: :users_username_index, message: "is already taken")
    |> put_password_hash()
  end

  def profile_changeset(user, attrs) do
    user
    |> cast(attrs, [:display_name])
    |> validate_length(:display_name, max: 80)
  end

  defp normalise_email(nil), do: nil
  defp normalise_email(email), do: email |> String.trim() |> String.downcase()

  defp normalise_username(nil), do: nil
  defp normalise_username(username), do: String.trim(username)

  defp put_password_hash(%Ecto.Changeset{valid?: true, changes: %{password: password}} = cs)
       when is_binary(password) do
    put_change(cs, :hashed_password, Bcrypt.hash_pwd_salt(password))
  end

  defp put_password_hash(changeset), do: changeset
end

defmodule Ferrylane.Accounts do
  @moduledoc """
  Accounts context: registration, credentials and admin role checks.

  Passwords are hashed with bcrypt through this module only; the seed script and
  the registration form share `register_user/2`, so a seeded account always
  authenticates through the same code path the login form uses.
  """

  import Ecto.Query, warn: false

  alias Ferrylane.Repo
  alias Ferrylane.Accounts.User

  @doc "Register a new account. `role` is set by the caller, never by params."
  def register_user(attrs, role \\ :commuter) when role in [:commuter, :admin] do
    %User{}
    |> User.registration_changeset(attrs)
    |> Ecto.Changeset.put_change(:role, role)
    |> Repo.insert()
  end

  def change_registration(%User{} = user, attrs \\ %{}) do
    User.registration_changeset(user, attrs)
  end

  @doc "Fetch a user by id. Returns nil for unknown ids."
  def get_user(id), do: Repo.get(User, id)

  def get_user!(id), do: Repo.get!(User, id)

  def get_user_by_email(email) when is_binary(email) do
    normalised = email |> String.trim() |> String.downcase()
    Repo.one(from u in User, where: u.email == ^normalised)
  end

  def get_user_by_email(_), do: nil

  def get_user_by_username(username) when is_binary(username) do
    Repo.one(from u in User, where: u.username == ^String.trim(username))
  end

  def get_user_by_username(_), do: nil

  def get_user_by_login(login) when is_binary(login) do
    get_user_by_email(login) || get_user_by_username(login)
  end

  def get_user_by_login(_), do: nil

  def list_users do
    Repo.all(from u in User, order_by: [asc: u.role, asc: u.email])
  end

  @doc """
  Authenticate a login (email or username) plus password.

  Returns `{:ok, user}` or `{:error, :invalid_credentials}`. A missing user
  still runs a bcrypt check so the response time does not reveal whether the
  account exists.
  """
  def authenticate(login, password) when is_binary(login) and is_binary(password) do
    case get_user_by_login(login) do
      %User{hashed_password: hash} = user ->
        if Bcrypt.verify_pass(password, hash) do
          {:ok, user}
        else
          {:error, :invalid_credentials}
        end

      nil ->
        Bcrypt.no_user_verify()
        {:error, :invalid_credentials}
    end
  end

  def authenticate(_login, _password), do: {:error, :invalid_credentials}

  @doc "Change a user's role. Used by seeds and future admin tooling only."
  def put_role(%User{} = user, role) when role in [:commuter, :admin] do
    user
    |> Ecto.Changeset.change(role: role)
    |> Repo.update()
  end

  def admin?(%User{role: :admin}), do: true
  def admin?(_), do: false
end

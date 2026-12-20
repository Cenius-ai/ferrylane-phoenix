defmodule Ferrylane.Repo.Migrations.CreateAccounts do
  use Ecto.Migration

  def change do
    create table(:users) do
      add :email, :string, null: false
      add :username, :string, null: false
      add :display_name, :string
      add :hashed_password, :string, null: false
      add :role, :string, null: false, default: "commuter"

      timestamps(type: :utc_datetime)
    end

    create unique_index(:users, [:email], name: :users_email_index)
    create unique_index(:users, [:username], name: :users_username_index)
  end
end

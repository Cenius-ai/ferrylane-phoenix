defmodule Ferrylane.Repo.Migrations.CreateNotices do
  use Ecto.Migration

  def change do
    create table(:delay_notices) do
      add :harbour_id, references(:harbours, on_delete: :delete_all), null: false
      add :sailing_id, references(:sailings, on_delete: :nilify_all)
      add :severity, :string, null: false, default: "minor"
      add :headline, :string, null: false
      add :body, :text, null: false
      add :published_at, :utc_datetime
      add :withdrawn_at, :utc_datetime
      add :created_by_id, references(:users, on_delete: :nilify_all)

      timestamps(type: :utc_datetime)
    end

    create index(:delay_notices, [:harbour_id, :published_at])
    create index(:delay_notices, [:sailing_id])

    create table(:subscriptions) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :harbour_id, references(:harbours, on_delete: :delete_all), null: false

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create unique_index(:subscriptions, [:user_id, :harbour_id])

    create table(:notice_deliveries) do
      add :notice_id, references(:delay_notices, on_delete: :delete_all), null: false
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :subscription_id, references(:subscriptions, on_delete: :nilify_all)
      add :email_subject, :string, null: false
      add :email_body, :text, null: false
      add :emailed_at, :utc_datetime, null: false
      add :read_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create unique_index(:notice_deliveries, [:notice_id, :user_id])
    create index(:notice_deliveries, [:user_id, :read_at])
  end
end

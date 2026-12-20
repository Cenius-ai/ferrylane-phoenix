defmodule Ferrylane.Repo.Migrations.CreateTimetable do
  use Ecto.Migration

  def change do
    create table(:harbours) do
      add :code, :string, null: false
      add :name, :string, null: false
      add :city, :string, null: false
      add :region, :string, null: false
      add :description, :text
      add :timezone, :string, null: false, default: "UTC"
      add :utc_offset_minutes, :integer, null: false, default: 0
      add :active, :boolean, null: false, default: true

      timestamps(type: :utc_datetime)
    end

    create unique_index(:harbours, [:code])

    create table(:vessels) do
      add :name, :string, null: false
      add :operator, :string, null: false
      add :passenger_capacity, :integer, null: false
      add :active, :boolean, null: false, default: true

      timestamps(type: :utc_datetime)
    end

    create unique_index(:vessels, [:name])

    create table(:sailings) do
      add :harbour_id, references(:harbours, on_delete: :delete_all), null: false
      add :vessel_id, references(:vessels, on_delete: :restrict), null: false
      add :destination, :string, null: false
      add :departs_at, :utc_datetime, null: false
      add :arrives_at, :utc_datetime, null: false
      add :status, :string, null: false, default: "scheduled"
      add :seats_taken, :integer, null: false, default: 0
      add :created_by_id, references(:users, on_delete: :nilify_all)

      timestamps(type: :utc_datetime)
    end

    create index(:sailings, [:harbour_id, :departs_at])
    create index(:sailings, [:vessel_id])
    create index(:sailings, [:status])
  end
end

defmodule Ferrylane.Ferries.Sailing do
  @moduledoc "One scheduled crossing from a harbour on a given vessel."

  use Ecto.Schema
  import Ecto.Changeset

  alias Ferrylane.Ferries.{Sailing, Times, Vessel}

  @statuses [:scheduled, :boarding, :departed, :cancelled]
  @terminal_statuses [:departed]

  schema "sailings" do
    field :destination, :string
    field :departs_at, :utc_datetime
    field :arrives_at, :utc_datetime
    field :status, Ecto.Enum, values: @statuses, default: :scheduled
    field :seats_taken, :integer, default: 0

    belongs_to :harbour, Ferrylane.Ferries.Harbour
    belongs_to :vessel, Ferrylane.Ferries.Vessel
    belongs_to :created_by, Ferrylane.Accounts.User

    has_many :delay_notices, Ferrylane.Notifications.DelayNotice

    timestamps(type: :utc_datetime)
  end

  def statuses, do: @statuses

  @doc """
  Build a changeset for a crossing.

  Options:

    * `:capacity` — the passenger capacity to validate `seats_taken` against.
      Defaults to the capacity of the selected vessel.

  The arrival/departure order and the capacity ceiling are enforced here, so
  the admin form, the seeds and any future API share one rule set.
  """
  def changeset(sailing, attrs, opts \\ []) do
    capacity = Keyword.get(opts, :capacity)

    sailing
    |> cast(attrs, [
      :harbour_id,
      :vessel_id,
      :destination,
      :departs_at,
      :arrives_at,
      :status,
      :seats_taken
    ])
    |> update_change(:destination, fn destination ->
      destination |> to_string() |> String.trim()
    end)
    |> validate_required([
      :harbour_id,
      :vessel_id,
      :destination,
      :departs_at,
      :arrives_at,
      :status
    ])
    |> validate_length(:destination, min: 2, max: 80)
    |> validate_number(:seats_taken, greater_than_or_equal_to: 0)
    |> validate_runs_forward()
    |> validate_within_capacity(capacity)
    |> validate_status_transition()
    |> assoc_constraint(:harbour)
    |> assoc_constraint(:vessel)
  end

  defp validate_runs_forward(changeset) do
    departs_at = get_field(changeset, :departs_at)
    arrives_at = get_field(changeset, :arrives_at)

    if departs_at && arrives_at && DateTime.compare(arrives_at, departs_at) != :gt do
      add_error(changeset, :arrives_at, "must be after the departure time")
    else
      changeset
    end
  end

  defp validate_within_capacity(changeset, capacity) do
    seats_taken = get_field(changeset, :seats_taken) || 0
    capacity = capacity || vessel_capacity(get_field(changeset, :vessel_id))

    cond do
      is_nil(capacity) ->
        changeset

      seats_taken > capacity ->
        add_error(
          changeset,
          :seats_taken,
          "is above the vessel capacity of #{capacity} passengers"
        )

      true ->
        changeset
    end
  end

  defp vessel_capacity(nil), do: nil

  defp vessel_capacity(vessel_id) do
    case Ferrylane.Repo.get(Vessel, vessel_id) do
      %Vessel{passenger_capacity: capacity} -> capacity
      nil -> nil
    end
  end

  # A crossing that has already departed is history; it cannot be reopened.
  defp validate_status_transition(%Ecto.Changeset{data: %Sailing{status: current}} = changeset)
       when current in @terminal_statuses do
    case get_change(changeset, :status) do
      nil ->
        changeset

      ^current ->
        changeset

      _other ->
        add_error(changeset, :status, "cannot change a departed crossing")
    end
  end

  defp validate_status_transition(changeset), do: changeset

  @doc "Number of sub-second differences between arrival and departure."
  def duration_minutes(%Sailing{departs_at: departs_at, arrives_at: arrives_at}) do
    case {departs_at, arrives_at} do
      {%DateTime{} = start, %DateTime{} = finish} ->
        finish |> DateTime.diff(start, :second) |> div(60)

      _ ->
        nil
    end
  end

  def status_label(:scheduled), do: "Scheduled"
  def status_label(:boarding), do: "Boarding"
  def status_label(:departed), do: "Departed"
  def status_label(:cancelled), do: "Cancelled"

  @doc "Glyph shown next to a status so the signal is never colour-only."
  def status_glyph(:scheduled), do: "◆"
  def status_glyph(:boarding), do: "▶"
  def status_glyph(:departed), do: "✓"
  def status_glyph(:cancelled), do: "✕"

  @doc "Local departure time for a harbour, formatted HH:MM."
  def local_departure(%Sailing{departs_at: departs_at}, harbour),
    do: Times.format_time(departs_at, harbour)

  @doc "Local arrival time for a harbour, formatted HH:MM."
  def local_arrival(%Sailing{arrives_at: arrives_at}, harbour),
    do: Times.format_time(arrives_at, harbour)
end

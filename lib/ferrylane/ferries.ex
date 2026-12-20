defmodule Ferrylane.Ferries do
  @moduledoc """
  Ferries context: harbours, vessels, crossings, the departure board and the
  capacity view.

  Nothing in here knows about LiveView; every screen goes through these
  functions so the board, the admin timetable and the tests share one rule set.
  """

  import Ecto.Query, warn: false

  alias Ferrylane.Ferries.{Harbour, Sailing, Times, Vessel}
  alias Ferrylane.Notifications
  alias Ferrylane.Repo
  alias Ferrylane.Topics

  @board_lead 5

  # ---------------------------------------------------------------------------
  # Harbours
  # ---------------------------------------------------------------------------

  def list_harbours(opts \\ []) do
    active_only = Keyword.get(opts, :active_only, true)

    Harbour
    |> maybe_filter_active(active_only)
    |> order_by([h], asc: h.name)
    |> Repo.all()
  end

  defp maybe_filter_active(query, true), do: where(query, [h], h.active == true)
  defp maybe_filter_active(query, false), do: query

  def get_harbour(id), do: Repo.get(Harbour, id)
  def get_harbour!(id), do: Repo.get!(Harbour, id)

  def get_harbour_by_code(code) when is_binary(code) do
    normalised = code |> String.trim() |> String.upcase()
    Repo.one(from h in Harbour, where: h.code == ^normalised)
  end

  def get_harbour_by_code(_), do: nil

  @doc "The harbour the root route links to when no specific board is asked for."
  def default_harbour, do: list_harbours() |> List.first()

  def change_harbour(%Harbour{} = harbour, attrs \\ %{}), do: Harbour.changeset(harbour, attrs)

  # ---------------------------------------------------------------------------
  # Vessels
  # ---------------------------------------------------------------------------

  def list_vessels(opts \\ []) do
    active_only = Keyword.get(opts, :active_only, true)

    Vessel
    |> maybe_filter_active(active_only)
    |> order_by([v], asc: v.name)
    |> Repo.all()
  end

  def get_vessel(id), do: Repo.get(Vessel, id)
  def get_vessel!(id), do: Repo.get!(Vessel, id)

  def change_vessel(%Vessel{} = vessel, attrs \\ %{}), do: Vessel.changeset(vessel, attrs)

  # ---------------------------------------------------------------------------
  # Crossings
  # ---------------------------------------------------------------------------

  @doc """
  Crossings for the admin timetable.

  Options: `:harbour_id`, `:date` (a `Date` in the harbour's local calendar) and
  `:harbour` (a `%Harbour{}`, used to resolve the local day).
  """
  def list_sailings(opts \\ []) do
    harbour = Keyword.get(opts, :harbour) || harbour_from_opts(opts)
    date = Keyword.get(opts, :date)

    Sailing
    |> maybe_filter_harbour(Keyword.get(opts, :harbour_id))
    |> maybe_filter_day(harbour, date)
    |> order_by([s], asc: s.departs_at)
    |> preload([:harbour, :vessel])
    |> Repo.all()
  end

  defp harbour_from_opts(opts) do
    case Keyword.get(opts, :harbour_id) do
      nil -> nil
      id -> get_harbour(id)
    end
  end

  defp maybe_filter_harbour(query, nil), do: query
  defp maybe_filter_harbour(query, harbour_id), do: where(query, [s], s.harbour_id == ^harbour_id)

  defp maybe_filter_day(query, nil, _date), do: query

  defp maybe_filter_day(query, %Harbour{} = harbour, %Date{} = date) do
    {from, to} = Times.day_bounds(harbour, date)
    where(query, [s], s.departs_at >= ^from and s.departs_at < ^to)
  end

  defp maybe_filter_day(query, _harbour, _date), do: query

  def get_sailing(id) do
    case to_integer(id) do
      nil -> nil
      id -> Repo.get(Sailing, id) |> Repo.preload([:harbour, :vessel])
    end
  end

  def get_sailing!(id),
    do: Repo.get!(Sailing, to_integer(id)) |> Repo.preload([:harbour, :vessel])

  @doc "A crossing scoped to the harbour it is published under, or nil."
  def get_sailing_for_harbour(%Harbour{id: harbour_id}, id) do
    case to_integer(id) do
      nil ->
        nil

      id ->
        Sailing
        |> where([s], s.id == ^id and s.harbour_id == ^harbour_id)
        |> preload([:harbour, :vessel])
        |> Repo.one()
    end
  end

  @doc "Crossings that have not departed yet, soonest first."
  def upcoming_sailings(%Harbour{} = harbour, limit \\ 5, now \\ Times.now()) do
    Sailing
    |> where([s], s.harbour_id == ^harbour.id and s.departs_at >= ^now)
    |> order_by([s], asc: s.departs_at)
    |> limit(^limit)
    |> preload([:vessel])
    |> Repo.all()
  end

  @doc """
  Everything one harbour board renders: the crossings of the local day split
  into the next departures, the rest of today and what has already left.
  """
  def board(%Harbour{} = harbour, now \\ Times.now()) do
    date = Times.local_date(now, harbour)
    {day_start, day_end} = Times.day_bounds(harbour, date)

    sailings =
      Sailing
      |> where(
        [s],
        s.harbour_id == ^harbour.id and s.departs_at >= ^day_start and s.departs_at < ^day_end
      )
      |> order_by([s], asc: s.departs_at)
      |> preload([:vessel])
      |> Repo.all()

    {upcoming, departed} =
      Enum.split_with(sailings, &(DateTime.compare(&1.departs_at, now) != :lt))

    {next_up, later} = Enum.split(upcoming, @board_lead)

    %{
      harbour: harbour,
      date: date,
      now: now,
      next: next_up,
      later: later,
      departed: Enum.reverse(departed),
      total: length(sailings),
      notices: Notifications.active_notices(harbour, 2)
    }
  end

  @doc """
  The network dashboard: one row per harbour with its next crossings plus the
  day's totals across the whole network.
  """
  def overview(now \\ Times.now()) do
    boards =
      list_harbours()
      |> Enum.map(&board(&1, now))

    totals = %{
      harbour_count: length(boards),
      crossings: boards |> Enum.map(& &1.total) |> Enum.sum(),
      remaining: boards |> Enum.map(&(length(&1.next) + length(&1.later))) |> Enum.sum(),
      departed: boards |> Enum.map(&length(&1.departed)) |> Enum.sum(),
      passengers:
        boards
        |> Enum.flat_map(&(&1.next ++ &1.later ++ &1.departed))
        |> Enum.map(&(&1.seats_taken || 0))
        |> Enum.sum()
    }

    %{boards: boards, totals: totals, now: now, notices: Notifications.recent_notices(4)}
  end

  def change_sailing(%Sailing{} = sailing, attrs \\ %{}, opts \\ []) do
    Sailing.changeset(sailing, attrs, opts)
  end

  def create_sailing(attrs, actor \\ nil) do
    attrs = Map.new(attrs)
    capacity = capacity_for_attrs(attrs)

    %Sailing{}
    |> Sailing.changeset(attrs, capacity: capacity)
    |> put_actor(actor)
    |> Repo.insert()
    |> tap_broadcast(:created)
  end

  def update_sailing(%Sailing{} = sailing, attrs, actor \\ nil) do
    attrs = Map.new(attrs)
    capacity = capacity_for_attrs(attrs) || capacity_of(sailing)

    sailing
    |> Sailing.changeset(attrs, capacity: capacity)
    |> put_actor_if_new(actor)
    |> Repo.update()
    |> tap_broadcast(:updated)
  end

  def delete_sailing(%Sailing{} = sailing) do
    result = Repo.delete(sailing)
    broadcast_change(sailing, :deleted)
    result
  end

  defp capacity_for_attrs(%{"vessel_id" => vessel_id}) when vessel_id not in [nil, ""] do
    case Repo.get(Vessel, to_integer(vessel_id)) do
      %Vessel{passenger_capacity: capacity} -> capacity
      nil -> nil
    end
  end

  defp capacity_for_attrs(_), do: nil

  defp capacity_of(%Sailing{vessel_id: vessel_id}) when is_integer(vessel_id) do
    case Repo.get(Vessel, vessel_id) do
      %Vessel{passenger_capacity: capacity} -> capacity
      nil -> nil
    end
  end

  defp capacity_of(_), do: nil

  defp to_integer(value) when is_integer(value), do: value

  defp to_integer(value) when is_binary(value) do
    case Integer.parse(value) do
      {int, _} -> int
      :error -> nil
    end
  end

  defp to_integer(_), do: nil

  defp put_actor(changeset, %{id: id}),
    do: Ecto.Changeset.put_change(changeset, :created_by_id, id)

  defp put_actor(changeset, _), do: changeset

  defp put_actor_if_new(changeset, %{id: id}) do
    if is_nil(Ecto.Changeset.get_field(changeset, :created_by_id)) do
      Ecto.Changeset.put_change(changeset, :created_by_id, id)
    else
      changeset
    end
  end

  defp put_actor_if_new(changeset, _), do: changeset

  defp tap_broadcast({:ok, %Sailing{} = sailing} = result, event) do
    broadcast_change(sailing, event)
    result
  end

  defp tap_broadcast(result, _event), do: result

  defp broadcast_change(%Sailing{harbour_id: harbour_id}, event) do
    case get_harbour(harbour_id) do
      %Harbour{} = harbour ->
        Topics.broadcast(Topics.harbour(harbour), {:sailings_changed, event})

      nil ->
        :ok
    end
  end

  # ---------------------------------------------------------------------------
  # Capacity (display only — Ferrylane never sells or reserves a seat)
  # ---------------------------------------------------------------------------

  def capacity(%Sailing{vessel: %Vessel{} = vessel} = sailing),
    do: capacity(sailing, vessel.passenger_capacity)

  def capacity(%Sailing{} = sailing), do: capacity(sailing, 0)

  def capacity(%Sailing{} = sailing, %Vessel{passenger_capacity: capacity}),
    do: capacity(sailing, capacity)

  def capacity(%Sailing{} = sailing, capacity) when is_integer(capacity) do
    capacity_from_totals(sailing.seats_taken || 0, capacity)
  end

  @doc """
  The same load figures as `capacity/2`, built from totals instead of a single
  crossing — used by the dashboard for per-harbour and whole-network load.
  """
  def capacity_from_totals(seats_taken, capacity) do
    taken = seats_taken || 0
    capacity = capacity || 0
    spaces_left = max(capacity - taken, 0)
    percent = if capacity > 0, do: round(taken / capacity * 100), else: 0

    %{
      capacity: capacity,
      seats_taken: taken,
      spaces_left: spaces_left,
      percent: min(percent, 100),
      state: load_state(capacity, taken, percent)
    }
  end

  defp load_state(_capacity, _taken, percent) when percent >= 100, do: :full

  defp load_state(capacity, taken, _percent) when taken >= capacity and capacity > 0, do: :full
  defp load_state(_capacity, _taken, percent) when percent >= 90, do: :near_full
  defp load_state(_capacity, _taken, percent) when percent >= 70, do: :filling
  defp load_state(_capacity, _taken, _percent), do: :plenty

  # ---------------------------------------------------------------------------
  # Operations dashboard
  # ---------------------------------------------------------------------------

  @dashboard_queue 12

  @doc """
  The operations dashboard: today's totals, the load carried per harbour, the
  shape of the day's departures by hour and the next crossings across the whole
  network.
  """
  def dashboard(now \\ Times.now()) do
    boards = list_harbours() |> Enum.map(&board(&1, now))
    crossings = Enum.flat_map(boards, &day_crossings/1)

    seats_taken = sum(crossings, fn sailing -> sailing.seats_taken || 0 end)
    capacity = sum(crossings, fn sailing -> sailing.vessel.passenger_capacity end)

    daily =
      Enum.map(boards, fn board ->
        day = day_crossings(board)
        seats = sum(day, fn sailing -> sailing.seats_taken || 0 end)
        vessel_capacity = sum(day, fn sailing -> sailing.vessel.passenger_capacity end)

        %{
          harbour: board.harbour,
          crossings: length(day),
          remaining: length(board.next) + length(board.later),
          departed: length(board.departed),
          next_departure: List.first(board.next),
          load: capacity_from_totals(seats, vessel_capacity)
        }
      end)

    %{
      now: now,
      boards: boards,
      per_harbour: daily,
      hourly: hourly_buckets(boards),
      next_crossings: crossing_queue(boards),
      notices: Notifications.recent_notices(4),
      totals: %{
        harbours: length(boards),
        crossings: length(crossings),
        remaining: sum(daily, & &1.remaining),
        departed: sum(daily, & &1.departed),
        seats_taken: seats_taken,
        capacity: capacity,
        load: capacity_from_totals(seats_taken, capacity),
        subscribers: Notifications.total_subscriptions()
      }
    }
  end

  defp day_crossings(%{next: next, later: later, departed: departed}),
    do: next ++ later ++ departed

  defp sum(list, fun), do: Enum.reduce(list, 0, fn item, acc -> acc + fun.(item) end)

  defp hourly_buckets(boards) do
    counts =
      boards
      |> Enum.flat_map(fn board ->
        board
        |> day_crossings()
        |> Enum.map(fn sailing -> Times.local(sailing.departs_at, board.harbour).hour end)
      end)
      |> Enum.frequencies()

    max_count = counts |> Enum.map(fn {_hour, count} -> count end) |> Enum.max(fn -> 0 end)

    if max_count == 0 do
      []
    else
      for hour <- 0..23, count = Map.get(counts, hour, 0), count > 0 do
        %{
          hour: hour,
          label: "#{String.pad_leading(to_string(hour), 2, "0")}:00",
          count: count,
          percent: round(count / max_count * 100)
        }
      end
    end
  end

  defp crossing_queue(boards) do
    boards
    |> Enum.flat_map(fn board ->
      (board.next ++ board.later) |> Enum.map(&{&1, board.harbour})
    end)
    |> Enum.sort_by(fn {sailing, _harbour} -> sailing.departs_at end, DateTime)
    |> Enum.take(@dashboard_queue)
  end

  @doc "Human wording for a load state, so a bar is never colour-only."
  def load_state_label(:full), do: "Full"
  def load_state_label(:near_full), do: "Near full"
  def load_state_label(:filling), do: "Filling up"
  def load_state_label(:plenty), do: "Plenty of space"

  def capacity_summary(%Sailing{} = sailing, vessel) do
    info = capacity(sailing, vessel)
    "#{info.seats_taken} / #{info.capacity} · #{info.spaces_left} spaces left"
  end
end

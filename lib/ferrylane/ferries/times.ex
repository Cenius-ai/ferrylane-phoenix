defmodule Ferrylane.Ferries.Times do
  @moduledoc """
  One shared clock for the whole product.

  Crossings are stored in UTC. Each harbour declares a fixed offset, so a board
  renders local harbour time without pulling in a time-zone database.
  """

  alias Ferrylane.Ferries.Harbour

  @tick_ms 10_000

  @doc "Current UTC time, truncated to the second."
  def now, do: DateTime.utc_now() |> DateTime.truncate(:second)

  @doc "How often an open board recomputes its departure windows."
  def tick_ms, do: @tick_ms

  def offset_seconds(%Harbour{utc_offset_minutes: minutes}) when is_integer(minutes),
    do: minutes * 60

  def offset_seconds(_harbour), do: 0

  @doc """
  Shift a UTC timestamp onto a harbour's local wall clock.

  The result stays in the UTC calendar (so every `DateTime` operation keeps
  working without a time zone database) but reads as local harbour time; the
  harbour's zone name is shown alongside it via `time_zone/1`.
  """
  def local(%DateTime{} = dt, harbour) do
    DateTime.add(dt, offset_seconds(harbour), :second)
  end

  def local(nil, _harbour), do: nil

  def local_date(%DateTime{} = dt, harbour), do: dt |> local(harbour) |> DateTime.to_date()

  def local_date(date, _harbour) when is_struct(date, Date), do: date

  @doc "UTC bounds covering one local calendar day in a harbour."
  def day_bounds(%Harbour{} = harbour, %Date{} = date) do
    offset = offset_seconds(harbour)
    {:ok, local_start} = DateTime.new(date, ~T[00:00:00], "Etc/UTC")
    {:ok, local_finish} = DateTime.new(Date.add(date, 1), ~T[00:00:00], "Etc/UTC")

    {DateTime.add(local_start, -offset, :second), DateTime.add(local_finish, -offset, :second)}
  end

  def format_time(nil, _harbour), do: "—"

  def format_time(%DateTime{} = dt, harbour),
    do: dt |> local(harbour) |> Calendar.strftime("%H:%M")

  def format_date(nil, _harbour), do: "—"

  def format_date(%DateTime{} = dt, harbour),
    do: dt |> local(harbour) |> Calendar.strftime("%a %d %b")

  def format_day(%Date{} = date), do: Calendar.strftime(date, "%a %d %b")

  def format_stamp(%DateTime{} = dt, harbour),
    do: "#{format_date(dt, harbour)} #{format_time(dt, harbour)}"

  def time_zone(%Harbour{} = harbour), do: harbour_timezone(harbour)

  def offset_label(%Harbour{utc_offset_minutes: minutes}), do: offset_label(minutes)
  def offset_label(nil), do: "UTC"

  def offset_label(minutes) when is_integer(minutes) do
    sign = if minutes < 0, do: "-", else: "+"
    minutes = abs(minutes)
    "UTC#{sign}#{pad(div(minutes, 60))}:#{pad(rem(minutes, 60))}"
  end

  @doc "Friendly relative time used on the alerts inbox and admin lists."
  def relative(dt, harbour \\ nil)

  def relative(nil, _harbour), do: "—"

  def relative(%DateTime{} = dt, _harbour) do
    reference = now()
    seconds = DateTime.diff(reference, dt, :second)

    cond do
      seconds < 0 -> "in #{humanise(-seconds)}"
      seconds < 60 -> "just now"
      true -> "#{humanise(seconds)} ago"
    end
  end

  defp humanise(seconds) when seconds < 3_600, do: "#{div(seconds, 60)} min"
  defp humanise(seconds) when seconds < 86_400, do: "#{div(seconds, 3_600)} h"
  defp humanise(seconds), do: "#{div(seconds, 86_400)} d"

  defp harbour_timezone(%Harbour{timezone: timezone}) when is_binary(timezone) and timezone != "",
    do: timezone

  defp harbour_timezone(_), do: "Etc/UTC"

  defp pad(number), do: number |> Integer.to_string() |> String.pad_leading(2, "0")
end

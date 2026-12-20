defmodule FerrylaneWeb.Components.CapacityBar do
  @moduledoc """
  Vessel capacity, displayed the same way everywhere: seats taken out of the
  vessel's capacity, spaces left, and a load bar whose state is also spelled out
  in words so the signal is never colour-only.
  """

  use FerrylaneWeb, :components

  attr :capacity, :map, required: true
  attr :vessel, :string, default: nil
  attr :compact, :boolean, default: false

  def capacity_bar(assigns) do
    ~H"""
    <div class={"capacity" <> if(@compact, do: " capacity--compact", else: "")}>
      <div
        class={"capacity__bar capacity__bar--#{@capacity.state}"}
        role="progressbar"
        aria-valuemin="0"
        aria-valuemax={@capacity.capacity}
        aria-valuenow={@capacity.seats_taken}
        aria-label={"#{@capacity.seats_taken} of #{@capacity.capacity} passenger spaces taken"}
      >
        <span class="capacity__fill" style={"width: #{@capacity.percent}%"}></span>
      </div>
      <p class="capacity__label">
        <span class="capacity__numbers">{@capacity.seats_taken} / {@capacity.capacity}</span>
        <span class={"capacity__state capacity__state--#{@capacity.state}"}>
          {Ferries.load_state_label(@capacity.state)}
        </span>
        <span :if={@vessel} class="capacity__vessel">{@vessel}</span>
      </p>
      <p class="capacity__spaces">{spaces(@capacity)}</p>
    </div>
    """
  end

  @doc "One-line summary used by the crossing detail screen."
  def capacity_summary(capacity) do
    "#{capacity.seats_taken} of #{capacity.capacity} passenger spaces taken · #{spaces(capacity)}"
  end

  defp spaces(%{spaces_left: 0}), do: "no spaces left — full crossing"
  defp spaces(%{spaces_left: 1}), do: "1 space left"
  defp spaces(%{spaces_left: left}), do: "#{left} spaces left"

  @doc "Local departure/arrival window for a crossing."
  def crossing_window(departs_at, arrives_at, harbour) do
    "#{Times.format_time(departs_at, harbour)} → #{Times.format_time(arrives_at, harbour)}"
  end
end

defmodule Ferrylane.Notifications.EmailCopy do
  @moduledoc """
  Renders the email a commuter would receive for a delay notice.

  Nothing is sent over the network (Ferrylane runs offline); the rendered copy
  is stored on the `NoticeDelivery` row and shown in the alerts inbox.
  """

  alias Ferrylane.Ferries.Times
  alias Ferrylane.Notifications.DelayNotice

  @spec render(DelayNotice.t()) :: %{subject: String.t(), body: String.t()}
  def render(%DelayNotice{} = notice) do
    %{subject: subject(notice), body: body(notice)}
  end

  def subject(%DelayNotice{headline: headline}), do: "Delay notice: #{headline}"

  def body(%DelayNotice{} = notice) do
    harbour = notice.harbour

    [
      "Ferrylane delay notice",
      "======================",
      "",
      "Harbour     : #{harbour_name(harbour)}",
      "Severity    : #{severity(notice)}",
      affected_crossing(notice),
      "Published   : #{published_at(notice, harbour)}",
      "",
      notice.headline,
      "",
      notice.body,
      "",
      "—",
      "You receive this because you follow #{harbour_name(harbour)} in Ferrylane.",
      "Manage your harbours at /subscriptions."
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.join("\n")
  end

  defp harbour_name(%{name: name, code: code}), do: "#{name} (#{code})"
  defp harbour_name(_), do: "Unknown harbour"

  defp severity(%DelayNotice{severity: severity}), do: DelayNotice.severity_label(severity)

  defp affected_crossing(
         %DelayNotice{sailing: %{departs_at: departs_at, destination: destination}} = notice
       ) do
    "Crossing    : #{Times.format_time(departs_at, notice.harbour)} to #{destination}"
  end

  defp affected_crossing(_), do: "Crossing    : all crossings from this harbour"

  defp published_at(%DelayNotice{published_at: nil}, _harbour), do: "not published"

  defp published_at(%DelayNotice{published_at: published_at}, harbour),
    do: Times.format_stamp(published_at, harbour)
end

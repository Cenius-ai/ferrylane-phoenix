defmodule FerrylaneWeb.DashboardLiveTest do
  use FerrylaneWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Ferrylane.{Ferries, Notifications}

  test "renders today's numbers, the load per harbour and the crossing queue", %{conn: conn} do
    hrb = harbour_fixture(code: "HRB", name: "Harborview Quay", utc_offset_minutes: 0)
    plm = harbour_fixture(code: "PLM", name: "Palmers Reach", utc_offset_minutes: 0)

    vessel =
      vessel_fixture(
        name: "MV Asterholm",
        operator: "Northshore Ferries",
        passenger_capacity: 240
      )

    Ferrylane.Fixtures.subscription_fixture(user_fixture(), hrb)

    sailing =
      sailing_fixture(
        harbour: hrb,
        vessel: vessel,
        destination: "Kestrel Bay",
        departs_at: seconds_from_now(1_800),
        seats_taken: 96
      )

    _later =
      sailing_fixture(
        harbour: plm,
        vessel: vessel,
        destination: "Harborview Quay",
        departs_at: seconds_from_now(3_600),
        seats_taken: 120
      )

    {:ok, view, html} = live(conn, ~p"/dashboard")

    assert html =~ "Operations dashboard"
    assert html =~ "Crossings today"
    assert html =~ "Seats taken"
    assert html =~ "Average load"
    assert html =~ "Harbour followers"
    assert html =~ "Load by harbour"
    assert html =~ "Departures by hour"
    assert html =~ "Next crossings across the network"
    assert html =~ "Dispatch board"
    assert html =~ "Harborview Quay"
    assert html =~ "Palmers Reach"
    assert html =~ "Kestrel Bay"
    assert html =~ "96 / 240"
    assert has_element?(view, "a[href='/h/HRB/crossings/#{sailing.id}']")
    assert has_element?(view, "a[href='/h/HRB']")
    assert has_element?(view, ".hour-row__fill")
  end

  test "updates live when a crossing changes", %{conn: conn} do
    harbour = harbour_fixture(code: "HRB", utc_offset_minutes: 0)
    vessel = vessel_fixture(passenger_capacity: 240)

    sailing =
      sailing_fixture(
        harbour: harbour,
        vessel: vessel,
        destination: "Kestrel Bay",
        departs_at: seconds_from_now(1_800),
        seats_taken: 20
      )

    {:ok, view, _html} = live(conn, ~p"/dashboard")
    assert render(view) =~ "Kestrel Bay"
    refute render(view) =~ "Wickford Quay"

    {:ok, _updated} =
      Ferries.update_sailing(sailing, %{"destination" => "Wickford Quay", "seats_taken" => 200})

    html = render(view)
    assert html =~ "Wickford Quay"
    assert html =~ "200 / 240"
  end

  test "puts a published notice on the dispatch board live", %{conn: conn} do
    harbour = harbour_fixture(code: "WST", name: "Westmere Landing", utc_offset_minutes: 0)
    notice = notice_fixture(harbour_id: harbour.id, headline: "Ramp closed at berth one")

    {:ok, view, _html} = live(conn, ~p"/dashboard")
    refute render(view) =~ "Ramp closed at berth one"

    assert {:ok, _published, _alerts} = Notifications.publish_notice(notice)
    assert render(view) =~ "Ramp closed at berth one"
    assert render(view) =~ "Dispatch board"
  end

  test "is public and linked from every screen", %{conn: conn} do
    html = conn |> get(~p"/dashboard") |> html_response(200)
    assert html =~ "Operations dashboard"

    board_html = conn |> get(~p"/h/HRB") |> html_response(200)
    assert board_html =~ ~s(href="/dashboard")
  end

  test "explains itself when there is nothing to report", %{conn: conn} do
    {:ok, _view, html} = live(conn, ~p"/dashboard")

    assert html =~ "No harbour boards are configured yet"
  end
end

defmodule FerrylaneWeb.BoardLiveTest do
  use FerrylaneWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Ferrylane.{Ferries, Notifications}

  setup do
    harbour =
      harbour_fixture(
        code: "HRB",
        name: "Harborview Quay",
        city: "Port Alden",
        region: "North Shore",
        utc_offset_minutes: 0,
        description: "The busiest crossing point on the North Shore."
      )

    other =
      harbour_fixture(
        code: "PLM",
        name: "Palmers Reach",
        city: "Kestrel Bay",
        region: "East Reach",
        utc_offset_minutes: 0
      )

    vessel =
      vessel_fixture(
        name: "MV Asterholm",
        operator: "Northshore Ferries",
        passenger_capacity: 240
      )

    %{harbour: harbour, other: other, vessel: vessel}
  end

  test "renders the seeded crossings with status chips and capacity bars", %{
    conn: conn,
    harbour: harbour,
    other: other,
    vessel: vessel
  } do
    sailing =
      sailing_fixture(
        harbour: harbour,
        vessel: vessel,
        destination: "Kestrel Bay",
        departs_at: seconds_from_now(1_200),
        seats_taken: 96
      )

    {:ok, view, html} = live(conn, ~p"/h/HRB")

    assert html =~ "Harborview Quay"
    assert html =~ "Port Alden"
    assert html =~ "Kestrel Bay"
    assert html =~ "MV Asterholm"
    assert html =~ "96 / 240"
    assert html =~ "144 spaces left"
    assert html =~ "Plenty of space"
    assert html =~ "Scheduled"
    assert html =~ other.name
    assert html =~ "Next departures"
    assert has_element?(view, ".capacity__bar")
    assert has_element?(view, "a[href='/h/HRB/crossings/#{sailing.id}']")
  end

  test "updates in place when a crossing changes, without a reload", %{
    conn: conn,
    harbour: harbour,
    vessel: vessel
  } do
    sailing =
      sailing_fixture(
        harbour: harbour,
        vessel: vessel,
        destination: "Kestrel Bay",
        departs_at: seconds_from_now(1_800)
      )

    {:ok, view, _html} = live(conn, ~p"/h/HRB")
    assert render(view) =~ "Kestrel Bay"
    refute render(view) =~ "Wickford Quay"

    {:ok, _updated} = Ferries.update_sailing(sailing, %{"destination" => "Wickford Quay"})

    assert render(view) =~ "Wickford Quay"
  end

  test "shows a notice banner live when a notice is published and drops it when withdrawn", %{
    conn: conn,
    harbour: harbour,
    vessel: vessel
  } do
    _sailing =
      sailing_fixture(harbour: harbour, vessel: vessel, departs_at: seconds_from_now(1_800))

    {:ok, view, _html} = live(conn, ~p"/h/HRB")
    refute render(view) =~ "Berth one closed"

    notice = notice_fixture(harbour_id: harbour.id, headline: "Berth one closed for repairs")
    assert {:ok, published, _alerts} = Notifications.publish_notice(notice)

    html = render(view)
    assert html =~ "Berth one closed for repairs"
    assert html =~ "Minor delay"

    assert {:ok, _withdrawn} = Notifications.unpublish_notice(published)
    refute render(view) =~ "Berth one closed for repairs"
  end

  test "shows a friendly panel for an unknown harbour code", %{conn: conn} do
    {:ok, _view, html} = live(conn, ~p"/h/ZZZ")

    assert html =~ "Unknown harbour code"
    assert html =~ "There is no board at that harbour code"
  end

  test "invites another harbour when nothing is scheduled today", %{conn: conn, other: other} do
    harbour = harbour_fixture(code: "WST", name: "Westmere Landing", utc_offset_minutes: 0)

    {:ok, _view, html} = live(conn, ~p"/h/WST")

    assert html =~ "No crossings from Westmere Landing today"
    assert html =~ other.name
    assert harbour.code == "WST"
  end

  test "counts the crossings still to sail on the network overview", %{
    conn: conn,
    harbour: harbour,
    vessel: vessel
  } do
    sailing_fixture(
      harbour: harbour,
      vessel: vessel,
      departs_at: seconds_from_now(900),
      seats_taken: 48
    )

    {:ok, _view, html} = live(conn, ~p"/")

    assert html =~ "Live departure overview"
    assert html =~ "Harborview Quay"
    assert html =~ "Still to sail"
    assert html =~ "Passengers aboard"
  end

  test "renders one crossing in full on its own board route", %{
    conn: conn,
    harbour: harbour,
    vessel: vessel
  } do
    sailing =
      sailing_fixture(
        harbour: harbour,
        vessel: vessel,
        destination: "Kestrel Bay",
        departs_at: seconds_from_now(1_800),
        seats_taken: 60
      )

    {:ok, _view, html} = live(conn, ~p"/h/HRB/crossings/#{sailing.id}")

    assert html =~ "Kestrel Bay"
    assert html =~ "Northshore Ferries"
    assert html =~ "60 / 240"
    assert html =~ "Vessel capacity"
  end

  test "reports an unknown crossing instead of crashing", %{conn: conn, harbour: harbour} do
    {:ok, _view, html} = live(conn, ~p"/h/#{harbour.code}/crossings/999999")

    assert html =~ "We could not find that crossing"
  end
end

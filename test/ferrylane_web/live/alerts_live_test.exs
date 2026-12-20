defmodule FerrylaneWeb.AlertsLiveTest do
  use FerrylaneWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Ferrylane.Notifications

  test "shows each delivery with its stored email copy and marks it read", %{conn: conn} do
    user = user_fixture()
    harbour = harbour_fixture(code: "HRB", name: "Harborview Quay")
    Ferrylane.Fixtures.subscription_fixture(user, harbour)

    notice =
      published_notice_fixture(
        harbour_id: harbour.id,
        severity: :major,
        headline: "Storm warning for the afternoon crossings",
        body: "Crossings after 14:00 may be cancelled at short notice."
      )

    conn = log_in_user(conn, user)
    {:ok, view, html} = live(conn, ~p"/alerts")

    assert html =~ "Alerts inbox"
    assert html =~ "Storm warning for the afternoon crossings"
    assert html =~ "Crossings after 14:00 may be cancelled at short notice."
    assert html =~ "Email copy stored for you"
    assert html =~ "Delay notice: Storm warning for the afternoon crossings"
    assert html =~ "Unread"
    assert html =~ "1 unread"

    html = view |> element("button[phx-click='mark-read']") |> render_click()

    assert html =~ "Read"
    assert html =~ "Inbox clear"
    assert Notifications.unread_count(user) == 0
    assert [%{id: delivery_id}] = Notifications.list_deliveries(user)
    assert delivery_id == hd(Notifications.list_deliveries(user)).id
  end

  test "arrives live in an open inbox when a notice is published", %{conn: conn} do
    user = user_fixture()
    harbour = harbour_fixture(code: "PLM", name: "Palmers Reach")
    Ferrylane.Fixtures.subscription_fixture(user, harbour)

    conn = log_in_user(conn, user)
    {:ok, view, html} = live(conn, ~p"/alerts")
    assert html =~ "No delay notices yet"
    refute render(view) =~ "Berth two is closed"

    notice =
      notice_fixture(harbour_id: harbour.id, severity: :severe, headline: "Berth two is closed")

    assert {:ok, _published, 1} = Notifications.publish_notice(notice)

    html = render(view)

    assert html =~ "Berth two is closed"
    assert html =~ "New severe disruption for Palmers Reach"
    assert html =~ "1 unread"
  end

  test "invites a commuter with no subscriptions to choose harbours", %{conn: conn} do
    user = user_fixture()

    conn = log_in_user(conn, user)
    {:ok, _view, html} = live(conn, ~p"/alerts")

    assert html =~ "You follow no harbours yet"
    assert html =~ "/subscriptions"
  end

  test "explains that alerts will arrive once a harbour is followed", %{conn: conn} do
    user = user_fixture()
    harbour = harbour_fixture(code: "WST", name: "Westmere Landing")
    Ferrylane.Fixtures.subscription_fixture(user, harbour)

    conn = log_in_user(conn, user)
    {:ok, _view, html} = live(conn, ~p"/alerts")

    assert html =~ "No delay notices yet"
    assert html =~ "Westmere Landing"
  end

  test "requires a signed-in commuter", %{conn: conn} do
    assert {:error, {:redirect, %{to: to}}} = live(conn, ~p"/alerts")
    assert to =~ "/sign-in"
  end
end

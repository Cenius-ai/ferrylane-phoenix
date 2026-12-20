defmodule FerrylaneWeb.SubscriptionsLiveTest do
  use FerrylaneWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Ferrylane.Notifications

  test "lists every harbour with its follow state and toggles it durably", %{conn: conn} do
    user = user_fixture()
    hrb = harbour_fixture(code: "HRB", name: "Harborview Quay", region: "North Shore")
    wst = harbour_fixture(code: "WST", name: "Westmere Landing", region: "West Islands")
    Ferrylane.Fixtures.subscription_fixture(user, hrb)

    conn = log_in_user(conn, user)
    {:ok, view, html} = live(conn, ~p"/subscriptions")

    assert html =~ "My harbour subscriptions"
    assert html =~ "Harborview Quay"
    assert html =~ "Westmere Landing"
    assert html =~ "North Shore"
    assert html =~ "1 harbours followed"
    assert html =~ "Subscribed"
    assert html =~ "Not subscribed"

    html =
      view |> element("button[phx-click='toggle'][phx-value-id='#{wst.id}']") |> render_click()

    assert html =~ "2 harbours followed"
    assert Notifications.subscribed?(user, wst)

    # State is persisted, so a fresh session sees it too.
    {:ok, _view2, html2} = live(log_in_user(build_conn(), user), ~p"/subscriptions")
    assert html2 =~ "2 harbours followed"
  end

  test "invites the busiest harbour when nothing is followed yet", %{conn: conn} do
    user = user_fixture()
    busiest = harbour_fixture(code: "HRB", name: "Harborview Quay")
    _other = harbour_fixture(code: "WST", name: "Westmere Landing")
    Ferrylane.Fixtures.subscription_fixture(user_fixture(), busiest)
    Ferrylane.Fixtures.subscription_fixture(user_fixture(), busiest)

    conn = log_in_user(conn, user)
    {:ok, _view, html} = live(conn, ~p"/subscriptions")

    assert html =~ "You follow no harbours yet"
    assert html =~ "Start with Harborview Quay"
  end
end

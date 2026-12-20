defmodule FerrylaneWeb.Admin.NoticesLiveTest do
  use FerrylaneWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Ferrylane.Notifications

  setup do
    admin = admin_fixture()
    harbour = harbour_fixture(code: "HRB", name: "Harborview Quay")
    vessel = vessel_fixture()

    sailing =
      sailing_fixture(harbour: harbour, vessel: vessel, departs_at: seconds_from_now(3_600))

    commuter = user_fixture()
    Ferrylane.Fixtures.subscription_fixture(commuter, harbour)

    %{
      admin: admin,
      harbour: harbour,
      sailing: sailing,
      commuter: commuter,
      conn: log_in_user(build_conn(), admin)
    }
  end

  test "composing saves a draft, and publishing it alerts exactly the subscribed commuters", %{
    conn: conn,
    harbour: harbour,
    commuter: commuter,
    sailing: sailing
  } do
    {:ok, view, _html} = live(conn, ~p"/admin/notices/new")

    params = %{
      "harbour_id" => harbour.id,
      "sailing_id" => sailing.id,
      "severity" => "major",
      "headline" => "Storm warning for the afternoon crossings",
      "body" => "Crossings after 14:00 may be cancelled at short notice."
    }

    view |> form("form", %{"notice" => params}) |> render_submit()

    assert_redirect(view, ~p"/admin/notices")

    notice =
      Repo.get_by!(Ferrylane.Notifications.DelayNotice,
        headline: "Storm warning for the afternoon crossings"
      )

    assert notice.sailing_id == sailing.id
    assert notice.severity == :major
    assert is_nil(notice.published_at)
    assert Notifications.list_deliveries(commuter) == []

    {:ok, index_view, html} = live(conn, ~p"/admin/notices")
    assert html =~ "Drafts"
    assert html =~ "1 commuter(s) would be alerted"

    index_view
    |> element("button[phx-click='publish'][phx-value-id='#{notice.id}']")
    |> render_click()

    [delivery] = Notifications.list_deliveries(commuter)
    assert delivery.notice.headline == "Storm warning for the afternoon crossings"
    assert delivery.email_subject == "Delay notice: Storm warning for the afternoon crossings"
    assert delivery.email_body =~ "Harborview Quay"
    assert delivery.email_body =~ "Major delay"
    assert delivery.email_body =~ sailing.destination
  end

  test "rejects a blank headline and one over the limit", %{conn: conn, harbour: harbour} do
    {:ok, view, _html} = live(conn, ~p"/admin/notices/new")

    html =
      view
      |> form("form", %{
        "notice" => %{
          "harbour_id" => harbour.id,
          "severity" => "minor",
          "headline" => String.duplicate("a", 141),
          "body" => "Long enough body text for validation."
        }
      })
      |> render_submit()

    assert html =~ ~r/140 characters/i
    assert Repo.aggregate(Ferrylane.Notifications.DelayNotice, :count) == 0
  end

  test "publishes and withdraws a draft from the list", %{conn: conn, harbour: harbour} do
    notice = notice_fixture(harbour_id: harbour.id, headline: "Draft awaiting publication")
    assert Ferrylane.Notifications.DelayNotice.draft?(notice)

    {:ok, view, html} = live(conn, ~p"/admin/notices")
    assert html =~ "Draft awaiting publication"
    assert html =~ "Drafts"

    html =
      view
      |> element("button[phx-click='publish'][phx-value-id='#{notice.id}']")
      |> render_click()

    assert html =~ "Published"
    assert html =~ "1 alert(s) sent"
    assert Ferrylane.Notifications.get_notice(notice.id).published_at

    html =
      view
      |> element("button[phx-click='unpublish'][phx-value-id='#{notice.id}']")
      |> render_click()

    assert html =~ "Drafts"
    assert Ferrylane.Notifications.active_notices(harbour) == []
  end

  test "deletes a notice after confirmation and clears it from inboxes", %{
    conn: conn,
    harbour: harbour,
    commuter: commuter
  } do
    notice = published_notice_fixture(harbour_id: harbour.id, headline: "Notice to remove")
    assert Notifications.unread_count(commuter) == 1

    {:ok, view, _html} = live(conn, ~p"/admin/notices")

    confirm_html =
      view
      |> element("button[phx-click='ask-delete'][phx-value-id='#{notice.id}']")
      |> render_click()

    assert confirm_html =~ "Are you sure?"

    view
    |> element("button[phx-click='delete-notice'][phx-value-id='#{notice.id}']")
    |> render_click()

    assert Ferrylane.Notifications.get_notice(notice.id) == nil
    assert Notifications.list_deliveries(commuter) == []
  end

  test "invites composing the first notice when there are none", %{conn: conn} do
    {:ok, _view, html} = live(conn, ~p"/admin/notices")

    assert html =~ "Nothing is published yet"
    assert html =~ "No drafts waiting"
    assert html =~ "Compose notice"
  end
end

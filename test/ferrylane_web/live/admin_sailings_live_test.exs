defmodule FerrylaneWeb.Admin.SailingsLiveTest do
  use FerrylaneWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Ferrylane.Ferries
  alias Ferrylane.Ferries.{Sailing, Times}

  setup do
    admin = admin_fixture()
    harbour = harbour_fixture(code: "HRB", name: "Harborview Quay", utc_offset_minutes: 0)

    vessel =
      vessel_fixture(
        name: "MV Asterholm",
        operator: "Northshore Ferries",
        passenger_capacity: 240
      )

    %{admin: admin, harbour: harbour, vessel: vessel, conn: log_in_user(build_conn(), admin)}
  end

  test "lists the day's crossings with their capacity", %{
    conn: conn,
    harbour: harbour,
    vessel: vessel
  } do
    sailing_fixture(
      harbour: harbour,
      vessel: vessel,
      destination: "Kestrel Bay",
      departs_at: seconds_from_now(1_800),
      seats_taken: 96
    )

    {:ok, view, html} = live(conn, ~p"/admin/sailings")

    assert html =~ "Timetable"
    assert html =~ "Kestrel Bay"
    assert html =~ "MV Asterholm"
    assert html =~ "96 / 240"
    assert has_element?(view, "a[href='/admin/sailings/new']")
    assert has_element?(view, "a[href='/h/HRB']")
  end

  test "creates a crossing through the form and it reaches the public board", %{
    conn: conn,
    harbour: harbour,
    vessel: vessel
  } do
    {:ok, view, _html} = live(conn, ~p"/admin/sailings/new")

    params = %{
      "harbour_id" => harbour.id,
      "vessel_id" => vessel.id,
      "destination" => "Bracken Holm",
      "departs_at" => datetime_input(seconds_from_now(7_200)),
      "arrives_at" => datetime_input(seconds_from_now(9_900)),
      "status" => "scheduled",
      "seats_taken" => "42"
    }

    view |> form("form", %{"sailing" => params}) |> render_submit()

    assert_redirect(view, ~p"/admin/sailings")

    created = Repo.get_by!(Sailing, harbour_id: harbour.id, destination: "Bracken Holm")
    assert created.seats_taken == 42
    assert created.vessel_id == vessel.id

    # The crossing is visible on the public board straight away.
    {:ok, _board, board_html} = live(build_conn(), ~p"/h/HRB")
    assert board_html =~ "Bracken Holm"
  end

  test "rejects an invalid crossing with inline errors and saves nothing", %{
    conn: conn,
    harbour: harbour,
    vessel: vessel
  } do
    {:ok, view, _html} = live(conn, ~p"/admin/sailings/new")

    params = %{
      "harbour_id" => harbour.id,
      "vessel_id" => vessel.id,
      "destination" => "   ",
      "departs_at" => datetime_input(seconds_from_now(7_200)),
      "arrives_at" => datetime_input(seconds_from_now(3_600)),
      "status" => "scheduled",
      "seats_taken" => "900"
    }

    html = view |> form("form", %{"sailing" => params}) |> render_submit()

    assert html =~ "be blank"
    assert html =~ ~r/must be after the departure time/i
    assert html =~ ~r/above the vessel capacity/i
    assert Repo.aggregate(Sailing, :count) == 0
  end

  test "edits a crossing and deletes it after confirming", %{
    conn: conn,
    harbour: harbour,
    vessel: vessel
  } do
    sailing =
      sailing_fixture(
        harbour: harbour,
        vessel: vessel,
        destination: "Kestrel Bay",
        departs_at: seconds_from_now(2_400)
      )

    {:ok, view, _html} = live(conn, ~p"/admin/sailings/#{sailing.id}/edit")

    html =
      view
      |> form("form", %{
        "sailing" => %{
          "harbour_id" => harbour.id,
          "vessel_id" => vessel.id,
          "destination" => "Wickford Quay",
          "departs_at" => datetime_input(sailing.departs_at),
          "arrives_at" => datetime_input(sailing.arrives_at),
          "status" => "boarding",
          "seats_taken" => "120"
        }
      })
      |> render_submit()

    assert_redirect(view, ~p"/admin/sailings")
    assert html
    updated = Ferries.get_sailing(sailing.id)
    assert updated.destination == "Wickford Quay"
    assert updated.status == :boarding

    {:ok, index_view, _html} = live(conn, ~p"/admin/sailings")

    # Deleting asks first, then removes the row on confirmation.
    confirm_html =
      index_view
      |> element("button[phx-click='ask-delete'][phx-value-id='#{sailing.id}']")
      |> render_click()

    assert confirm_html =~ "Are you sure?"

    index_view
    |> element("button[phx-click='delete-sailing'][phx-value-id='#{sailing.id}']")
    |> render_click()

    assert Ferries.get_sailing(sailing.id) == nil
  end

  test "redirects a commuter away from the timetable" do
    commuter_conn = log_in_user(build_conn(), user_fixture())

    assert {:error, {:redirect, %{to: to}}} = live(commuter_conn, ~p"/admin/sailings")
    assert to == "/"

    # The plug-level guard also closes the plain HTTP route.
    assert redirected_to(get(commuter_conn, ~p"/admin/sailings")) == "/"
  end

  test "sends an anonymous visitor to sign in" do
    assert {:error, {:redirect, %{to: to}}} = live(build_conn(), ~p"/admin/sailings")
    assert to =~ "/sign-in"
  end

  defp datetime_input(%DateTime{} = dt) do
    dt
    |> Times.local(%{utc_offset_minutes: 0, timezone: "Etc/UTC"})
    |> Calendar.strftime("%Y-%m-%dT%H:%M")
  end
end

defmodule Ferrylane.SeedsTest do
  @moduledoc """
  The seed script is what makes the app demonstrable on first boot, so it is
  tested directly: the standard demo account must authenticate and a second run
  must not create duplicates.
  """

  use Ferrylane.DataCase, async: false

  import ExUnit.CaptureIO

  alias Ferrylane.{Accounts, Ferries, Notifications, Repo}
  alias Ferrylane.Ferries.{Harbour, Sailing, Vessel}
  alias Ferrylane.Notifications.{DelayNotice, NoticeDelivery, Subscription}

  setup do
    capture_io(fn -> Ferrylane.Seeds.run() end)

    counts = %{
      harbours: Repo.aggregate(Harbour, :count),
      vessels: Repo.aggregate(Vessel, :count),
      sailings: Repo.aggregate(Sailing, :count),
      users: Repo.aggregate(Ferrylane.Accounts.User, :count),
      subscriptions: Repo.aggregate(Subscription, :count),
      notices: Repo.aggregate(DelayNotice, :count),
      deliveries: Repo.aggregate(NoticeDelivery, :count)
    }

    %{counts: counts}
  end

  test "creates a full, believable demo dataset", %{counts: counts} do
    assert counts.harbours == 3
    assert counts.vessels == 4
    assert counts.users == 5
    assert counts.sailings >= 30
    assert counts.subscriptions >= 6
    assert counts.notices == 4

    # Three published notices, each fanned out to its harbour's subscribers.
    assert counts.deliveries == 9

    published = Notifications.list_notices(:published)
    drafts = Notifications.list_notices(:draft)
    assert length(published) == 3
    assert length(drafts) == 1

    assert Enum.all?(published, & &1.published_at)
    assert Enum.all?(drafts, &is_nil(&1.published_at))
  end

  test "the standard demo account signs in as an admin and follows every harbour" do
    assert {:ok, demo} = Accounts.authenticate("cenius@cenius.ai", "cenius")
    assert demo.role == :admin
    assert demo.username == "cenius"
    assert Notifications.subscription_count(demo) == 3
    assert Notifications.unread_count(demo) >= 1
  end

  test "seeds a commuter account that also signs in" do
    assert {:ok, commuter} = Accounts.authenticate("mara.olsson@example.com", "commuter-mara")
    assert commuter.role == :commuter
    assert Notifications.subscription_count(commuter) == 1
  end

  test "today's board is populated for every harbour" do
    for harbour <- Ferries.list_harbours() do
      board = Ferries.board(harbour)

      assert board.total > 0, "#{harbour.code} should have crossings today"
      assert Enum.all?(board.next, & &1.vessel)
    end
  end

  test "running the seed twice creates no duplicates", %{counts: before_counts} do
    capture_io(fn -> Ferrylane.Seeds.run() end)

    assert Repo.aggregate(Harbour, :count) == before_counts.harbours
    assert Repo.aggregate(Vessel, :count) == before_counts.vessels
    assert Repo.aggregate(Sailing, :count) == before_counts.sailings
    assert Repo.aggregate(Ferrylane.Accounts.User, :count) == before_counts.users
    assert Repo.aggregate(Subscription, :count) == before_counts.subscriptions
    assert Repo.aggregate(DelayNotice, :count) == before_counts.notices
    assert Repo.aggregate(NoticeDelivery, :count) == before_counts.deliveries
  end
end

defmodule Ferrylane.NotificationsTest do
  use Ferrylane.DataCase, async: false

  alias Ferrylane.Notifications
  alias Ferrylane.Notifications.NoticeDelivery

  describe "publishing a notice" do
    test "creates exactly one delivery with a rendered email copy per subscriber" do
      harbour = harbour_fixture(code: "GGG")
      subscriber_a = user_fixture()
      subscriber_b = user_fixture()
      outsider = user_fixture()

      subscription_fixture(subscriber_a, harbour)
      subscription_fixture(subscriber_b, harbour)

      notice =
        notice_fixture(
          harbour_id: harbour.id,
          severity: :major,
          headline: "Storm warning for the afternoon crossings",
          body: "Crossings after 14:00 may be cancelled at short notice."
        )

      assert {:ok, published, 2} = Notifications.publish_notice(notice)
      assert published.published_at

      deliveries = Repo.all(NoticeDelivery)
      assert length(deliveries) == 2

      assert Enum.sort(Enum.map(deliveries, & &1.user_id)) ==
               Enum.sort([subscriber_a.id, subscriber_b.id])

      delivery = Enum.find(deliveries, &(&1.user_id == subscriber_a.id))
      assert delivery.email_subject == "Delay notice: Storm warning for the afternoon crossings"
      assert delivery.email_body =~ "Storm warning for the afternoon crossings"
      assert delivery.email_body =~ harbour.name
      assert delivery.email_body =~ "Major delay"
      assert delivery.emailed_at
      refute delivery.read_at

      assert Notifications.list_deliveries(outsider) == []
      assert Notifications.unread_count(subscriber_a) == 1
    end

    test "names the affected crossing in the email copy when one is set" do
      harbour = harbour_fixture(code: "HHH")
      subscriber = user_fixture()
      subscription_fixture(subscriber, harbour)
      sailing = sailing_fixture(harbour: harbour, destination: "Bracken Holm")

      notice =
        notice_fixture(
          harbour_id: harbour.id,
          sailing_id: sailing.id,
          severity: :minor,
          headline: "Ramp maintenance at berth one",
          body: "Board by the north gate while the ramp is repaired."
        )

      assert {:ok, _notice, 1} = Notifications.publish_notice(notice)

      [delivery] = Notifications.list_deliveries(subscriber)
      assert delivery.email_body =~ "Bracken Holm"
      assert delivery.email_body =~ "Crossing"
    end

    test "is idempotent: publishing twice creates no duplicate deliveries" do
      harbour = harbour_fixture(code: "JJJ")
      subscriber = user_fixture()
      subscription_fixture(subscriber, harbour)

      notice = notice_fixture(harbour_id: harbour.id, headline: "Double publish check")

      assert {:ok, _notice, 1} = Notifications.publish_notice(notice)
      assert {:ok, _notice, 0} = Notifications.publish_notice(notice)
      assert Repo.aggregate(NoticeDelivery, :count) == 1
    end

    test "a draft creates no deliveries at all" do
      harbour = harbour_fixture(code: "KKK")
      subscriber = user_fixture()
      subscription_fixture(subscriber, harbour)

      _draft = notice_fixture(harbour_id: harbour.id, headline: "Still a draft")

      assert Repo.aggregate(NoticeDelivery, :count) == 0
      assert Notifications.list_deliveries(subscriber) == []
      assert Notifications.active_notices(harbour) == []
    end

    test "fan-out only reaches commuters subscribed to that harbour" do
      harbour = harbour_fixture(code: "LLL")
      other_harbour = harbour_fixture(code: "MMM")
      included = user_fixture()
      excluded = user_fixture()
      subscription_fixture(included, harbour)
      subscription_fixture(excluded, other_harbour)

      notice = notice_fixture(harbour_id: harbour.id, headline: "Harbour specific delay")
      assert {:ok, _notice, 1} = Notifications.publish_notice(notice)

      assert Notifications.unread_count(included) == 1
      assert Notifications.unread_count(excluded) == 0
    end
  end

  describe "the harbour board's view of notices" do
    test "shows live notices and drops them when withdrawn" do
      harbour = harbour_fixture(code: "NNN")

      notice =
        published_notice_fixture(harbour_id: harbour.id, headline: "Boarding from berth two")

      assert [active] = Notifications.active_notices(harbour)
      assert active.id == notice.id

      assert {:ok, _withdrawn} = Notifications.unpublish_notice(notice)
      assert Notifications.active_notices(harbour) == []

      assert {:ok, _republished, _alerts} = Notifications.publish_notice(notice)
      assert [active] = Notifications.active_notices(harbour)
      assert active.id == notice.id
    end

    test "deleting a notice removes it and its deliveries" do
      harbour = harbour_fixture(code: "PPP")
      subscriber = user_fixture()
      subscription_fixture(subscriber, harbour)
      notice = published_notice_fixture(harbour_id: harbour.id, headline: "Notice to be deleted")

      assert Notifications.unread_count(subscriber) == 1
      assert {:ok, _deleted} = Notifications.delete_notice(notice)

      assert Notifications.active_notices(harbour) == []
      assert Notifications.list_deliveries(subscriber) == []
      assert Repo.aggregate(NoticeDelivery, :count) == 0
    end

    test "validates the headline" do
      harbour = harbour_fixture()
      author = admin_fixture()

      assert {:error, changeset} =
               Notifications.create_notice(
                 %{
                   harbour_id: harbour.id,
                   severity: :minor,
                   headline: "   ",
                   body: "Body text here."
                 },
                 author
               )

      assert %{headline: [_ | _]} = errors_on(changeset)

      assert {:error, changeset} =
               Notifications.create_notice(
                 %{
                   harbour_id: harbour.id,
                   severity: :minor,
                   headline: String.duplicate("a", 141),
                   body: "Body text here."
                 },
                 author
               )

      assert %{headline: [message | _]} = errors_on(changeset)
      assert message =~ "140"
    end
  end

  describe "subscriptions" do
    test "toggle follows and unfollows a harbour idempotently" do
      user = user_fixture()
      harbour = harbour_fixture(code: "QQQ")

      refute Notifications.subscribed?(user, harbour)
      assert {:ok, :subscribed} = Notifications.toggle_subscription(user, harbour)
      assert Notifications.subscribed?(user, harbour)
      assert Notifications.subscription_count(user) == 1

      # Subscribing twice keeps a single row, toggling flips the state.
      assert {:ok, _subscription} = Notifications.subscribe(user, harbour)
      assert Notifications.subscription_count(user) == 1

      assert {:ok, :unsubscribed} = Notifications.toggle_subscription(user, harbour)
      refute Notifications.subscribed?(user, harbour)
      assert Notifications.subscription_count(user) == 0

      assert {:ok, :subscribed} = Notifications.toggle_subscription(user, harbour)
      assert Notifications.subscription_count(user) == 1
    end

    test "harbours_with_state reflects what the commuter follows" do
      user = user_fixture()
      followed = harbour_fixture(name: "Followed Quay")
      harbour_fixture(name: "Unfollowed Quay")
      subscription_fixture(user, followed)

      rows = Notifications.harbours_with_state(user)

      assert Enum.find(rows, &(&1.harbour.id == followed.id)).subscribed
      refute Enum.find(rows, &(&1.harbour.id != followed.id)).subscribed
    end
  end

  describe "deliveries are scoped to their owner" do
    test "marking somebody else's delivery as read reports it as missing" do
      harbour = harbour_fixture(code: "RRR")
      owner = user_fixture()
      stranger = user_fixture()
      subscription_fixture(owner, harbour)
      _notice = published_notice_fixture(harbour_id: harbour.id, headline: "Scoped delivery")

      [delivery] = Notifications.list_deliveries(owner)

      assert {:error, :not_found} = Notifications.mark_read(stranger, delivery.id)
      assert Notifications.unread_count(owner) == 1

      assert {:ok, read} = Notifications.mark_read(owner, delivery.id)
      assert read.read_at
      assert Notifications.unread_count(owner) == 0

      {unread, read_list} = Notifications.split_deliveries(Notifications.list_deliveries(owner))
      assert unread == []
      assert length(read_list) == 1
    end
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Enum.reduce(opts, message, fn {key, value}, acc ->
        String.replace(acc, "%{#{key}}", to_string(value))
      end)
    end)
  end
end

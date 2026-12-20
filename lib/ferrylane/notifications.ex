defmodule Ferrylane.Notifications do
  @moduledoc """
  Notifications context: harbour subscriptions, delay notices and the rendered
  email copy delivered to every subscribed commuter.

  Publishing is one transactional service call: the notice goes live, exactly
  one delivery (with its rendered email copy) is written per subscriber, and
  only then are the harbour, the global notice feed and each subscriber's own
  channel broadcast to.
  """

  import Ecto.Query, warn: false

  alias Ferrylane.Ferries.{Harbour, Times}
  alias Ferrylane.Notifications.{DelayNotice, EmailCopy, NoticeDelivery, Subscription}
  alias Ferrylane.Repo
  alias Ferrylane.Topics

  # ---------------------------------------------------------------------------
  # PubSub
  # ---------------------------------------------------------------------------

  def follow_notices, do: Topics.subscribe(Topics.notices())
  def follow_harbour(%Harbour{} = harbour), do: Topics.subscribe(Topics.harbour(harbour))
  def follow_harbour(code) when is_binary(code), do: Topics.subscribe(Topics.harbour(code))
  def follow_user(%{id: id}), do: Topics.subscribe(Topics.user(id))
  def unfollow_harbour(%Harbour{} = harbour), do: Topics.unsubscribe(Topics.harbour(harbour))

  # ---------------------------------------------------------------------------
  # Subscriptions
  # ---------------------------------------------------------------------------

  def list_subscriptions(%{id: user_id}) do
    Subscription
    |> where([s], s.user_id == ^user_id)
    |> order_by([s], asc: s.id)
    |> preload([:harbour])
    |> Repo.all()
  end

  def list_subscriptions(_), do: []

  def harbour_ids(%{id: user_id}) do
    Repo.all(from s in Subscription, where: s.user_id == ^user_id, select: s.harbour_id)
  end

  def harbour_ids(_), do: []

  def subscribed?(nil, _harbour), do: false

  def subscribed?(%{id: user_id}, %Harbour{id: harbour_id}) do
    Repo.exists?(
      from s in Subscription, where: s.user_id == ^user_id and s.harbour_id == ^harbour_id
    )
  end

  def subscription_count(user), do: length(harbour_ids(user))

  @doc "Subscribe a commuter to a harbour. Safe to call when already subscribed."
  def subscribe(%{id: user_id}, %Harbour{id: harbour_id}) do
    case Repo.get_by(Subscription, user_id: user_id, harbour_id: harbour_id) do
      %Subscription{} = subscription ->
        {:ok, subscription}

      nil ->
        %Subscription{}
        |> Subscription.changeset(%{user_id: user_id, harbour_id: harbour_id})
        |> Repo.insert()
    end
  end

  @doc "Unsubscribe a commuter. Safe to call when not subscribed."
  def unsubscribe(%{id: user_id}, %Harbour{id: harbour_id}) do
    case Repo.get_by(Subscription, user_id: user_id, harbour_id: harbour_id) do
      nil ->
        {:ok, :not_subscribed}

      %Subscription{} = subscription ->
        Repo.delete(subscription)
    end
  end

  def toggle_subscription(user, %Harbour{} = harbour) do
    if subscribed?(user, harbour) do
      case unsubscribe(user, harbour) do
        {:ok, _} -> {:ok, :unsubscribed}
        {:error, reason} -> {:error, reason}
      end
    else
      case subscribe(user, harbour) do
        {:ok, _} -> {:ok, :subscribed}
        {:error, reason} -> {:error, reason}
      end
    end
  end

  @doc "Every active harbour with the commuter's current follow state."
  def harbours_with_state(user) do
    subscribed = MapSet.new(harbour_ids(user))

    Harbour
    |> where([h], h.active == true)
    |> order_by([h], asc: h.name)
    |> Repo.all()
    |> Enum.map(&%{harbour: &1, subscribed: MapSet.member?(subscribed, &1.id)})
  end

  @doc "How many harbour subscriptions exist across every commuter."
  def total_subscriptions do
    Repo.aggregate(Subscription, :count)
  end

  def subscriber_count(%Harbour{id: harbour_id}) do
    Repo.aggregate(from(s in Subscription, where: s.harbour_id == ^harbour_id), :count)
  end

  # ---------------------------------------------------------------------------
  # Delay notices (admin side)
  # ---------------------------------------------------------------------------

  def list_notices(filter \\ :all) do
    DelayNotice
    |> filter_notices(filter)
    |> order_by([n], desc: n.inserted_at, desc: n.id)
    |> preload([:harbour, :sailing])
    |> Repo.all()
  end

  defp filter_notices(query, :published),
    do: where(query, [n], not is_nil(n.published_at) and is_nil(n.withdrawn_at))

  defp filter_notices(query, :draft),
    do: where(query, [n], is_nil(n.published_at) or not is_nil(n.withdrawn_at))

  defp filter_notices(query, _), do: query

  def get_notice(id) do
    case Repo.get(DelayNotice, id) do
      nil -> nil
      notice -> Repo.preload(notice, [:harbour, :sailing])
    end
  end

  def get_notice!(id), do: Repo.get!(DelayNotice, id) |> Repo.preload([:harbour, :sailing])

  def change_notice(%DelayNotice{} = notice, attrs \\ %{}),
    do: DelayNotice.changeset(notice, attrs)

  def create_notice(attrs, actor) do
    attrs = stringify(attrs)

    %DelayNotice{}
    |> DelayNotice.changeset(attrs)
    |> clear_blank_target(attrs)
    |> put_creator(actor)
    |> Repo.insert()
  end

  def update_notice(%DelayNotice{} = notice, attrs, _actor) do
    attrs = stringify(attrs)
    notice = Repo.preload(notice, [:harbour, :sailing])

    notice
    |> DelayNotice.changeset(attrs)
    |> clear_blank_target(attrs)
    |> Repo.update()
  end

  def delete_notice(%DelayNotice{} = notice) do
    notice = Repo.preload(notice, [:harbour, :sailing])

    case Repo.delete(notice) do
      {:ok, deleted} ->
        broadcast_notice_change(deleted)
        {:ok, deleted}

      other ->
        other
    end
  end

  @doc """
  Publish a notice and fan out one delivery with its rendered email copy to
  every commuter subscribed to its harbour.

  Idempotent: publishing an already-published notice creates no duplicates, and
  a draft that was never published creates no deliveries at all.
  """
  def publish_notice(%DelayNotice{id: id}) do
    notice = Repo.get!(DelayNotice, id) |> Repo.preload([:harbour, :sailing])
    now = Times.now()

    result =
      Repo.transaction(fn ->
        notice =
          if DelayNotice.published?(notice) do
            notice
          else
            notice |> DelayNotice.publish_changeset(now) |> Repo.update!()
          end

        {inserted, subscriber_ids} = fan_out(notice, now)
        {notice, inserted, subscriber_ids}
      end)

    case result do
      {:ok, {notice, inserted, subscriber_ids}} ->
        broadcast_notice(notice, subscriber_ids)
        {:ok, notice, inserted}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc "Take a notice off every board without destroying its delivery history."
  def unpublish_notice(%DelayNotice{id: id}) do
    notice = Repo.get!(DelayNotice, id) |> Repo.preload([:harbour, :sailing])

    case notice |> DelayNotice.withdraw_changeset(Times.now()) |> Repo.update() do
      {:ok, withdrawn} ->
        broadcast_notice_change(withdrawn)
        {:ok, withdrawn}

      other ->
        other
    end
  end

  defp fan_out(%DelayNotice{} = notice, now) do
    copy = EmailCopy.render(notice)

    subscriptions = Repo.all(from s in Subscription, where: s.harbour_id == ^notice.harbour_id)

    rows =
      Enum.map(subscriptions, fn subscription ->
        %{
          notice_id: notice.id,
          user_id: subscription.user_id,
          subscription_id: subscription.id,
          email_subject: copy.subject,
          email_body: copy.body,
          emailed_at: now,
          inserted_at: now,
          updated_at: now
        }
      end)

    inserted =
      case rows do
        [] ->
          0

        rows ->
          {count, _} = Repo.insert_all(NoticeDelivery, rows, on_conflict: :nothing)
          count
      end

    {inserted, Enum.map(subscriptions, & &1.user_id)}
  end

  defp broadcast_notice(%DelayNotice{} = notice, subscriber_ids) do
    Topics.broadcast(Topics.harbour(notice.harbour), {:notice_changed, notice.harbour_id})
    Topics.broadcast(Topics.notices(), {:notice_changed, notice.harbour_id})

    Enum.each(subscriber_ids, fn user_id ->
      Topics.broadcast(
        Topics.user(user_id),
        {:notice_published,
         %{
           harbour_id: notice.harbour_id,
           harbour_name: notice.harbour.name,
           headline: notice.headline,
           severity: notice.severity
         }}
      )
    end)

    :ok
  end

  defp broadcast_notice_change(%DelayNotice{harbour_id: harbour_id} = notice) do
    case notice.harbour || Repo.get(Harbour, harbour_id) do
      %Harbour{} = harbour ->
        Topics.broadcast(Topics.harbour(harbour), {:notice_changed, harbour_id})

      nil ->
        :ok
    end

    Topics.broadcast(Topics.notices(), {:notice_changed, harbour_id})
    :ok
  end

  # ---------------------------------------------------------------------------
  # Notices shown to commuters and boards
  # ---------------------------------------------------------------------------

  @doc "Live notices pinned on a harbour board, newest first."
  def active_notices(%Harbour{id: harbour_id}, limit \\ 3) do
    DelayNotice
    |> where([n], n.harbour_id == ^harbour_id)
    |> live()
    |> order_by([n], desc: n.published_at, desc: n.id)
    |> limit(^limit)
    |> preload([:harbour, :sailing])
    |> Repo.all()
  end

  @doc "Live notices for a crossing's harbour, including ones naming that crossing."
  def notices_for_sailing(%{harbour_id: harbour_id, id: sailing_id}, limit \\ 3) do
    DelayNotice
    |> where([n], n.harbour_id == ^harbour_id)
    |> live()
    |> where([n], is_nil(n.sailing_id) or n.sailing_id == ^sailing_id)
    |> order_by([n], desc: n.published_at, desc: n.id)
    |> limit(^limit)
    |> preload([:harbour, :sailing])
    |> Repo.all()
  end

  def recent_notices(limit \\ 5) do
    DelayNotice
    |> live()
    |> order_by([n], desc: n.published_at, desc: n.id)
    |> limit(^limit)
    |> preload([:harbour, :sailing])
    |> Repo.all()
  end

  defp live(query), do: where(query, [n], not is_nil(n.published_at) and is_nil(n.withdrawn_at))

  def delivery_count(%DelayNotice{id: notice_id}) do
    Repo.aggregate(from(d in NoticeDelivery, where: d.notice_id == ^notice_id), :count)
  end

  def notice_counts do
    %{
      published: Repo.aggregate(live(DelayNotice), :count),
      drafts: Repo.aggregate(filter_notices(DelayNotice, :draft), :count)
    }
  end

  # ---------------------------------------------------------------------------
  # Deliveries (commuter inbox)
  # ---------------------------------------------------------------------------

  @doc "Every delivery for a commuter: unread first, newest first."
  def list_deliveries(%{id: user_id}) do
    NoticeDelivery
    |> where([d], d.user_id == ^user_id)
    |> order_by([d], asc: is_nil(d.read_at), desc: d.emailed_at, desc: d.id)
    |> preload(notice: [:harbour, :sailing])
    |> Repo.all()
  end

  def list_deliveries(_), do: []

  def split_deliveries(deliveries) do
    Enum.split_with(deliveries, &NoticeDelivery.unread?/1)
  end

  def unread_count(%{id: user_id}) do
    Repo.aggregate(
      from(d in NoticeDelivery, where: d.user_id == ^user_id and is_nil(d.read_at)),
      :count
    )
  end

  def unread_count(_), do: 0

  @doc """
  Mark one delivery as read, scoped to its owner. A delivery that belongs to
  somebody else reports as not found, exactly like a missing row.
  """
  def mark_read(%{id: user_id}, delivery_id) do
    case Repo.get_by(NoticeDelivery, id: delivery_id, user_id: user_id) do
      nil ->
        {:error, :not_found}

      %NoticeDelivery{read_at: read_at} = delivery when not is_nil(read_at) ->
        {:ok, delivery}

      delivery ->
        delivery
        |> NoticeDelivery.read_changeset(Times.now())
        |> Repo.update()
    end
  end

  def mark_read(_user, _delivery_id), do: {:error, :not_found}

  def mark_all_read(%{id: user_id}) do
    now = Times.now()

    {count, _} =
      Repo.update_all(
        from(d in NoticeDelivery, where: d.user_id == ^user_id and is_nil(d.read_at)),
        set: [read_at: now, updated_at: now]
      )

    {:ok, count}
  end

  def mark_all_read(_), do: {:ok, 0}

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp stringify(attrs) do
    Enum.into(attrs, %{}, fn {key, value} -> {to_string(key), value} end)
  end

  # An empty select option means "no specific crossing"; nil out the association
  # instead of failing the cast, so a notice can be detached from a sailing.
  defp clear_blank_target(changeset, attrs) do
    case Map.get(attrs, "sailing_id") do
      blank when blank in ["", nil] -> Ecto.Changeset.put_change(changeset, :sailing_id, nil)
      _value -> changeset
    end
  end

  defp put_creator(changeset, %{id: user_id}),
    do: Ecto.Changeset.put_change(changeset, :created_by_id, user_id)

  defp put_creator(changeset, _actor), do: changeset
end

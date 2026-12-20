defmodule FerrylaneWeb.AlertsLive do
  @moduledoc """
  The commuter's delay-notice inbox: unread above read, each item carrying the
  exact email copy that was rendered for it, arriving live over PubSub.
  """

  use FerrylaneWeb, :live_view

  @toast_timeout 10_000

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket), do: Notifications.follow_notices()

    {:ok, socket |> assign(:page_title, "Delay alerts") |> assign(:toast, nil) |> load()}
  end

  @impl true
  def handle_event("mark-read", %{"id" => id}, socket) do
    case Notifications.mark_read(socket.assigns.current_user, parse_id(id)) do
      {:ok, _delivery} ->
        {:noreply, socket |> load() |> put_flash(:info, "Notice marked as read.")}

      {:error, :not_found} ->
        {:noreply,
         socket
         |> load()
         |> put_flash(:error, "We could not mark that notice as read. It is still unread.")}
    end
  end

  def handle_event("mark-all-read", _params, socket) do
    {:ok, count} = Notifications.mark_all_read(socket.assigns.current_user)

    message =
      case count do
        0 -> "There was nothing left to mark as read."
        count -> "Marked #{count} notices as read."
      end

    {:noreply, socket |> load() |> put_flash(:info, message)}
  end

  @impl true
  def handle_info({:notice_published, notice}, socket) do
    Process.send_after(self(), :clear_toast, @toast_timeout)
    {:noreply, socket |> assign(:toast, notice) |> load()}
  end

  def handle_info({:notice_changed, _harbour_id}, socket), do: {:noreply, load(socket)}
  def handle_info(:clear_toast, socket), do: {:noreply, assign(socket, :toast, nil)}
  def handle_info(_message, socket), do: {:noreply, socket}

  defp load(socket) do
    user = socket.assigns.current_user
    {unread, read} = user |> Notifications.list_deliveries() |> Notifications.split_deliveries()

    socket
    |> assign(:unread, unread)
    |> assign(:read, read)
    |> assign(:unread_count, length(unread))
    |> assign(:subscriptions, Notifications.list_subscriptions(user))
  end

  defp parse_id(id) when is_binary(id) do
    case Integer.parse(id) do
      {value, _rest} -> value
      :error -> nil
    end
  end

  defp parse_id(id), do: id

  @impl true
  def render(assigns) do
    ~H"""
    <div :if={@toast} class="toast-wrap">
      <.alert_toast notice={@toast} />
    </div>

    <.page_header
      kicker="Delay notices"
      title="Alerts inbox"
      lead="Every delay notice for the harbours you follow, with the email copy Ferrylane stored for you. New notices arrive here live — no reload needed."
    >
      <:actions>
        <.unread_badge count={@unread_count} />
        <button
          :if={@unread_count > 0}
          type="button"
          class="btn btn--ghost btn--small"
          phx-click="mark-all-read"
          phx-disable-with="Marking…"
        >
          Mark all as read
        </button>
        <a class="btn btn--ghost btn--small" href="/subscriptions">Manage harbours</a>
      </:actions>
    </.page_header>

    <.empty_state
      :if={@subscriptions == []}
      title="You follow no harbours yet"
      body="Subscribe to a harbour and Ferrylane will store a copy of every delay notice published for it here."
      action_href="/subscriptions"
      action_label="Choose the harbours you follow"
    />

    <div :if={@subscriptions != []}>
      <.empty_state
        :if={@unread == [] and @read == []}
        title="No delay notices yet"
        body={"You follow #{Enum.map_join(@subscriptions, ", ", & &1.harbour.name)} and everything is running to timetable. A notice published for one of them appears here within a second, with its email copy."}
        action_href={~p"/h/#{hd(@subscriptions).harbour.code}"}
        action_label={"Open the #{hd(@subscriptions).harbour.code} board"}
      />

      <section :if={@unread != []} aria-labelledby="unread-heading">
        <.section_title label="Unread" count={length(@unread)} tone="warn" />
        <h2 class="visually-hidden" id="unread-heading">Unread notices</h2>
        <.delivery_card :for={delivery <- @unread} delivery={delivery} />
      </section>

      <section :if={@read != []} aria-labelledby="read-heading">
        <.section_title label="Read" count={length(@read)} />
        <h2 class="visually-hidden" id="read-heading">Read notices</h2>
        <.delivery_card :for={delivery <- @read} delivery={delivery} />
      </section>
    </div>
    """
  end
end

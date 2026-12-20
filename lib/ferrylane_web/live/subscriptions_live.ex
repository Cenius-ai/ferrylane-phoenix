defmodule FerrylaneWeb.SubscriptionsLive do
  @moduledoc """
  A commuter's harbour subscriptions: every harbour with its current follow
  state, toggled over LiveView and persisted across sessions.
  """

  use FerrylaneWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket), do: Notifications.follow_notices()

    {:ok, socket |> assign(:page_title, "My harbour subscriptions") |> load()}
  end

  @impl true
  def handle_event("toggle", %{"id" => id}, socket) do
    user = socket.assigns.current_user

    case Ferries.get_harbour(parse_id(id)) do
      %Harbour{} = harbour ->
        {:noreply, toggle(socket, user, harbour)}

      _ ->
        {:noreply,
         socket
         |> load()
         |> put_flash(:error, "That harbour is no longer available, so nothing was changed.")}
    end
  end

  defp toggle(socket, user, harbour) do
    case Notifications.toggle_subscription(user, harbour) do
      {:ok, :subscribed} ->
        socket
        |> load()
        |> put_flash(
          :info,
          "You now follow #{harbour.name}. Delay notices will arrive in your alerts inbox."
        )

      {:ok, :unsubscribed} ->
        socket
        |> load()
        |> put_flash(:info, "You no longer follow #{harbour.name}.")

      {:error, _reason} ->
        # The switch reverts to its previous state because the list is reloaded
        # from the database, and the flash explains what happened.
        socket
        |> load()
        |> put_flash(
          :error,
          "We could not save that change, so nothing was altered. Please try again."
        )
    end
  end

  @impl true
  def handle_info({:notice_changed, _harbour_id}, socket), do: {:noreply, load(socket)}
  def handle_info(_message, socket), do: {:noreply, socket}

  defp load(socket) do
    rows = Notifications.harbours_with_state(socket.assigns.current_user)

    socket
    |> assign(:rows, rows)
    |> assign(:followed, length(Enum.filter(rows, & &1.subscribed)))
    |> assign(:busiest, busiest(rows))
  end

  defp busiest(rows) do
    rows
    |> Enum.map(&Map.put(&1, :subscribers, Notifications.subscriber_count(&1.harbour)))
    |> Enum.max_by(& &1.subscribers, fn -> nil end)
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
    <.page_header
      kicker="Delay notices"
      title="My harbour subscriptions"
      lead="Follow the harbours you cross from. When harbour operations publish a delay notice for one of them, it reaches your alerts inbox immediately and an email copy is stored with it."
    >
      <:actions>
        <.unread_badge count={@followed} label="harbours followed" />
        <a class="btn btn--ghost btn--small" href="/alerts">Open alerts inbox</a>
      </:actions>
    </.page_header>

    <.empty_state
      :if={@followed == 0 and @busiest}
      title="You follow no harbours yet"
      body={"Start with #{@busiest.harbour.name} in #{@busiest.harbour.region} — it runs the most crossings of any harbour we serve."}
      action_href={~p"/h/#{@busiest.harbour.code}"}
      action_label={"Open the #{@busiest.harbour.code} board"}
    />

    <.empty_state
      :if={@rows == []}
      title="No harbours available"
      body="Ferrylane has no active harbour boards, so there is nothing to follow yet."
    />

    <ul :if={@rows != []} class="harbour-list">
      <li :for={row <- @rows} class="harbour-row" id={"harbour-" <> to_string(row.harbour.id)}>
        <div class="harbour-row__main">
          <p class="harbour-row__code">{row.harbour.code}</p>
          <h2 class="harbour-row__name">
            <a href={~p"/h/#{row.harbour.code}"}>{row.harbour.name}</a>
          </h2>
          <p class="harbour-row__place">{row.harbour.city} · {row.harbour.region}</p>
          <p class="harbour-row__description">{row.harbour.description}</p>
        </div>

        <div class="harbour-row__side">
          <p class="harbour-row__state">
            <span class={"chip " <> if(row.subscribed, do: "chip--subscribed", else: "chip--not-subscribed")}>
              <span class="chip__glyph" aria-hidden="true">{if row.subscribed, do: "●", else: "○"}</span>
              <span>{if row.subscribed, do: "Subscribed", else: "Not subscribed"}</span>
            </span>
          </p>

          <button
            type="button"
            class={"btn btn--small " <> if(row.subscribed, do: "btn--ghost", else: "btn--primary")}
            phx-click="toggle"
            phx-value-id={row.harbour.id}
            phx-disable-with="Saving…"
            aria-label={
              if row.subscribed,
                do: "Unsubscribe from #{row.harbour.name}",
                else: "Subscribe to #{row.harbour.name}"
            }
          >
            {if row.subscribed, do: "Unsubscribe", else: "Subscribe"}
          </button>
        </div>
      </li>
    </ul>

    <p class="footnote">
      Subscription state is stored against your account, so it survives signing out and back in.
    </p>
    """
  end
end

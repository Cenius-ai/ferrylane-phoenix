defmodule FerrylaneWeb.CrossingLive do
  @moduledoc """
  One crossing in full: the vessel, its passenger capacity and current load,
  the local departure/arrival window and every notice that touches it.
  """

  use FerrylaneWeb, :live_view

  import FerrylaneWeb.UserAuth, only: [admin?: 1]

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket}
  end

  @impl true
  def handle_params(%{"code" => code, "id" => id}, _uri, socket) do
    with %Harbour{} = harbour <- Ferries.get_harbour_by_code(code),
         %Sailing{} = sailing <- Ferries.get_sailing_for_harbour(harbour, id) do
      if connected?(socket), do: Notifications.follow_harbour(harbour)

      {:noreply,
       socket
       |> assign(:harbour, harbour)
       |> assign(:sailing, sailing)
       |> assign(:notices, Notifications.notices_for_sailing(sailing))
       |> assign(
         :page_title,
         "#{sailing.destination} · #{Times.format_time(sailing.departs_at, harbour)}"
       )}
    else
      _ ->
        {:noreply,
         socket
         |> assign(:harbour, nil)
         |> assign(:sailing, nil)
         |> assign(:notices, [])
         |> assign(:harbours, Ferries.list_harbours())
         |> assign(:page_title, "Crossing not found")}
    end
  end

  def handle_params(_params, _uri, socket), do: {:noreply, socket}

  @impl true
  def handle_info({event, _payload}, socket) when event in [:sailings_changed, :notice_changed] do
    case socket.assigns[:sailing] do
      %Sailing{} ->
        sailing = Ferries.get_sailing(socket.assigns.sailing.id)

        {:noreply,
         socket
         |> assign(:sailing, sailing)
         |> assign(:notices, Notifications.notices_for_sailing(sailing))}

      _ ->
        {:noreply, socket}
    end
  end

  def handle_info(_message, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    ~H"""
    <div :if={@sailing == nil}>
      <.page_header
        kicker="Ferrylane · crossing not found"
        title="We could not find that crossing"
        lead="The crossing may have been removed from the timetable, or the link may be out of date."
      />
      <.empty_state
        :if={@harbours != []}
        title="Crossing not found"
        body="Open a harbour board to see every crossing still scheduled."
        action_href={~p"/h/#{hd(@harbours).code}"}
        action_label={"Open #{hd(@harbours).name}"}
      />
      <.empty_state
        :if={@harbours == []}
        title="No harbour boards yet"
        body="Ferrylane has no harbour boards configured."
      />
    </div>

    <div :if={@sailing}>
      <p class="breadcrumb">
        <a href={~p"/"}>Network</a>
        <span class="muted">›</span>
        <a href={~p"/h/#{@harbour.code}"}>{@harbour.name}</a>
        <span class="muted">›</span>
        <span>{Times.format_time(@sailing.departs_at, @harbour)} to {@sailing.destination}</span>
      </p>

      <.page_header
        kicker={"#{@harbour.code} · #{@harbour.city}"}
        title={"#{Times.format_time(@sailing.departs_at, @harbour)} to #{@sailing.destination}"}
        lead={"Departs #{@harbour.name} on #{Times.format_date(@sailing.departs_at, @harbour)}."}
      >
        <:actions>
          <.status_chip status={@sailing.status} />
          <a
            :if={admin?(@current_user)}
            class="btn btn--ghost btn--small"
            href={~p"/admin/sailings/#{@sailing.id}/edit"}
          >
            Edit crossing
          </a>
        </:actions>
      </.page_header>

      <.notice_banner :for={notice <- @notices} notice={notice} harbour={@harbour} />

      <section class="detail-grid">
        <article class="panel" aria-labelledby="vessel-heading">
          <h2 class="panel__title" id="vessel-heading">Vessel</h2>
          <dl class="detail-list">
            <div>
              <dt>Vessel</dt><dd>{@sailing.vessel.name}</dd>
            </div>
            <div>
              <dt>Operator</dt><dd>{@sailing.vessel.operator}</dd>
            </div>
            <div>
              <dt>Passenger capacity</dt><dd>{@sailing.vessel.passenger_capacity}</dd>
            </div>
            <div>
              <dt>Seats taken</dt><dd>{@sailing.seats_taken}</dd>
            </div>
            <div>
              <dt>Spaces left</dt><dd>{capacity(@sailing).spaces_left}</dd>
            </div>
            <div>
              <dt>Load state</dt><dd>{Ferries.load_state_label(capacity(@sailing).state)}</dd>
            </div>
          </dl>
          <p class="muted small">
            Capacity is display only. Ferrylane does not sell or reserve seats — board at the pier.
          </p>
        </article>

        <article class="panel" aria-labelledby="journey-heading">
          <h2 class="panel__title" id="journey-heading">Crossing</h2>
          <dl class="detail-list">
            <div>
              <dt>Harbour</dt><dd>{@harbour.name} ({@harbour.code})</dd>
            </div>
            <div>
              <dt>Destination</dt><dd>{@sailing.destination}</dd>
            </div>
            <div>
              <dt>Departs</dt><dd>{Times.format_time(@sailing.departs_at, @harbour)}</dd>
            </div>
            <div>
              <dt>Arrives</dt><dd>{Times.format_time(@sailing.arrives_at, @harbour)}</dd>
            </div>
            <div>
              <dt>Crossing time</dt><dd>{Sailing.duration_minutes(@sailing)} min</dd>
            </div>
            <div>
              <dt>Status</dt><dd><.status_chip status={@sailing.status} /></dd>
            </div>
          </dl>
          <.time_note harbour={@harbour} />
        </article>
      </section>

      <section class="panel" aria-labelledby="capacity-heading">
        <.section_title label="Vessel capacity" count={@sailing.vessel.passenger_capacity} />
        <h2 class="visually-hidden" id="capacity-heading">Vessel capacity</h2>
        <.capacity_bar capacity={capacity(@sailing)} vessel={@sailing.vessel.name} />
        <p class="capacity-note">{capacity_summary(capacity(@sailing))}</p>
      </section>

      <section class="panel" aria-labelledby="crossing-notices-heading">
        <.section_title label="Notices affecting this crossing" count={length(@notices)} tone="warn" />
        <h2 class="visually-hidden" id="crossing-notices-heading">Notices affecting this crossing</h2>

        <ul :if={@notices != []} class="notice-list">
          <li :for={notice <- @notices} class="notice-list__item">
            <.severity_chip severity={notice.severity} />
            <div>
              <p class="notice-list__headline">{notice.headline}</p>
              <p class="notice-list__body">{notice.body}</p>
              <p class="notice-list__meta">
                <span>{Times.format_stamp(notice.published_at, @harbour)}</span>
                <span class="muted">·</span>
                <span>{Times.relative(notice.published_at)}</span>
              </p>
            </div>
          </li>
        </ul>

        <.empty_state
          :if={@notices == []}
          title="No notices for this crossing"
          body="This crossing is running to timetable. Any notice published for it appears here automatically."
        />
      </section>
    </div>
    """
  end

  defp capacity(%Sailing{} = sailing), do: Ferries.capacity(sailing)
end

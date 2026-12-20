defmodule FerrylaneWeb.DashboardLive do
  @moduledoc """
  The operations dashboard: today's numbers at a glance, the load carried per
  harbour, the shape of the day's departures and the next crossings across the
  whole network. Everything on it is seeded, live and clickable through to the
  board it belongs to.
  """

  use FerrylaneWeb, :live_view

  @tick_ms 30_000

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Notifications.follow_notices()
      Enum.each(Ferries.list_harbours(), &Notifications.follow_harbour/1)
      schedule_tick()
    end

    {:ok, socket |> assign(:page_title, "Operations dashboard") |> refresh()}
  end

  @impl true
  def handle_info(:tick, socket) do
    schedule_tick()
    {:noreply, refresh(socket)}
  end

  def handle_info({event, _payload}, socket) when event in [:notice_changed, :sailings_changed] do
    {:noreply, refresh(socket)}
  end

  def handle_info(_message, socket), do: {:noreply, socket}

  defp schedule_tick, do: Process.send_after(self(), :tick, @tick_ms)

  defp refresh(socket), do: assign(socket, :dashboard, Ferries.dashboard())

  @impl true
  def render(assigns) do
    ~H"""
    <.page_header
      kicker="Ferrylane operations"
      title="Operations dashboard"
      lead="Today across the network: how much of every vessel is filled, when the crossings fall, and which ones leave next."
    >
      <:actions>
        <p class="live-note">
          <span class="live-note__dot" aria-hidden="true"></span> Live · updates without a reload
        </p>
        <a class="btn btn--ghost btn--small" href="/">Network overview</a>
        <a :if={admin?(@current_user)} class="btn btn--primary btn--small" href="/admin/sailings">
          Timetable
        </a>
      </:actions>
    </.page_header>

    <.empty_state
      :if={@dashboard.totals.harbours == 0}
      title="No harbour boards are configured yet"
      body="Ferrylane has no harbours, vessels or crossings to report on. Run `mix ecto.setup` to load the demo timetable."
    />

    <div :if={@dashboard.totals.harbours > 0}>
      <section class="stat-row" aria-label="Today across the network">
        <.stat
          label="Crossings today"
          value={@dashboard.totals.crossings}
          meta={"across #{@dashboard.totals.harbours} harbours"}
        />
        <.stat
          label="Still to sail"
          value={@dashboard.totals.remaining}
          meta="upcoming today"
          tone="accent"
        />
        <.stat
          label="Seats taken"
          value={@dashboard.totals.seats_taken}
          meta={"of #{@dashboard.totals.capacity} passenger spaces today"}
        />
        <.stat
          label="Average load"
          value={"#{@dashboard.totals.load.percent}%"}
          meta={Ferries.load_state_label(@dashboard.totals.load.state)}
          tone={if @dashboard.totals.load.percent >= 90, do: "warn", else: nil}
        />
        <.stat
          label="Active notices"
          value={length(@dashboard.notices)}
          meta="published by harbour operations"
          tone={if @dashboard.notices == [], do: nil, else: "warn"}
        />
        <.stat
          label="Harbour followers"
          value={@dashboard.totals.subscribers}
          meta="commuter subscriptions in place"
        />
      </section>

      <div class="panel-grid">
        <section class="panel" aria-labelledby="harbour-load-heading">
          <.section_title label="Load by harbour" count={@dashboard.totals.harbours} />
          <h2 class="visually-hidden" id="harbour-load-heading">Load by harbour</h2>

          <ul class="load-list">
            <li :for={row <- @dashboard.per_harbour} class="load-row">
              <div class="load-row__head">
                <p class="load-row__name">
                  <a href={~p"/h/#{row.harbour.code}"}>
                    <span class="load-row__code">{row.harbour.code}</span>
                    {row.harbour.name}
                  </a>
                </p>
                <p class="load-row__meta">
                  {row.crossings} crossing(s) today <span class="muted">·</span>
                  {row.remaining} still to sail
                </p>
              </div>

              <.capacity_bar capacity={row.load} />

              <p :if={row.next_departure} class="load-row__next">
                Next: {Times.format_time(row.next_departure.departs_at, row.harbour)} to {row.next_departure.destination} on {row.next_departure.vessel.name}
              </p>
              <p :if={is_nil(row.next_departure)} class="load-row__next">
                Nothing further today — see another harbour's board.
              </p>
            </li>
          </ul>
        </section>

        <section class="panel" aria-labelledby="hourly-heading">
          <.section_title label="Departures by hour" count={length(@dashboard.hourly)} />
          <h2 class="visually-hidden" id="hourly-heading">Departures by hour</h2>
          <p class="panel__lead">Every crossing today, in each harbour's local time.</p>

          <ul :if={@dashboard.hourly != []} class="hour-list">
            <li :for={bucket <- @dashboard.hourly} class="hour-row">
              <span class="hour-row__label">{bucket.label}</span>
              <span class="hour-row__count">{bucket.count}</span>
              <span class="hour-row__bar">
                <span class="hour-row__fill" style={"width: #{bucket.percent}%"}></span>
              </span>
            </li>
          </ul>

          <.empty_state
            :if={@dashboard.hourly == []}
            title="No crossings scheduled today"
            body="Nothing is timetabled for today yet. Add a crossing from the admin timetable and it appears here immediately."
            action_href={if admin?(@current_user), do: "/admin/sailings/new", else: nil}
            action_label="New crossing"
          />
        </section>
      </div>

      <section class="panel" aria-labelledby="queue-heading">
        <.section_title
          label="Next crossings across the network"
          count={length(@dashboard.next_crossings)}
        />
        <h2 class="visually-hidden" id="queue-heading">Next crossings across the network</h2>

        <div :if={@dashboard.next_crossings != []} class="table-wrap">
          <table class="data-table">
            <caption class="visually-hidden">
              The next crossings from every harbour, soonest first
            </caption>
            <thead>
              <tr>
                <th scope="col">Departs</th>
                <th scope="col">Harbour</th>
                <th scope="col">To</th>
                <th scope="col">Vessel</th>
                <th scope="col">Status</th>
                <th scope="col">Capacity</th>
              </tr>
            </thead>
            <tbody>
              <tr
                :for={{sailing, harbour} <- @dashboard.next_crossings}
                class={"row row--#{sailing.status}"}
              >
                <td data-label="Departs">
                  <a href={~p"/h/#{harbour.code}/crossings/#{sailing.id}"}>
                    {Times.format_time(sailing.departs_at, harbour)}
                  </a>
                </td>
                <td data-label="Harbour">
                  <a href={~p"/h/#{harbour.code}"}>{harbour.code}</a>
                  <span class="muted">· {harbour.name}</span>
                </td>
                <td data-label="To">{sailing.destination}</td>
                <td data-label="Vessel">{sailing.vessel.name}</td>
                <td data-label="Status"><.status_chip status={sailing.status} /></td>
                <td data-label="Capacity">
                  <.capacity_bar capacity={Ferries.capacity(sailing)} compact={true} />
                </td>
              </tr>
            </tbody>
          </table>
        </div>

        <.empty_state
          :if={@dashboard.next_crossings == []}
          title="No further crossings today"
          body="Every crossing has sailed. Tomorrow's timetable appears here as soon as it starts."
        />
      </section>

      <section class="panel" aria-labelledby="dashboard-notices-heading">
        <.section_title label="Dispatch board" count={length(@dashboard.notices)} tone="warn" />
        <h2 class="visually-hidden" id="dashboard-notices-heading">Latest delay notices</h2>

        <ul :if={@dashboard.notices != []} class="notice-list">
          <li :for={notice <- @dashboard.notices} class="notice-list__item">
            <.severity_chip severity={notice.severity} />
            <div>
              <p class="notice-list__headline">{notice.headline}</p>
              <p class="notice-list__meta">
                <a href={~p"/h/#{notice.harbour.code}"}>{notice.harbour.name}</a>
                <span class="muted">·</span>
                <span>{Times.format_stamp(notice.published_at, notice.harbour)}</span>
                <span class="muted">·</span>
                <span>{Times.relative(notice.published_at)}</span>
                <span :if={notice.sailing}>
                  <span class="muted">·</span>
                  affects {notice.sailing.destination} at {Times.format_time(
                    notice.sailing.departs_at,
                    notice.harbour
                  )}
                </span>
              </p>
            </div>
          </li>
        </ul>

        <.empty_state
          :if={@dashboard.notices == []}
          title="Nothing on the dispatch board"
          body="No delay notices are in force. Publish one from the admin notices screen and it appears here and on every subscriber's board at once."
        />
      </section>
    </div>
    """
  end

  defp admin?(%{role: :admin}), do: true
  defp admin?(_), do: false
end

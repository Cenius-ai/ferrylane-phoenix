defmodule FerrylaneWeb.NetworkLive do
  @moduledoc """
  The network overview — this product's dashboard. Every harbour with its next
  crossings, the day's totals and the notices currently in force, updating live.
  """

  use FerrylaneWeb, :live_view

  @tick_ms 30_000

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Notifications.follow_notices()
      schedule_tick()
    end

    {:ok,
     socket
     |> assign(:page_title, "Live departure overview")
     |> assign(:overview, Ferries.overview())}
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

  defp refresh(socket), do: assign(socket, :overview, Ferries.overview())

  defp alternative_harbour(boards, current) do
    Enum.find(boards, &(&1.harbour.id != current.harbour.id)) || current
  end

  @impl true
  def render(assigns) do
    ~H"""
    <.page_header
      kicker="Ferrylane network"
      title="Live departure overview"
      lead="Every harbour we serve, with its next crossings, vessel capacity and the delay notices in force right now."
    >
      <:actions>
        <p class="live-note">
          <span class="live-note__dot" aria-hidden="true"></span> Live · updates without a reload
        </p>
      </:actions>
    </.page_header>

    <.empty_state
      :if={@overview.boards == []}
      title="No harbours are configured yet"
      body="Ferrylane has no harbour boards to show. Run `mix ecto.setup` to load the demo timetable."
    />

    <div :if={@overview.boards != []}>
      <section class="stat-row" aria-label="Today across the network">
        <.stat
          label="Crossings today"
          value={@overview.totals.crossings}
          meta={"across #{@overview.totals.harbour_count} harbours"}
        />
        <.stat
          label="Still to sail"
          value={@overview.totals.remaining}
          meta="upcoming today"
          tone="accent"
        />
        <.stat label="Already sailed" value={@overview.totals.departed} meta="today" />
        <.stat
          label="Passengers aboard"
          value={@overview.totals.passengers}
          meta="seats taken on today's crossings"
        />
        <.stat
          label="Active notices"
          value={length(@overview.notices)}
          meta="published by harbour operations"
          tone={if @overview.notices == [], do: nil, else: "warn"}
        />
      </section>

      <section class="board-grid" aria-labelledby="boards-heading">
        <.section_title label="Harbour boards" count={length(@overview.boards)} />
        <h2 class="visually-hidden" id="boards-heading">Harbour boards</h2>

        <article :for={board <- @overview.boards} class="panel board-card">
          <header class="board-card__head">
            <div>
              <p class="board-card__code">{board.harbour.code}</p>
              <h3 class="board-card__name">
                <a href={~p"/h/#{board.harbour.code}"}>{board.harbour.name}</a>
              </h3>
              <p class="board-card__place">{board.harbour.city}, {board.harbour.region}</p>
            </div>
            <p class="board-card__meta">
              {length(board.next) + length(board.later)} still to sail
            </p>
          </header>

          <p :if={board.notices != []} class="board-card__notice">
            <.severity_chip severity={hd(board.notices).severity} />
            <span>{hd(board.notices).headline}</span>
          </p>

          <div :if={board.next != []} class="table-wrap">
            <table class="data-table data-table--compact">
              <caption class="visually-hidden">
                Next crossings from {board.harbour.name}
              </caption>
              <thead>
                <tr>
                  <th scope="col">Departs</th>
                  <th scope="col">To</th>
                  <th scope="col">Vessel</th>
                  <th scope="col">Status</th>
                  <th scope="col">Capacity</th>
                </tr>
              </thead>
              <tbody>
                <tr :for={sailing <- Enum.take(board.next, 3)}>
                  <td data-label="Departs">
                    <a href={~p"/h/#{board.harbour.code}/crossings/#{sailing.id}"}>
                      {Times.format_time(sailing.departs_at, board.harbour)}
                    </a>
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
            :if={board.next == []}
            title="No crossings left today"
            body={"#{board.harbour.name} has finished for today. Another harbour may still have crossings."}
            action_href={~p"/h/#{alternative_harbour(@overview.boards, board).harbour.code}"}
            action_label={"Open #{alternative_harbour(@overview.boards, board).harbour.name}"}
          />

          <footer class="board-card__foot">
            <a class="btn btn--ghost btn--small" href={~p"/h/#{board.harbour.code}"}>
              Open {@overview.boards |> Enum.map(& &1.harbour.code) |> then(fn _ -> "board" end)}
            </a>
            <span class="muted">Times in local harbour time</span>
          </footer>
        </article>
      </section>

      <section class="panel" aria-labelledby="notices-heading">
        <.section_title label="Latest delay notices" count={length(@overview.notices)} tone="warn" />
        <h2 class="visually-hidden" id="notices-heading">Latest delay notices</h2>

        <ul :if={@overview.notices != []} class="notice-list">
          <li :for={notice <- @overview.notices} class="notice-list__item">
            <.severity_chip severity={notice.severity} />
            <div>
              <p class="notice-list__headline">{notice.headline}</p>
              <p class="notice-list__meta">
                <a href={~p"/h/#{notice.harbour.code}"}>{notice.harbour.name}</a>
                <span class="muted">·</span>
                <span>{Times.format_stamp(notice.published_at, notice.harbour)}</span>
                <span class="muted">·</span>
                <span>{Times.relative(notice.published_at)}</span>
              </p>
            </div>
          </li>
        </ul>

        <.empty_state
          :if={@overview.notices == []}
          title="No delay notices in force"
          body="Every harbour is running to timetable. A notice published by harbour operations appears here within a second."
        />
      </section>
    </div>
    """
  end
end

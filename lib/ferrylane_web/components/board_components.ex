defmodule FerrylaneWeb.Components.Board do
  @moduledoc "Departure-board pieces: status chips, notice banners, switchers and rows."

  use FerrylaneWeb, :components

  import FerrylaneWeb.Components.CapacityBar, only: [capacity_bar: 1]
  import FerrylaneWeb.CoreComponents, only: [empty_state: 1, section_title: 1]

  attr :status, :atom, required: true

  def status_chip(assigns) do
    ~H"""
    <span class={"chip chip--#{@status}"}>
      <span class="chip__glyph" aria-hidden="true">{Sailing.status_glyph(@status)}</span>
      <span>{Sailing.status_label(@status)}</span>
    </span>
    """
  end

  attr :severity, :atom, required: true

  def severity_chip(assigns) do
    ~H"""
    <span class={"chip chip--severity-#{@severity}"}>
      <span class="chip__glyph" aria-hidden="true">{DelayNotice.severity_glyph(@severity)}</span>
      <span>{DelayNotice.severity_label(@severity)}</span>
    </span>
    """
  end

  attr :notice, :map, required: true
  attr :harbour, :map, required: true

  def notice_banner(assigns) do
    ~H"""
    <aside class={"notice-banner notice-banner--#{@notice.severity}"} role="status">
      <div class="notice-banner__head">
        <.severity_chip severity={@notice.severity} />
        <p class="notice-banner__headline">{@notice.headline}</p>
      </div>
      <p class="notice-banner__body">{@notice.body}</p>
      <p class="notice-banner__meta">
        <span>{Times.format_stamp(@notice.published_at, @harbour)}</span>
        <span class="muted">·</span>
        <span>{Times.relative(@notice.published_at)}</span>
        <span :if={@notice.sailing} class="muted">·</span>
        <span :if={@notice.sailing}>
          affects {@notice.sailing.destination} at {Times.format_time(
            @notice.sailing.departs_at,
            @harbour
          )}
        </span>
      </p>
    </aside>
    """
  end

  attr :harbours, :list, required: true
  attr :current, :map, default: nil

  def harbour_switcher(assigns) do
    ~H"""
    <nav class="switcher" aria-label="Harbour boards">
      <span class="switcher__label">Boards</span>
      <ul class="switcher__list">
        <li :for={harbour <- @harbours}>
          <a
            class={"switcher__item" <> if(active?(@current, harbour), do: " switcher__item--active", else: "")}
            href={~p"/h/#{harbour.code}"}
            aria-current={if active?(@current, harbour), do: "page", else: nil}
          >
            <span class="switcher__code">{harbour.code}</span>
            <span class="switcher__name">{harbour.name}</span>
          </a>
        </li>
      </ul>
    </nav>
    """
  end

  defp active?(nil, _harbour), do: false
  defp active?(current, harbour), do: current.id == harbour.id

  attr :sailing, :map, required: true
  attr :harbour, :map, required: true

  def sailing_row(assigns) do
    ~H"""
    <tr class={"row row--#{@sailing.status}"}>
      <td data-label="Departs" class="cell cell--time">
        <a class="time-link" href={~p"/h/#{@harbour.code}/crossings/#{@sailing.id}"}>
          {Times.format_time(@sailing.departs_at, @harbour)}
        </a>
      </td>
      <td data-label="To" class="cell">{@sailing.destination}</td>
      <td data-label="Vessel" class="cell">
        <span class="cell__strong">{@sailing.vessel.name}</span>
        <span class="muted"> · {@sailing.vessel.operator}</span>
      </td>
      <td data-label="Status" class="cell"><.status_chip status={@sailing.status} /></td>
      <td data-label="Capacity" class="cell">
        <.capacity_bar capacity={Ferries.capacity(@sailing)} compact={true} />
      </td>
    </tr>
    """
  end

  attr :title, :string, required: true
  attr :hint, :string, default: nil
  attr :sailings, :list, required: true
  attr :harbour, :map, required: true
  attr :empty_title, :string, required: true
  attr :empty_body, :string, required: true
  attr :empty_action_href, :string, default: nil
  attr :empty_action_label, :string, default: nil

  def departures_section(assigns) do
    ~H"""
    <section class="board-section">
      <.section_title label={@title} count={length(@sailings)} />
      <p :if={@hint} class="board-section__hint">{@hint}</p>

      <div :if={@sailings != []} class="table-wrap">
        <table class="data-table">
          <caption class="visually-hidden">{@title} for {@harbour.name}</caption>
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
            <.sailing_row :for={sailing <- @sailings} sailing={sailing} harbour={@harbour} />
          </tbody>
        </table>
      </div>

      <.empty_state
        :if={@sailings == []}
        title={@empty_title}
        body={@empty_body}
        action_href={@empty_action_href}
        action_label={@empty_action_label}
      />
    </section>
    """
  end
end

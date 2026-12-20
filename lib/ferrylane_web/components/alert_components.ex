defmodule FerrylaneWeb.Components.Alerts do
  @moduledoc "Commuter inbox pieces: delivery cards with their stored email copy."

  use FerrylaneWeb, :components

  import FerrylaneWeb.Components.Board, only: [severity_chip: 1]

  attr :delivery, :map, required: true

  def delivery_card(assigns) do
    assigns = Map.put(assigns, :notice, assigns.delivery.notice)
    assigns = Map.put(assigns, :harbour, assigns.notice.harbour)

    ~H"""
    <article class={"delivery" <> if(NoticeDelivery.read?(@delivery), do: " delivery--read", else: " delivery--unread")}>
      <header class="delivery__head">
        <.severity_chip severity={@notice.severity} />
        <h3 class="delivery__headline">{@notice.headline}</h3>
        <p class="delivery__meta">
          <a href={~p"/h/#{@harbour.code}"}>{@harbour.name}</a>
          <span class="muted">·</span>
          <span>{Times.format_stamp(@delivery.emailed_at, @harbour)}</span>
          <span class="muted">·</span>
          <span>{Times.relative(@delivery.emailed_at)}</span>
          <span :if={@delivery.read_at} class="chip chip--read">
            <span class="chip__glyph" aria-hidden="true">✓</span><span>Read</span>
          </span>
          <span :if={is_nil(@delivery.read_at)} class="chip chip--unread">
            <span class="chip__glyph" aria-hidden="true">•</span><span>Unread</span>
          </span>
        </p>
      </header>

      <p class="delivery__body">{@notice.body}</p>

      <p :if={@notice.sailing} class="delivery__affected">
        Affects the crossing to {@notice.sailing.destination} at {Times.format_time(
          @notice.sailing.departs_at,
          @harbour
        )}
      </p>

      <details class="email-copy">
        <summary class="email-copy__summary">Email copy stored for you</summary>
        <p class="email-copy__field">
          <span class="email-copy__label">Subject</span>
          <code>{@delivery.email_subject}</code>
        </p>
        <pre class="email-copy__body" tabindex="0">{@delivery.email_body}</pre>
      </details>

      <footer class="delivery__actions">
        <button
          :if={is_nil(@delivery.read_at)}
          type="button"
          class="btn btn--small btn--primary"
          phx-click="mark-read"
          phx-value-id={@delivery.id}
          phx-disable-with="Marking…"
        >
          Mark as read
        </button>
        <a class="btn btn--small btn--ghost" href={~p"/h/#{@harbour.code}"}>
          Open {@harbour.code} board
        </a>
      </footer>
    </article>
    """
  end

  attr :notice, :map, required: true

  def alert_toast(assigns) do
    ~H"""
    <div class={"alert-toast alert-toast--#{@notice.severity}"} role="alert" aria-live="assertive">
      <p class="alert-toast__title">
        New {String.downcase(DelayNotice.severity_label(@notice.severity))} for {@notice.harbour_name}
      </p>
      <p class="alert-toast__body">{@notice.headline}</p>
    </div>
    """
  end

  attr :count, :integer, default: 0
  attr :label, :string, default: "unread"

  def unread_badge(assigns) do
    ~H"""
    <span :if={@count > 0} class="badge badge--unread">
      {@count} {@label}<span class="visually-hidden"> notices</span>
    </span>
    <span :if={@count == 0} class="badge badge--clear">Inbox clear</span>
    """
  end
end

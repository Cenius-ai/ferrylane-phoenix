defmodule FerrylaneWeb.Layouts do
  @moduledoc """
  The root document and the application shell.

  Layouts read their assigns through `value/3` because the same component is
  rendered from LiveViews (assigns map) and from controllers (conn assigns).
  """

  use FerrylaneWeb, :html

  import FerrylaneWeb.UserAuth, only: [admin?: 1, display_name: 1]

  @default_title "Ferrylane · live harbour departure boards"

  def root(assigns) do
    ~H"""
    <!DOCTYPE html>
    <html lang="en">
      <.document_head page_title={value(assigns, :page_title)} />
      <body>
        <a class="skip-link" href="#main">Skip to main content</a>
        {@inner_content}
      </body>
    </html>
    """
  end

  def app(assigns) do
    assigns =
      Map.merge(assigns, %{
        current_user: value(assigns, :current_user),
        unread_count: value(assigns, :unread_count, 0),
        subscription_count: value(assigns, :subscription_count, 0),
        flash: value(assigns, :flash, %{})
      })

    ~H"""
    <.app_header
      current_user={@current_user}
      unread_count={@unread_count}
      subscription_count={@subscription_count}
    />
    <main id="main" class="app-main">
      <.flash_group flash={@flash} />
      {@inner_content}
    </main>
    <.app_footer />
    """
  end

  @doc "Full, styled error document — used by `FerrylaneWeb.ErrorHTML`."
  def error_page(assigns) do
    ~H"""
    <!DOCTYPE html>
    <html lang="en">
      <.document_head page_title={value(assigns, :page_title, "Something went wrong")} />
      <body>
        <a class="skip-link" href="#main">Skip to main content</a>
        <header class="app-header">
          <div class="app-header__inner">
            <.wordmark />
          </div>
        </header>
        <main id="main" class="app-main">
          <section class="panel empty" aria-labelledby="error-title">
            <p class="panel__kicker">Error {@status}</p>
            <h1 class="empty__title" id="error-title">{@title}</h1>
            <p class="empty__body">{@message}</p>
            <div class="empty__actions">
              <a class="btn btn--primary" href="/">Back to the departure boards</a>
              <a class="btn btn--ghost" href="/sign-in">Sign in</a>
            </div>
          </section>
        </main>
        <.app_footer />
      </body>
    </html>
    """
  end

  # ---------------------------------------------------------------------------
  # Shell pieces
  # ---------------------------------------------------------------------------

  attr :page_title, :string, default: nil

  def document_head(assigns) do
    ~H"""
    <head>
      <meta charset="utf-8" />
      <meta name="viewport" content="width=device-width, initial-scale=1" />
      <meta name="csrf-token" content={Plug.CSRFProtection.get_csrf_token()} />
      <meta
        name="description"
        content="Ferrylane: live ferry departure boards, vessel capacity and delay notices for every harbour we serve."
      />
      <title>{document_title(@page_title)}</title>
      <link rel="icon" href="/favicon.svg" type="image/svg+xml" />
      <link rel="stylesheet" href="/css/app.css" />
      <script defer src="/js/phoenix.min.js">
      </script>
      <script defer src="/js/phoenix_live_view.min.js">
      </script>
      <script defer src="/js/app.js">
      </script>
    </head>
    """
  end

  attr :current_user, :map, default: nil
  attr :unread_count, :integer, default: 0
  attr :subscription_count, :integer, default: 0

  def app_header(assigns) do
    ~H"""
    <header class="app-header">
      <div class="app-header__inner">
        <.wordmark />

        <nav class="app-nav" aria-label="Primary">
          <a class="app-nav__link" href="/dashboard">Dashboard</a>
          <a class="app-nav__link" href="/">Network</a>
          <a :if={@current_user} class="app-nav__link" href="/subscriptions">
            Subscriptions<span class="app-nav__count">·{@subscription_count}</span>
          </a>
          <a :if={@current_user} class="app-nav__link" href="/alerts">
            Alerts
            <span :if={@unread_count > 0} class="app-nav__badge">
              {@unread_count}<span class="visually-hidden"> unread</span>
            </span>
          </a>
          <a :if={admin?(@current_user)} class="app-nav__link" href="/admin/sailings">Timetable</a>
          <a :if={admin?(@current_user)} class="app-nav__link" href="/admin/notices">Notices</a>
        </nav>

        <div class="app-header__session">
          <span :if={@current_user} class="session__who">
            {display_name(@current_user)}
            <span class="muted">· {@current_user.role}</span>
          </span>
          <a :if={@current_user} class="btn btn--ghost btn--small" href="/sign-out">Sign out</a>
          <a :if={is_nil(@current_user)} class="btn btn--ghost btn--small" href="/sign-in">Sign in</a>
          <a :if={is_nil(@current_user)} class="btn btn--primary btn--small" href="/register">
            Create account
          </a>
        </div>
      </div>
    </header>
    """
  end

  def wordmark(assigns) do
    ~H"""
    <a class="wordmark" href="/">
      <svg
        class="wordmark__glyph"
        viewBox="0 0 24 24"
        width="22"
        height="22"
        aria-hidden="true"
        focusable="false"
      >
        <path d="M3 13.5h18l-1.8 5.5H4.8z" fill="currentColor" />
        <path d="M12 3.2v7.8M7.5 6.4h9" stroke="currentColor" stroke-width="1.8" fill="none" />
        <path d="M2 21.5h20" stroke="currentColor" stroke-width="1.8" fill="none" />
      </svg>
      <span class="wordmark__text">Ferrylane</span>
      <span class="wordmark__tag">live boards</span>
    </a>
    """
  end

  def app_footer(assigns) do
    ~H"""
    <footer class="app-footer">
      <p>
        Ferrylane — departure boards, vessel capacity and delay notices. Times are shown in each
        harbour's local time; capacity is indicative and no seats are sold here.
      </p>
      <p class="app-footer__meta">
        Operated by the Ferrylane harbour group · <a href="/health">service status</a>
      </p>
    </footer>
    """
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  @doc "Reads a layout assign from either a LiveView assigns map or a conn's assigns."
  def value(assigns, key, default \\ nil) do
    case Map.get(assigns, key) do
      nil -> Map.get(Map.get(assigns, :assigns, %{}) || %{}, key) || default
      value -> value
    end
  end

  defp document_title(nil), do: @default_title
  defp document_title(title), do: "#{title} · Ferrylane"
end

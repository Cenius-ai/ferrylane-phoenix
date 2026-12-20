defmodule FerrylaneWeb.Router do
  use FerrylaneWeb, :router

  import FerrylaneWeb.UserAuth

  @content_security_policy [
                             "default-src 'self'",
                             "base-uri 'self'",
                             "frame-ancestors 'none'",
                             "object-src 'none'",
                             "img-src 'self' data:",
                             # Every script is an external file served from this origin — no inline JS.
                             "script-src 'self'",
                             # Capacity bars render data-driven widths through style attributes.
                             "style-src 'self' 'unsafe-inline'",
                             "font-src 'self'",
                             "connect-src 'self' ws: wss:",
                             "form-action 'self'"
                           ]
                           |> Enum.join("; ")

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_flash
    plug :protect_from_forgery
    plug :put_secure_browser_headers, %{"content-security-policy" => @content_security_policy}
    plug :put_root_layout, html: {FerrylaneWeb.Layouts, :root}
    plug :put_layout, html: {FerrylaneWeb.Layouts, :app}
    plug :fetch_current_user
  end

  pipeline :require_authenticated do
    plug :require_authenticated_user
  end

  pipeline :require_admin do
    plug :require_authenticated_user
    plug :require_admin_user
  end

  # ---------------------------------------------------------------------------
  # Session and registration (plain HTML forms, so they work without JS)
  # ---------------------------------------------------------------------------

  scope "/", FerrylaneWeb do
    pipe_through :browser

    get "/health", HealthController, :show

    get "/sign-in", SessionController, :new
    post "/sign-in", SessionController, :create
    delete "/sign-out", SessionController, :delete
    # The header link uses GET so it also works from inside a LiveView page,
    # where the session's CSRF token is not available to the renderer.
    get "/sign-out", SessionController, :delete

    get "/register", RegistrationController, :new
    post "/register", RegistrationController, :create
  end

  # ---------------------------------------------------------------------------
  # Public boards
  # ---------------------------------------------------------------------------

  scope "/", FerrylaneWeb do
    pipe_through :browser

    live_session :public, on_mount: [{FerrylaneWeb.UserAuth, :mount_current_user}] do
      live "/", NetworkLive, :index
      live "/dashboard", DashboardLive, :index
      live "/h/:code", BoardLive, :show
      live "/h/:code/crossings/:id", CrossingLive, :show
    end
  end

  # ---------------------------------------------------------------------------
  # Commuter screens
  # ---------------------------------------------------------------------------

  scope "/", FerrylaneWeb do
    pipe_through [:browser, :require_authenticated]

    live_session :commuter, on_mount: [{FerrylaneWeb.UserAuth, :require_authenticated}] do
      live "/subscriptions", SubscriptionsLive, :index
      live "/alerts", AlertsLive, :index
    end
  end

  # ---------------------------------------------------------------------------
  # Harbour operations admin
  # ---------------------------------------------------------------------------

  scope "/", FerrylaneWeb do
    pipe_through [:browser, :require_admin]

    live_session :admin,
      on_mount: [
        {FerrylaneWeb.UserAuth, :require_authenticated},
        {FerrylaneWeb.UserAuth, :require_admin}
      ] do
      live "/admin/sailings", Admin.SailingsLive, :index
      live "/admin/sailings/new", Admin.SailingsLive, :new
      live "/admin/sailings/:id/edit", Admin.SailingsLive, :edit

      live "/admin/notices", Admin.NoticesLive, :index
      live "/admin/notices/new", Admin.NoticesLive, :new
      live "/admin/notices/:id/edit", Admin.NoticesLive, :edit
    end
  end
end

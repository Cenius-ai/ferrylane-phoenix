defmodule FerrylaneWeb do
  @moduledoc """
  Entry point for the web layer: the `use` macros that assemble controllers,
  LiveViews and HTML modules, plus the shared component imports.
  """

  defmacro __using__(which) when is_atom(which) do
    apply(__MODULE__, which, [])
  end

  def static_paths, do: ~w(css js images favicon.svg favicon.ico robots.txt)

  def router do
    quote do
      use Phoenix.Router, helpers: false

      import Plug.Conn
      import Phoenix.Controller
      import Phoenix.LiveView.Router
    end
  end

  def controller do
    quote do
      use Phoenix.Controller, formats: [:html, :json]

      import Plug.Conn

      unquote(html_helpers())
    end
  end

  def live_view do
    quote do
      use Phoenix.LiveView, layout: {FerrylaneWeb.Layouts, :app}

      unquote(html_helpers())
    end
  end

  def html do
    quote do
      use Phoenix.Component

      unquote(html_helpers())
    end
  end

  @doc "Shared setup for standalone component modules (no LiveView, no layout)."
  def components do
    quote do
      use Phoenix.Component

      use Phoenix.VerifiedRoutes,
        endpoint: FerrylaneWeb.Endpoint,
        router: FerrylaneWeb.Router,
        statics: FerrylaneWeb.static_paths()

      alias Ferrylane.Ferries
      alias Ferrylane.Ferries.{Harbour, Sailing, Times, Vessel}
      alias Ferrylane.Notifications
      alias Ferrylane.Notifications.{DelayNotice, NoticeDelivery}
    end
  end

  defp html_helpers do
    quote do
      import FerrylaneWeb.CoreComponents
      import FerrylaneWeb.Components.Admin
      import FerrylaneWeb.Components.Alerts
      import FerrylaneWeb.Components.Board
      import FerrylaneWeb.Components.CapacityBar

      alias Ferrylane.Accounts
      alias Ferrylane.Accounts.User
      alias Ferrylane.Ferries
      alias Ferrylane.Ferries.{Harbour, Sailing, Times, Vessel}
      alias Ferrylane.Notifications
      alias Ferrylane.Notifications.{DelayNotice, NoticeDelivery, Subscription}
      alias FerrylaneWeb.Layouts

      use Phoenix.VerifiedRoutes,
        endpoint: FerrylaneWeb.Endpoint,
        router: FerrylaneWeb.Router,
        statics: FerrylaneWeb.static_paths()
    end
  end
end

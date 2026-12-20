defmodule FerrylaneWeb.UserAuth do
  @moduledoc """
  Session auth for Ferrylane.

  One signed, httpOnly session cookie holds the user id. Controllers are guarded
  by plugs and LiveViews by `on_mount` hooks, so an admin route (or an admin
  LiveView event) is closed to a commuter server-side — never only in a template.
  """

  import Phoenix.Controller, only: [put_flash: 3, redirect: 2]
  import Phoenix.LiveView, only: [attach_hook: 4, connected?: 1]
  import Plug.Conn

  alias Ferrylane.Accounts
  alias Ferrylane.Accounts.User
  alias Ferrylane.Notifications
  alias FerrylaneWeb.Endpoint

  @session_key :user_id

  # ---------------------------------------------------------------------------
  # Session helpers
  # ---------------------------------------------------------------------------

  def log_in_user(conn, %User{id: id}) do
    conn
    |> renew_session()
    |> put_session(@session_key, id)
    |> put_session(:live_socket_id, "users_sessions:#{id}")
  end

  def log_out_user(conn) do
    if user_id = get_session(conn, @session_key) do
      Endpoint.broadcast("users_sessions:#{user_id}", "disconnect", %{})
    end

    conn
    |> renew_session()
    |> delete_session(@session_key)
  end

  defp renew_session(conn) do
    # Rotate the session on every sign-in/sign-out so a fixed session id cannot
    # be replayed across the auth boundary.
    Plug.CSRFProtection.delete_csrf_token()

    conn
    |> configure_session(renew: true)
    |> clear_session()
  end

  def home_for(%User{role: :admin}), do: "/admin/sailings"
  def home_for(%User{}), do: "/subscriptions"
  def home_for(_), do: "/"

  def display_name(%User{display_name: name}) when is_binary(name) and name != "", do: name
  def display_name(%User{username: username}), do: username
  def display_name(_), do: "commuter"

  def admin?(%User{role: :admin}), do: true
  def admin?(_), do: false

  @doc "Only same-origin paths are accepted as post-login destinations."
  def return_to(nil), do: nil
  def return_to(""), do: nil
  def return_to("//" <> _), do: nil
  def return_to("/" <> _ = path), do: path
  def return_to(_), do: nil

  # ---------------------------------------------------------------------------
  # Plugs
  # ---------------------------------------------------------------------------

  def fetch_current_user(conn, _opts) do
    user = load_user(get_session(conn, @session_key))

    conn
    |> assign(:current_user, user)
    |> assign(:unread_count, Notifications.unread_count(user))
    |> assign(:subscription_count, Notifications.subscription_count(user))
  end

  def require_authenticated_user(conn, _opts) do
    case conn.assigns[:current_user] do
      %User{} ->
        conn

      nil ->
        conn
        |> put_flash(:error, "Sign in to open that page.")
        |> redirect(to: "/sign-in?return_to=#{conn.request_path}")
        |> halt()
    end
  end

  def require_admin_user(conn, _opts) do
    case conn.assigns[:current_user] do
      %User{role: :admin} ->
        conn

      %User{} ->
        conn
        |> put_flash(:error, "Timetable and notices are for harbour operations admins.")
        |> redirect(to: "/")
        |> halt()

      nil ->
        conn
        |> put_flash(:error, "Sign in as a harbour operations admin to continue.")
        |> redirect(to: "/sign-in?return_to=#{conn.request_path}")
        |> halt()
    end
  end

  defp load_user(nil), do: nil
  defp load_user(user_id), do: Accounts.get_user(user_id)

  # ---------------------------------------------------------------------------
  # LiveView hooks
  # ---------------------------------------------------------------------------

  def on_mount(:mount_current_user, _params, session, socket) do
    {:cont, assign_user(socket, session)}
  end

  def on_mount(:require_authenticated, _params, session, socket) do
    socket = assign_user(socket, session)

    case socket.assigns.current_user do
      %User{} = user ->
        {:cont, watch_notice_deliveries(socket, user)}

      nil ->
        {:halt,
         socket
         |> Phoenix.LiveView.put_flash(:error, "Sign in to open that page.")
         |> Phoenix.LiveView.redirect(to: "/sign-in")}
    end
  end

  def on_mount(:require_admin, _params, _session, socket) do
    case socket.assigns.current_user do
      %User{role: :admin} ->
        {:cont, socket}

      %User{} ->
        {:halt,
         socket
         |> Phoenix.LiveView.put_flash(
           :error,
           "Timetable and notices are for harbour operations admins."
         )
         |> Phoenix.LiveView.redirect(to: "/")}

      nil ->
        {:halt,
         socket
         |> Phoenix.LiveView.put_flash(
           :error,
           "Sign in as a harbour operations admin to continue."
         )
         |> Phoenix.LiveView.redirect(to: "/sign-in")}
    end
  end

  defp assign_user(socket, session) do
    user = load_user(session["user_id"])

    socket
    |> Phoenix.Component.assign(:current_user, user)
    |> Phoenix.Component.assign(:unread_count, Notifications.unread_count(user))
    |> Phoenix.Component.assign(:subscription_count, Notifications.subscription_count(user))
  end

  # Keeps the header unread badge honest on every signed-in screen: a notice
  # published for the commuter's harbours bumps the badge with no reload.
  defp watch_notice_deliveries(socket, user) do
    if connected?(socket) do
      Notifications.follow_user(user)

      attach_hook(socket, :unread_badge, :handle_info, fn
        {:notice_published, _notice}, socket ->
          {:cont, Phoenix.Component.update(socket, :unread_count, &(&1 + 1))}

        {:notice_changed, _harbour_id}, socket ->
          current = socket.assigns[:current_user]

          {:cont,
           Phoenix.Component.assign(socket, :unread_count, Notifications.unread_count(current))}

        _other, socket ->
          {:cont, socket}
      end)
    else
      socket
    end
  end
end

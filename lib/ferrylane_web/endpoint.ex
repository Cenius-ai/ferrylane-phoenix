defmodule FerrylaneWeb.Endpoint do
  use Phoenix.Endpoint, otp_app: :ferrylane

  # Plain-HTTP preview: the session cookie is signed and httpOnly but must not
  # be marked secure, otherwise the browser drops it and every signed-in page
  # bounces back to the sign-in form.
  @session_options [
    store: :cookie,
    key: "_ferrylane_key",
    signing_salt: "ferrylane-dev-session-salt",
    same_site: "Lax",
    http_only: true,
    secure: false
  ]

  socket "/live", Phoenix.LiveView.Socket,
    websocket: [connect_info: [session: @session_options]],
    longpoll: [connect_info: [session: @session_options]]

  plug Plug.Static,
    at: "/",
    from: :ferrylane,
    gzip: false,
    only: FerrylaneWeb.static_paths()

  if code_reloading? do
    plug Phoenix.CodeReloader
  end

  plug Plug.RequestId

  plug Plug.Telemetry, event_prefix: [:phoenix, :endpoint]

  plug Plug.Parsers,
    parsers: [:urlencoded, :multipart, :json],
    pass: ["*/*"],
    json_decoder: Jason

  plug Plug.MethodOverride
  plug Plug.Head
  plug Plug.Session, @session_options
  plug FerrylaneWeb.Router
end

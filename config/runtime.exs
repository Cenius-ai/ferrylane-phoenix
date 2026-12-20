import Config

# Runtime configuration. Every value below has a working default, so the app
# boots with no .env file present at all.
if config_env() == :prod do
  config :ferrylane, FerrylaneWeb.Endpoint,
    secret_key_base:
      Ferrylane.ConfigEnv.get(
        "SECRET_KEY_BASE",
        "ferrylane-dev-8c1d4a6f2b9e5073af16c8d94e2b75a0f3c6d81b4e97a25c0d3f8b16e4a92c7d"
      ),
    http: [
      ip: {0, 0, 0, 0},
      port: String.to_integer(Ferrylane.ConfigEnv.get("PORT", "4000"))
    ]
end

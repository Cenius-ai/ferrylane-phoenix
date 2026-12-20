import Config

config :ferrylane, FerrylaneWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base:
    "ferrylane-test-2f7b9d1c4e8a0356b1d9f2c7a4e60b38d95c1f7a2b6e4083d7a1c5f9b3e60284",
  server: false

config :ferrylane, Ferrylane.Repo,
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: 5

config :logger, level: :warning
config :phoenix, :plug_init_mode, :runtime

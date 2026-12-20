import Config

# Helper for reading environment variables that treats "" as "not set", so an
# empty value in a hand-copied .env file still falls back to the dev default.
defmodule Ferrylane.ConfigEnv do
  @moduledoc false
  def get(name, default) do
    case System.get_env(name) do
      nil -> default
      "" -> default
      value -> value
    end
  end
end

# ---------------------------------------------------------------------------
# Datastore
#
# The delivered app runs on an embedded, file-relative SQLite database so a
# fresh clone boots with zero external services. Set DATABASE_ADAPTER=postgres
# plus DATABASE_URL to run the identical schema on PostgreSQL (see INSTALL.md).
# ---------------------------------------------------------------------------
db_adapter =
  case Ferrylane.ConfigEnv.get("DATABASE_ADAPTER", "sqlite") do
    adapter when adapter in ["postgres", "postgresql"] -> Ecto.Adapters.Postgres
    _ -> Ecto.Adapters.SQLite3
  end

config :ferrylane, :ecto_adapter, db_adapter

repo_config =
  if db_adapter == Ecto.Adapters.SQLite3 do
    database =
      case config_env() do
        :test -> "ferrylane_test.db"
        _ -> Ferrylane.ConfigEnv.get("SQLITE_DATABASE", "ferrylane_#{config_env()}.db")
      end

    [
      adapter: db_adapter,
      database: database,
      pool_size: 5,
      journal_mode: :wal,
      busy_timeout: 5_000
    ]
  else
    [
      adapter: db_adapter,
      url:
        Ferrylane.ConfigEnv.get(
          "DATABASE_URL",
          "postgres://postgres:postgres@localhost:5432/ferrylane_dev"
        ),
      pool_size: 10
    ]
  end

config :ferrylane, Ferrylane.Repo, repo_config

config :ferrylane,
  ecto_repos: [Ferrylane.Repo],
  generators: [timestamp_type: :utc_datetime]

config :ferrylane, FerrylaneWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: FerrylaneWeb.ErrorHTML, json: FerrylaneWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: Ferrylane.PubSub,
  live_view: [signing_salt: Ferrylane.ConfigEnv.get("LIVE_VIEW_SALT", "ferrylane-dev-lv-salt")]

config :ferrylane, boot_setup: config_env() != :test

config :phoenix, :json_library, Jason

config :logger, :console,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

import_config "#{config_env()}.exs"

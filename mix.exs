defmodule Ferrylane.MixProject do
  use Mix.Project

  def project do
    [
      app: :ferrylane,
      version: "0.1.0",
      elixir: "~> 1.15",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps()
    ]
  end

  def application do
    [
      mod: {Ferrylane.Application, []},
      extra_applications: [:logger, :runtime_tools]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      {:phoenix, "~> 1.8.0"},
      {:phoenix_live_view, "~> 1.2"},
      {:phoenix_ecto, "~> 4.6"},
      {:ecto_sql, "~> 3.13"},
      {:ecto_sqlite3, "~> 0.21"},
      # PostgreSQL is the documented alternative to the embedded SQLite default:
      # set DATABASE_ADAPTER=postgres + DATABASE_URL and recompile.
      {:postgrex, "~> 0.22"},
      {:bcrypt_elixir, "~> 3.2"},
      {:jason, "~> 1.4"},
      {:bandit, "~> 1.6"},
      {:lazy_html, ">= 0.1.0", only: :test}
    ]
  end

  defp aliases do
    [
      setup: ["deps.get", "ecto.setup"],
      "ecto.setup": ["ecto.create", "ecto.migrate", "run priv/repo/seeds.exs"],
      "ecto.reset": ["ecto.drop", "ecto.setup"],
      test: ["ecto.create --quiet", "ecto.migrate --quiet", "test"],
      "assets.vendor": ["run scripts/vendor_assets.exs"]
    ]
  end
end

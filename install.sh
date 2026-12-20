#!/usr/bin/env bash
#
# Ferrylane installer.
#
# Installs the project's own dependencies with the Elixir toolchain's package
# manager, creates and migrates the database, loads the demo data, then EXITS.
# It installs nothing at the system level and never starts the web server.
#
# Run with:  bash install.sh

set -euo pipefail
cd "$(dirname "$0")"

export MIX_ENV="${MIX_ENV:-dev}"
export CI=true

echo "==> Ferrylane setup"
elixir --version | tail -n 1

# Non-interactive Hex/Rebar bootstrap: a bare `mix deps.get` would prompt.
mix local.hex --force
mix local.rebar --force
mix deps.get
mix compile

# Self-hosted client bundles (no CDN, no remote font, nothing fetched at runtime).
mix assets.vendor

echo "==> Database: create, migrate, seed"
mix ecto.create
mix ecto.migrate
mix run priv/repo/seeds.exs

cat <<'DONE'

Setup complete. Nothing is running yet.

  Start the app:  mix phx.server
  Then open:      http://localhost:4000

  Demo accounts:  cenius@cenius.ai / cenius        (harbour operations admin)
                  mara.olsson@example.com / commuter-mara  (commuter)

  Tests:          mix test
DONE

# Installing Ferrylane

Ferrylane is a single Phoenix application: one tree, one package manager
(`mix`/Hex), one server.

## 1. Prerequisites (installed on the machine, once)

Ferrylane does not install these for you — `install.sh` only uses the project's
own package manager.

| Requirement | Version | Notes |
| --- | --- | --- |
| Elixir | 1.15 or newer (built and tested on 1.17) | brings `mix`, `iex` |
| Erlang/OTP | 26 or newer (built and tested on 27) | required by Elixir |
| A C compiler and `make` | any recent | `bcrypt_elixir` and `exqlite` (SQLite) build small native extensions at install time |
| SQLite headers | usually bundled with your OS | only needed if `exqlite` cannot find a bundled SQLite |

Check what you have:

```bash
elixir --version
cc --version && make --version
```

## 2. Install the project dependencies, database and demo data

```bash
bash install.sh
```

This is the whole setup. It runs, in order:

1. `mix local.hex --force` and `mix local.rebar --force` — non-interactive
   bootstrap of the Hex/Rebar archives (a bare `mix deps.get` would prompt).
2. `mix deps.get` — project dependencies from Hex.
3. `mix compile` — builds the app, including every HEEx template.
4. `mix assets.vendor` — copies the Phoenix and LiveView client bundles into
   `priv/static/js` so all assets are served from this origin.
5. `mix ecto.create && mix ecto.migrate` — creates and migrates the database.
6. `mix run priv/repo/seeds.exs` — the demo data (idempotent; safe to re-run).

Then it exits. It never starts the web server.

Run it a second time and nothing is duplicated: every seed insert checks for an
existing row first.

## 3. Run the app

```bash
mix phx.server
```

The endpoint binds `0.0.0.0` on `$PORT`, defaulting to `4000`:

```bash
PORT=4100 mix phx.server      # optional: a different port
```

Open <http://localhost:4000>. Sign in with either demo account (the sign-in
card shows them):

| Email | Role | Password |
| --- | --- | --- |
| `cenius@cenius.ai` | Harbour operations admin | `cenius` |
| `mara.olsson@example.com` | Commuter | `commuter-mara` |

Verified without the installer: a fresh clone with no `.env` file boots into a
populated app, because the datastore is created, migrated and seeded on the
normal boot path as well.

## 4. Tests

```bash
mix test
```

`mix test` creates and migrates `ferrylane_test.db` on its own. The suite needs
no network and no external service.

## Configuration

Every value below is optional: the app has a working default for each one, so it
boots with no `.env` file at all. Copy `.env.example` to `.env` if you want to
override anything (`.env` is gitignored; it is never required).

| Variable | Default | Purpose |
| --- | --- | --- |
| `PORT` | `4000` | HTTP port the endpoint binds |
| `SECRET_KEY_BASE` | a development value | session/endpoint signing. **Set a real value in production** |
| `LIVE_VIEW_SALT` | a development value | LiveView token salt |
| `DATABASE_ADAPTER` | `sqlite` | `sqlite` (embedded) or `postgres` |
| `SQLITE_DATABASE` | `ferrylane_dev.db` | SQLite file, relative to the project root |
| `DATABASE_URL` | empty | read when `DATABASE_ADAPTER=postgres` |

Ferrylane reads configuration from the process environment, as any Phoenix app
does. `.env` is a template: export the values you need before starting, e.g.
`set -a; . ./.env; set +a; mix phx.server` (or just prefix one, e.g.
`PORT=4100 mix phx.server`). Nothing in `.env` is required.

Plain HTTP is the default: the session cookie is signed and httpOnly but
deliberately not marked `secure`, so signing in works over `http://localhost`.
Terminate TLS in front of the app and set `force_ssl` in the endpoint if you
deploy it publicly.

### Running on PostgreSQL

The delivered default is SQLite so that nothing external is needed. To use
PostgreSQL instead:

```bash
mix deps.get                       # postgrex is already a dependency
export DATABASE_ADAPTER=postgres
export DATABASE_URL=postgres://user:password@localhost:5432/ferrylane_dev
mix compile                        # the adapter is chosen at compile time
mix ecto.create && mix ecto.migrate && mix run priv/repo/seeds.exs
mix phx.server
```

The migrations and the seed are adapter-agnostic; only the repository adapter
changes.

## Troubleshooting

- **`mix deps.get` asks a question / fails immediately** — run
  `mix local.hex --force && mix local.rebar --force` first (that is what
  `install.sh` does), then `mix deps.get` again.
- **`Failed to build bcrypt_elixir` / `exqlite`** — no C compiler or `make` on
  the machine. Install your platform's build tools, then re-run `install.sh`.
- **`Port 4000 is already in use`** — something else holds the port; start with
  `PORT=4100 mix phx.server`.
- **The boards are empty** — the seed did not run:
  `mix run priv/repo/seeds.exs` (safe to repeat at any time).
- **`database ... locked`** — another `mix` process holds the SQLite file
  (its `-wal` files); stop the other process and retry.

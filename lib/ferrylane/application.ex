defmodule Ferrylane.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    # The datastore is created, migrated and seeded before the endpoint accepts
    # traffic, so a fresh clone (`mix phx.server` with no prior `mix ecto.setup`)
    # still boots into a populated app. Disabled in test, where the sandbox owns
    # the database.
    if Application.get_env(:ferrylane, :boot_setup, true), do: Ferrylane.Boot.prepare!()

    children = [
      Ferrylane.Repo,
      {Phoenix.PubSub, name: Ferrylane.PubSub},
      FerrylaneWeb.Endpoint
    ]

    opts = [strategy: :one_for_one, name: Ferrylane.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  def config_change(changed, _new, removed) do
    FerrylaneWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end

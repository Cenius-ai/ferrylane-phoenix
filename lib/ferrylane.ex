defmodule Ferrylane do
  @moduledoc """
  Ferrylane — live ferry departure boards, vessel capacity and delay notices.

  The application is split into three contexts:

    * `Ferrylane.Accounts` — commuter and admin accounts plus session auth
    * `Ferrylane.Ferries` — harbours, vessels, crossings and the capacity view
    * `Ferrylane.Notifications` — harbour subscriptions, delay notices and the
      rendered email copy stored for every subscribed commuter
  """

  @doc """
  The Ecto adapter this build is compiled against. SQLite (embedded, relative
  file) is the default; `DATABASE_ADAPTER=postgres` selects PostgreSQL.
  """
  def ecto_adapter, do: Application.fetch_env!(:ferrylane, :ecto_adapter)

  @doc "True when the app runs on the embedded SQLite adapter."
  def sqlite?, do: ecto_adapter() == Ecto.Adapters.SQLite3
end

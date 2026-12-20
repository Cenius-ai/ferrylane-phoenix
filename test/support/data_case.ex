defmodule Ferrylane.DataCase do
  @moduledoc """
  Test case for context tests: every test runs inside a database transaction on
  the shared SQLite connection, so fixtures never leak between tests.
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      alias Ferrylane.Repo

      import Ecto.Query
      import Ferrylane.DataCase
      import Ferrylane.Fixtures
    end
  end

  setup tags do
    pid = Ecto.Adapters.SQL.Sandbox.start_owner!(Ferrylane.Repo, shared: not tags[:async])
    on_exit(fn -> Ecto.Adapters.SQL.Sandbox.stop_owner(pid) end)
    :ok
  end
end

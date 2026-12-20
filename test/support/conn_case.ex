defmodule FerrylaneWeb.ConnCase do
  @moduledoc "Test case for controller and LiveView tests."

  use ExUnit.CaseTemplate

  using do
    quote do
      @endpoint FerrylaneWeb.Endpoint

      use Phoenix.VerifiedRoutes,
        endpoint: FerrylaneWeb.Endpoint,
        router: FerrylaneWeb.Router,
        statics: FerrylaneWeb.static_paths()

      import Plug.Conn
      import Phoenix.ConnTest
      import FerrylaneWeb.ConnCase
      import Ferrylane.Fixtures

      alias Ferrylane.Repo
    end
  end

  setup tags do
    pid = Ecto.Adapters.SQL.Sandbox.start_owner!(Ferrylane.Repo, shared: not tags[:async])
    on_exit(fn -> Ecto.Adapters.SQL.Sandbox.stop_owner(pid) end)

    {:ok, conn: Phoenix.ConnTest.build_conn()}
  end

  @doc "Sign a user into a test connection by putting their id in the session."
  def log_in_user(conn, user) do
    conn
    |> Phoenix.ConnTest.init_test_session(%{})
    |> Plug.Conn.put_session(:user_id, user.id)
  end
end

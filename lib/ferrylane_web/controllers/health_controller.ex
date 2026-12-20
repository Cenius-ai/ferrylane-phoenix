defmodule FerrylaneWeb.HealthController do
  @moduledoc "Cheap liveness probe used by deployments and the smoke tests."

  use FerrylaneWeb, :controller

  def show(conn, _params) do
    conn
    |> put_resp_content_type("text/plain")
    |> send_resp(200, "ok\n")
  end
end

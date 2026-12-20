defmodule Ferrylane.Repo do
  use Ecto.Repo,
    otp_app: :ferrylane,
    adapter: Application.compile_env!(:ferrylane, :ecto_adapter)
end

defmodule Ferrylane.Boot do
  @moduledoc """
  Idempotent self-healing setup that runs on every boot path.

  `install.sh` already creates, migrates and seeds the database, but a warm
  container, a `mix phx.server` on a fresh clone or a release boot must not
  depend on the installer having run. Every step here is safe to repeat.
  """

  require Logger

  alias Ferrylane.Ferries.Harbour

  @doc "Create the datastore file, run migrations and seed demo data if empty."
  def prepare! do
    ensure_storage()
    migrate!()
    seed_if_empty()
    :ok
  end

  defp ensure_storage do
    case Ferrylane.Repo.__adapter__().storage_up(Ferrylane.Repo.config()) do
      :ok ->
        :ok

      {:error, :already_up} ->
        :ok

      {:error, reason} ->
        Logger.warning("[ferrylane] could not create the datastore: #{inspect(reason)}")
        :ok
    end
  rescue
    error ->
      Logger.warning("[ferrylane] datastore check failed: #{Exception.message(error)}")
      :ok
  end

  defp migrate! do
    Ecto.Migrator.with_repo(Ferrylane.Repo, fn repo ->
      Ecto.Migrator.run(repo, :up, all: true, log: false)
    end)
  rescue
    error ->
      Logger.error("[ferrylane] migration failed: #{Exception.message(error)}")
      reraise error, __STACKTRACE__
  end

  defp seed_if_empty do
    Ecto.Migrator.with_repo(Ferrylane.Repo, fn _repo ->
      if Ferrylane.Repo.aggregate(Harbour, :count) == 0 do
        Logger.info("[ferrylane] empty datastore — seeding demo data")
        Ferrylane.Seeds.run()
      end
    end)
  rescue
    error ->
      # A seeding failure must not make the app unbootable; the boards render
      # their empty states instead. The full error goes to the log.
      Logger.error("[ferrylane] seeding skipped: #{Exception.message(error)}")
      :ok
  end
end

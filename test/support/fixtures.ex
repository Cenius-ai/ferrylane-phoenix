defmodule Ferrylane.Fixtures do
  @moduledoc """
  Fixtures for the test suite. They exercise the same context functions the
  product uses, so a fixture can never create a row the app could not.
  """

  alias Ferrylane.{Accounts, Ferries, Notifications, Repo}
  alias Ferrylane.Ferries.{Harbour, Times, Vessel}

  @letters "ABCDEFGHIJKLMNOPQRSTUVWXYZ"

  def user_fixture(attrs \\ %{}) do
    attrs = Map.new(attrs)
    role = Map.get(attrs, :role, :commuter)
    n = System.unique_integer([:positive])

    defaults = %{
      email: "commuter-#{n}@example.com",
      username: "commuter#{n}",
      display_name: "Commuter #{n}",
      password: "sailing-#{n}",
      password_confirmation: "sailing-#{n}"
    }

    {:ok, user} =
      Accounts.register_user(Map.merge(defaults, Map.delete(attrs, :role)), role)

    user
  end

  def admin_fixture(attrs \\ %{}), do: user_fixture(Map.put(Map.new(attrs), :role, :admin))

  def harbour_fixture(attrs \\ %{}) do
    attrs = Map.new(attrs)
    n = System.unique_integer([:positive])

    defaults = %{
      code: code_from(n),
      name: "Harbour #{n}",
      city: "Port #{n}",
      region: "Region #{n}",
      description: "A test harbour used by the Ferrylane test suite.",
      timezone: "Europe/Stockholm",
      utc_offset_minutes: 60
    }

    {:ok, harbour} =
      %Harbour{} |> Ferries.change_harbour(Map.merge(defaults, attrs)) |> Repo.insert()

    harbour
  end

  def vessel_fixture(attrs \\ %{}) do
    n = System.unique_integer([:positive])

    defaults = %{
      name: "MV Test #{n}",
      operator: "Test Ferries",
      passenger_capacity: 240
    }

    {:ok, vessel} =
      %Vessel{} |> Ferries.change_vessel(Map.merge(defaults, Map.new(attrs))) |> Repo.insert()

    vessel
  end

  def sailing_fixture(attrs \\ %{}) do
    attrs = Map.new(attrs)
    harbour = Map.get_lazy(attrs, :harbour, &harbour_fixture/0)
    vessel = Map.get_lazy(attrs, :vessel, &vessel_fixture/0)
    departs_at = Map.get(attrs, :departs_at, seconds_from_now(3_600))

    defaults = %{
      harbour_id: harbour.id,
      vessel_id: vessel.id,
      destination: "Kestrel Bay",
      departs_at: departs_at,
      arrives_at: DateTime.add(departs_at, 2_700, :second),
      status: :scheduled,
      seats_taken: div(vessel.passenger_capacity, 4)
    }

    {:ok, sailing} =
      Ferries.create_sailing(Map.merge(defaults, Map.drop(attrs, [:harbour, :vessel])))

    Ferries.get_sailing(sailing.id)
  end

  def subscription_fixture(user, harbour) do
    {:ok, subscription} = Notifications.subscribe(user, harbour)
    subscription
  end

  def notice_fixture(attrs \\ %{}) do
    attrs = Map.new(attrs)
    n = System.unique_integer([:positive])

    defaults = %{
      harbour_id: harbour_fixture().id,
      severity: :minor,
      headline: "Test notice #{n}",
      body: "Fixture body for notice #{n}, long enough to pass validation."
    }

    author = Map.get_lazy(attrs, :author, &admin_fixture/0)

    {:ok, notice} =
      Notifications.create_notice(
        Map.merge(defaults, Map.drop(attrs, [:author])),
        author
      )

    Notifications.get_notice(notice.id)
  end

  def published_notice_fixture(attrs \\ %{}) do
    notice = notice_fixture(attrs)
    {:ok, published, _alerts} = Notifications.publish_notice(notice)
    Notifications.get_notice(published.id)
  end

  @doc "A UTC timestamp `seconds` from now, truncated to the second."
  def seconds_from_now(seconds) do
    Times.now() |> DateTime.add(seconds, :second) |> DateTime.truncate(:second)
  end

  @doc "Codes are unique per test and always three letters, as Harbour validates."
  def code_from(n) do
    [rem(n, 26), rem(div(n, 26), 26), rem(div(n, 676), 26)]
    |> Enum.map(&String.at(@letters, &1))
    |> Enum.join()
  end
end

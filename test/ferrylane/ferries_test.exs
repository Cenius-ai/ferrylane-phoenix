defmodule Ferrylane.FerriesTest do
  use Ferrylane.DataCase, async: false

  alias Ferrylane.Ferries
  alias Ferrylane.Ferries.{Sailing, Times}

  describe "board/2" do
    test "returns the harbour's own crossings for the local day, soonest first" do
      harbour = harbour_fixture(code: "AAA")
      other = harbour_fixture(code: "BBB")
      now = Times.now()

      later =
        sailing_fixture(
          harbour: harbour,
          destination: "Wickford Quay",
          departs_at: seconds_from_now(7_200)
        )

      next =
        sailing_fixture(
          harbour: harbour,
          destination: "Kestrel Bay",
          departs_at: seconds_from_now(1_800)
        )

      past =
        sailing_fixture(
          harbour: harbour,
          destination: "Lowick",
          departs_at: seconds_from_now(-3_600),
          status: :departed
        )

      _unrelated =
        sailing_fixture(
          harbour: other,
          destination: "Elsewhere",
          departs_at: seconds_from_now(1_200)
        )

      board = Ferries.board(harbour, now)

      # Soonest first, and the same harbour's past crossing is kept separate.
      assert Enum.map(board.next, & &1.id) == [next.id, later.id]
      assert board.later == []
      assert Enum.map(board.departed, & &1.id) == [past.id]
      assert board.total == 3
      assert Enum.all?(board.next, & &1.vessel)
    end

    test "moves everything after the fifth crossing into later today" do
      harbour = harbour_fixture(code: "ABB", utc_offset_minutes: 0)

      sailings =
        for index <- 1..7 do
          sailing_fixture(harbour: harbour, departs_at: seconds_from_now(index * 600))
        end

      board = Ferries.board(harbour)

      assert Enum.map(board.next, & &1.id) == Enum.map(Enum.take(sailings, 5), & &1.id)
      assert Enum.map(board.later, & &1.id) == Enum.map(Enum.drop(sailings, 5), & &1.id)
    end

    test "keeps crossings from other days off today's board" do
      harbour = harbour_fixture(code: "CCC")
      _tomorrow = sailing_fixture(harbour: harbour, departs_at: seconds_from_now(60 * 60 * 26))

      board = Ferries.board(harbour, Times.now())

      assert board.total == 0
      assert board.next == []
      assert board.later == []
    end
  end

  describe "capacity/1" do
    test "reports seats taken, spaces left and a plenty load state" do
      vessel = vessel_fixture(passenger_capacity: 240)
      sailing = sailing_fixture(vessel: vessel, seats_taken: 96)

      capacity = Ferries.capacity(sailing)

      assert capacity.capacity == 240
      assert capacity.seats_taken == 96
      assert capacity.spaces_left == 144
      assert capacity.state == :plenty
      assert capacity.percent == 40
    end

    test "reports a full crossing when no spaces remain" do
      vessel = vessel_fixture(passenger_capacity: 120)
      sailing = sailing_fixture(vessel: vessel, seats_taken: 120)

      capacity = Ferries.capacity(sailing)

      assert capacity.spaces_left == 0
      assert capacity.state == :full
      assert capacity.percent == 100
      assert Ferries.load_state_label(capacity.state) == "Full"
    end

    test "steps through filling and near-full states" do
      vessel = vessel_fixture(passenger_capacity: 100)

      assert Ferries.capacity(sailing_fixture(vessel: vessel, seats_taken: 75)).state == :filling

      assert Ferries.capacity(sailing_fixture(vessel: vessel, seats_taken: 95)).state ==
               :near_full
    end
  end

  describe "create_sailing/2 and update_sailing/3" do
    test "rejects a blank destination" do
      harbour = harbour_fixture()
      vessel = vessel_fixture()

      assert {:error, changeset} =
               Ferries.create_sailing(%{
                 "harbour_id" => harbour.id,
                 "vessel_id" => vessel.id,
                 "destination" => "   ",
                 "departs_at" => seconds_from_now(3_600),
                 "arrives_at" => seconds_from_now(5_400),
                 "status" => "scheduled",
                 "seats_taken" => "10"
               })

      assert %{destination: [_ | _]} = errors_on(changeset)
      assert Repo.aggregate(Ferrylane.Ferries.Sailing, :count) == 0
    end

    test "rejects an arrival before the departure" do
      harbour = harbour_fixture()
      vessel = vessel_fixture()

      assert {:error, changeset} =
               Ferries.create_sailing(%{
                 "harbour_id" => harbour.id,
                 "vessel_id" => vessel.id,
                 "destination" => "Kestrel Bay",
                 "departs_at" => seconds_from_now(7_200),
                 "arrives_at" => seconds_from_now(3_600),
                 "status" => "scheduled",
                 "seats_taken" => "10"
               })

      assert %{arrives_at: [message | _]} = errors_on(changeset)
      assert message =~ "after the departure"
    end

    test "rejects seats taken above the vessel capacity" do
      harbour = harbour_fixture()
      vessel = vessel_fixture(passenger_capacity: 100)

      assert {:error, changeset} =
               Ferries.create_sailing(%{
                 "harbour_id" => harbour.id,
                 "vessel_id" => vessel.id,
                 "destination" => "Kestrel Bay",
                 "departs_at" => seconds_from_now(3_600),
                 "arrives_at" => seconds_from_now(5_400),
                 "status" => "scheduled",
                 "seats_taken" => "140"
               })

      assert %{seats_taken: [message | _]} = errors_on(changeset)
      assert message =~ "240" or message =~ "capacity"
    end

    test "saves a valid crossing and broadcasts it on the harbour topic" do
      harbour = harbour_fixture(code: "DDD")
      vessel = vessel_fixture()
      Ferrylane.Notifications.follow_harbour(harbour)
      actor = admin_fixture()

      assert {:ok, sailing} =
               Ferries.create_sailing(
                 %{
                   "harbour_id" => harbour.id,
                   "vessel_id" => vessel.id,
                   "destination" => "Bracken Holm",
                   "departs_at" => seconds_from_now(3_600),
                   "arrives_at" => seconds_from_now(6_300),
                   "status" => "scheduled",
                   "seats_taken" => "40"
                 },
                 actor
               )

      assert_sailing_broadcast(harbour)
      assert sailing.created_by_id == actor.id
      assert Ferries.get_sailing(sailing.id).destination == "Bracken Holm"
    end

    test "refuses to reopen a crossing that has already departed" do
      harbour = harbour_fixture()

      sailing =
        sailing_fixture(harbour: harbour, status: :departed, departs_at: seconds_from_now(-7_200))

      assert {:error, changeset} = Ferries.update_sailing(sailing, %{"status" => "scheduled"})
      assert %{status: [message | _]} = errors_on(changeset)
      assert message =~ "departed"
    end
  end

  describe "overview/1" do
    test "aggregates today's crossings across every harbour" do
      harbour_a = harbour_fixture(code: "EEE")
      harbour_b = harbour_fixture(code: "FFF")
      sailing_fixture(harbour: harbour_a, departs_at: seconds_from_now(1_800), seats_taken: 30)
      sailing_fixture(harbour: harbour_b, departs_at: seconds_from_now(3_600), seats_taken: 70)

      sailing_fixture(
        harbour: harbour_b,
        departs_at: seconds_from_now(-1_800),
        status: :departed,
        seats_taken: 50
      )

      overview = Ferries.overview(Times.now())

      assert overview.totals.crossings == 3
      assert overview.totals.remaining == 2
      assert overview.totals.departed == 1
      assert overview.totals.passengers == 150
      assert length(overview.boards) == 2
    end
  end

  describe "sailing status" do
    test "exposes the statuses the admin form offers" do
      assert Sailing.statuses() == [:scheduled, :boarding, :departed, :cancelled]
      assert Sailing.status_label(:boarding) == "Boarding"
      assert Sailing.status_glyph(:cancelled) == "✕"
    end
  end

  defp assert_sailing_broadcast(harbour) do
    assert_receive {:sailings_changed, :created}, 500
  after
    _ = harbour
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Enum.reduce(opts, message, fn {key, value}, acc ->
        String.replace(acc, "%{#{key}}", to_string(value))
      end)
    end)
  end
end

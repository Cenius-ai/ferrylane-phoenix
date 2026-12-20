defmodule Ferrylane.Seeds do
  @moduledoc """
  Idempotent demo data for Ferrylane.

  Running this twice creates no duplicate rows: every insert is guarded by a
  lookup on the row's natural key. Sailings are generated relative to *today*,
  so a fresh clone always opens onto a full day of crossings.
  """

  alias Ferrylane.{Accounts, Ferries, Notifications, Repo}
  alias Ferrylane.Accounts.User
  alias Ferrylane.Ferries.{Harbour, Sailing, Times, Vessel}
  alias Ferrylane.Notifications.DelayNotice

  @harbour_order ["HRB", "PLM", "WST"]

  @harbours [
    %{
      code: "HRB",
      name: "Harborview Quay",
      city: "Port Alden",
      region: "North Shore",
      timezone: "Europe/Stockholm",
      utc_offset_minutes: 60,
      description:
        "The busiest crossing point on the North Shore, with two berths running sailings to Kestrel Bay and Wickford Quay through the day."
    },
    %{
      code: "PLM",
      name: "Palmers Reach",
      city: "Kestrel Bay",
      region: "East Reach",
      timezone: "Europe/Helsinki",
      utc_offset_minutes: 120,
      description:
        "Deep-water berth for the high-capacity East Reach crossings, carrying foot passengers and light freight."
    },
    %{
      code: "WST",
      name: "Westmere Landing",
      city: "Lowick",
      region: "West Islands",
      timezone: "Europe/London",
      utc_offset_minutes: 0,
      description:
        "The island link from Lowick: a smaller pier with fewer crossings, but the only route to Bracken Holm."
    }
  ]

  @vessels [
    %{name: "MV Asterholm", operator: "Northshore Ferries", passenger_capacity: 240},
    %{name: "MV Brightwater", operator: "Northshore Ferries", passenger_capacity: 180},
    %{name: "MV Cinder Bay", operator: "Eastreach Line", passenger_capacity: 320},
    %{name: "MV Dovetail", operator: "West Islands Ferries", passenger_capacity: 120}
  ]

  @schedules %{
    "HRB" => [
      {"06:30", "Kestrel Bay"},
      {"07:45", "Wickford Quay"},
      {"09:00", "Kestrel Bay"},
      {"10:15", "Wickford Quay"},
      {"11:30", "Kestrel Bay"},
      {"12:45", "Wickford Quay"},
      {"14:00", "Kestrel Bay"},
      {"15:15", "Wickford Quay"},
      {"16:30", "Kestrel Bay"},
      {"17:45", "Wickford Quay"},
      {"19:00", "Kestrel Bay"},
      {"20:15", "Wickford Quay"},
      {"21:30", "Kestrel Bay"}
    ],
    "PLM" => [
      {"07:00", "Harborview Quay"},
      {"08:20", "Lowick"},
      {"09:40", "Harborview Quay"},
      {"11:00", "Lowick"},
      {"12:20", "Harborview Quay"},
      {"13:40", "Lowick"},
      {"15:00", "Harborview Quay"},
      {"16:20", "Lowick"},
      {"17:40", "Harborview Quay"},
      {"19:00", "Lowick"},
      {"20:20", "Harborview Quay"}
    ],
    "WST" => [
      {"06:50", "Harborview Quay"},
      {"08:30", "Bracken Holm"},
      {"10:10", "Kestrel Bay"},
      {"11:50", "Bracken Holm"},
      {"13:30", "Harborview Quay"},
      {"15:10", "Bracken Holm"},
      {"16:50", "Kestrel Bay"},
      {"18:30", "Bracken Holm"},
      {"20:10", "Harborview Quay"},
      {"21:50", "Bracken Holm"}
    ]
  }

  # Crossings added for tomorrow so the admin timetable filter has a second day.
  @tomorrow %{
    "HRB" => [{"06:30", "Kestrel Bay"}, {"08:00", "Wickford Quay"}, {"09:30", "Kestrel Bay"}],
    "PLM" => [{"07:00", "Harborview Quay"}, {"09:40", "Lowick"}],
    "WST" => [{"08:30", "Bracken Holm"}, {"13:30", "Harborview Quay"}]
  }

  # Deterministic load factors keep the demo boards varied (and stable between
  # renders): one full crossing, several near-full, the rest comfortable.
  @load_factors [0.42, 0.63, 0.78, 0.91, 0.55, 1.0, 0.35, 0.82, 0.68, 0.47, 0.72, 0.88, 0.51]

  @cancelled %{"HRB" => [8], "WST" => [4]}

  @users [
    %{
      email: "cenius@cenius.ai",
      username: "cenius",
      display_name: "Cenius (demo admin)",
      password: "cenius",
      role: :admin,
      harbours: ["HRB", "PLM", "WST"]
    },
    %{
      email: "ops.harbourmaster@ferrylane.example",
      username: "harbourmaster",
      display_name: "Ines Karlsson, harbour master",
      password: "ferrylane-ops",
      role: :admin,
      harbours: ["HRB"]
    },
    %{
      email: "mara.olsson@example.com",
      username: "mara.olsson",
      display_name: "Mara Olsson",
      password: "commuter-mara",
      role: :commuter,
      harbours: ["HRB"]
    },
    %{
      email: "dev.patel@example.com",
      username: "dev.patel",
      display_name: "Dev Patel",
      password: "commuter-dev",
      role: :commuter,
      harbours: ["PLM", "WST"]
    },
    %{
      email: "alina.novak@example.com",
      username: "alina.novak",
      display_name: "Alina Novak",
      password: "commuter-alina",
      role: :commuter,
      harbours: ["HRB", "WST"]
    }
  ]

  @notices [
    %{
      harbour: "HRB",
      severity: :minor,
      headline: "09:00 crossing to Kestrel Bay delayed by 15 minutes",
      body:
        "Berth two is still occupied by the inbound Asterholm. Boarding for the 09:00 crossing to Kestrel Bay will begin at approximately 09:15 from berth one.",
      sailing: {"HRB", "09:00"},
      published: true
    },
    %{
      harbour: "PLM",
      severity: :major,
      headline: "Storm warning: afternoon crossings to Lowick under review",
      body:
        "A north-easterly gale is forecast from midday. Crossings to Lowick after 14:00 may be cancelled at short notice; foot passengers should allow extra time at the terminal.",
      sailing: nil,
      published: true
    },
    %{
      harbour: "WST",
      severity: :info,
      headline: "Extra 21:50 crossing added for the Bracken Holm festival",
      body:
        "An additional late crossing has been added tonight so festival-goers can return to Lowick. Tickets are sold at the pier only, and capacity is limited to 120 passengers.",
      sailing: {"WST", "21:50"},
      published: true
    },
    %{
      harbour: "HRB",
      severity: :severe,
      headline: "Draft: ramp maintenance at Harborview berth one",
      body:
        "Engineering works at berth one are planned for next Tuesday. This notice is still a draft and is not visible to commuters.",
      sailing: nil,
      published: false
    }
  ]

  def run do
    now = Times.now()
    harbours = Map.new(@harbours, fn spec -> {spec.code, ensure_harbour(spec)} end)
    vessels = Enum.map(@vessels, &ensure_vessel/1)
    users = Enum.map(@users, &ensure_user/1)
    sailings = ensure_sailings(now, harbours, vessels)
    ensure_subscriptions(users, harbours)
    notices = ensure_notices(harbours, sailings, users)

    IO.puts(
      "Ferrylane seed complete: #{map_size(harbours)} harbours, #{length(vessels)} vessels, " <>
        "#{length(sailings)} crossings, #{length(users)} accounts, #{length(notices)} notices."
    )

    :ok
  end

  # ---------------------------------------------------------------------------
  # Harbours and vessels
  # ---------------------------------------------------------------------------

  defp ensure_harbour(spec) do
    case Repo.get_by(Harbour, code: spec.code) do
      %Harbour{} = harbour ->
        harbour

      nil ->
        {:ok, harbour} = %Harbour{} |> Ferries.change_harbour(spec) |> Repo.insert()
        harbour
    end
  end

  defp ensure_vessel(spec) do
    case Repo.get_by(Vessel, name: spec.name) do
      %Vessel{} = vessel ->
        vessel

      nil ->
        {:ok, vessel} = %Vessel{} |> Ferries.change_vessel(spec) |> Repo.insert()
        vessel
    end
  end

  # ---------------------------------------------------------------------------
  # Accounts
  # ---------------------------------------------------------------------------

  defp ensure_user(spec) do
    case Accounts.get_user_by_email(spec.email) do
      %User{} = user ->
        user

      nil ->
        attrs = %{
          email: spec.email,
          username: spec.username,
          display_name: spec.display_name,
          password: spec.password,
          password_confirmation: spec.password
        }

        {:ok, user} = Accounts.register_user(attrs, spec.role)
        user
    end
  end

  defp ensure_subscriptions(users, harbours) do
    Enum.each(Enum.zip(users, @users), fn {user, spec} ->
      Enum.each(spec.harbours, fn code ->
        with %Harbour{} = harbour <- Map.get(harbours, code) do
          {:ok, _subscription} = Notifications.subscribe(user, harbour)
        end
      end)
    end)
  end

  # ---------------------------------------------------------------------------
  # Crossings
  # ---------------------------------------------------------------------------

  defp ensure_sailings(now, harbours, vessels) do
    today =
      Enum.flat_map(@schedules, fn {code, departures} ->
        build_day(now, harbours[code], vessels, departures, 0, code)
      end)

    tomorrow =
      Enum.flat_map(@tomorrow, fn {code, departures} ->
        build_day(now, harbours[code], vessels, departures, 1, code)
      end)

    today ++ tomorrow
  end

  defp build_day(now, %Harbour{} = harbour, vessels, departures, day_offset, code) do
    code_index = Enum.find_index(@harbour_order, &(&1 == code)) || 0

    departures
    |> Enum.with_index()
    |> Enum.map(fn {{time, destination}, index} ->
      ensure_sailing(%{
        now: now,
        harbour: harbour,
        vessels: vessels,
        time: time,
        destination: destination,
        index: index,
        code: code,
        code_index: code_index,
        day_offset: day_offset
      })
    end)
  end

  defp ensure_sailing(%{harbour: harbour, now: now, code: code, index: index} = spec) do
    departs_at = local_to_utc(spec.time, harbour, spec.day_offset)

    case Repo.get_by(Sailing, harbour_id: harbour.id, departs_at: departs_at) do
      %Sailing{} = sailing ->
        sailing

      nil ->
        vessel = Enum.at(spec.vessels, rem(index + spec.code_index, length(spec.vessels)))
        duration_minutes = 40 + rem(index, 4) * 10
        arrives_at = DateTime.add(departs_at, duration_minutes * 60, :second)

        attrs = %{
          harbour_id: harbour.id,
          vessel_id: vessel.id,
          destination: spec.destination,
          departs_at: departs_at,
          arrives_at: arrives_at,
          status: status_for(departs_at, now, code, index, spec.day_offset),
          seats_taken: seats_for(vessel, index, spec.code_index)
        }

        {:ok, sailing} = Ferries.create_sailing(attrs)
        sailing
    end
  end

  defp local_to_utc(time, %Harbour{} = harbour, day_offset) do
    date = Times.local_date(Times.now(), harbour) |> Date.add(day_offset)
    {:ok, local} = DateTime.new(date, parse_time(time), "Etc/UTC")

    local
    |> DateTime.add(-Times.offset_seconds(harbour), :second)
    |> DateTime.truncate(:second)
  end

  defp parse_time(<<hh::binary-size(2), ":", mm::binary-size(2)>>) do
    Time.new!(String.to_integer(hh), String.to_integer(mm), 0)
  end

  defp status_for(_departs_at, _now, _code, _index, 1), do: :scheduled

  defp status_for(departs_at, now, code, index, 0) do
    cond do
      index in Map.get(@cancelled, code, []) -> :cancelled
      DateTime.compare(departs_at, now) == :lt -> :departed
      DateTime.diff(departs_at, now, :second) <= 25 * 60 -> :boarding
      true -> :scheduled
    end
  end

  defp seats_for(vessel, index, code_index) do
    factor = Enum.at(@load_factors, rem(index * 3 + code_index, length(@load_factors)))
    round(vessel.passenger_capacity * factor)
  end

  # ---------------------------------------------------------------------------
  # Delay notices
  # ---------------------------------------------------------------------------

  defp ensure_notices(harbours, sailings, users) do
    author = Enum.find(users, &(&1.role == :admin)) || List.first(users)

    Enum.map(@notices, fn spec ->
      case Repo.get_by(DelayNotice, headline: spec.headline) do
        %DelayNotice{} = notice ->
          notice

        nil ->
          attrs = %{
            harbour_id: harbours[spec.harbour].id,
            severity: spec.severity,
            headline: spec.headline,
            body: spec.body,
            sailing_id: sailing_id(sailings, spec, harbours)
          }

          {:ok, notice} = Notifications.create_notice(attrs, author)

          if spec.published do
            {:ok, _published, _alerts} = Notifications.publish_notice(notice)
          end

          notice
      end
    end)
  end

  defp sailing_id(_sailings, %{sailing: nil}, _harbours), do: nil

  defp sailing_id(sailings, %{sailing: {code, time}}, harbours) do
    harbour = harbours[code]

    Enum.find_value(sailings, fn %Sailing{} = sailing ->
      if sailing.harbour_id == harbour.id and
           Times.format_time(sailing.departs_at, harbour) == time do
        sailing.id
      end
    end)
  end
end

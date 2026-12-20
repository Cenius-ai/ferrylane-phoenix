defmodule FerrylaneWeb.Admin.SailingsLive do
  @moduledoc """
  Admin timetable: filter crossings by harbour and day, create, edit and delete
  them. Every save broadcasts on the harbour's topic, so open boards update
  immediately.
  """

  use FerrylaneWeb, :live_view

  alias FerrylaneWeb.FormErrors

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Notifications.follow_notices()
      Enum.each(Ferries.list_harbours(), &Notifications.follow_harbour/1)
    end

    harbours = Ferries.list_harbours()
    default = List.first(harbours)

    {:ok,
     socket
     |> assign(:page_title, "Timetable")
     |> assign(:harbours, harbours)
     |> assign(:vessels, Ferries.list_vessels())
     |> assign(:harbour, default)
     |> assign(:filters, %{
       harbour_id: default && default.id,
       date: default && Times.local_date(Times.now(), default)
     })
     |> assign(:confirming, nil)
     |> assign(:editing, nil)
     |> assign(:form, nil)
     |> load_sailings()}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    case socket.assigns.live_action do
      :new ->
        {:noreply, assign(socket, :form, to_form(new_params(socket), as: :sailing))}

      :edit ->
        case Ferries.get_sailing(parse_id(params["id"])) do
          %Sailing{} = sailing ->
            {:noreply,
             socket
             |> assign(:editing, sailing)
             |> assign(
               :form,
               to_form(
                 Ferries.change_sailing(sailing, %{}, capacity: sailing.vessel.passenger_capacity),
                 as: :sailing
               )
             )}

          nil ->
            {:noreply,
             socket
             |> put_flash(:error, "That crossing no longer exists.")
             |> push_navigate(to: ~p"/admin/sailings")}
        end

      _ ->
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("filter", %{"filters" => params}, socket) do
    filters = %{
      harbour_id: parse_id(params["harbour_id"]) || socket.assigns.filters.harbour_id,
      date: parse_date(params["date"]) || socket.assigns.filters.date
    }

    {:noreply, socket |> assign(:filters, filters) |> load_sailings()}
  end

  def handle_event("save", %{"sailing" => params}, socket) do
    case persist(socket, params) do
      {:ok, _sailing} ->
        {:noreply,
         socket
         |> put_flash(:info, "Crossing saved. The harbour board has been updated.")
         |> push_navigate(to: ~p"/admin/sailings")}

      {:error, changeset} ->
        message =
          changeset
          |> FormErrors.to_map()
          |> FormErrors.summary()
          |> List.first() || "Please check the highlighted field."

        {:noreply,
         socket
         |> assign(:form, to_form(changeset, as: :sailing))
         |> put_flash(:error, message)}
    end
  end

  def handle_event("ask-delete", %{"id" => id}, socket),
    do: {:noreply, assign(socket, :confirming, parse_id(id))}

  def handle_event("cancel-delete", _params, socket),
    do: {:noreply, assign(socket, :confirming, nil)}

  def handle_event("delete-sailing", %{"id" => id}, socket) do
    socket = assign(socket, :confirming, nil)

    case Ferries.get_sailing(parse_id(id)) do
      %Sailing{} = sailing ->
        case Ferries.delete_sailing(sailing) do
          {:ok, _} ->
            {:noreply,
             socket
             |> load_sailings()
             |> put_flash(:info, "Crossing removed from the timetable.")}

          {:error, _} ->
            {:noreply,
             socket |> load_sailings() |> put_flash(:error, "We could not delete that crossing.")}
        end

      nil ->
        {:noreply,
         socket
         |> load_sailings()
         |> put_flash(:error, "That crossing has already been removed.")}
    end
  end

  @impl true
  def handle_info({event, _payload}, socket) when event in [:sailings_changed, :notice_changed] do
    {:noreply, load_sailings(socket)}
  end

  def handle_info(_message, socket), do: {:noreply, socket}

  # ---------------------------------------------------------------------------
  # Data
  # ---------------------------------------------------------------------------

  defp load_sailings(socket) do
    %{harbour_id: harbour_id, date: date} = socket.assigns.filters
    harbour = harbour_id && Ferries.get_harbour(harbour_id)

    sailings =
      if harbour do
        Ferries.list_sailings(harbour: harbour, harbour_id: harbour.id, date: date)
      else
        Ferries.list_sailings()
      end

    socket
    |> assign(:sailings, sailings)
    |> assign(:harbour, harbour)
  end

  defp persist(socket, params) do
    params = normalise(params)

    case socket.assigns.editing do
      %Sailing{} = sailing -> Ferries.update_sailing(sailing, params, socket.assigns.current_user)
      _ -> Ferries.create_sailing(params, socket.assigns.current_user)
    end
  end

  defp normalise(params) do
    params
    |> Map.put("departs_at", parse_datetime(params["departs_at"]))
    |> Map.put("arrives_at", parse_datetime(params["arrives_at"]))
  end

  defp new_params(socket) do
    harbour = Ferries.default_harbour() || List.first(socket.assigns.harbours)
    vessel = List.first(socket.assigns.vessels)
    departs_at = next_slot(socket.assigns.filters.date, harbour)

    %{
      "harbour_id" => blank_to_nil(harbour && harbour.id),
      "vessel_id" => blank_to_nil(vessel && vessel.id),
      "destination" => "",
      "departs_at" => datetime_value(departs_at),
      "arrives_at" => datetime_value(departs_at && DateTime.add(departs_at, 45 * 60, :second)),
      "status" => "scheduled",
      "seats_taken" => "0"
    }
  end

  # The next whole hour, so the create form only needs a destination typed in.
  defp next_slot(%Date{} = date, %Harbour{} = harbour) do
    local_now = Times.local(Times.now(), harbour)

    local =
      if DateTime.to_date(local_now) == date do
        local_now
      else
        {:ok, midnight} = DateTime.new(date, ~T[08:00:00], "Etc/UTC")
        midnight
      end

    local
    |> DateTime.add(3600 - (local.minute * 60 + local.second), :second)
    |> DateTime.add(-Times.offset_seconds(harbour), :second)
    |> DateTime.truncate(:second)
  end

  defp next_slot(_date, _harbour), do: Times.now() |> DateTime.add(3600, :second)

  defp blank_to_nil(nil), do: ""
  defp blank_to_nil(value), do: to_string(value)

  defp parse_id(id) when is_integer(id), do: id

  defp parse_id(id) when is_binary(id) do
    case Integer.parse(id) do
      {value, _rest} -> value
      :error -> nil
    end
  end

  defp parse_id(_), do: nil

  defp parse_date(date) when is_binary(date) do
    case Date.from_iso8601(date) do
      {:ok, parsed} -> parsed
      _ -> nil
    end
  end

  defp parse_date(_), do: nil

  # A `datetime-local` input posts "2026-09-28T12:41" (no seconds), which ISO8601
  # parsing rejects, so seconds are filled in before parsing.
  defp parse_datetime(value) when is_binary(value) do
    value = String.trim(value)

    with true <- value != "",
         {:ok, naive} <- parse_naive(value) do
      DateTime.from_naive!(naive, "Etc/UTC")
    else
      _ -> nil
    end
  end

  defp parse_datetime(_), do: nil

  defp parse_naive(value) do
    case NaiveDateTime.from_iso8601(value) do
      {:ok, naive} -> {:ok, naive}
      {:error, _reason} -> NaiveDateTime.from_iso8601(value <> ":00")
    end
  end

  defp datetime_value(%DateTime{} = dt), do: Calendar.strftime(dt, "%Y-%m-%dT%H:%M")
  defp datetime_value(other), do: other

  # ---------------------------------------------------------------------------
  # Rendering
  # ---------------------------------------------------------------------------

  @impl true
  def render(%{live_action: :index} = assigns) do
    ~H"""
    <.page_header
      kicker="Harbour operations"
      title="Timetable"
      lead="The crossings the public boards read from. Filter by harbour and day, then add, change or remove a crossing."
    >
      <:actions>
        <a class="btn btn--primary btn--small" href={~p"/admin/sailings/new"}>New crossing</a>
      </:actions>
    </.page_header>

    <form id="sailings-filter" class="filter-bar" phx-change="filter" aria-label="Filter crossings">
      <div class="field field--inline">
        <label class="field__label" for="filters-harbour">Harbour</label>
        <select class="field__input" id="filters-harbour" name="filters[harbour_id]">
          <option
            :for={harbour <- @harbours}
            value={harbour.id}
            selected={@filters.harbour_id == harbour.id}
          >
            {harbour.code} · {harbour.name}
          </option>
        </select>
      </div>

      <div class="field field--inline">
        <label class="field__label" for="filters-date">Day</label>
        <input
          class="field__input"
          id="filters-date"
          type="date"
          name="filters[date]"
          value={@filters.date && Date.to_iso8601(@filters.date)}
        />
      </div>

      <p class="filter-bar__note">
        {length(@sailings)} crossing(s) · times shown in UTC
        <span :if={@harbour}> for {@harbour.name} ({Times.offset_label(@harbour)})</span>
      </p>
    </form>

    <.empty_state
      :if={@sailings == []}
      title="No crossings for that harbour and day"
      body="Nothing is scheduled yet. Create the first crossing with the form below and it appears on the public board straight away."
      action_href={~p"/admin/sailings/new"}
      action_label="New crossing"
    />

    <div :if={@sailings != []} class="table-wrap">
      <table class="data-table">
        <caption>
          {if @harbour,
            do: "#{@harbour.name} crossings for #{Times.format_day(@filters.date)}",
            else: "All crossings"}
        </caption>
        <thead>
          <tr>
            <th scope="col">Departs</th>
            <th scope="col">Arrives</th>
            <th scope="col">Destination</th>
            <th scope="col">Vessel</th>
            <th scope="col">Status</th>
            <th scope="col">Capacity</th>
            <th scope="col">Actions</th>
          </tr>
        </thead>
        <tbody>
          <tr :for={sailing <- @sailings} class={"row row--#{sailing.status}"}>
            <td data-label="Departs">{Times.format_time(sailing.departs_at, sailing.harbour)}</td>
            <td data-label="Arrives">{Times.format_time(sailing.arrives_at, sailing.harbour)}</td>
            <td data-label="Destination">{sailing.destination}</td>
            <td data-label="Vessel">
              {sailing.vessel.name}
              <span class="muted">· {sailing.vessel.passenger_capacity} pax</span>
            </td>
            <td data-label="Status"><.status_chip status={sailing.status} /></td>
            <td data-label="Capacity">
              <.capacity_bar capacity={Ferries.capacity(sailing)} compact={true} />
            </td>
            <td data-label="Actions" class="cell--actions">
              <a class="btn btn--small btn--ghost" href={~p"/admin/sailings/#{sailing.id}/edit"}>Edit</a>
              <.confirm_buttons
                confirming={@confirming == sailing.id}
                label="Delete"
                confirm_label="Delete crossing"
                event="delete-sailing"
                id={sailing.id}
              />
              <a class="link-quiet" href={~p"/h/#{sailing.harbour.code}"}>Board</a>
            </td>
          </tr>
        </tbody>
      </table>
    </div>
    """
  end

  def render(assigns) do
    ~H"""
    <.page_header
      kicker="Harbour operations · timetable"
      title={if @editing, do: "Edit crossing", else: "New crossing"}
      lead="Saving updates the public harbour board immediately through PubSub."
    >
      <:actions>
        <a class="btn btn--ghost btn--small" href={~p"/admin/sailings"}>Back to timetable</a>
      </:actions>
    </.page_header>

    <.empty_state
      :if={@vessels == [] or @harbours == []}
      title="Harbours and vessels are needed first"
      body="A crossing needs an active harbour and vessel. Run `mix ecto.setup` to load the demo timetable."
    />

    <.form
      :if={@vessels != [] and @harbours != []}
      for={@form}
      as={:sailing}
      id="sailing-form"
      phx-submit="save"
      class="panel form"
    >
      <div class="field">
        <label class="field__label" for="sailing-harbour">Harbour</label>
        <select class="field__input" id="sailing-harbour" name={@form[:harbour_id].name}>
          <option
            :for={harbour <- @harbours}
            value={harbour.id}
            selected={to_string(@form[:harbour_id].value) == to_string(harbour.id)}
          >
            {harbour.code} · {harbour.name}
          </option>
        </select>
        <.field_error field={@form[:harbour_id]} />
      </div>

      <div class="field">
        <label class="field__label" for="sailing-vessel">Vessel</label>
        <select class="field__input" id="sailing-vessel" name={@form[:vessel_id].name}>
          <option
            :for={vessel <- @vessels}
            value={vessel.id}
            selected={to_string(@form[:vessel_id].value) == to_string(vessel.id)}
          >
            {vessel.name} · {vessel.passenger_capacity} passengers
          </option>
        </select>
        <.field_error field={@form[:vessel_id]} />
      </div>

      <div class="field">
        <label class="field__label" for="sailing-destination">Destination</label>
        <input
          class="field__input"
          id="sailing-destination"
          name={@form[:destination].name}
          type="text"
          value={@form[:destination].value}
          required
          maxlength="80"
          placeholder="Kestrel Bay"
        />
        <.field_error field={@form[:destination]} />
      </div>

      <div class="field">
        <label class="field__label" for="sailing-departs">Departs (UTC)</label>
        <input
          class="field__input"
          id="sailing-departs"
          name={@form[:departs_at].name}
          type="datetime-local"
          value={datetime_value(@form[:departs_at].value)}
          required
        />
        <.field_error field={@form[:departs_at]} />
      </div>

      <div class="field">
        <label class="field__label" for="sailing-arrives">Arrives (UTC)</label>
        <input
          class="field__input"
          id="sailing-arrives"
          name={@form[:arrives_at].name}
          type="datetime-local"
          value={datetime_value(@form[:arrives_at].value)}
          required
        />
        <.field_error field={@form[:arrives_at]} />
      </div>

      <div class="field">
        <label class="field__label" for="sailing-status">Status</label>
        <select class="field__input" id="sailing-status" name={@form[:status].name}>
          <option
            :for={status <- Sailing.statuses()}
            value={status}
            selected={to_string(@form[:status].value) == to_string(status)}
          >
            {Sailing.status_label(status)}
          </option>
        </select>
        <.field_error field={@form[:status]} />
      </div>

      <div class="field">
        <label class="field__label" for="sailing-seats">Seats taken</label>
        <input
          class="field__input"
          id="sailing-seats"
          name={@form[:seats_taken].name}
          type="number"
          min="0"
          step="1"
          inputmode="numeric"
          value={@form[:seats_taken].value}
        />
        <p class="field__hint">Cannot exceed the selected vessel's passenger capacity.</p>
        <.field_error field={@form[:seats_taken]} />
      </div>

      <div class="form__actions">
        <button type="submit" class="btn btn--primary" phx-disable-with="Saving…">
          {if @editing, do: "Save crossing", else: "Create crossing"}
        </button>
        <a class="btn btn--ghost" href={~p"/admin/sailings"}>Cancel</a>
      </div>
    </.form>
    """
  end
end

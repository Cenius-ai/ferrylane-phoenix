defmodule FerrylaneWeb.BoardLive do
  @moduledoc """
  The public departure board for one harbour: next departures, the rest of the
  day, capacity per crossing and any delay notices, all updating live over
  PubSub with a periodic clock tick for the time-driven splits.
  """

  use FerrylaneWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, :harbours, Ferries.list_harbours())}
  end

  @impl true
  def handle_params(%{"code" => code}, _uri, socket) do
    case Ferries.get_harbour_by_code(code) do
      nil ->
        {:noreply,
         socket
         |> assign(:harbour, nil)
         |> assign(:board, nil)
         |> assign(:page_title, "Board not found")}

      %Harbour{} = harbour ->
        socket = resubscribe(socket, harbour)

        {:noreply,
         socket
         |> assign(:harbour, harbour)
         |> assign(:page_title, "#{harbour.name} departures")
         |> load_board()}
    end
  end

  def handle_params(_params, _uri, socket), do: {:noreply, socket}

  @impl true
  def handle_info(:tick, socket) do
    schedule_tick()

    case socket.assigns[:harbour] do
      %Harbour{} -> {:noreply, load_board(socket)}
      _ -> {:noreply, socket}
    end
  end

  def handle_info({event, _payload}, socket) when event in [:sailings_changed, :notice_changed] do
    if socket.assigns[:harbour] do
      {:noreply, load_board(socket)}
    else
      {:noreply, socket}
    end
  end

  def handle_info(_message, socket), do: {:noreply, socket}

  defp resubscribe(socket, harbour) do
    if connected?(socket) do
      case socket.assigns[:harbour] do
        %Harbour{id: id} when id != harbour.id ->
          Notifications.unfollow_harbour(socket.assigns.harbour)

        _ ->
          :ok
      end

      Notifications.follow_harbour(harbour)
      Notifications.follow_notices()
      schedule_tick()
    end

    socket
  end

  defp schedule_tick, do: Process.send_after(self(), :tick, Times.tick_ms())

  defp load_board(socket), do: assign(socket, :board, Ferries.board(socket.assigns.harbour))

  defp other_board(harbours, current) do
    Enum.find(harbours, &(&1.id != current.id)) || current
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div :if={@harbour == nil}>
      <.page_header
        kicker="Ferrylane · board not found"
        title="There is no board at that harbour code"
        lead="Harbour codes are three letters, for example HRB. Pick a board from the list below."
      />

      <.empty_state
        :if={@harbours != []}
        title="Unknown harbour code"
        body={"We serve #{Enum.map_join(@harbours, ", ", & &1.code)}. Open one of those boards instead."}
        action_href={~p"/h/#{hd(@harbours).code}"}
        action_label={"Open #{hd(@harbours).name}"}
      />

      <.empty_state
        :if={@harbours == []}
        title="No harbour boards yet"
        body="Ferrylane has no harbour boards configured. Run `mix ecto.setup` to load the demo timetable."
      />

      <.harbour_switcher :if={@harbours != []} harbours={@harbours} />
    </div>

    <div :if={@harbour}>
      <.page_header
        kicker={"#{@harbour.city} · #{@harbour.region}"}
        title={"#{@harbour.name} departures"}
        lead={@harbour.description}
      >
        <:actions>
          <p class="live-note">
            <span class="live-note__dot" aria-hidden="true"></span>
            Live · updated {Times.relative(@board.now)}
          </p>
          <a :if={@current_user} class="btn btn--ghost btn--small" href="/subscriptions">
            Alert me about delays
          </a>
          <a :if={is_nil(@current_user)} class="btn btn--ghost btn--small" href="/sign-in">
            Sign in for delay alerts
          </a>
        </:actions>
      </.page_header>

      <.notice_banner :for={notice <- @board.notices} notice={notice} harbour={@harbour} />

      <.harbour_switcher harbours={@harbours} current={@harbour} />

      <.time_note harbour={@harbour} />

      <.empty_state
        :if={@board.total == 0}
        title={"No crossings from #{@harbour.name} today"}
        body="Nothing is scheduled from this harbour today. Pick another harbour from the board switcher above."
        action_href={~p"/h/#{other_board(@harbours, @harbour).code}"}
        action_label={"Open #{other_board(@harbours, @harbour).name}"}
      />

      <.departures_section
        :if={@board.total > 0}
        title="Next departures"
        hint="The next five crossings, soonest first."
        sailings={@board.next}
        harbour={@harbour}
        empty_title="No more crossings today"
        empty_body={"Every crossing from #{@harbour.name} has left. Pick another harbour for later crossings."}
        empty_action_href={~p"/h/#{other_board(@harbours, @harbour).code}"}
        empty_action_label={"Open #{other_board(@harbours, @harbour).name}"}
      />

      <.departures_section
        :if={@board.total > 0 and @board.later != []}
        title="Later today"
        hint="Crossings still to come from this harbour today."
        sailings={@board.later}
        harbour={@harbour}
        empty_title="Nothing later today"
        empty_body="There are no further crossings scheduled today."
      />

      <.departures_section
        :if={@board.departed != []}
        title="Departed earlier today"
        hint="Shown for reference; these crossings have already sailed."
        sailings={@board.departed}
        harbour={@harbour}
        empty_title="Nothing has sailed yet"
        empty_body="The first crossing of the day is still to come."
      />
    </div>
    """
  end
end

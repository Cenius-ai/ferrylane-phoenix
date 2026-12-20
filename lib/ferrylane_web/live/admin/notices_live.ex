defmodule FerrylaneWeb.Admin.NoticesLive do
  @moduledoc """
  Admin delay notices: compose a draft, edit it, publish it (which fans out one
  alert and one rendered email copy per subscribed commuter), unpublish it or
  delete it.
  """

  use FerrylaneWeb, :live_view

  alias FerrylaneWeb.FormErrors

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Notifications.follow_notices()
      Enum.each(Ferries.list_harbours(), &Notifications.follow_harbour/1)
    end

    harbour = Ferries.default_harbour()

    {:ok,
     socket
     |> assign(:page_title, "Delay notices")
     |> assign(:harbours, Ferries.list_harbours())
     |> assign(:sailings, sailings_for(harbour))
     |> assign(:confirming, nil)
     |> assign(:editing, nil)
     |> assign(:form, nil)
     |> assign_counts()
     |> load_notices()}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    case socket.assigns.live_action do
      :new ->
        harbour = Ferries.default_harbour()

        {:noreply,
         socket
         |> assign(:sailings, sailings_for(harbour))
         |> assign(
           :form,
           to_form(
             %{
               "harbour_id" => harbour && to_string(harbour.id),
               "sailing_id" => "",
               "severity" => "minor",
               "headline" => "",
               "body" => ""
             },
             as: :notice
           )
         )}

      :edit ->
        case Notifications.get_notice(parse_id(params["id"])) do
          %DelayNotice{} = notice ->
            {:noreply,
             socket
             |> assign(:editing, notice)
             |> assign(:sailings, sailings_for(notice.harbour))
             |> assign(:form, to_form(notice_params(notice), as: :notice))}

          nil ->
            {:noreply,
             socket
             |> put_flash(:error, "That notice no longer exists.")
             |> push_navigate(to: ~p"/admin/notices")}
        end

      _ ->
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("harbour-changed", %{"notice" => params}, socket) do
    harbour = Ferries.get_harbour(parse_id(params["harbour_id"]))

    {:noreply,
     socket
     |> assign(:sailings, sailings_for(harbour))
     |> assign(:form, to_form(params, as: :notice))}
  end

  def handle_event("save", %{"notice" => params} = payload, socket) do
    case persist(socket, params) do
      {:ok, notice} ->
        {:noreply,
         socket |> announce(payload["commit"], notice) |> push_navigate(to: ~p"/admin/notices")}

      {:error, changeset} ->
        message =
          changeset
          |> FormErrors.to_map()
          |> FormErrors.summary()
          |> List.first() || "Please check the highlighted field."

        {:noreply,
         socket
         |> assign(:form, to_form(changeset, as: :notice))
         |> put_flash(:error, message)}
    end
  end

  def handle_event("publish", %{"id" => id}, socket) do
    case Notifications.get_notice(parse_id(id)) do
      %DelayNotice{} = notice ->
        case Notifications.publish_notice(notice) do
          {:ok, _notice, inserted} ->
            {:noreply,
             socket
             |> load_notices()
             |> put_flash(:info, publish_message(inserted, notice.harbour))}

          {:error, _reason} ->
            {:noreply,
             socket |> load_notices() |> put_flash(:error, "We could not publish that notice.")}
        end

      nil ->
        {:noreply, socket |> load_notices() |> put_flash(:error, "That notice no longer exists.")}
    end
  end

  def handle_event("unpublish", %{"id" => id}, socket) do
    case Notifications.get_notice(parse_id(id)) do
      %DelayNotice{} = notice ->
        case Notifications.unpublish_notice(notice) do
          {:ok, _} ->
            {:noreply,
             socket
             |> load_notices()
             |> put_flash(:info, "Notice withdrawn — its banner has left the harbour board.")}

          {:error, _reason} ->
            {:noreply,
             socket |> load_notices() |> put_flash(:error, "We could not withdraw that notice.")}
        end

      nil ->
        {:noreply, socket |> load_notices() |> put_flash(:error, "That notice no longer exists.")}
    end
  end

  def handle_event("ask-delete", %{"id" => id}, socket),
    do: {:noreply, assign(socket, :confirming, parse_id(id))}

  def handle_event("cancel-delete", _params, socket),
    do: {:noreply, assign(socket, :confirming, nil)}

  def handle_event("delete-notice", %{"id" => id}, socket) do
    socket = assign(socket, :confirming, nil)

    case Notifications.get_notice(parse_id(id)) do
      %DelayNotice{} = notice ->
        case Notifications.delete_notice(notice) do
          {:ok, _} ->
            {:noreply,
             socket
             |> load_notices()
             |> put_flash(:info, "Notice deleted — it has left the boards and commuter inboxes.")}

          {:error, _} ->
            {:noreply,
             socket |> load_notices() |> put_flash(:error, "We could not delete that notice.")}
        end

      nil ->
        {:noreply,
         socket |> load_notices() |> put_flash(:error, "That notice has already been deleted.")}
    end
  end

  @impl true
  def handle_info({:notice_changed, _harbour_id}, socket) do
    {:noreply, socket |> assign_counts() |> load_notices()}
  end

  def handle_info({event, _payload}, socket) when event in [:sailings_changed] do
    {:noreply, load_notices(socket)}
  end

  def handle_info(_message, socket), do: {:noreply, socket}

  # ---------------------------------------------------------------------------
  # Data
  # ---------------------------------------------------------------------------

  defp load_notices(socket) do
    socket
    |> assign(:published, Notifications.list_notices(:published))
    |> assign(:drafts, Notifications.list_notices(:draft))
    |> assign(:delivery_counts, delivery_counts())
  end

  defp assign_counts(socket) do
    counts = Notifications.notice_counts()
    assign(socket, :notice_counts, counts)
  end

  defp delivery_counts do
    Ferrylane.Notifications.DelayNotice
    |> Ferrylane.Repo.all()
    |> Map.new(&{&1.id, Notifications.delivery_count(&1)})
  end

  defp sailings_for(nil), do: []

  defp sailings_for(%Harbour{} = harbour) do
    Ferries.list_sailings(
      harbour: harbour,
      harbour_id: harbour.id,
      date: Times.local_date(Times.now(), harbour)
    )
  end

  defp persist(socket, params) do
    case socket.assigns.editing do
      %DelayNotice{} = notice ->
        Notifications.update_notice(notice, params, socket.assigns.current_user)

      _ ->
        Notifications.create_notice(params, socket.assigns.current_user)
    end
  end

  defp announce(socket, "publish", %DelayNotice{} = notice) do
    case Notifications.publish_notice(notice) do
      {:ok, _notice, inserted} ->
        put_flash(socket, :info, publish_message(inserted, harbour_of(notice)))

      {:error, _reason} ->
        put_flash(socket, :error, "The notice was saved but could not be published.")
    end
  end

  defp announce(socket, _commit, %DelayNotice{} = notice) do
    message =
      if DelayNotice.published?(notice) do
        "Notice saved. Commuters already alerted keep their copy."
      else
        "Draft saved. Publish it to alert the commuters of #{harbour_of(notice).name}."
      end

    put_flash(socket, :info, message)
  end

  # A freshly inserted notice carries an unloaded association, so the harbour is
  # read back when the notice itself does not have it.
  defp harbour_of(%DelayNotice{harbour: %Harbour{} = harbour}), do: harbour
  defp harbour_of(%DelayNotice{harbour_id: harbour_id}), do: Ferries.get_harbour(harbour_id)

  defp publish_message(0, harbour) do
    "Published for #{harbour.name}. No commuters follow that harbour yet, so no alerts were sent."
  end

  defp publish_message(1, harbour) do
    "Published for #{harbour.name} — one commuter alert and email copy created."
  end

  defp publish_message(count, harbour) do
    "Published for #{harbour.name} — #{count} commuter alerts and email copies created."
  end

  defp notice_params(%DelayNotice{} = notice) do
    %{
      "harbour_id" => to_string(notice.harbour_id),
      "sailing_id" => (notice.sailing_id && to_string(notice.sailing_id)) || "",
      "severity" => to_string(notice.severity),
      "headline" => notice.headline,
      "body" => notice.body
    }
  end

  defp parse_id(id) when is_integer(id), do: id

  defp parse_id(id) when is_binary(id) do
    case Integer.parse(id) do
      {value, _rest} -> value
      :error -> nil
    end
  end

  defp parse_id(_), do: nil

  # ---------------------------------------------------------------------------
  # Rendering
  # ---------------------------------------------------------------------------

  @impl true
  def render(%{live_action: :index} = assigns) do
    ~H"""
    <.page_header
      kicker="Harbour operations"
      title="Delay notices"
      lead="Published notices drive the live alerts and email copies commuters receive; drafts stay internal until you publish them."
    >
      <:actions>
        <a class="btn btn--primary btn--small" href={~p"/admin/notices/new"}>Compose notice</a>
      </:actions>
    </.page_header>

    <section aria-labelledby="published-heading">
      <.section_title label="Published" count={@notice_counts.published} tone="warn" />
      <h2 class="visually-hidden" id="published-heading">Published notices</h2>

      <.empty_state
        :if={@published == []}
        title="Nothing is published yet"
        body="Compose a notice and publish it: every commuter following that harbour gets an alert and a stored email copy."
        action_href={~p"/admin/notices/new"}
        action_label="Compose notice"
      />

      <ul :if={@published != []} class="notice-admin-list">
        <li
          :for={notice <- @published}
          class="panel notice-admin"
          id={"notice-" <> to_string(notice.id)}
        >
          <header class="notice-admin__head">
            <.severity_chip severity={notice.severity} />
            <h3 class="notice-admin__headline">{notice.headline}</h3>
          </header>
          <p class="notice-admin__body">{notice.body}</p>
          <p class="notice-admin__meta">
            <a href={~p"/h/#{notice.harbour.code}"}>{notice.harbour.name}</a>
            <span class="muted">·</span>
            <span>published {Times.format_stamp(notice.published_at, notice.harbour)}</span>
            <span class="muted">·</span>
            <span>{Map.get(@delivery_counts, notice.id, 0)} alert(s) sent</span>
            <span :if={notice.sailing}>
              <span class="muted">·</span>
              affects {notice.sailing.destination} at {Times.format_time(
                notice.sailing.departs_at,
                notice.harbour
              )}
            </span>
          </p>
          <footer class="notice-admin__actions">
            <button
              type="button"
              class="btn btn--small btn--ghost"
              phx-click="unpublish"
              phx-value-id={notice.id}
              phx-disable-with="Withdrawing…"
            >
              Unpublish
            </button>
            <a class="btn btn--small btn--ghost" href={~p"/admin/notices/#{notice.id}/edit"}>Edit</a>
            <.confirm_buttons
              confirming={@confirming == notice.id}
              label="Delete"
              confirm_label="Delete notice"
              event="delete-notice"
              id={notice.id}
            />
          </footer>
        </li>
      </ul>
    </section>

    <section aria-labelledby="drafts-heading">
      <.section_title label="Drafts" count={@notice_counts.drafts} />
      <h2 class="visually-hidden" id="drafts-heading">Draft notices</h2>

      <.empty_state
        :if={@drafts == []}
        title="No drafts waiting"
        body="Notices you save without publishing stay here until you are ready to alert commuters."
      />

      <ul :if={@drafts != []} class="notice-admin-list">
        <li
          :for={notice <- @drafts}
          class="panel notice-admin notice-admin--draft"
          id={"notice-" <> to_string(notice.id)}
        >
          <header class="notice-admin__head">
            <.severity_chip severity={notice.severity} />
            <h3 class="notice-admin__headline">{notice.headline}</h3>
            <span class="chip chip--draft"><span class="chip__glyph" aria-hidden="true">✎</span><span>Draft</span></span>
          </header>
          <p class="notice-admin__body">{notice.body}</p>
          <p class="notice-admin__meta">
            {notice.harbour.name}
            <span class="muted">·</span>
            <span>created {Times.relative(notice.inserted_at)}</span>
            <span class="muted">·</span>
            <span>{Notifications.subscriber_count(notice.harbour)} commuter(s) would be alerted</span>
          </p>
          <footer class="notice-admin__actions">
            <button
              type="button"
              class="btn btn--small btn--primary"
              phx-click="publish"
              phx-value-id={notice.id}
              phx-disable-with="Publishing…"
            >
              Publish
            </button>
            <a class="btn btn--small btn--ghost" href={~p"/admin/notices/#{notice.id}/edit"}>Edit</a>
            <.confirm_buttons
              confirming={@confirming == notice.id}
              label="Delete"
              confirm_label="Delete notice"
              event="delete-notice"
              id={notice.id}
            />
          </footer>
        </li>
      </ul>
    </section>
    """
  end

  def render(assigns) do
    ~H"""
    <.page_header
      kicker="Harbour operations · delay notices"
      title={if @editing, do: "Edit notice", else: "Compose delay notice"}
      lead="Publishing fans out exactly one alert and one email copy per subscriber of the chosen harbour."
    >
      <:actions>
        <a class="btn btn--ghost btn--small" href={~p"/admin/notices"}>Back to notices</a>
      </:actions>
    </.page_header>

    <.form
      :if={@harbours != []}
      for={@form}
      as={:notice}
      id="notice-form"
      phx-submit="save"
      phx-change="harbour-changed"
      class="panel form"
    >
      <div class="field">
        <label class="field__label" for="notice-harbour">Harbour</label>
        <select class="field__input" id="notice-harbour" name={@form[:harbour_id].name}>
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
        <label class="field__label" for="notice-sailing">Affected crossing (optional)</label>
        <select class="field__input" id="notice-sailing" name={@form[:sailing_id].name}>
          <option value="" selected={to_string(@form[:sailing_id].value) in ["", "nil"]}>
            No specific crossing
          </option>
          <option
            :for={sailing <- @sailings}
            value={sailing.id}
            selected={to_string(@form[:sailing_id].value) == to_string(sailing.id)}
          >
            {Times.format_time(sailing.departs_at, sailing.harbour)} to {sailing.destination}
          </option>
        </select>
        <.field_error field={@form[:sailing_id]} />
      </div>

      <div class="field">
        <label class="field__label" for="notice-severity">Severity</label>
        <select class="field__input" id="notice-severity" name={@form[:severity].name}>
          <option
            :for={severity <- DelayNotice.severities()}
            value={severity}
            selected={to_string(@form[:severity].value) == to_string(severity)}
          >
            {DelayNotice.severity_label(severity)}
          </option>
        </select>
        <.field_error field={@form[:severity]} />
      </div>

      <div class="field">
        <label class="field__label" for="notice-headline">Headline</label>
        <input
          class="field__input"
          id="notice-headline"
          name={@form[:headline].name}
          type="text"
          value={@form[:headline].value}
          maxlength={DelayNotice.headline_max()}
          required
          placeholder="09:00 crossing to Kestrel Bay delayed by 15 minutes"
        />
        <p class="field__hint">
          Up to {DelayNotice.headline_max()} characters. This becomes the email subject.
        </p>
        <.field_error field={@form[:headline]} />
      </div>

      <div class="field">
        <label class="field__label" for="notice-body">Message</label>
        <textarea
          class="field__input field__input--area"
          id="notice-body"
          name={@form[:body].name}
          rows="5"
          required
        >{@form[:body].value}</textarea>
        <p class="field__hint">What is happening, and what commuters should do about it.</p>
        <.field_error field={@form[:body]} />
      </div>

      <div class="form__actions">
        <button
          type="submit"
          name="commit"
          value="draft"
          class="btn btn--primary"
          phx-disable-with="Saving…"
        >
          {if @editing, do: "Save changes", else: "Save draft"}
        </button>
        <button
          type="submit"
          name="commit"
          value="publish"
          class="btn btn--ghost"
          phx-disable-with="Publishing…"
        >
          Save and publish
        </button>
        <a class="btn btn--ghost" href={~p"/admin/notices"}>Cancel</a>
      </div>
    </.form>

    <.empty_state
      :if={@harbours == []}
      title="No harbours yet"
      body="A delay notice belongs to a harbour. Run `mix ecto.setup` to load the demo harbours first."
    />
    """
  end
end

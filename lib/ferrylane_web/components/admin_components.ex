defmodule FerrylaneWeb.Components.Admin do
  @moduledoc "Harbour-operations pieces: inline field errors and two-step confirmations."

  use FerrylaneWeb, :components

  import FerrylaneWeb.CoreComponents, only: [field_message: 1]

  @doc "Inline error message for a form field (`@form[:field]`)."
  attr :field, :map, required: true

  def field_error(assigns) do
    assigns = Map.put(assigns, :message, field_message(assigns.field))

    ~H"""
    <p :if={@message} class="field__error" id={"#{@field.id}-error"} role="alert">
      {@message}
    </p>
    """
  end

  @doc """
  A destructive action behind an explicit confirmation: the first click asks,
  the second performs the event the caller handles.
  """
  attr :confirming, :boolean, required: true
  attr :label, :string, required: true
  attr :confirm_label, :string, default: "Confirm"
  attr :event, :string, required: true
  attr :id, :any, required: true
  attr :ask_event, :string, default: "ask-delete"
  attr :cancel_event, :string, default: "cancel-delete"

  def confirm_buttons(assigns) do
    ~H"""
    <span class="confirm">
      <button
        :if={not @confirming}
        type="button"
        class="btn btn--small btn--danger"
        phx-click={@ask_event}
        phx-value-id={@id}
      >
        {@label}
      </button>

      <span :if={@confirming} class="confirm__group">
        <span class="confirm__prompt">Are you sure?</span>
        <button
          type="button"
          class="btn btn--small btn--danger"
          phx-click={@event}
          phx-value-id={@id}
          phx-disable-with="Working…"
        >
          {@confirm_label}
        </button>
        <button
          type="button"
          class="btn btn--small btn--ghost"
          phx-click={@cancel_event}
          phx-value-id={@id}
        >
          Cancel
        </button>
      </span>
    </span>
    """
  end

  @doc "Timezone note shown wherever local harbour times are rendered."
  attr :harbour, :map, required: true

  def time_note(assigns) do
    ~H"""
    <p class="time-note">
      Times shown in {@harbour.name} local time (<span class="mono">{Times.offset_label(@harbour)}</span>).
    </p>
    """
  end
end

defmodule FerrylaneWeb.CoreComponents do
  @moduledoc "Small shared building blocks used across every Ferrylane screen."

  use Phoenix.Component

  attr :flash, :map, default: %{}
  attr :id, :string, default: "flash-group"

  def flash_group(assigns) do
    ~H"""
    <div id={@id} class="flash-group" aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />
    </div>
    """
  end

  attr :kind, :atom, required: true
  attr :flash, :map, required: true

  def flash(assigns) do
    assigns = Map.put(assigns, :message, Phoenix.Flash.get(assigns.flash, assigns.kind))

    ~H"""
    <p
      :if={@message}
      class={"flash flash--#{@kind}"}
      role={if @kind == :error, do: "alert", else: "status"}
    >
      <span class="flash__kind">{if @kind == :error, do: "Error", else: "Notice"}</span>
      <span>{@message}</span>
    </p>
    """
  end

  @doc """
  Turns a changeset error (`{message, opts}`) into the human sentence shown next
  to a form field.
  """
  def translate_error({message, opts}) do
    Enum.reduce(opts, message, fn {key, value}, acc ->
      String.replace(acc, "%{#{key}}", to_string(value))
    end)
  end

  def translate_error(message) when is_binary(message), do: message
  def translate_error(other), do: to_string(other)

  @doc "Human sentence for the first error on a form field, or nil."
  def field_message(%{errors: errors}) when is_list(errors) do
    case List.first(errors) do
      nil -> nil
      error -> error |> translate_error() |> String.capitalize()
    end
  end

  def field_message(_), do: nil

  attr :label, :string, required: true
  attr :value, :any, required: true
  attr :meta, :string, default: nil
  attr :tone, :string, default: nil

  def stat(assigns) do
    ~H"""
    <div class={"stat" <> if(@tone, do: " stat--#{@tone}", else: "")}>
      <p class="stat__label">{@label}</p>
      <p class="stat__value">{@value}</p>
      <p :if={@meta} class="stat__meta">{@meta}</p>
    </div>
    """
  end

  attr :title, :string, required: true
  attr :body, :string, required: true
  attr :action_href, :string, default: nil
  attr :action_label, :string, default: nil
  attr :tone, :string, default: "neutral"

  def empty_state(assigns) do
    ~H"""
    <div class={"empty empty--#{@tone}"}>
      <p class="empty__title">{@title}</p>
      <p class="empty__body">{@body}</p>
      <p :if={@action_href && @action_label} class="empty__actions">
        <a class="btn btn--primary btn--small" href={@action_href}>{@action_label}</a>
      </p>
    </div>
    """
  end

  attr :title, :string, required: true
  attr :lead, :string, default: nil
  attr :kicker, :string, default: nil
  slot :actions

  def page_header(assigns) do
    ~H"""
    <header class="page-header">
      <div>
        <p :if={@kicker} class="page-header__kicker">{@kicker}</p>
        <h1 class="page-header__title">{@title}</h1>
        <p :if={@lead} class="page-header__lead">{@lead}</p>
      </div>
      <div :if={@actions != []} class="page-header__actions">
        {render_slot(@actions)}
      </div>
    </header>
    """
  end

  attr :label, :string, required: true
  attr :count, :integer, default: 0
  attr :tone, :string, default: "info"

  def section_title(assigns) do
    ~H"""
    <h2 class={"section-title section-title--#{@tone}"}>
      <span class="section-title__rule" aria-hidden="true">──</span>
      <span>{@label}</span>
      <span class="section-title__count">{@count}</span>
      <span class="section-title__rule" aria-hidden="true">──────────────────────────────</span>
    </h2>
    """
  end
end

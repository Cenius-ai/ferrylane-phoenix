defmodule FerrylaneWeb.ErrorJSON do
  @moduledoc "JSON error bodies for non-HTML requests (the LiveView socket, probes)."

  def render(template, _assigns) do
    %{errors: %{detail: Phoenix.Controller.status_message_from_template(template)}}
  end
end

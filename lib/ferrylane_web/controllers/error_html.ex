defmodule FerrylaneWeb.ErrorHTML do
  @moduledoc """
  Friendly, styled error pages inside the Ferrylane shell — never a Phoenix
  debug dump, and never a stack trace in the response body.
  """

  use FerrylaneWeb, :html

  alias FerrylaneWeb.Layouts

  def render(template, assigns) do
    {status, title, message} = error_for(template)

    Layouts.error_page(
      Map.merge(assigns, %{
        status: status,
        title: title,
        message: message,
        page_title: title
      })
    )
  end

  defp error_for("404.html") do
    {404, "That page is not on any pier",
     "We could not find what you asked for. The network overview lists every harbour we serve."}
  end

  defp error_for("500.html") do
    {500, "Something went wrong on the quayside",
     "The board could not be prepared just now. Please try again in a moment."}
  end

  defp error_for(template) do
    status =
      case Integer.parse(to_string(template)) do
        {code, _rest} when code in 100..599 -> code
        _ -> 500
      end

    {status, Phoenix.Controller.status_message_from_template(template),
     "That request could not be completed. The boards are still running."}
  end
end

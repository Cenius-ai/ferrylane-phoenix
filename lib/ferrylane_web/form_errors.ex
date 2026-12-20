defmodule FerrylaneWeb.FormErrors do
  @moduledoc """
  Turns a changeset into the per-field messages the server-rendered auth forms
  display next to each input.
  """

  @doc "Returns `%{field => [message, ...]}` with placeholders interpolated."
  def to_map(%Ecto.Changeset{} = changeset) do
    changeset
    |> Ecto.Changeset.traverse_errors(fn {message, opts} -> interpolate(message, opts) end)
    |> Map.new(fn {field, messages} -> {field, Enum.map(messages, &sentence/1)} end)
  end

  @doc "The first message for a field, or nil."
  def first(messages, field) when is_map(messages), do: List.first(Map.get(messages, field, []))

  def summary(messages) when is_map(messages) do
    messages
    |> Enum.sort_by(fn {field, _} -> to_string(field) end)
    |> Enum.map(fn {_field, [message | _]} -> message end)
  end

  defp interpolate(message, opts) do
    Enum.reduce(opts, message, fn {key, value}, acc ->
      String.replace(acc, "%{#{key}}", to_string(value))
    end)
  end

  defp sentence(message) do
    case String.trim(to_string(message)) do
      "" -> "is invalid"
      trimmed -> String.capitalize(trimmed)
    end
  end
end

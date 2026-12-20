defmodule Ferrylane.Topics do
  @moduledoc """
  PubSub topics. Boards listen to their own harbour, commuters to their own
  user channel, and every screen that shows notices listens to the global feed.
  """

  alias Ferrylane.Ferries.Harbour

  def notices, do: "ferrylane:notices"

  def harbour(%Harbour{code: code}), do: harbour(code)

  def harbour(code) when is_binary(code), do: "ferrylane:harbour:#{String.upcase(code)}"
  def harbour(code), do: harbour(to_string(code))

  def user(id), do: "ferrylane:user:#{id}"

  # Broadcasting is a no-op while the PubSub registry is not running yet (for
  # example while Boot seeds the database before the supervision tree is up).
  def broadcast(topic, message) do
    if Process.whereis(Ferrylane.PubSub) do
      Phoenix.PubSub.broadcast(Ferrylane.PubSub, topic, message)
    else
      :ok
    end
  end

  def subscribe(topic), do: Phoenix.PubSub.subscribe(Ferrylane.PubSub, topic)

  def unsubscribe(topic), do: Phoenix.PubSub.unsubscribe(Ferrylane.PubSub, topic)
end

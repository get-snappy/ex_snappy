defmodule ExSnappy.SnapshotError do
  @moduledoc """
  Raised when a snapshot can't be delivered to go-snappy and `:on_error` is set to `:raise`.
  """
  defexception [:name, :reason]

  @impl true
  def message(%{name: name, reason: reason}) do
    "snapshot #{inspect(name)} was not delivered to go-snappy: #{ExSnappy.SnapshotError.format_reason(reason)}"
  end

  @doc false
  def format_reason(reason) when is_binary(reason), do: reason
  def format_reason(reason), do: inspect(reason)
end

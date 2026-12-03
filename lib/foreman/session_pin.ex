defmodule Foreman.SessionPin do
  @moduledoc "Board pin preference, separate from the session lifecycle."
  use Foreman.Fsm, observed_never_invalid: true

  initial(:unpinned)
  state(:unpinned)
  state(:pinned)
  event(:pin, source: :claimed)
  event(:unpin, source: :claimed)
  event(:expire, source: :observed)
  guard(:expired?)
  transition(:pin, from: :unpinned, to: :unpinned, guard: :expired?)
  transition(:pin, from: :pinned, to: :unpinned, guard: :expired?)
  transition(:pin, from: :unpinned, to: :pinned)
  transition(:pin, from: :pinned, to: :pinned)
  transition(:unpin, from: :any, to: :unpinned)
  transition(:expire, from: :any, to: :unpinned, guard: :expired?)
  transition(:expire, from: :any, to: :stay)

  def expired?(data, _), do: Map.get(data, :expired, false)
end

defmodule Foreman.DeliveryMachine do
  @moduledoc "One CLI delivery attempt: HTTP, optional durable fallback, then a terminal result."
  use Foreman.Fsm
  initial(:sending)
  state(:sending)
  state(:spooling_not_reached)
  state(:spooling_after_timeout)
  state(:finished)
  event(:accepted, source: :claimed)
  event(:conflict, source: :claimed)
  event(:refused, source: :claimed)
  event(:not_queued, source: :claimed)
  event(:not_sent, source: :claimed)
  event(:timed_out, source: :claimed)
  event(:saved, source: :claimed)
  event(:failed, source: :claimed)
  effects([:reply, :persist])
  transition(:accepted, from: :sending, to: :finished, do: [reply: :saved])
  transition(:conflict, from: :sending, to: :finished, do: [reply: :out_of_order])
  transition(:refused, from: :sending, to: :finished, do: [reply: :refused])
  transition(:not_queued, from: :sending, to: :finished, do: [reply: :unavailable])
  transition(:not_sent, from: :sending, to: :spooling_not_reached, do: [persist: :request])
  transition(:timed_out, from: :sending, to: :spooling_after_timeout, do: [persist: :request])
  transition(:saved, from: :spooling_not_reached, to: :finished, do: [reply: :queued])
  transition(:failed, from: :spooling_not_reached, to: :finished, do: [reply: :not_saved])
  transition(:saved, from: :spooling_after_timeout, to: :finished, do: [reply: :unknown])
  transition(:failed, from: :spooling_after_timeout, to: :finished, do: [reply: :unknown])

  invalid([:accepted, :conflict, :refused, :not_queued, :not_sent, :timed_out, :saved, :failed],
    from: :any
  )
end

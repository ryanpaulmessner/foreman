defmodule Foreman.PaneTyping do
  @moduledoc "One synchronous typing attempt; terminal results never retry."
  use Foreman.Fsm
  initial(:checking)
  state(:checking)
  state(:typing)
  state(:entered)
  state(:not_entered)
  state(:refused)
  state(:failed_while_typing)
  event(:ready, source: :observed)
  event(:blocked, source: :observed)
  event(:submitted, source: :observed)
  event(:mismatch, source: :observed)
  event(:failed, source: :observed)
  transition(:ready, from: :checking, to: :typing)
  transition(:blocked, from: :checking, to: :refused)
  transition(:submitted, from: :typing, to: :entered)
  transition(:mismatch, from: :typing, to: :not_entered)
  transition(:failed, from: :typing, to: :failed_while_typing)
  invalid([:ready, :blocked, :submitted, :mismatch, :failed], from: :any)
end

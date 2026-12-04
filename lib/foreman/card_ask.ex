defmodule Foreman.CardAsk do
  @moduledoc """
  Ask on an open card (question cards spec, Decision 40, as changed by Ryan on
  2026-11-04, cards 602ad7c1 and 8ff81918). The card has one text box; Ask sends
  its text to the asking session through the queue and the card stays open.

  - `idle`: nothing to show under the footer.
  - `copy`: the source is unknown or ended; show the hint and copy field.
  - `failed`: enqueueing failed; show the reason. A duplicate waiting question
    has no retry control or copy field.

  Delivery and waiting belong to `Foreman.QueuedNote`, not this page machine.
  Enqueuing clears the text box; cancellation restores the queue's saved text.
  """
  use Foreman.Fsm
  initial(:idle)
  state(:idle)
  state(:copy)
  state(:failed)
  event(:queued, source: :observed)
  event(:cancelled, source: :observed)
  event(:unsendable, source: :observed)
  event(:failed, source: :observed)
  event(:card_closed)
  effects([:clear_text])
  transition(:queued, from: :any, to: :idle, do: [clear_text: :card])
  transition(:cancelled, from: :any, to: :idle)
  transition(:unsendable, from: :any, to: :copy)
  transition(:failed, from: :any, to: :failed)
  transition(:card_closed, from: :any, to: :idle)
end

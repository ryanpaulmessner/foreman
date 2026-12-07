defmodule Foreman.SessionFinish do
  @moduledoc "Finish eligibility, separate from lifecycle and persisted across monitor restarts."
  use Foreman.Fsm, observed_never_invalid: true

  initial(:ready)
  state(:ready)
  state(:launching)
  state(:resuming)
  event(:launch)
  event(:resume)
  event(:idle, source: :observed)
  event(:finish, source: :observed)
  event(:question_closed, source: :observed)
  event(:mark_unseen)
  guard(:idle?)
  effects([:record])

  transition(:mark_unseen, from: :any, to: :stay, guard: :idle?, do: [record: :unseen])
  invalid(:mark_unseen, from: :any)

  def idle?(data, _), do: data.state == "idle" and is_nil(data.ended_at)

  transition(:question_closed, from: :any, to: :ready)
  transition(:launch, from: :any, to: :launching)
  transition(:resume, from: :any, to: :resuming)
  transition([:idle, :finish], from: :resuming, to: :ready)
  transition([:idle, :finish], from: :launching, to: :ready, do: [record: :finish])
  transition(:finish, from: :ready, to: :ready, do: [record: :finish])
  transition(:idle, from: :ready, to: :ready)

  def load("resuming"), do: :resuming
  def load("launching"), do: :launching
  def load(_), do: :ready
  def dump(:ready), do: nil
  def dump(phase), do: Atom.to_string(phase)
end

defmodule Foreman.SendWait do
  @moduledoc """
  How `foreman send` watches its message after the board accepted it (safe-send spec,
  decision 7). It polls the message until it has an end state. With `--wait`, a typed
  message is then watched until the target next becomes idle or waiting, or ends.

  `data` holds `now`, `deadline` (when the message must have an end state), `last_ok_at`
  (the last poll the board answered) and `wait` (the `--wait` switch). The payload of
  `status` is the board's `send_status` reply.
  """
  use Foreman.Fsm

  @final ~w(sent_started sent_not_started not_entered expired cancelled session_ended failed_while_typing)
  @typed ~w(sent_started sent_not_started)
  @refusals ~w(usage out_of_order refused token_missing token_rejected too_large)

  def final_states, do: @final

  initial(:message)
  state(:message)
  state(:target)
  state(:finished)
  event(:status, source: :observed)
  effects([:reply, :poll])
  guard(:refused?)
  guard(:typed_and_wait?)
  guard(:final?)
  guard(:overdue?)
  guard(:settled?)
  guard(:outage?)

  transition(:status, from: :message, to: :finished, guard: :refused?, do: [reply: :result])

  transition(:status,
    from: :message,
    to: :target,
    guard: :typed_and_wait?,
    do: [poll: :again]
  )

  transition(:status, from: :message, to: :finished, guard: :final?, do: [reply: :message])
  transition(:status, from: :message, to: :finished, guard: :overdue?, do: [reply: :unknown])
  transition(:status, from: :message, to: :stay, do: [poll: :again])
  transition(:status, from: :target, to: :finished, guard: :refused?, do: [reply: :result])
  transition(:status, from: :target, to: :finished, guard: :settled?, do: [reply: :target])
  transition(:status, from: :target, to: :finished, guard: :outage?, do: [reply: :unavailable])
  transition(:status, from: :target, to: :stay, do: [poll: :again])
  invalid([:status], from: :any)

  def refused?(_, body), do: body["kind"] in @refusals
  def final?(_, body), do: body["state"] in @final
  def typed_and_wait?(data, body), do: data[:wait] == true and body["state"] in @typed

  def overdue?(%{now: now, deadline: deadline}, _) when is_integer(now) and is_integer(deadline),
    do: now >= deadline

  def overdue?(_, _), do: false

  @doc """
  The target ended, or it is idle or waiting after the message: for "sent, started" a
  state newer than the Enter, for "sent, not started" its state now.
  """
  def settled?(_, %{"target_state" => "ended"}), do: true

  def settled?(_, %{"target_state" => state} = body) when is_binary(state) do
    (state == "idle" or String.starts_with?(state, "waiting.")) and
      (body["state"] == "sent_not_started" or after_enter?(body))
  end

  def settled?(_, _), do: false

  def outage?(%{now: now, last_ok_at: at}, body) when is_integer(now) and is_integer(at),
    do: body["kind"] == "unavailable" and now - at >= 60_000

  def outage?(_, _), do: false

  defp after_enter?(%{"target_state_at" => state_at, "entered_at" => entered_at})
       when is_binary(state_at) and is_binary(entered_at) do
    with {:ok, state_at, _} <- DateTime.from_iso8601(state_at),
         {:ok, entered_at, _} <- DateTime.from_iso8601(entered_at) do
      DateTime.compare(state_at, entered_at) == :gt
    else
      _ -> false
    end
  end

  defp after_enter?(_), do: false
end

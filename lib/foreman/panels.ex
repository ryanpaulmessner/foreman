defmodule Foreman.Panels do
  @moduledoc "Panels over the current page. The browser receives this same transition table."
  use Foreman.Fsm
  initial(:page_only)
  state(:page_only)
  state(:peek_open)
  state(:keys_open)
  state(:keys_over_peek)
  event(:keys)
  event(:peek)
  event(:escape)
  event(:close)
  event(:outside)
  event(:back)
  event(:navigate)
  transition(:keys, from: :page_only, to: :keys_open)
  transition(:keys, from: :peek_open, to: :keys_over_peek)
  transition(:keys, from: :keys_open, to: :page_only)
  transition(:keys, from: :keys_over_peek, to: :peek_open)
  transition(:escape, from: :keys_over_peek, to: :peek_open)
  transition(:close, from: :keys_over_peek, to: :peek_open)
  transition(:outside, from: :keys_over_peek, to: :peek_open)
  transition(:peek, from: :any, to: :peek_open)
  transition(:escape, from: :any, to: :page_only)
  transition(:close, from: :any, to: :page_only)
  transition(:outside, from: :any, to: :page_only)
  transition(:back, from: :any, to: :page_only)
  transition(:navigate, from: :any, to: :page_only)

  def browser_table do
    Map.new(__fsm__(:states), fn state ->
      {state,
       Map.new(__fsm__(:events), fn event ->
         {next, []} = step(state, event, %{})
         {event, next}
       end)}
    end)
  end
end

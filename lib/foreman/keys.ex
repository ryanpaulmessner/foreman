defmodule Foreman.Keys do
  @moduledoc "Board keys and the go-to prefix. The browser and Keys list share these bindings."
  use Foreman.Fsm
  initial(:ready)
  state(:ready)
  state(:go)
  event(:prefix)
  event(:key)
  event(:reset)
  transition(:prefix, from: :ready, to: :go)
  transition(:key, from: :any, to: :ready)
  transition(:reset, from: :any, to: :ready)
  ignore(:prefix, from: :any)

  def bindings do
    [
      binding("j", "down", "Next row"),
      binding("k", "up", "Previous row"),
      binding("Enter", "open", "Open the highlighted row"),
      binding(" ", "peek", "Peek at the highlighted session", "Space"),
      binding("n", "next", "Next card, then Done sessions"),
      binding("g", "prefix", "Go to a page"),
      page("n", "/needs-you", "Needs you"),
      page("s", "/sessions", "Sessions"),
      page("a", "/answers", "Answers"),
      page("i", "/", "Initiatives"),
      page("w", "/week", "This week"),
      page("p", "/pull-requests", "Pull requests"),
      binding("/", "picker", "Open the go-to picker"),
      chord("Meta", "Cmd+K"),
      chord("Control", "Ctrl+K"),
      binding("?", "keys", "Show or close Keys"),
      binding("Escape", "escape", "Close the top panel", "Esc")
    ]
  end

  @doc """
  The go-to picker's status filters for the Keys list. The picker's box reads the same
  list (`Foreman.Picker.statuses/0`), so the two cannot differ.
  """
  def picker_filters do
    for status <- Foreman.Picker.statuses() do
      %{
        key: status.key,
        label: status.key <> " then Space",
        description: "Only #{status.label} sessions"
      }
    end
  end

  defp binding(key, action, description, label \\ nil),
    do: %{
      key: key,
      prefix: nil,
      mod: nil,
      action: action,
      label: label || key,
      description: description
    }

  # The one allowed chord (Cmd+K or Ctrl+K) opens the picker, as `/` does.
  defp chord(mod, label),
    do: %{binding("k", "picker", "Open the go-to picker", label) | mod: mod}

  defp page(key, path, name),
    do: %{binding(key, path, name, "g then " <> key) | prefix: "g"}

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

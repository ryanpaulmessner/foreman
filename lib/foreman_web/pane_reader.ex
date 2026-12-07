defmodule ForemanWeb.PaneReader do
  @moduledoc """
  Runs `Foreman.PaneReader` effects in each owning LiveView process.

  Call `init/1` at mount, assign the session as `:row`, and pass
  `{:view, %{live: ..., shown: ..., visible: ...}}` to `step/2` when those facts
  change (only on a connected socket). The caller decides what "shown" means.
  Forward `:pane_tick` to `tick/1`, and `handle_async(:pane_capture, result, socket)`
  to `captured/2`. Call `step(socket, :closed)` on termination or when closing
  the reader. Keep the same session for that LiveView's lifetime; mount a fresh
  LiveView process to read another session.

  One reader per LiveView; separate LiveViews have separate timers and captures.
  The output assigns are `:reader`, `:shown` and `:retry_result`. Capture runs
  outside the LiveView; persistence remains here so both callers save alike.
  """
  import Phoenix.Component, only: [assign: 2, assign: 3, update: 3]
  import Phoenix.LiveView, only: [start_async: 3]
  alias Foreman.{PaneCapture, PaneReader, SessionCaptures}

  def init(socket) do
    assign(socket,
      reader: PaneReader.__fsm__(:initial),
      reader_data: PaneReader.data(),
      timer: nil,
      capturing: false,
      captured: nil,
      shown: nil,
      retry_result: nil
    )
  end

  def tick(socket), do: socket |> assign(:timer, nil) |> step(:tick)

  def captured(socket, {:ok, {:ok, text}}) do
    hash = PaneCapture.hash(text)

    socket
    |> assign(capturing: false, captured: {text, hash})
    |> step({:captured, %{hash: hash, at: DateTime.utc_now()}})
  end

  def captured(socket, _failed), do: socket |> assign(:capturing, false) |> step(:failed)

  def step(socket, event) do
    case PaneReader.step(socket.assigns.reader, event, socket.assigns.reader_data) do
      {:error, _} -> socket
      {state, effects} -> Enum.reduce(effects, assign(socket, :reader, state), &effect/2)
    end
  end

  defp effect({:capture, :pane}, %{assigns: %{capturing: true}} = socket), do: socket

  defp effect({:capture, :pane}, socket) do
    target = PaneCapture.target(socket.assigns.row)

    socket
    |> assign(:capturing, true)
    |> start_async(:pane_capture, fn -> PaneCapture.read(target) end)
  end

  defp effect({:timer, kind}, socket) do
    socket = effect({:cancel, :timer}, socket)
    delay = if kind == :retry, do: 5_000, else: 1_000
    assign(socket, :timer, Process.send_after(self(), :pane_tick, delay))
  end

  defp effect({:cancel, :timer}, socket) do
    if socket.assigns.timer, do: Process.cancel_timer(socket.assigns.timer)
    assign(socket, :timer, nil)
  end

  defp effect({:push, :output}, %{assigns: %{captured: {text, hash}}} = socket) do
    socket
    |> assign(shown: text, retry_result: nil)
    |> update(:reader_data, &%{&1 | hash: hash})
  end

  defp effect({:push, :error}, socket), do: assign(socket, :retry_result, nil)

  defp effect({:push, :still_down}, socket),
    do: assign(socket, :retry_result, "tmux still does not answer.")

  defp effect({:save, :capture}, socket), do: save(socket)
  defp effect(_, socket), do: socket

  defp save(%{assigns: %{shown: text, row: row}} = socket) when is_binary(text) do
    at = DateTime.utc_now()

    case SessionCaptures.save(row.id, text, :poll, at) do
      {:ok, _} -> update(socket, :reader_data, &%{&1 | saved_hash: &1.hash, saved_at: at})
      _ -> socket
    end
  end

  defp save(socket), do: socket
end

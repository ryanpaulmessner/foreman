defmodule Foreman.SessionMonitor do
  @moduledoc "Worker-side liveness polling; stopping this process never touches tmux."
  use GenServer
  def start_link(opts), do: GenServer.start_link(__MODULE__, opts, name: __MODULE__)

  def init(opts) do
    send(self(), :poll)
    {:ok, %{opts: opts, history: %{}}}
  end

  def handle_info(:poll, %{opts: opts, history: history} = state) do
    history = Foreman.Sessions.reconcile(history, opts)
    Process.send_after(self(), :poll, 3_000)
    {:noreply, %{state | history: history}}
  end
end

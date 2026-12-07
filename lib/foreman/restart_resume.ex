defmodule Foreman.RestartResume do
  @moduledoc """
  Resumes the checked rows of a restart batch after Ryan presses Resume (spec decisions 4
  and 5). One worker-side process; every decision is read from the stored batch, so a
  board restart in the middle continues where it stopped.

  Each tick looks at the batch that is resuming (`Foreman.RestartBatches.resuming/0`):

  - A row is starting: it is `resumed` when its start returned and its session left
    "starting"; `not_resumed` when the start failed or the session is dead with no start
    running (the board restarted before the start finished); `unconfirmed` when 60 s
    passed since it started. A tmux error never fails a row by itself: the row waits for
    the 60 s rule.
  - No row is starting: the next checked waiting row, in the batch's order (the main
    coordinator, other coordinators, builds), is skipped when its session already runs,
    else started, but not less than 2 s after the row before it started. The row is
    stored as starting before the launch, so it is never started a second time.
  - No checked row is waiting: the batch is done.

  A start uses the single Resume (`Foreman.SessionResume.resume/2`) unchanged. A Pi build
  with a stored model is resumed on that model and pinned through the existing
  model-resume steps (`model_resume: true`, then `Foreman.SessionLaunch.activate_model/2`).
  The launch runs in a task, so the 60 s rule holds while it runs.

  Options (tests): `:name`, `:now` (a zero-arity clock), `:launcher` (a one-arity
  function of the session row), `:tick` (ms between ticks, `nil` for none), `:gap` and
  `:timeout` (ms). Defaults come from `config :foreman, :restart_resume`.
  """
  use GenServer
  require Logger

  alias Foreman.{AgentSession, AgentSessions, RestartBatch, RestartBatches}

  @defaults [tick: 1_000, gap: 2_000, timeout: 60_000]

  def start_link(opts \\ []) do
    {name, opts} = Keyword.pop(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc "Asks the runner to look now (after Resume is pressed). A no-op when it does not run."
  def poke(name \\ __MODULE__) do
    case GenServer.whereis(name) do
      nil -> :ok
      pid -> send(pid, :tick)
    end

    :ok
  end

  @impl true
  def init(opts) do
    config = Keyword.merge(@defaults, Application.get_env(:foreman, :restart_resume, []))
    opts = Keyword.merge(config, opts)
    {:ok, tasks} = Task.Supervisor.start_link()

    # The board (re)started: a resuming batch continues with the rows that are left.
    {:resuming, [start: :next]} = RestartBatch.step(:resuming, :board_started, %{})
    send(self(), :tick)

    {:ok,
     %{
       now: Keyword.get(opts, :now, &DateTime.utc_now/0),
       launcher: Keyword.get(opts, :launcher, &launch/1),
       tick: opts[:tick],
       gap: opts[:gap],
       timeout: opts[:timeout],
       tasks: tasks,
       # {batch_id, session_id} => :running | {:done, result}; lost on a board restart.
       starts: %{},
       refs: %{},
       timer: nil
     }}
  end

  @impl true
  def handle_info(:tick, state) do
    {:noreply, state |> safe_run() |> schedule()}
  end

  def handle_info({ref, result}, %{refs: refs} = state) when is_map_key(refs, ref) do
    Process.demonitor(ref, [:flush])
    {:noreply, state |> answered(ref, {:done, result}) |> safe_run()}
  end

  def handle_info({:DOWN, ref, :process, _, reason}, %{refs: refs} = state)
      when is_map_key(refs, ref) do
    Logger.warning("restart resume: a start crashed: #{inspect(reason)}")
    {:noreply, state |> answered(ref, {:done, {:error, :crashed}}) |> safe_run()}
  end

  def handle_info(_, state), do: {:noreply, state}

  # A start that answers after its row finished (the 60 s rule) changes nothing.
  defp answered(state, ref, answer) do
    {key, refs} = Map.pop(state.refs, ref)

    starts =
      if Map.has_key?(state.starts, key),
        do: Map.put(state.starts, key, answer),
        else: state.starts

    %{state | refs: refs, starts: starts}
  end

  # The next tick tries again: a database error must not stop the runner's supervisor.
  defp safe_run(state) do
    run(state)
  rescue
    error ->
      Logger.error("restart resume: #{Exception.message(error)}")
      state
  end

  defp schedule(%{tick: nil} = state), do: state

  defp schedule(state) do
    if state.timer, do: Process.cancel_timer(state.timer)
    %{state | timer: Process.send_after(self(), :tick, state.tick)}
  end

  # One pass. Each step that finishes a row runs the pass again, so a skipped row does
  # not wait for the next tick; a start or a wait ends the pass.
  defp run(state) do
    case RestartBatches.resuming() do
      nil ->
        state

      batch ->
        case Enum.find(batch.rows, &(&1.result == "starting")) do
          nil -> next(state, batch)
          row -> watch(state, batch, row)
        end
    end
  end

  defp watch(state, batch, row) do
    key = {batch.id, row.session_id}
    elapsed = DateTime.diff(state.now.(), row.started_at, :millisecond)

    case outcome(Map.get(state.starts, key), row.session, elapsed, state.timeout) do
      :wait ->
        state

      {event, reason} ->
        state = %{state | starts: Map.delete(state.starts, key)}

        case RestartBatches.finish_row(batch.id, row.session_id, event, reason) do
          {:ok, _} -> run(state)
          {:error, _} -> state
        end
    end
  end

  @doc """
  What a starting row's observations mean: `:wait`, or the row event to fire with its
  reason. `start` is what this process knows of the start: `:running`, `{:done, result}`
  or nil (it was started before a board restart). `session` is the row's session as
  stored now; `elapsed` is the time since the row started, in ms.
  """
  def outcome(_start, _session, elapsed, timeout) when elapsed >= timeout, do: {:timeout, nil}
  def outcome(:running, _session, _elapsed, _timeout), do: :wait
  # A tmux error never fails a row by itself: the 60 s rule decides.
  def outcome({:done, {:error, :tmux_unavailable}}, _session, _elapsed, _timeout), do: :wait

  def outcome({:done, {:error, {:pin, _}}}, _session, _elapsed, _timeout),
    do: {:pin_unconfirmed, "Pi did not show the model as pinned."}

  def outcome({:done, {:error, reason}}, session, _elapsed, _timeout),
    do: {:failed, failure(reason, session)}

  def outcome(_start, %AgentSession{ended_at: nil, state: "starting"}, _elapsed, _timeout),
    do: :wait

  def outcome(_start, %AgentSession{ended_at: nil}, _elapsed, _timeout), do: {:live, nil}

  def outcome(nil, _session, _elapsed, _timeout),
    do: {:failed, "The board restarted before the start finished."}

  def outcome(_start, _session, _elapsed, _timeout), do: {:failed, "It ended while starting."}

  defp next(state, batch) do
    case Enum.find(batch.rows, &(&1.checked and &1.result == "waiting")) do
      nil ->
        RestartBatches.settle(batch.id)
        state

      row ->
        cond do
          running?(row.session) ->
            case RestartBatches.skip_row(batch.id, row.session_id) do
              {:ok, _} -> run(state)
              {:error, _} -> state
            end

          too_soon?(state, batch) ->
            state

          true ->
            start(state, batch, row)
        end
    end
  end

  defp running?(%AgentSession{ended_at: nil}), do: true
  defp running?(session), do: AgentSessions.live_by_name(session.name) != nil

  # Not less than `gap` after the row before it started (stored, so it holds across a
  # board restart).
  defp too_soon?(state, batch) do
    last = batch.rows |> Enum.map(& &1.started_at) |> Enum.reject(&is_nil/1)

    case last do
      [] -> false
      times -> DateTime.diff(state.now.(), Enum.max(times, DateTime), :millisecond) < state.gap
    end
  end

  defp start(state, batch, row) do
    key = {batch.id, row.session_id}

    case RestartBatches.start_row(batch.id, row.session_id, state.now.()) do
      {:ok, _} ->
        session = AgentSessions.get(row.session_id)
        launcher = state.launcher
        task = Task.Supervisor.async_nolink(state.tasks, fn -> launcher.(session) end)

        %{
          state
          | starts: Map.put(state.starts, key, :running),
            refs: Map.put(state.refs, task.ref, key)
        }

      {:error, _} ->
        state
    end
  end

  @doc """
  The default start: the single Resume, with the same options as the session page's
  Resume. A Pi build with a stored model resumes on it and is pinned. Returns
  `{:ok, row}`, `{:error, reason}` or `{:error, {:pin, reason}}`.
  """
  def launch(%AgentSession{} = session) do
    opts = Application.get_env(:foreman, :session_controls_tmux, [])

    if pinned?(session) do
      with {:ok, row} <-
             Foreman.SessionResume.resume(session, Keyword.put(opts, :model_resume, true)) do
        case Foreman.SessionLaunch.activate_model(row, opts) do
          :ok -> {:ok, row}
          {:error, reason} -> {:error, {:pin, reason}}
        end
      end
    else
      Foreman.SessionResume.resume(session, opts)
    end
  end

  @doc "A Pi build with a stored model resumes on that model, pinned (spec decision 4)."
  def pinned?(%{harness: "pi", kind: "build", model: model}),
    do: is_binary(model) and model != ""

  def pinned?(_), do: false

  # The single Resume's errors in plain words.
  defp failure(:invalid, session) do
    case AgentSessions.get(session.id) do
      %AgentSession{} = row ->
        if AgentSessions.resumable?(row),
          do: "It cannot resume now.",
          else: Foreman.SessionControls.resume_reason(row)

      nil ->
        "The session is gone."
    end
  end

  defp failure(:workdir_gone, _), do: "The worktree was removed."
  defp failure(:still_open, _), do: "Its old pane is still open."
  defp failure(:pi_unavailable, _), do: "pi was not found."
  defp failure(:claude_unavailable, _), do: "claude was not found."
  defp failure(:not_found, _), do: "The session is gone."
  defp failure(:not_resumable, _), do: "It did not start."
  defp failure(:crashed, _), do: "The start stopped with an error."
  defp failure(reason, _) when is_binary(reason), do: reason
  defp failure(_, _), do: "The start failed."
end

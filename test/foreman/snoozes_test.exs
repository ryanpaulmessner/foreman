defmodule Foreman.SnoozesTest do
  use Foreman.DataCase, async: false
  alias Foreman.{Requests, Snoozes}

  setup do
    Foreman.Overlay.backfill("sample", [%{bead_id: "s-1", status: "open", issue_type: "task"}])

    {:ok, request} =
      Requests.ask({"sample", "s-1"}, "decision", %{
        "actor" => "pi",
        "session" => "build",
        "facts" => Foreman.DecisionFacts.valid(%{"question" => "Ship?"})
      })

    %{
      request: request,
      now: ~U[2026-12-03 18:00:00.000000Z],
      until: ~U[2026-12-03 19:00:00.000000Z]
    }
  end

  test "stale Undo cannot wake a replacement time or a new snooze", %{
    request: request,
    now: now,
    until: until
  } do
    {:ok, original} = Snoozes.put("card", request.id, until, now: now)
    expected = {original.id, original.until}
    {:ok, replacement} = Snoozes.put("card", request.id, DateTime.add(until, 3600), now: now)
    assert {:error, :stale} = Snoozes.wake("card", request.id, :wake, expected: expected)
    assert Snoozes.open("card", request.id) == replacement
    {:ok, _} = Snoozes.wake("card", request.id)
    {:ok, current} = Snoozes.put("card", request.id, until, now: now)
    assert {:error, :stale} = Snoozes.wake("card", request.id, :wake, expected: expected)
    assert Snoozes.open("card", request.id) == current
  end

  for kind <- ~w(decision review_ui batch chore push open_pr merge session_waiting) do
    test "#{kind} cards stay pending while snoozed", %{now: now, until: until} do
      request =
        Foreman.Repo.insert!(%Foreman.Requests.Request{
          repo_key: "sample",
          bead_id: "s-1",
          kind: unquote(kind),
          actor: "pi",
          state: "pending",
          facts: %{}
        })

      assert {:ok, _} = Snoozes.put("card", request.id, until, now: now)
      refute Enum.any?(Requests.pending_visible(), &(&1.id == request.id))
      assert Requests.get(request.id).state == "pending"
      assert {:ok, _} = Snoozes.wake("card", request.id)
      assert Enum.any?(Requests.pending_visible(), &(&1.id == request.id))
    end
  end

  test "CLI wait returns pending while snoozed and the answer after resolution", %{
    request: request,
    now: now,
    until: until
  } do
    {:ok, _} = Snoozes.put("card", request.id, until, now: now)
    path = Path.join(System.tmp_dir!(), "snooze-token-#{Ecto.UUID.generate()}")
    File.write!(path, "test-only-token-long")
    old = Application.get_env(:foreman, :token_file)
    Application.put_env(:foreman, :token_file, path)

    on_exit(fn ->
      File.rm!(path)

      if old,
        do: Application.put_env(:foreman, :token_file, old),
        else: Application.delete_env(:foreman, :token_file)
    end)

    Req.Test.stub(__MODULE__, fn conn ->
      {200, body} = Foreman.AgentCommands.execute(%{"action" => "wait", "id" => request.id})
      Req.Test.json(conn, body)
    end)

    # `wait` exits 9 while the card is still pending at its timeout, and 0 for a final state.
    wait = fn code ->
      ExUnit.CaptureIO.capture_io(fn ->
        assert Foreman.CLI.run(["wait", request.id, "--timeout", "0"],
                 req_options: [plug: {Req.Test, __MODULE__}]
               ) == code
      end)
      |> Jason.decode!()
    end

    assert wait.(9)["state"] == "pending"
    {:ok, _} = Requests.resolve(request.id, :answer, %{"answer" => "Yes"})
    assert %{"state" => "answered", "outcome" => %{"answer" => "Yes"}} = wait.(0)
  end

  test "Wake returns a card to attention and records its reason", %{
    request: request,
    now: now,
    until: until
  } do
    {:ok, _} = Snoozes.put("card", request.id, until, now: now)

    assert {:ok, %{state: "woke", woke_reason: "by_hand", woke_at: ^now}} =
             Snoozes.wake("card", request.id, :wake, now: now)

    assert Snoozes.open("card", request.id) == nil
    assert Enum.map(Requests.pending_visible(), & &1.id) == [request.id]
    assert {:ok, nil} = Snoozes.wake("card", request.id, :wake, now: now)
  end

  test "reconciliation reads persisted snoozes and wakes only overdue ones", %{
    request: request,
    now: now,
    until: until
  } do
    {:ok, _} = Snoozes.put("card", request.id, until, now: now)
    assert :ok = Snoozes.reconcile(now: now)
    assert Requests.pending_visible() == []
    assert :ok = Snoozes.reconcile(now: until)
    assert Enum.map(Requests.pending_visible(), & &1.id) == [request.id]
    assert :ok = Snoozes.reconcile(now: until)
    assert Foreman.Repo.aggregate(Foreman.SnoozeRecord, :count) == 1
  end

  test "board startup and subsequent ticks wake persisted due snoozes", %{
    request: request,
    now: now,
    until: until
  } do
    {:ok, _} = Snoozes.put("card", request.id, until, now: now)
    clock = start_supervised!({Agent, fn -> until end})
    runtime = start_supervised!({Foreman.Runtime, now: fn -> Agent.get(clock, & &1) end})
    _ = :sys.get_state(runtime)
    assert Snoozes.open("card", request.id) == nil
    {:ok, _} = Snoozes.put("card", request.id, DateTime.add(until, 3600), now: until)
    Agent.update(clock, fn _ -> DateTime.add(until, 3600) end)
    send(runtime, :tick)
    _ = :sys.get_state(runtime)
    assert Snoozes.open("card", request.id) == nil
  end

  test "an agent card reply wakes its card", %{request: request, now: now, until: until} do
    {:ok, _} = Snoozes.put("card", request.id, until, now: now)
    assert {:ok, _} = Foreman.CardMessages.reply(request.id, "pi", "build", "Ready now")
    assert Snoozes.open("card", request.id) == nil
    assert Requests.get(request.id).state == "pending"
  end

  test "ask update wakes its card", %{request: request, now: now, until: until} do
    {:ok, _} = Snoozes.put("card", request.id, until, now: now)
    assert {:ok, _} = Requests.update(request.id, "pi", "build", %{"question" => "Ship now?"})
    assert Snoozes.open("card", request.id) == nil
  end

  test "answering ends the snooze without waking it", %{request: request, now: now, until: until} do
    {:ok, snooze} = Snoozes.put("card", request.id, until, now: now)
    assert {:ok, _} = Requests.resolve(request.id, :answer, %{"answer" => "Yes"})
    assert %{state: "ended", woke_at: nil} = Foreman.Repo.get!(Foreman.SnoozeRecord, snooze.id)
    assert Requests.get(request.id).outcome == %{"answer" => "Yes"}
  end

  test "withdrawal ends the snooze", %{request: request, now: now, until: until} do
    {:ok, snooze} = Snoozes.put("card", request.id, until, now: now)
    assert {:ok, _} = Requests.withdraw(request.id, "pi", "build", "No longer needed")
    assert %{state: "ended", woke_at: nil} = Foreman.Repo.get!(Foreman.SnoozeRecord, snooze.id)
  end

  test "invalid times or closed cards cannot be snoozed", %{
    request: request,
    now: now,
    until: until
  } do
    assert {:error, :invalid} = Snoozes.put("card", request.id, DateTime.add(now, 899), now: now)
    assert {:error, :invalid} = Snoozes.put("card", request.id, "later", now: now)
    assert {:ok, _} = Requests.withdraw(request.id, "pi", "build", "No longer needed")
    assert {:error, :not_pending} = Snoozes.put("card", request.id, until, now: now)
  end

  test "a new time replaces the open snooze instead of adding another", %{
    request: request,
    now: now,
    until: until
  } do
    {:ok, original} = Snoozes.put("card", request.id, until, now: now)
    later = DateTime.add(until, 3600)
    assert {:ok, %{id: id, until: ^later}} = Snoozes.put("card", request.id, later, now: now)
    assert id == original.id
    assert Foreman.Repo.aggregate(Foreman.SnoozeRecord, :count) == 1
  end

  test "the shared table supports a session waking early when it waits", %{now: now, until: until} do
    session =
      Foreman.Repo.insert!(%Foreman.AgentSession{
        name: "snooze-session",
        kind: "build",
        tmux_server: "default",
        state: "idle",
        state_at: now,
        started_at: now
      })

    assert {:ok, _} = Snoozes.put("session", session.id, until, now: now)
    session |> Ecto.Changeset.change(state: "waiting.question") |> Foreman.Repo.update!()

    assert {:ok, %{state: "woke", woke_reason: "early"}} =
             Snoozes.wake("session", session.id, :changed, now: now)
  end

  test "presets use the board timezone and omit choices less than fifteen minutes away" do
    now = ~U[2026-12-04 00:46:00Z]

    assert Snoozes.choices(now, "America/Chicago") == [
             %{key: "hour", label: "1 hour", until: ~U[2026-12-04 01:46:00Z]},
             %{key: "tomorrow", label: "Tomorrow", until: ~U[2026-12-04 15:00:00Z]}
           ]

    assert %{key: "tonight", until: ~U[2026-12-04 01:00:00Z]} =
             Enum.at(Snoozes.choices(~U[2026-12-04 00:45:00Z], "America/Chicago"), 1)
  end

  test "a stale native notification cannot claim a card that was snoozed again", %{
    request: request,
    now: now,
    until: until
  } do
    {:ok, _} = Snoozes.put("card", request.id, until, now: now)
    {:ok, wake} = Snoozes.wake("card", request.id)
    {:ok, _} = Snoozes.put("card", request.id, until, now: now)
    refute Snoozes.claim_os_notification(wake.id)
  end

  test "a preset can be persisted", %{request: request} do
    now = ~U[2026-12-03 18:00:00Z]
    [choice | _] = Snoozes.choices(now, "America/Chicago")
    assert {:ok, snooze} = Snoozes.put("card", request.id, choice.until, now: now)
    assert DateTime.compare(snooze.until, ~U[2026-12-03 19:00:00Z]) == :eq
  end

  test "an enclosing transaction rollback also rolls back an early wake", %{
    request: request,
    now: now,
    until: until
  } do
    {:ok, original} = Snoozes.put("card", request.id, until, now: now)

    assert {:error, :delivery_failed} =
             Foreman.Repo.transaction(fn ->
               assert {:ok, %{state: "woke"}} = Snoozes.wake("card", request.id, :changed)
               Foreman.Repo.rollback(:delivery_failed)
             end)

    assert Snoozes.open("card", request.id) == original
  end

  test "attention excludes snoozed cards but full pending keeps them", %{
    request: request,
    now: now,
    until: until
  } do
    assert {:ok, _} = Snoozes.put("card", request.id, until, now: now)
    assert Enum.map(Requests.pending(), & &1.id) == [request.id]
    assert Requests.pending_visible() == []
  end

  test "a snooze persists without changing the agent's pending request", %{
    request: request,
    now: now,
    until: until
  } do
    before = Jason.encode!(Requests.get(request.id))
    assert {:ok, snooze} = Snoozes.put("card", request.id, until, now: now)
    assert Snoozes.open("card", request.id) == snooze
    assert snooze.state == "snoozed"
    assert snooze.until == until
    assert Jason.encode!(Requests.get(request.id)) == before
  end
end

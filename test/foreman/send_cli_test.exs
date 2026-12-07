defmodule Foreman.SendCLITest do
  @moduledoc "fm-jsa.7: `foreman send` output and exit codes, with a fake board."
  # stderr capture is global, so other CLI tests must not run beside these.
  use ExUnit.Case, async: false
  import ExUnit.CaptureIO
  alias Foreman.CLI

  @accepted %{
    "note_id" => 7,
    "state" => "waiting",
    "target" => "build-a",
    "hold_until" => "2026-12-03T12:01:00.000000Z"
  }

  # A fake board: the send answer, then one status answer per poll from `statuses`.
  defp board(statuses, send_answer \\ {:ok, %{status: 200, body: @accepted}}) do
    queue = :ets.new(:statuses, [:public, :ordered_set])
    Enum.with_index(statuses, fn status, i -> :ets.insert(queue, {i, status}) end)
    parent = self()

    fn request, _limit ->
      send(parent, {:board, request})

      case request["action"] do
        "send" ->
          send_answer

        "send_status" ->
          case :ets.first(queue) do
            :"$end_of_table" ->
              {:ok, %{status: 200, body: List.last(statuses)}}

            key ->
              [{^key, status}] = :ets.lookup(queue, key)
              :ets.delete(queue, key)
              {:ok, %{status: 200, body: status}}
          end
      end
    end
  end

  defp status(state, extra \\ %{}),
    do:
      Map.merge(
        %{"note_id" => 7, "state" => state, "target" => "build-a", "target_state" => "working"},
        extra
      )

  defp run(args, http, extra \\ []) do
    parent = self()

    opts =
      [
        http: http,
        sleep: fn _ -> :ok end,
        spool: fn request ->
          send(parent, {:spooled, request})
          :ok
        end,
        cwd: "/does/not/exist"
      ] ++ extra

    stderr =
      capture_io(:stderr, fn ->
        stdout = capture_io(fn -> send(parent, {:code, CLI.run(args, opts)}) end)
        send(parent, {:stdout, stdout})
      end)

    assert_received {:code, code}
    assert_received {:stdout, stdout}
    {code, stdout, stderr}
  end

  test "the request carries the target, the text, the default hold and the caller" do
    {0, _, _} =
      run(
        ["send", "build-a", "Fix finding 2.", "--session", "coord"],
        board([status("sent_started")])
      )

    assert_received {:board, %{"action" => "send"} = request}

    assert %{
             "target" => "build-a",
             "text" => "Fix finding 2.",
             "timeout" => 60,
             "wait" => false,
             "session" => "coord"
           } = request

    assert {:ok, _} = Ecto.UUID.cast(request["request_id"])
    assert_received {:board, %{"action" => "send_status", "note_id" => 7}}
  end

  test "each end state prints its result and exits with its own code" do
    for {state, code, line} <- [
          {"sent_started", 0, "sent, started: build-a started to work on it."},
          {"sent_not_started", 11, "sent, not started"},
          {"not_entered", 12, "not entered: build-a's prompt box had other text"},
          {"expired", 13,
           "expired, nothing was typed: build-a was not free to take it within 5 s."},
          {"session_ended", 14, "session ended, nothing was typed"},
          {"failed_while_typing", 15, "failed while typing"},
          {"cancelled", 16, "cancelled, nothing was typed"}
        ] do
      {exit_code, stdout, stderr} =
        run(
          ["send", "build-a", "go", "--timeout", "5"],
          board([status("waiting"), status("typing"), status(state)])
        )

      assert exit_code == code, state
      assert stdout =~ line, state
      if code == 0, do: assert(stderr == ""), else: assert(stderr =~ "hint: foreman ")

      {^code, json, _} =
        run(["send", "build-a", "go", "--timeout", "5", "--json"], board([status(state)]))

      assert %{"kind" => "saved", "state" => ^state, "message" => message, "note_id" => 7} =
               Jason.decode!(json)

      assert message =~ line
    end
  end

  test "expired says that nothing was typed and names the command to send again" do
    {13, stdout, stderr} = run(["send", "build-a", "go"], board([status("expired")]))
    assert stdout =~ "expired, nothing was typed: build-a was not free to take it within 60 s."
    assert stderr =~ ~s(hint: foreman send build-a "<text>")
  end

  test "a refused send exits 4 with the board's reason and polls nothing" do
    refusal =
      {:ok,
       %{
         status: 422,
         body: %{
           "error" => "not_allowed",
           "message" => "build-a may not send to build-b."
         }
       }}

    {4, stdout, stderr} = run(["send", "build-b", "hi"], board([], refusal))
    assert stdout == ""

    assert stderr =~
             "error: foreman refused command: not_allowed; build-a may not send to build-b."

    refute_received {:board, %{"action" => "send_status"}}

    {4, json, _} = run(["send", "build-b", "hi", "--json"], board([], refusal))

    assert %{"kind" => "refused", "error" => "not_allowed", "request_id" => _} =
             Jason.decode!(json)
  end

  test "a board that is down: not saved, exit 6, and the message is never spooled" do
    down = fn _, _ -> {:error, %Req.TransportError{reason: :econnrefused}} end
    {6, _, stderr} = run(["send", "build-a", "hi"], down)
    assert stderr =~ "the board did not get the message. Nothing was queued or typed."
    refute_received {:spooled, _}
  end

  test "no end state before the deadline: unknown, exit 5" do
    clock = :atomics.new(1, [])

    {5, stdout, stderr} =
      run(["send", "build-a", "hi", "--timeout", "1"], board([status("typing")]),
        monotonic_time: fn -> :atomics.add_get(clock, 1, 10_000) end
      )

    assert stdout =~ "no end state"
    assert stderr =~ "hint: foreman session explain build-a"
  end

  test "--wait returns the target's next idle state after it started" do
    entered = "2026-12-03T12:00:01.000000Z"

    statuses = [
      status("entered", %{"entered_at" => entered}),
      status("sent_started", %{"entered_at" => entered, "target_state_at" => entered}),
      # An idle state from before the Enter is not the next idle state.
      status("sent_started", %{
        "entered_at" => entered,
        "target_state" => "idle",
        "target_state_at" => entered
      }),
      status("sent_started", %{
        "entered_at" => entered,
        "target_state" => "idle",
        "target_state_at" => "2026-12-03T12:05:00.000000Z"
      })
    ]

    {0, stdout, _} = run(["send", "build-a", "go", "--wait"], board(statuses))
    assert stdout == "sent, started: build-a started to work on it.\nbuild-a is idle.\n"
    polls = for {:board, %{"action" => "send_status"}} <- flush(), do: :poll
    assert length(polls) == 4

    {0, json, _} = run(["send", "build-a", "go", "--wait", "--json"], board(statuses))
    assert %{"state" => "sent_started", "target_state" => "idle"} = Jason.decode!(json)
  end

  defp flush do
    receive do
      message -> [message | flush()]
    after
      0 -> []
    end
  end

  test "--wait prints a waiting state, and an end of the session exits 14" do
    entered = "2026-12-03T12:00:01.000000Z"
    later = "2026-12-03T12:09:00.000000Z"
    base = %{"entered_at" => entered, "target_state_at" => later}

    {0, stdout, _} =
      run(
        ["send", "build-a", "go", "--wait"],
        board([status("sent_started", Map.put(base, "target_state", "waiting.question"))])
      )

    assert stdout =~ "build-a is waiting: question."

    {14, stdout, _} =
      run(
        ["send", "build-a", "go", "--wait"],
        board([status("sent_started", Map.put(base, "target_state", "ended"))])
      )

    assert stdout =~ "build-a has ended."
  end

  test "--wait after sent, not started prints the state the target is in now" do
    {11, stdout, _} =
      run(
        ["send", "build-a", "go", "--wait"],
        board([
          status("sent_not_started", %{
            "entered_at" => "2026-12-03T12:00:01.000000Z",
            "target_state" => "idle",
            "target_state_at" => "2026-12-03T11:00:00.000000Z"
          })
        ])
      )

    assert stdout =~ "sent, not started"
    assert stdout =~ "build-a is idle."
  end

  test "--wait does not wait after a message that was not typed" do
    {13, stdout, _} = run(["send", "build-a", "go", "--wait"], board([status("expired")]))
    refute stdout =~ "is idle"
  end

  test "usage errors exit 2 and send nothing" do
    for args <- [
          ["send", "build-a"],
          ["send", "build-a", "  "],
          ["send", "build-a", "hi", "--timeout", "0"],
          ["send", "build-a", "hi", "--timeout", "3601"],
          ["send", "build-a", "hi", "extra"]
        ] do
      {code, _, stderr} = run(args, fn _, _ -> flunk("sent #{inspect(args)}") end)
      assert code == 2, inspect(args)
      assert stderr =~ "error: "
    end
  end

  test "foreman help send lists the flags and the exit codes" do
    help = capture_io(fn -> assert CLI.run(["help", "send"]) == 0 end)
    assert help =~ "Usage: foreman send <session> <text> [--timeout <seconds>] [--wait]"
    assert help =~ "--timeout <value>"
    assert help =~ "--wait "

    for line <- [
          "0 sent, started",
          "11 sent, not started",
          "12 not entered",
          "13 expired, nothing was typed",
          "14 session ended",
          "15 failed while typing",
          "16 cancelled"
        ],
        do: assert(help =~ line)

    assert capture_io(fn -> assert CLI.run(["send", "--help"]) == 0 end) == help
  end
end

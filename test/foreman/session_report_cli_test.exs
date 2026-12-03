defmodule Foreman.SessionReportCLITest do
  use ExUnit.Case, async: true
  alias Foreman.CLI

  test "invalid states, kinds, counters and missing names are refused before transport" do
    for args <- [
          ~w(session report --state broken --seq 1),
          ~w(session report --state waiting --seq 1),
          ~w(session report --state waiting --kind broken --seq 1),
          ~w(session report --state idle --kind permission --seq 1),
          ~w(session report --state working),
          ~w(session report --state working --seq -1),
          ~w(session report --state working --seq 9223372036854775808)
        ] do
      assert {:error, _} = CLI.parse(args, session: "build")
    end

    assert {:error, _} = CLI.parse(~w(session report --state idle --seq 1), session: "")
  end

  test "an agent start time is carried unchanged and invalid times are refused" do
    start = "2026-01-01T00:00:00.000000Z"

    assert {:ok, %{request: request}} =
             CLI.parse(
               ~w(session report --state idle --seq 0 --started-at) ++ [start],
               session: "build"
             )

    assert request["started_at"] == start

    for value <- ["bad", "2999-01-01T00:00:00Z"] do
      assert {:error, _} =
               CLI.parse(
                 ~w(session report --state idle --seq 0 --started-at) ++ [value],
                 session: "build"
               )
    end
  end

  test "reports use the registered name rather than the coordinator window" do
    assert {:ok, %{request: request}} =
             CLI.parse(~w(session report --state waiting --kind permission --seq 42),
               session: "pane-build",
               tmux_pane: "%22"
             )

    assert request["action"] == "session_report"
    assert request["session"] == "pane-build"
    assert request["state"] == "waiting"
    assert request["kind"] == "permission"
    assert request["seq"] == 42
    assert request["transient"] == true
  end
end

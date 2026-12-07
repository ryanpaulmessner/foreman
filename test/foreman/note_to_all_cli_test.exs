defmodule Foreman.NoteToAllCLITest do
  @moduledoc "`foreman note --all-coordinators --json` lists every target with its state (fm-jsa.6)."
  use Foreman.DataCase, async: false
  import ExUnit.CaptureIO
  import Foreman.AgentSessionFixtures
  import Mimic
  setup :set_mimic_global

  setup do
    path = Path.join(System.tmp_dir!(), "note-all-token-#{System.unique_integer([:positive])}")
    File.write!(path, "test-only-token-long")
    old = Application.get_env(:foreman, :token_file)
    Application.put_env(:foreman, :token_file, path)

    on_exit(fn ->
      File.rm!(path)
      Application.put_env(:foreman, :token_file, old)
    end)

    Req.Test.stub(__MODULE__, fn conn -> ForemanWeb.Endpoint.call(conn, []) end)
    :ok
  end

  test "the JSON lists every target with its name and state, and keeps delivered and skipped" do
    for {name, pane, state} <- [
          {"coord-idle", "%1", "idle"},
          {"coord-busy", "%2", "working"},
          {"source", "%3", "working"}
        ] do
      agent_session(name: name, kind: "epic_coordinator", harness: "claude", pane_id: pane)
      |> Ecto.Changeset.change(state: state)
      |> Repo.update!()
    end

    agent_session(name: "coord-ended", kind: "epic_coordinator", pane_id: "%4")
    |> Foreman.AgentSessions.end_session()

    parent = self()
    stub(Foreman.SessionTmux, :prompt_ready, fn _, _ -> :ok end)
    stub(Foreman.SessionTmux, :with_source_lock, fn _, fun, _ -> fun.() end)

    stub(Foreman.SessionTmux, :type_source, fn source, text, _ ->
      send(parent, {:typed, source.target, text})
      :entered
    end)

    args = [
      "note",
      "--all-coordinators",
      "Use MIX_TEST_PARTITION",
      "--actor",
      "claude",
      "--session",
      "source",
      "--json"
    ]

    wire =
      capture_io(fn ->
        assert Foreman.CLI.run(args, req_options: [plug: {Req.Test, __MODULE__}]) == 0
      end)
      |> Jason.decode!()

    assert Enum.map(wire["targets"], &{&1["name"], &1["state"]}) |> Enum.sort() == [
             {"coord-busy", "waiting"},
             {"coord-ended", "ended"},
             {"coord-idle", "sent"}
           ]

    assert [%{"name" => "coord-idle", "pane" => "%1"}] = wire["delivered"]
    assert [%{"name" => "coord-busy"}] = wire["waiting"]
    assert [%{"name" => "coord-ended", "reason" => "session_ended"}] = wire["skipped"]
    assert wire["kind"] == "saved"

    assert_receive {:typed, "%1", "[foreman note from source] Use MIX_TEST_PARTITION"}
    refute_receive {:typed, _, _}
  end

  test "the help names the result list" do
    help = capture_io(fn -> assert Foreman.CLIHelp.run(["note"]) == 0 end)
    assert help =~ "--all-coordinators  Queue a note to all coordinators"
    assert help =~ "10 min"
  end
end

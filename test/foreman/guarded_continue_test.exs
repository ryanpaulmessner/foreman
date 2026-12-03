defmodule Foreman.GuardedContinueTest do
  use ExUnit.Case, async: true

  test "session-page Continue leaves other text without Enter" do
    owner = self()
    screen = start_supervised!({Agent, fn -> [box(""), box("continue plus draft")] end})

    runner = fn "tmux", args, _ ->
      cond do
        "capture-pane" in args ->
          Agent.get_and_update(screen, &next_frame/1)

        "send-keys" in args ->
          send(owner, {:keys, args})
          {"", 0}
      end
    end

    assert Foreman.SessionPane.continue(%{socket: "scratch", pane: "%1", harness: "pi"},
             runner: runner,
             key_delay: 0
           ) == {:error, :tmux_unavailable}

    assert_receive {:keys,
                    ["-N", "-L", "scratch", "send-keys", "-t", "%1", "-l", "--", "continue"]}

    refute_receive {:keys, _}
  end

  test "external card Continue keeps its digest check and refuses mixed read-back" do
    before = "───\n❯\n───"

    facts = %{
      "window" => "@1",
      "pane" => "%1",
      "pid" => "123",
      "snapshot" => :crypto.hash(:sha256, before) |> Base.encode16()
    }

    opts = scripted([before, styled(""), styled("continue plus draft")])
    assert Foreman.SessionTmux.continue_external(facts, opts) == {:error, :invalid_window}
    assert_receive {:keys, args}
    assert List.last(args) == "continue"
    refute_receive {:keys, _}
  end

  test "board card Continue refuses mixed read-back" do
    session = %{project: "sample", ticket: "ticket", window: "@1", session_id: "identity"}
    opts = scripted([styled(""), styled("continue plus draft")])
    assert Foreman.SessionTmux.continue_session(session, opts) == {:error, :invalid_window}
    assert_receive {:keys, args}
    assert List.last(args) == "continue"
    refute_receive {:keys, _}
  end

  test "a model-pin line with other text gets no Enter" do
    owner = self()

    state =
      start_supervised!(
        {Agent, fn -> [box("") <> "\nBifrost astra", box(""), box("/bifrost pin draft")] end}
      )

    runner = fn "tmux", args, _ ->
      cond do
        "capture-pane" in args ->
          Agent.get_and_update(state, &next_frame/1)

        "display-message" in args ->
          {"pi", 0}

        "send-keys" in args ->
          send(owner, {:keys, args})
          {"", 0}
      end
    end

    row = %{harness: "pi", tmux_server: "default", pane_id: "%1", model: "openai/astra"}

    assert Foreman.SessionLaunch.activate_model(row, runner: runner, key_delay: 0, poll_delay: 0) ==
             {:error, :tmux_unavailable}

    assert_receive {:keys, args}
    assert List.last(args) == "/bifrost pin"
    refute_receive {:keys, _}
  end

  test "external Continue refuses a changed screen before any key" do
    facts = %{"window" => "@1", "pane" => "%1", "pid" => "123", "snapshot" => "old"}

    assert Foreman.SessionTmux.continue_external(facts, scripted([styled("")])) ==
             {:error, :invalid_window}

    refute_receive {:keys, _}
  end

  for kind <- [:page, :external, :board] do
    test "#{kind} Continue refuses a dialog before any key" do
      dialog = "permission dialog"

      case unquote(kind) do
        :page ->
          assert Foreman.SessionPane.continue(
                   %{socket: "scratch", pane: "%1", harness: "claude"},
                   scripted([dialog])
                 ) == {:error, :prompt_busy}

        :external ->
          facts = %{
            "window" => "@1",
            "pane" => "%1",
            "pid" => "123",
            "snapshot" => :crypto.hash(:sha256, dialog) |> Base.encode16()
          }

          assert Foreman.SessionTmux.continue_external(facts, scripted([dialog, dialog])) ==
                   {:error, :invalid_window}

        :board ->
          session = %{project: "sample", ticket: "ticket", window: "@1", session_id: "identity"}

          assert Foreman.SessionTmux.continue_session(session, scripted([dialog])) ==
                   {:error, :invalid_window}
      end

      refute_receive {:keys, _}
    end
  end

  test "external Pi Continue reads the Pi box rather than treating it as Claude" do
    before = box("")

    facts = %{
      "window" => "@1",
      "pane" => "%1",
      "pid" => "123",
      "snapshot" => :crypto.hash(:sha256, before) |> Base.encode16()
    }

    opts = scripted([before, before, box("continue")]) |> Keyword.put(:harness, "pi")
    assert Foreman.SessionTmux.continue_external(facts, opts) == :ok
    assert_receive {:keys, args}
    assert List.last(args) == "continue"
    assert_receive {:keys, args}
    assert List.last(args) == "Enter"
    refute_receive {:keys, _}
  end

  test "model pin refuses a dialog even when its footer marker is present" do
    run = fn "tmux", args, _ ->
      cond do
        "capture-pane" in args -> {"permission dialog\nBifrost astra", 0}
        "display-message" in args -> {"pi", 0}
        true -> flunk("unexpected key: #{inspect(args)}")
      end
    end

    row = %{harness: "pi", tmux_server: "default", pane_id: "%1", model: "openai/astra"}
    assert Foreman.SessionLaunch.activate_model(row, runner: run) == {:error, :prompt_busy}
  end

  defp scripted(screens) do
    owner = self()
    state = start_supervised!({Agent, fn -> screens end})

    runner = fn "tmux", args, _ ->
      cond do
        "list-panes" in args ->
          {"sample\tticket\t@1\t%1\t123\t1\n", 0}

        "list-windows" in args ->
          {"sample\tticket\t@1\trunning\t0\tidentity\n", 0}

        "display-message" in args ->
          {"identity %1", 0}

        "capture-pane" in args ->
          Agent.get_and_update(state, &next_frame/1)

        "send-keys" in args ->
          send(owner, {:keys, args})
          {"", 0}
      end
    end

    [runner: runner, socket: "scratch", key_delay: 0]
  end

  defp next_frame([head | tail]), do: {{head, 0}, if(tail == [], do: [head], else: tail)}

  defp styled(text), do: "\e[0m───\n❯ #{text}\n───"
  defp box(text), do: "───\n#{text}\n───\nfooter"
end

defmodule Foreman.PaneTyperPollTest do
  use ExUnit.Case, async: true
  alias Foreman.PaneTyper

  test "equal on the third read enters once, with no keys during polling" do
    {run, opts, trace} = script([box("he"), box("hell"), box("hello")])
    assert PaneTyper.type("poll-test", "%1", "pi", "hello", run, opts) == :entered

    assert trace.() == [
             {:read, 0},
             {:keys, 0, ["-l", "--", "hello"]},
             {:read, 0},
             {:wait, 100},
             {:read, 100},
             {:wait, 100},
             {:read, 200},
             {:keys, 200, ["Enter"]}
           ]
  end

  test "a box that never equals the text ends after two seconds without Enter" do
    {run, opts, trace} = script([box("hell")])
    assert PaneTyper.type("poll-test", "%1", "pi", "hello", run, opts) == :not_entered
    events = trace.()
    assert List.last(events) == {:read, 2000}
    assert Enum.count(events, &match?({:wait, 100}, &1)) == 20
    assert Enum.filter(events, &match?({:keys, _, _}, &1)) == [{:keys, 0, ["-l", "--", "hello"]}]
  end

  test "a person's extra text during the window is never submitted" do
    {run, opts, trace} = script([box("hel"), box("hello Ryan's draft")])
    assert PaneTyper.type("poll-test", "%1", "pi", "hello", run, opts) == :not_entered
    assert List.last(trace.()) == {:read, 2000}

    assert Enum.filter(trace.(), &match?({:keys, _, _}, &1)) == [
             {:keys, 0, ["-l", "--", "hello"]}
           ]
  end

  test "an unreadable redraw may recover before the deadline" do
    {run, opts, trace} = script(["redrawing", "redrawing", box("hello")])
    assert PaneTyper.type("poll-test", "%1", "pi", "hello", run, opts) == :entered
    assert List.last(trace.()) == {:keys, 200, ["Enter"]}
  end

  test "unreadable through the injected deadline is not entered" do
    {run, opts, trace} = script(["redrawing"])

    assert PaneTyper.type(
             "poll-test",
             "%1",
             "pi",
             "hello",
             run,
             Keyword.put(opts, :readback_timeout, 250)
           ) == :not_entered

    assert List.last(trace.()) == {:read, 250}
    refute Enum.any?(trace.(), &match?({:keys, _, ["Enter"]}, &1))
  end

  defp box(text), do: "───\n#{text}\n───\nfooter"

  defp script(screens) do
    state =
      start_supervised!({Agent, fn -> %{now: 0, screens: [box("") | screens], trace: []} end})

    clock = fn -> Agent.get(state, & &1.now) end

    sleep = fn ms ->
      Agent.update(state, fn s -> %{s | now: s.now + ms, trace: s.trace ++ [{:wait, ms}]} end)
    end

    run = fn
      ["capture-pane" | _] ->
        Agent.get_and_update(state, fn s ->
          [screen | rest] = s.screens

          {{:ok, screen},
           %{
             s
             | screens: if(rest == [], do: [screen], else: rest),
               trace: s.trace ++ [{:read, s.now}]
           }}
        end)

      ["send-keys", "-t", "%1" | keys] ->
        Agent.update(state, fn s -> %{s | trace: s.trace ++ [{:keys, s.now, keys}]} end)
        {:ok, ""}
    end

    {run, [readback_clock: clock, readback_sleep: sleep], fn -> Agent.get(state, & &1.trace) end}
  end
end

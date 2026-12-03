defmodule Foreman.LongPromptStatusTest do
  use ExUnit.Case, async: true

  test "typing a 1900-byte draft does not turn an idle Claude into working" do
    screen = File.read!("test/fixtures/session_status/long_prompt_box.txt")

    input = %{
      harness: "claude",
      title: "",
      command: "claude",
      screen: screen,
      report: nil,
      activity: %{mark: "typed", at: 100},
      now: 100
    }

    assert %{status: :idle, signal: :screen} = Foreman.SessionStatus.decide(input)
  end
end

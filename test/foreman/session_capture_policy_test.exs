defmodule Foreman.SessionCapturePolicyTest do
  use ExUnit.Case, async: true
  alias Foreman.SessionCapturePolicy

  @at ~U[2026-12-03 12:00:00.000000Z]

  for state <- [:empty, :poll, :final], reason <- ["exit", "stop", "park"] do
    test "#{reason} leaves #{state} in final even inside the poll interval" do
      saved = %{output: "same", captured_at: @at}
      event = {:save, %{reason: unquote(reason), output: "same", at: @at}}
      assert {:final, [save: :capture]} = SessionCapturePolicy.step(unquote(state), event, saved)
    end
  end
end

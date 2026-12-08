defmodule Foreman.CLIWaitExitTest do
  use ExUnit.Case, async: true
  import ExUnit.CaptureIO
  alias Foreman.CLI

  test "all final states exit zero, pending states exit nine" do
    for state <-
          ~w(answered done declined withdrawn wrong_question failed superseded pending approved executing) do
      expected = if state in ~w(pending approved executing), do: 9, else: 0

      output =
        capture_io(fn ->
          assert CLI.run(["wait", "a", "--timeout", "0", "--json"],
                   http: fn _, _ -> {:ok, %{status: 200, body: %{"state" => state}}} end
                 ) == expected
        end)

      assert Jason.decode!(output)["state"] == state
    end
  end

  test "missing id polls for sixty seconds and then exits refused" do
    clock = :atomics.new(1, [])

    stderr =
      capture_io(:stderr, fn ->
        output =
          capture_io(fn ->
            assert CLI.run(["wait", "late", "--timeout", "90"],
                     monotonic_time: fn -> :atomics.get(clock, 1) end,
                     poll_interval: 0,
                     http: fn _, _ ->
                       :atomics.add(clock, 1, 20_000)
                       {:ok, %{status: 404, body: %{"error" => "not_found"}}}
                     end
                   ) == 4
          end)

        assert Jason.decode!(output)["error"] == "not_found"
      end)

    assert stderr =~ "not_found_yet"
    assert :atomics.get(clock, 1) == 60_000
  end

  test "a queued ask lands inside the grace period and returns its pending snapshot" do
    clock = :atomics.new(1, [])

    stderr =
      capture_io(:stderr, fn ->
        output =
          capture_io(fn ->
            assert CLI.run(["wait", "late", "--timeout", "30"],
                     monotonic_time: fn -> :atomics.get(clock, 1) end,
                     poll_interval: 0,
                     http: fn _, _ ->
                       now = :atomics.add_get(clock, 1, 10_000)

                       if now < 30_000,
                         do: {:ok, %{status: 404, body: %{"error" => "not_found"}}},
                         else:
                           {:ok, %{status: 200, body: %{"id" => "late", "state" => "pending"}}}
                     end
                   ) == 9
          end)

        assert Jason.decode!(output) == %{"id" => "late", "state" => "pending"}
      end)

    assert stderr =~ "not_found_yet"
  end

  test "missing id exits four when the grace period ends at the wait deadline" do
    calls = :atomics.new(1, [])

    capture_io(:stderr, fn ->
      output =
        capture_io(fn ->
          assert CLI.run(["wait", "late", "--timeout", "60", "--json"],
                   monotonic_time: fn ->
                     case :atomics.add_get(calls, 1, 1) do
                       1 -> 0
                       2 -> 59_999
                       _ -> 60_000
                     end
                   end,
                   http: fn _, _ -> {:ok, %{status: 404, body: %{"error" => "not_found"}}} end
                 ) == 4
        end)

      assert Jason.decode!(output)["error"] == "not_found"
    end)
  end

  test "a short timeout keeps missing ids unresolved in both wait forms" do
    for args <- [["wait", "late"], ["wait", "--any", "late", "later"]] do
      capture_io(:stderr, fn ->
        output =
          capture_io(fn ->
            assert CLI.run(args ++ ["--timeout", "0", "--json"],
                     http: fn _, _ -> {:ok, %{status: 404, body: %{"error" => "not_found"}}} end,
                     spool: fn _ -> flunk("wait spooled") end
                   ) == 9
          end)

        body = Jason.decode!(output)
        assert body["kind"] == "not_found_yet"
        assert body["error"] == "not_found_yet"
        assert body["hint"] == Enum.join(["foreman" | args], " ")
      end)
    end
  end

  test "any returns a final answer even when another id is missing" do
    output =
      capture_io(fn ->
        assert CLI.run(["wait", "--any", "missing", "done", "--timeout", "0", "--json"],
                 http: fn request, _ ->
                   if request["id"] == "missing",
                     do: {:ok, %{status: 404, body: %{"error" => "not_found"}}},
                     else: {:ok, %{status: 200, body: %{"id" => "done", "state" => "declined"}}}
                 end
               ) == 0
      end)

    assert Jason.decode!(output) == %{"id" => "done", "state" => "declined"}
  end

  test "a found card prints no error lines, although the card has its own kind field" do
    for state <- ~w(pending answered) do
      stderr =
        capture_io(:stderr, fn ->
          capture_io(fn ->
            CLI.run(["wait", "a", "--timeout", "0"],
              http: fn _, _ ->
                {:ok, %{status: 200, body: %{"state" => state, "kind" => "decision"}}}
              end
            )
          end)
        end)

      assert stderr == ""
    end
  end
end

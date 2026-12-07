defmodule ForemanWeb.SessionStateTest do
  @moduledoc "Table test for the one session state function (spec Decision 9, R1, R2)."
  use ExUnit.Case, async: true
  import Phoenix.LiveViewTest
  alias ForemanWeb.SessionState

  @now ~U[2026-11-04 12:00:00Z]
  @five_ago ~U[2026-11-04 11:55:00Z]
  @hour_ago ~U[2026-11-04 11:00:00Z]

  defp facts(attrs), do: Map.merge(%{kind: "build", open_cards: 0, state_at: @five_ago}, attrs)
  defp view(attrs), do: SessionState.view(facts(attrs), @now)

  test "Done is an unseen idle finish below Waiting and In review" do
    done = %{state: "idle", finished_at: @five_ago, seen_at: @hour_ago}
    assert %{label: "Done", second: "finished 5 min ago", at: @five_ago} = view(done)
    assert view(Map.put(done, :seen_at, nil)).label == "Done"
    assert view(Map.put(done, :seen_at, @five_ago)).label == "Idle"
    assert view(Map.put(done, :finished_at, nil)).label == "Idle"
    assert view(Map.put(done, :open_cards, 1)).label == "Waiting on you"
    assert view(Map.put(done, :stage, :in_review)).label == "In review"
    assert view(Map.put(done, :state, "working")).label == "Working"
    assert view(Map.put(done, :state, "ended")).label == "Ended"
  end

  for signal <- ["screen", "rule", "title", "report", "activity", nil] do
    test "a Done row keeps its finish line with no #{inspect(signal)} evidence part" do
      done = %{
        state: "idle",
        finished_at: @five_ago,
        seen_at: nil,
        status_signal: unquote(signal)
      }

      assert %{label: "Done", second: "finished 5 min ago", at: @five_ago} = view(done)
      assert view(Map.put(done, :seen_at, @now)).label == "Idle"
    end
  end

  test "an unreadable Done pane keeps the Done label and says the board cannot read it" do
    done = %{
      state: "idle",
      finished_at: @five_ago,
      status_signal: "screen",
      pane_unreadable: true,
      ended_at: nil,
      last_seen_at: @five_ago
    }

    assert %{label: "Done", second: second} = view(done)
    assert second == "Status from 5 min ago. The board cannot read this pane now."
  end

  test "screen evidence keeps the review handoff detail" do
    result =
      view(%{
        state: "idle",
        status_signal: "screen",
        stage: :reported,
        round: 2,
        coordinator: "lead"
      })

    assert result.second == "Round 2 report · lead reviews · screen"
  end

  test "screen evidence keeps an unrelated open card's detail" do
    result = view(%{state: "working", status_signal: "rule", open_cards: 1, card_at: @hour_ago})
    assert result.second == "1 card · 1 h ago · screen"
  end

  test "rule evidence preserves a snoozed card's return time" do
    result = view(%{state: "waiting.permission", status_signal: "rule", snoozed_until: @now})
    assert result.second =~ "snoozed until"
    assert result.second =~ "seen on screen"
    assert result.at == @now
  end

  test "an ISO reset time uses relative time and preserves its hover timestamp" do
    result = view(%{state: "waiting.usage_limit", reset_at: "2026-11-04T14:00:00Z"})
    assert result.second == "Usage limit · resets in 2 h"
    assert result.at == ~U[2026-11-04 14:00:00Z]
  end

  test "detail second line: a working build names its round; a coordinator has none (fm-9mm.21)" do
    detail = %{state: "working", round: 2, output_at: @five_ago}
    assert view(detail).second == "Round 2 · output 5 min ago"

    for kind <- ~w(main_coordinator epic_coordinator) do
      coordinator = view(%{detail | round: nil} |> Map.put(:kind, kind))
      assert coordinator.second == "output 5 min ago"
      assert coordinator.at == @five_ago
      assert view(%{state: "working", round: nil, kind: kind}).second == nil
    end
  end

  @waiting %{label: "Waiting on you", color: "primary", variant: "solid", icon: "hero-inbox"}

  # {case, facts, label row, second line, time named by the second line}
  @table [
    {"question with cards", %{state: "waiting.question", open_cards: 2, card_at: @hour_ago},
     @waiting, "2 cards · 1 h ago", @hour_ago},
    {"one card", %{state: "waiting.question", open_cards: 1, card_at: @five_ago}, @waiting,
     "1 card · 5 min ago", @five_ago},
    {"permission prompt", %{state: "waiting.permission", open_cards: 1}, @waiting,
     "Permission prompt · 5 min ago", @five_ago},
    {"usage limit, reset text from the hook",
     %{state: "waiting.usage_limit", open_cards: 1, reset_at: "3pm (Europe/London)"}, @waiting,
     "Usage limit · resets 3pm (Europe/London)", nil},
    {"usage limit, reset time",
     %{state: "waiting.usage_limit", reset_at: ~U[2026-11-04 14:00:00Z]}, @waiting,
     "Usage limit · resets in 2 h", ~U[2026-11-04 14:00:00Z]},
    {"R2: open card on an ended session",
     %{state: "ended", open_cards: 1, card_at: @hour_ago, ended_at: @five_ago}, @waiting,
     "ended 5 min ago", @five_ago},
    {"R2: open card on a working session", %{state: "working", open_cards: 1, card_at: @five_ago},
     @waiting, "1 card · 5 min ago", @five_ago},
    {"in review: idle build, ticket reported", %{state: "idle", stage: :reported},
     %{label: "In review", color: "warning", variant: "soft", icon: nil}, "for 5 min", @five_ago},
    {"in review: idle build, ticket in_review", %{state: "idle", stage: :in_review},
     %{label: "In review", color: "warning", variant: "soft", icon: nil}, "for 5 min", @five_ago},
    {"working", %{state: "working"},
     %{label: "Working", color: "info", variant: "soft", icon: nil}, nil, nil},
    {"starting", %{state: "starting"},
     %{label: "Working", color: "info", variant: "soft", icon: nil}, nil, nil},
    {"idle", %{state: "idle", stage: :building},
     %{label: "Idle", color: "neutral", variant: "soft", icon: nil}, "for 5 min", @five_ago},
    {"idle coordinator, review stage does not apply",
     %{state: "idle", kind: "epic_coordinator", stage: :reported},
     %{label: "Idle", color: "neutral", variant: "soft", icon: nil}, "for 5 min", @five_ago},
    {"parked", %{state: "parked", kind: "epic_coordinator", ended_at: @hour_ago},
     %{label: "Parked", color: "neutral", variant: "outline", icon: nil}, "parked 1 h ago",
     @hour_ago},
    {"ended", %{state: "ended", ended_at: @hour_ago},
     %{label: "Ended", color: "neutral", variant: "outline", icon: nil}, "ended 1 h ago",
     @hour_ago},
    {"R8: waiting build whose coordinator ended",
     %{state: "waiting.permission", parent_ended_at: @hour_ago}, @waiting, "Parent ended 1 h ago",
     @hour_ago},
    {"R8: live build whose coordinator ended", %{state: "working", parent_ended_at: @hour_ago},
     %{label: "Working", color: "info", variant: "soft", icon: nil}, "Parent ended 1 h ago",
     @hour_ago}
  ]

  for {name, facts, badge, second, at} <- @table do
    test "#{name}" do
      assert view(unquote(Macro.escape(facts))) ==
               Map.merge(unquote(Macro.escape(badge)), %{
                 second: unquote(second),
                 at: unquote(Macro.escape(at))
               })
    end
  end

  test "idle for under a minute reads as such" do
    assert %{second: "for under 1 min"} =
             SessionState.view(facts(%{state: "idle", state_at: @now}), @now)
  end

  test "R1: every state, card count and stage gives exactly one label from the table" do
    labels = ["Waiting on you", "In review", "Working", "Idle", "Parked", "Ended"]

    for state <- Foreman.SessionLifecycle.stored(),
        cards <- [0, 1, 3],
        stage <- [nil, :building, :reported, :in_review, :committed],
        kind <- Foreman.AgentSession.kinds() do
      view =
        view(%{state: state, open_cards: cards, stage: stage, kind: kind, ended_at: @hour_ago})

      assert view.label in labels
      assert is_binary(view.color) and is_binary(view.variant)
      if cards > 0, do: assert(view.label == "Waiting on you")
    end
  end

  test "the badge component shows the label, icon and second line with the full time on hover" do
    html =
      render_component(&SessionState.badge/1,
        id: "s1",
        view: view(%{state: "waiting.question", open_cards: 1, card_at: @five_ago})
      )

    doc = LazyHTML.from_fragment(html)
    assert LazyHTML.text(LazyHTML.query(doc, "#s1-label")) =~ "Waiting on you"

    assert LazyHTML.attribute(LazyHTML.query(doc, "#s1-second"), "title") == [
             "2026-11-04T11:55:00Z"
           ]

    assert LazyHTML.text(LazyHTML.query(doc, "#s1-second")) =~ "1 card · "
  end
end

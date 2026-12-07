defmodule ForemanWeb.SessionEndReasonLiveTest do
  use ForemanWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  import Foreman.AgentSessionFixtures
  alias Foreman.{AgentSessions, Repo, SessionCaptures}

  for {reason, copy} <- [
        {"stopped", "You pressed Stop."},
        {"exited", "The agent exited."},
        {"pane_gone", "The pane closed."},
        {"restart", ", when tmux restarted."}
      ],
      resumable <- [true, false] do
    test "#{reason} appears in the ended header (resumable: #{resumable})", %{conn: conn} do
      row =
        agent_session(%{
          harness: "claude",
          conversation_id: if(unquote(resumable), do: Ecto.UUID.generate())
        })

      {:ok, row, _} = AgentSessions.fire(row, :stop)
      row = row |> Ecto.Changeset.change(end_reason: unquote(reason)) |> Repo.update!()
      SessionCaptures.save(row.id, "last output", :park)
      {:ok, view, _} = live(conn, "/sessions/#{row.id}")
      assert has_element?(view, "#session-next-step h2", unquote(copy))
      assert has_element?(view, "#session-next-step h2 time[title]", "just now")
    end
  end

  test "an open question keeps the end reason visible", %{conn: conn} do
    row = agent_session(%{harness: "claude", conversation_id: Ecto.UUID.generate()})
    {:ok, row, _} = AgentSessions.fire(row, :stop)

    Repo.insert!(%Foreman.Requests.Request{
      repo_key: "sample",
      bead_id: "s-1",
      kind: "decision",
      actor: "pi",
      state: "pending",
      agent_session_id: row.id,
      facts: %{"question" => "Ship?"}
    })

    {:ok, view, _} = live(conn, "/sessions/#{row.id}")
    assert has_element?(view, "#session-next-step h2", "Its question is still open.")
    assert has_element?(view, "#session-ended-reason", "You pressed Stop.")
    assert has_element?(view, "#session-ended-reason time[title]")
  end

  test "parked keeps its existing header", %{conn: conn} do
    row = agent_session(%{kind: "epic_coordinator", harness: "claude"})
    {:ok, row, _} = AgentSessions.fire(row, :park)
    {:ok, view, _} = live(conn, "/sessions/#{row.id}")
    assert has_element?(view, "#session-next-step h2", "Parked")
    assert has_element?(view, "#session-next-step p", "Its builds keep running.")
  end

  test "an old row without a reason still uses its saved screen's source", %{conn: conn} do
    row = agent_session(%{harness: "claude", conversation_id: Ecto.UUID.generate()})
    {:ok, row, _} = AgentSessions.fire(row, :stop)
    row = row |> Ecto.Changeset.change(end_reason: nil, ended_from: nil) |> Repo.update!()
    SessionCaptures.save(row.id, "last output", :exit)
    {:ok, view, _} = live(conn, "/sessions/#{row.id}")
    assert has_element?(view, "#session-next-step h2", "Ended")
    assert has_element?(view, "#session-next-step p", "The agent exited.")
    refute has_element?(view, "#session-next-step h2", "The agent exited.")
  end
end

defmodule ForemanWeb.KeysLiveTest do
  use ForemanWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  import Foreman.AgentSessionFixtures

  test "tree key rows follow pinned then drawn tree order and exclude folded children", %{
    conn: conn
  } do
    parent = agent_session(name: "alpha", kind: "main_coordinator")
    child = agent_session(name: "beta", parent_id: parent.id)
    other = agent_session(name: "omega")
    Foreman.AgentSessions.pin(other.id)
    {:ok, view, _} = live(conn, "/sessions")
    assert key_rows(view, "#pinned-sessions") == ["/sessions/#{other.id}"]

    assert key_rows(view, "#session-tree") ==
             Enum.map([parent, child, other], &"/sessions/#{&1.id}")

    render_click(view, "collapse", %{id: parent.id})
    assert key_rows(view, "#session-tree") == Enum.map([parent, other], &"/sessions/#{&1.id}")
    render_click(view, "sessions-view", %{view: "grid"})

    assert key_rows(view, "#session-grid") ==
             Enum.map([parent, child, other], &"/sessions/#{&1.id}")

    assert has_element?(view, "#session-tree[hidden]")
    assert has_element?(view, "#grid-card-#{child.id}[data-key-peek='#{child.id}']")
  end

  test "Done strip cards are key rows with a peek target, in drawn order", %{conn: conn} do
    rows =
      for name <- ["alpha", "beta"] do
        row = agent_session(name: name)
        {:ok, row, _} = Foreman.AgentSessions.fire(row, :output_changed)
        {:ok, row, _} = Foreman.AgentSessions.fire(row, :quiet)
        {:ok, row} = Foreman.AgentSessions.mark_not_seen(row.id)
        row
      end

    {:ok, view, _} = live(conn, "/sessions")
    assert key_rows(view, "#done-sessions") == Enum.map(rows, &"/sessions/#{&1.id}")

    for row <- rows,
        do: assert(has_element?(view, "#done-#{row.id}[data-key-peek='#{row.id}']"))
  end

  test "closing a ticket sheet patch leaves an ephemeral peek open", %{conn: conn} do
    row = agent_session()
    {:ok, view, _} = live(conn, "/?ticket=sample:s-1")
    render_hook(view, "panels", %{event: "peek", id: row.id})
    assert has_element?(view, "#peek-panel")
    render_patch(view, "/")
    assert has_element?(view, "#peek-panel")
  end

  test "Enter's row destination opens a session", %{conn: conn} do
    row = agent_session()
    {:ok, view, _} = live(conn, "/sessions")
    render_hook(view, "board-key", %{action: "open", href: "/sessions/#{row.id}"})
    assert_redirect(view, "/sessions/#{row.id}")
  end

  defp key_rows(view, selector) do
    view
    |> element(selector)
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("[data-key-row]:not([hidden])")
    |> LazyHTML.attribute("data-key-row")
  end

  test "each go-to key navigates away from an open peek", %{conn: conn} do
    row = agent_session(state: "ended", ended_at: DateTime.utc_now())

    for path <- ["/needs-you", "/sessions", "/answers", "/", "/week", "/pull-requests"] do
      {:ok, view, _} = live(conn, "/sessions?peek=#{row.id}")
      render_hook(view, "board-key", %{action: path})
      assert_redirect(view, path)
    end
  end

  test "next wraps through pending cards and does nothing when there are none", %{conn: conn} do
    {:ok, empty, _} = live(conn, "/answers")
    render_hook(empty, "board-key", %{action: "next"})
    assert has_element?(empty, "#panels-controller")

    Foreman.Beads.Projection.replace(
      "sample",
      Jason.encode!(%{
        id: "s-1",
        title: "Ticket",
        issue_type: "task",
        status: "open",
        priority: 2
      })
    )

    cards =
      for q <- ["First?", "Second?"] do
        {:ok, card} =
          Foreman.Requests.ask({"sample", "s-1"}, "decision", %{
            "actor" => "pi",
            "facts" => Foreman.DecisionFacts.valid(%{"question" => q, "options" => ["A", "B"]})
          })

        card
      end

    [first, second] = cards
    render_hook(empty, "board-key", %{action: "next"})
    assert_redirect(empty, "/needs-you?card=#{first.id}")
    {:ok, view, _} = live(conn, "/needs-you?card=#{first.id}")
    assert key_rows(view, "#pending-requests") == Enum.map(cards, &"/needs-you?card=#{&1.id}")

    for card <- [second, first] do
      render_hook(view, "board-key", %{action: "next"})
      assert_patch(view, "/needs-you?card=#{card.id}")
      assert has_element?(view, "#card-open-#{card.id}")
    end
  end

  test "every handler binding appears in Keys, including its description", %{conn: conn} do
    {:ok, view, _} = live(conn, "/sessions")
    render_hook(view, "panels", %{event: "keys"})
    assert has_element?(view, "#keys-panel")
    table = view |> element("#panels-controller") |> render() |> LazyHTML.from_fragment()
    [encoded] = LazyHTML.attribute(table, "data-keys")

    for binding <- Jason.decode!(encoded) do
      assert has_element?(
               view,
               "#keys-table [data-key='#{binding["key"]}'][data-prefix='#{binding["prefix"] || ""}'][data-mod='#{binding["mod"] || ""}']",
               binding["description"]
             )
    end
  end

  test "every status filter the picker's box handles appears in Keys, d included", %{conn: conn} do
    {:ok, view, _} = live(conn, "/sessions")
    render_hook(view, "panels", %{event: "picker"})
    picker = find_live_child(view, "picker")

    [chips] =
      picker
      |> render()
      |> LazyHTML.from_fragment()
      |> LazyHTML.query("#picker-keys")
      |> LazyHTML.attribute("data-chips")

    assert chips =~ "d"
    render_hook(view, "panels", %{event: "escape"})
    render_hook(view, "panels", %{event: "keys"})
    assert has_element?(view, "#keys-picker-filters", "In the go-to picker")

    for key <- String.graphemes(chips) do
      label = Foreman.Picker.status_label(Foreman.Picker.status_for_key(key))
      row = "#keys-table [data-picker-filter='#{key}']"
      assert has_element?(view, row <> " th", "#{key} then Space")
      assert has_element?(view, row <> " td", "Only #{label} sessions")
    end

    assert has_element?(view, "#keys-table [data-picker-filter='d'] td", "Only Done sessions")
  end

  test "the Keys list says n also goes to Done sessions", %{conn: conn} do
    {:ok, view, _} = live(conn, "/sessions")
    render_hook(view, "panels", %{event: "keys"})

    assert has_element?(
             view,
             "#keys-table [data-key='n'][data-prefix=''] td",
             "Next card, then Done sessions"
           )
  end

  test "the Keys list shows the picker keys", %{conn: conn} do
    {:ok, view, _} = live(conn, "/sessions")
    render_hook(view, "panels", %{event: "keys"})

    for {key, mod, label} <- [{"/", "", "/"}, {"k", "Meta", "Cmd+K"}, {"k", "Control", "Ctrl+K"}] do
      assert has_element?(
               view,
               "#keys-table [data-key='#{key}'][data-mod='#{mod}'] th",
               label
             )

      assert has_element?(
               view,
               "#keys-table [data-key='#{key}'][data-mod='#{mod}'] td",
               "Open the go-to picker"
             )
    end
  end

  test "Keys over a peek preserves its reader and URL when closed", %{conn: conn} do
    row = agent_session(state: "ended", ended_at: DateTime.utc_now())
    {:ok, view, _} = live(conn, "/sessions?peek=#{row.id}")
    child = find_live_child(view, "peek-session-#{row.id}")

    for close <- ["keys", "escape"] do
      render_hook(view, "panels", %{event: "keys"})
      assert has_element?(view, "#keys-panel")
      assert has_element?(view, "#peek-panel")
      render_hook(view, "panels", %{event: close})
      refute has_element?(view, "#keys-panel")
      assert find_live_child(view, "peek-session-#{row.id}").pid == child.pid
      assert has_element?(view, "#peek-panel")
    end

    render_hook(view, "panels", %{event: "escape"})
    assert_patch(view, "/sessions")
    refute has_element?(view, "#peek-panel")
  end
end

defmodule ForemanWeb.PickerLiveTest do
  use ForemanWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  import Foreman.AgentSessionFixtures
  alias Foreman.AgentSessions

  @pages ~w(needs-you sessions answers initiatives week pull-requests previews settings)

  defp state(row, events) do
    Enum.reduce(events, row, fn event, row ->
      {:ok, row, _} = AgentSessions.fire(row, event)
      row
    end)
  end

  defp board do
    coordinator =
      agent_session(name: "foreman", kind: "main_coordinator") |> state([:output_changed])

    build =
      agent_session(
        name: "release-build",
        parent_id: coordinator.id,
        ticket: "fm-a.1",
        branch: "feat/release"
      )
      |> state([:output_changed, :asked])

    docs =
      agent_session(name: "release-docs", parent_id: coordinator.id) |> state([:output_changed])

    review = agent_session(name: "review-output") |> state([:output_changed, :quiet])
    agent_session(name: "gone-build", ended_at: DateTime.utc_now())
    %{coordinator: coordinator, build: build, docs: docs, review: review}
  end

  defp card(question, session \\ nil) do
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

    {:ok, card} =
      Foreman.Requests.ask({"sample", "s-1"}, "decision", %{
        "actor" => "pi",
        "facts" => Foreman.DecisionFacts.valid(%{"question" => question, "options" => ["A", "B"]})
      })

    if session, do: asked_by(card, session), else: card
  end

  defp open_picker(conn, path) do
    {:ok, view, _} = live(conn, path)
    render_hook(view, "panels", %{event: "picker"})
    {view, find_live_child(view, "picker")}
  end

  defp rows(picker) do
    picker
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("[data-picker-row]")
    |> LazyHTML.attribute("id")
  end

  defp selected(picker) do
    picker
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("[data-picker-row][aria-selected='true']")
    |> LazyHTML.attribute("id")
  end

  defp type(picker, text),
    do: picker |> form("#picker-form", picker: %{q: text}) |> render_change()

  test "the empty box lists Waiting, Working and Idle sessions, then cards, then pages", %{
    conn: conn
  } do
    s = board()
    first = card("Which layout should we keep?", s.build)
    second = card("Ship the notes?")
    {view, picker} = open_picker(conn, "/answers")

    assert has_element?(view, "#picker-panel[role='dialog']")
    assert has_element?(picker, "#picker-input[placeholder='Go to a session, a card or a page']")

    assert rows(picker) ==
             ["picker-session-#{s.build.id}"] ++
               Enum.map([s.coordinator, s.docs, s.review], &"picker-session-#{&1.id}") ++
               ["picker-card-#{first.id}", "picker-card-#{second.id}"] ++
               Enum.map(@pages, &"picker-page-#{&1}")

    assert selected(picker) == ["picker-session-#{s.build.id}"]

    for {group, label} <- [waiting: "Waiting on you", working: "Working", idle: "Idle"] do
      assert has_element?(picker, "#picker-group-#{group}", label)
    end

    row = "#picker-session-#{s.build.id}"
    assert has_element?(picker, row <> " [id$='-state-label']", "Waiting on you")
    assert has_element?(picker, row, "release-build")
    assert has_element?(picker, row, "build")
    assert has_element?(picker, row, "fm-a.1")
    assert has_element?(picker, row, "from foreman")
    assert has_element?(picker, "#picker-card-#{first.id}", "Which layout should we keep?")
    assert has_element?(picker, "#picker-card-#{first.id}", "release-build")
    assert has_element?(picker, "#picker-page-settings", "Settings")
    refute render(picker) =~ "gone-build"
  end

  test "typing filters the list, puts the session on top and marks the letters", %{conn: conn} do
    s = board()
    {_view, picker} = open_picker(conn, "/answers")
    type(picker, "doc")

    assert [first | _] = rows(picker)
    assert first == "picker-session-#{s.docs.id}"
    assert selected(picker) == [first]
    assert has_element?(picker, "##{first} mark", "doc")

    refute has_element?(picker, "#picker-group-waiting")

    type(picker, "feat/rel")
    assert has_element?(picker, "#picker-session-#{s.build.id} mark", "feat/rel")
  end

  test "no results says so, and with a chip on offers to remove it", %{conn: conn} do
    board()
    {_view, picker} = open_picker(conn, "/answers")
    type(picker, "zzqx")
    assert rows(picker) == []
    assert has_element?(picker, "#picker-empty", ~s(Nothing matches "zzqx".))
    refute has_element?(picker, "#picker-remove-chip")

    render_hook(picker, "chip", %{key: "w"})
    type(picker, "zzqx")
    assert has_element?(picker, "#picker-empty", ~s(Nothing matches "zzqx".))
    picker |> element("#picker-remove-chip", "Remove the Waiting filter") |> render_click()
    refute has_element?(picker, "#picker-chip-w[aria-pressed='true']")
    assert has_element?(picker, "#picker-empty", ~s(Nothing matches "zzqx".))
  end

  test "w, k and i chips show one status group; clearing removes the chip", %{conn: conn} do
    s = board()
    card("A card")
    {_view, picker} = open_picker(conn, "/answers")

    for {key, expected} <- [
          {"w", [s.build]},
          {"k", [s.coordinator, s.docs]},
          {"i", [s.review]}
        ] do
      render_hook(picker, "chip", %{key: key})
      assert rows(picker) == Enum.map(expected, &"picker-session-#{&1.id}")
      assert has_element?(picker, "#picker-chip-#{key}[aria-pressed='true']")

      assert has_element?(
               picker,
               "[aria-pressed='true']",
               Foreman.Picker.status_label(Foreman.Picker.status_for_key(key))
             )

      render_hook(picker, "clear-chip", %{})
      refute has_element?(picker, "[aria-pressed='true']")
      assert length(rows(picker)) == 4 + 1 + length(@pages)
    end

    picker |> element("#picker-chip-w") |> render_click()
    assert rows(picker) == ["picker-session-#{s.build.id}"]
    picker |> element("#picker-chip-w") |> render_click()
    assert length(rows(picker)) == 4 + 1 + length(@pages)
  end

  test "a chip with no sessions in that status says so", %{conn: conn} do
    agent_session(name: "solo") |> state([:output_changed])
    {_view, picker} = open_picker(conn, "/answers")
    render_hook(picker, "chip", %{key: "i"})
    assert rows(picker) == []
    assert has_element?(picker, "#picker-empty", "No session is idle.")
    assert has_element?(picker, "#picker-remove-chip", "Remove the Idle filter")
  end

  test "with no live sessions and no cards the list has the pages only", %{conn: conn} do
    agent_session(name: "gone-build", ended_at: DateTime.utc_now())
    {_view, picker} = open_picker(conn, "/answers")
    assert rows(picker) == Enum.map(@pages, &"picker-page-#{&1}")
    assert has_element?(picker, "#picker-group-pages", "Pages")
    refute has_element?(picker, "#picker-empty")
  end

  test "Up and Down move the selection and stay inside the list", %{conn: conn} do
    s = board()
    {_view, picker} = open_picker(conn, "/answers")
    render_hook(picker, "move", %{by: -1})
    assert selected(picker) == ["picker-session-#{s.build.id}"]
    render_hook(picker, "move", %{by: 1})
    assert selected(picker) == ["picker-session-#{s.coordinator.id}"]
    for _ <- 1..30, do: render_hook(picker, "move", %{by: 1})
    assert selected(picker) == ["picker-page-settings"]
  end

  test "Enter opens the selected session's page and closes the picker", %{conn: conn} do
    s = board()
    {view, picker} = open_picker(conn, "/answers")
    type(picker, "rev")
    render_hook(picker, "open", %{})
    assert_redirect(view, "/sessions/#{s.review.id}")
  end

  test "Enter opens a card, and a page", %{conn: conn} do
    board()
    asked = card("Which layout should we keep?")
    {view, picker} = open_picker(conn, "/sessions")
    type(picker, "layout")
    render_hook(picker, "open", %{})
    assert_redirect(view, "/needs-you?card=#{asked.id}")

    {view, picker} = open_picker(conn, "/needs-you")
    type(picker, "layout")
    render_hook(picker, "open", %{})
    assert_patch(view, "/needs-you?card=#{asked.id}")
    refute has_element?(view, "#picker-panel")
    assert has_element?(view, "#card-open-#{asked.id}")

    {view, picker} = open_picker(conn, "/sessions")
    picker |> element("#picker-page-settings") |> render_click()
    assert_redirect(view, "/settings")
  end

  test "Shift+Enter opens the session's peek and closes the picker", %{conn: conn} do
    s = board()
    {view, picker} = open_picker(conn, "/sessions")
    type(picker, "rev")
    render_hook(picker, "peek", %{})
    assert_patch(view, "/sessions?peek=#{s.review.id}")
    refute has_element?(view, "#picker-panel")
    assert has_element?(view, "#peek-panel")
    assert find_live_child(view, "peek-session-#{s.review.id}")
  end

  test "Shift+Enter on a card or a page does nothing", %{conn: conn} do
    board()
    {view, picker} = open_picker(conn, "/sessions")
    type(picker, "settings")
    render_hook(picker, "peek", %{})
    assert has_element?(view, "#picker-panel")
    refute has_element?(view, "#peek-panel")
  end

  test "the row's Peek button opens that session's peek", %{conn: conn} do
    s = board()
    {view, picker} = open_picker(conn, "/sessions")

    picker
    |> element("#picker-peek-#{s.docs.id}[title='Peek'][aria-label='Peek at release-docs']")
    |> render_click()

    assert_patch(view, "/sessions?peek=#{s.docs.id}")
    refute has_element?(view, "#picker-panel")
    assert has_element?(view, "#peek-panel")
  end

  test "on a session's own page its row has no Peek button", %{conn: conn} do
    s = board()
    {_view, picker} = open_picker(conn, "/sessions/#{s.docs.id}")
    refute has_element?(picker, "#picker-peek-#{s.docs.id}")
    assert has_element?(picker, "#picker-peek-#{s.review.id}")
  end

  test "over a peek: Esc closes the picker only, a second Esc closes the peek", %{conn: conn} do
    s = board()
    {:ok, view, _} = live(conn, "/sessions?peek=#{s.review.id}")
    peek = find_live_child(view, "peek-session-#{s.review.id}")
    render_hook(view, "panels", %{event: "picker"})
    assert has_element?(view, "#picker-panel")
    assert has_element?(view, "#peek-panel[inert]")

    render_hook(view, "panels", %{event: "escape"})
    refute has_element?(view, "#picker-panel")
    assert has_element?(view, "#peek-panel:not([inert])")
    assert find_live_child(view, "peek-session-#{s.review.id}").pid == peek.pid

    render_hook(view, "panels", %{event: "escape"})
    assert_patch(view, "/sessions")
    refute has_element?(view, "#peek-panel")
  end

  test "over a peek: Enter on a row closes both and goes there", %{conn: conn} do
    s = board()
    {:ok, view, _} = live(conn, "/sessions?peek=#{s.review.id}")
    render_hook(view, "panels", %{event: "picker"})
    picker = find_live_child(view, "picker")
    type(picker, "release-docs")
    render_hook(picker, "open", %{})
    assert_redirect(view, "/sessions/#{s.docs.id}")
  end

  test "on Needs you, Enter on a card over a peek opens the card and closes the peek", %{
    conn: conn
  } do
    s = board()
    first = card("First question?")
    second = card("Which layout should we keep?")
    {:ok, view, _} = live(conn, "/needs-you?card=#{first.id}&peek=#{s.review.id}")
    assert has_element?(view, "#peek-panel")
    render_hook(view, "panels", %{event: "picker"})
    picker = find_live_child(view, "picker")
    type(picker, "layout")
    render_hook(picker, "open", %{})
    assert_patch(view, "/needs-you?card=#{second.id}")
    refute has_element?(view, "#peek-panel")
    refute has_element?(view, "#picker-panel")
    assert has_element?(view, "#card-open-#{second.id}")
  end

  test "while the picker is open, ? does not open Keys", %{conn: conn} do
    {view, _picker} = open_picker(conn, "/answers")
    render_hook(view, "panels", %{event: "keys"})
    assert has_element?(view, "#picker-panel")
    refute has_element?(view, "#keys-panel")
  end

  test "Esc and a click outside close the picker", %{conn: conn} do
    board()

    for event <- ["escape", "outside"] do
      {view, _} = open_picker(conn, "/answers")
      render_hook(view, "panels", %{event: event})
      refute has_element?(view, "#picker-panel")
    end
  end

  test "a session that starts to wait while the picker is open moves to Waiting", %{
    conn: conn
  } do
    s = board()
    {_view, picker} = open_picker(conn, "/answers")
    refute has_element?(picker, "#picker-group-waiting #picker-session-#{s.review.id}")
    state(s.review, [:output_changed, :asked])
    send(picker.pid, {:notification, :foreman_events, %{"kind" => "sessions_changed"}})

    assert has_element?(picker, "#picker-group-waiting #picker-session-#{s.review.id}")
    assert has_element?(picker, "#picker-group-waiting #picker-session-#{s.build.id}")
  end

  test "a board event on a page that does not use it keeps the page and the picker", %{
    conn: conn
  } do
    for path <- ["/answers", "/previews"] do
      {view, picker} = open_picker(conn, path)
      send(view.pid, {:notification, :foreman_events, %{"kind" => "sessions_changed"}})
      assert has_element?(view, "#picker-panel"), path
      assert find_live_child(view, "picker").pid == picker.pid
    end
  end

  test "a new card shows while the picker is open and the selection stays", %{conn: conn} do
    s = board()
    {_view, picker} = open_picker(conn, "/answers")
    for _ <- 1..2, do: render_hook(picker, "move", %{by: 1})
    assert selected(picker) == ["picker-session-#{s.docs.id}"]
    new = card("A new question?")
    send(picker.pid, {:notification, :foreman_events, %{"kind" => "requests_changed"}})
    assert has_element?(picker, "#picker-card-#{new.id}")
    assert selected(picker) == ["picker-session-#{s.docs.id}"]
  end

  defp done(name) do
    row = agent_session(name: name) |> state([:output_changed, :quiet])
    {:ok, row} = AgentSessions.mark_not_seen(row.id)
    row
  end

  test "Done sessions have their own group between Waiting on you and Working", %{
    conn: conn
  } do
    s = board()
    finished = done("finished-build")
    {_view, picker} = open_picker(conn, "/answers")

    assert rows(picker) |> Enum.take(5) ==
             Enum.map(
               [s.build, finished, s.coordinator, s.docs, s.review],
               &"picker-session-#{&1.id}"
             )

    assert has_element?(picker, "#picker-group-done", "Done")
    row = "#picker-group-done #picker-session-#{finished.id}"
    assert has_element?(picker, row <> " [id$='-state-label']", "Done")
    refute has_element?(picker, "#picker-group-idle #picker-session-#{finished.id}")

    render_hook(picker, "chip", %{key: "i"})
    assert rows(picker) == ["picker-session-#{s.review.id}"]
  end

  test "d then Space shows only Done sessions, with a chip; clearing removes it", %{conn: conn} do
    board()
    finished = done("finished-build")
    {_view, picker} = open_picker(conn, "/answers")
    assert has_element?(picker, "#picker-keys[data-chips='wdki']")
    assert has_element?(picker, "#picker-chip-d[aria-pressed='false']", "Done")

    render_hook(picker, "chip", %{key: "d", box: true})
    assert rows(picker) == ["picker-session-#{finished.id}"]
    assert has_element?(picker, "#picker-chip-d[aria-pressed='true']", "Done")
    assert has_element?(picker, "#picker-keys[data-chip='done']")

    render_hook(picker, "clear-chip", %{})
    refute has_element?(picker, "[aria-pressed='true']")
    assert length(rows(picker)) == 5 + length(@pages)
  end

  test "the d chip with no Done session says so", %{conn: conn} do
    board()
    {_view, picker} = open_picker(conn, "/answers")
    picker |> element("#picker-chip-d") |> render_click()
    assert rows(picker) == []
    assert has_element?(picker, "#picker-empty", "No session is done.")
    assert has_element?(picker, "#picker-remove-chip", "Remove the Done filter")
  end

  for {how, act} <- [shift_enter: :peek, peek_button: :button] do
    test "#{how} opens a peek that marks a Done session seen after 2 s", %{conn: conn} do
      finished = done("finished-build")
      {view, picker} = open_picker(conn, "/sessions")
      type(picker, "finished")

      case unquote(act) do
        :peek -> render_hook(picker, "peek", %{})
        :button -> picker |> element("#picker-peek-#{finished.id}") |> render_click()
      end

      assert_patch(view, "/sessions?peek=#{finished.id}")
      peek = find_live_child(view, "peek-session-#{finished.id}")
      started = System.monotonic_time(:millisecond)
      render_hook(peek, "peek-visibility", %{visible: true, focused: true})
      await_seen(finished.id, started + 3_000)
      assert System.monotonic_time(:millisecond) - started >= 2_000
    end
  end

  defp await_seen(id, deadline) do
    if AgentSessions.get(id).seen_at == nil do
      assert System.monotonic_time(:millisecond) < deadline

      receive do
      after
        25 -> await_seen(id, deadline)
      end
    end
  end

  test "the picker opens from every page", %{conn: conn} do
    for path <- [
          "/",
          "/needs-you",
          "/sessions",
          "/answers",
          "/week",
          "/pull-requests",
          "/previews",
          "/settings"
        ] do
      {view, picker} = open_picker(conn, path)
      assert has_element?(view, "#picker-panel"), path
      assert has_element?(picker, "#picker-page-sessions"), path
    end
  end
end

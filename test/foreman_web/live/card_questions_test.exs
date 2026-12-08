defmodule ForemanWeb.CardQuestionsTest do
  use ForemanWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  alias Foreman.{CardMessages, Requests}
  import Mimic
  setup :set_mimic_global

  setup do
    Foreman.Beads.Projection.replace(
      "sample",
      Jason.encode!(%{id: "s-1", title: "Ticket", issue_type: "task", status: "open"})
    )

    {:ok, r} =
      Requests.ask({"sample", "s-1"}, "decision", %{
        "actor" => "pi",
        "session" => "build",
        "facts" => Foreman.DecisionFacts.valid(%{"question" => "Which?"})
      })

    %{request: r}
  end

  defp ask(view, r, text, prefix \\ "") do
    view
    |> form("##{prefix}decision-#{r.id}", decision: %{note: text})
    |> render_submit(%{"action" => "ask"})
  end

  test "Ask on a busy session shows a durable waiting line and Cancel", %{conn: conn, request: r} do
    register(r)

    Foreman.RequestSource.row(Requests.get(r.id))
    |> Ecto.Changeset.change(state: "working")
    |> Foreman.Repo.update!()

    {:ok, view, _} = live(conn, "/needs-you")
    ask(view, r, "Why this option?")

    assert has_element?(
             view,
             "#card-question-waiting-#{r.id}",
             "Waiting to send: build is working."
           )

    assert has_element?(view, "#card-question-cancel-#{r.id}", "Cancel")
    assert has_element?(view, "#card-ask-#{r.id}[disabled]")
    {:ok, reloaded, _} = live(conn, "/needs-you")
    assert has_element?(reloaded, "#card-question-waiting-#{r.id}")
  end

  test "Ask on an idle session with text in its prompt shows the draft line, then the working line",
       %{conn: conn, request: r} do
    register(r)
    source = Foreman.RequestSource.row(Requests.get(r.id))

    set_state =
      &(&1
        |> Ecto.Changeset.change(state: &2, state_at: DateTime.utc_now())
        |> Foreman.Repo.update!())

    source = set_state.(source, "idle")

    {:ok, view, _} = live(conn, "/needs-you")
    ask(view, r, "Why this option?")

    Foreman.QueuedNotes.run(
      ready: fn _, _ -> {:error, :prompt_busy} end,
      claim_lock: fn _, fun, _ -> fun.() end,
      type: fn _, _, _ -> flunk("typed over a draft") end
    )

    send(view.pid, :reconcile)

    assert has_element?(
             view,
             "#card-question-waiting-#{r.id}",
             "Waiting to send: build has text in its prompt."
           )

    refute has_element?(view, "#card-question-waiting-#{r.id}", "is working")
    assert has_element?(view, "#card-question-cancel-#{r.id}", "Cancel")

    # Ryan sends his draft and the session works: the line follows.
    set_state.(source, "working")
    send(view.pid, :reconcile)

    assert has_element?(
             view,
             "#card-question-waiting-#{r.id}",
             "Waiting to send: build is working."
           )
  end

  test "Cancel restores the question text and cancels the queued message", %{
    conn: conn,
    request: r
  } do
    register(r)
    {:ok, view, _} = live(conn, "/needs-you")
    ask(view, r, "Why this option?")
    view |> element("#card-question-cancel-#{r.id}") |> render_click()
    assert has_element?(view, "#card-text-#{r.id}", "Why this option?")
    refute has_element?(view, "#card-question-waiting-#{r.id}")
    assert Foreman.QueuedNotes.question_for_request(r.id).state == "cancelled"
  end

  test "Ask sends the text as a question and keeps the request pending", %{
    conn: conn,
    request: r
  } do
    register(r)

    {:ok, view, _} = live(conn, "/needs-you")

    assert has_element?(
             view,
             ~s(#card-ask-#{r.id}[title="Goes to build. The reply shows on this card."])
           )

    ask(view, r, "Why this option?")

    Foreman.RequestSource.row(Requests.get(r.id))
    |> Ecto.Changeset.change(state: "idle")
    |> Foreman.Repo.update!()

    Foreman.QueuedNotes.run(
      ready: fn _, _ -> :ok end,
      claim_lock: fn _, fun, _ -> fun.() end,
      type: fn source, text, _ ->
        assert source.target == "%42"
        assert text == "[card question #{r.id}] Why this option?"
        :entered
      end
    )

    send(view.pid, :reconcile)

    assert has_element?(view, "#request-#{r.id} [data-card-message]", "Why this option?")
    assert Requests.get(r.id).state == "pending"
    assert has_element?(view, "#card-text-#{r.id}")
    refute has_element?(view, "#card-text-#{r.id}", "Why this option?")
    refute has_element?(view, "#card-question-copy-#{r.id}")
  end

  test "a closed session explains the failure and keeps the copy field", %{
    conn: conn,
    request: r
  } do
    register(r)
    {:ok, view, _} = live(conn, "/needs-you")
    ask(view, r, "Why?")
    Foreman.RequestSource.row(Requests.get(r.id)) |> Foreman.AgentSessions.end_session()
    Foreman.QueuedNotes.run()
    send(view.pid, :reconcile)
    assert has_element?(view, "#card-question-result-#{r.id}", "The session that asked has ended")

    assert has_element?(
             view,
             ~s(#card-question-copy-#{r.id} input[value="[card question #{r.id}] Why?"])
           )

    assert has_element?(view, "#card-question-result-#{r.id}.bb-status-error")
    refute has_element?(view, "#card-question-retry-#{r.id}")
    refute render(view) =~ "tmux select-window"

    assert CardMessages.list(r.id) == []
  end

  test "asking again after the target ends shows one copy field for the new text", %{
    conn: conn,
    request: r
  } do
    register(r)
    {:ok, view, _} = live(conn, "/needs-you")
    ask(view, r, "First?")
    Foreman.RequestSource.row(Requests.get(r.id)) |> Foreman.AgentSessions.end_session()
    Foreman.QueuedNotes.run()
    send(view.pid, :reconcile)
    ask(view, r, "Second?")
    assert view |> element("#card-question-copy-#{r.id}") |> render() |> is_binary()

    assert has_element?(
             view,
             ~s(#card-question-copy-#{r.id} input[value="[card question #{r.id}] Second?"])
           )
  end

  test "a second Ask is refused with clear copy and keeps its text", %{conn: conn, request: r} do
    register(r)
    {:ok, view, _} = live(conn, "/needs-you")
    ask(view, r, "First?")
    render_submit(view, "resolve", %{"id" => r.id, "action" => "ask", "text" => "Second?"})

    assert has_element?(
             view,
             "#card-question-unavailable-#{r.id}",
             "A question is already waiting to send. Cancel it before asking another."
           )

    assert has_element?(view, "#card-text-#{r.id}", "Second?")
    assert Foreman.QueuedNotes.question_for_request(r.id).text == "[card question #{r.id}] First?"
    refute has_element?(view, "#card-question-retry-#{r.id}")
  end

  for {result, expected, style} <- [
        {:entered, "Sent. build did not start to work on it.", "bb-status-info"},
        {:not_entered,
         "Not sent: build's prompt had other text. The question is in its prompt box without Enter.",
         "bb-status-error"},
        {:failed_while_typing,
         "The question may not have been sent. The board stopped while typing it.",
         "bb-status-error"}
      ] do
    test "queue result #{result} is shown on the card", %{conn: conn, request: r} do
      register(r)
      {:ok, view, _} = live(conn, "/needs-you")
      ask(view, r, "Why?")
      target = Foreman.RequestSource.row(Requests.get(r.id))
      target |> Ecto.Changeset.change(state: "idle") |> Foreman.Repo.update!()
      now = DateTime.utc_now()

      opts = [
        now: now,
        ready: fn _, _ -> :ok end,
        claim_lock: fn _, fun, _ -> fun.() end,
        type: fn _, _, _ -> unquote(result) end
      ]

      Foreman.QueuedNotes.run(opts)
      Foreman.QueuedNotes.run(Keyword.put(opts, :now, DateTime.add(now, 11)))
      send(view.pid, :reconcile)

      assert has_element?(
               view,
               "#card-question-result-#{r.id}.#{unquote(style)}",
               unquote(expected)
             )

      assert has_element?(view, "#card-question-focus-#{r.id}", "Focus terminal")
      refute has_element?(view, "#card-question-retry-#{r.id}")
      {:ok, reloaded, _} = live(conn, "/needs-you")
      assert has_element?(reloaded, "#card-question-result-#{r.id}", unquote(expected))
    end
  end

  test "snoozing retains the waiting question and Undo restores its Cancel control", %{
    conn: conn,
    request: r
  } do
    register(r)
    {:ok, view, _} = live(conn, "/needs-you")
    ask(view, r, "Why?")
    view |> element("#snooze-hour-#{r.id}") |> render_click()
    assert has_element?(view, "#card-result-#{r.id}", "Snoozed until")
    assert Foreman.QueuedNotes.question_for_request(r.id).state == "waiting"
    refute has_element?(view, "#card-question-waiting-#{r.id}")
    view |> element("#snooze-undo-#{r.id}") |> render_click()
    assert has_element?(view, "#card-question-waiting-#{r.id}")
    assert has_element?(view, "#card-question-cancel-#{r.id}")
  end

  test "closed cards keep the cancelled-question line in their thread", %{conn: conn, request: r} do
    register(r)
    {:ok, view, _} = live(conn, "/needs-you")
    ask(view, r, "Why?")
    Requests.withdraw_from_card(r.id, "Finished")
    send(view.pid, :reconcile)

    assert has_element?(
             view,
             "#recent-requests [data-card-message]",
             "Not sent: the card was answered first."
           )
  end

  test "closed sessions supersede questioned cards and keep the thread in outcomes", %{
    conn: conn,
    request: r
  } do
    r =
      r
      |> Ecto.Changeset.change(
        kind: "session_waiting",
        facts: %{
          "target" => "external",
          "window" => "@8",
          "reason" => "question",
          "question" => "Which?"
        }
      )
      |> Foreman.Repo.update!()

    Foreman.Repo.insert!(%Foreman.CardMessage{request_id: r.id, author: "ryan", body: "Why?"})
    {:ok, view, _} = live(conn, "/needs-you")
    stub(Foreman.SessionTmux, :external_target, fn _ -> {:error, :window_gone} end)
    assert :ok = Foreman.SessionWaiting.reconcile_external()
    assert :ok = Foreman.SessionWaiting.reconcile_external()
    assert Requests.get(r.id).state == "superseded"
    assert Foreman.SessionWaiting.pending({r.repo_key, r.bead_id}, r.session) == []

    send(
      view.pid,
      {:notification, :foreman_events, %{"kind" => "requests_changed", "key" => r.id}}
    )

    refute has_element?(view, "#request-#{r.id}")
    assert has_element?(view, "#recent-requests [data-card-message]", "Why?")
  end

  test "recent outcomes batch messages and do not resolve finished session sources", %{
    conn: conn,
    request: r
  } do
    for n <- 1..3 do
      {:ok, request} =
        Requests.ask({r.repo_key, r.bead_id}, "decision", %{
          "actor" => "pi",
          "session" => "build-#{n}",
          "facts" => Foreman.DecisionFacts.valid(%{"question" => "Which #{n}?"})
        })

      {:ok, _} = CardMessages.reply(request.id, "pi", nil, "Reply #{n}")
      {:ok, _} = Requests.withdraw_from_card(request.id, "Finished")
    end

    {:ok, _} = Requests.withdraw_from_card(r.id, "Finished")
    {:ok, view, _} = live(conn, "/needs-you")
    handler = "card-query-#{r.id}"

    :telemetry.attach(
      handler,
      [:foreman, :repo, :query],
      fn _, _, meta, {owner, pid} ->
        if self() == pid, do: send(owner, {:card_query, meta.query})
      end,
      {self(), view.pid}
    )

    on_exit(fn -> :telemetry.detach(handler) end)
    send(view.pid, :reconcile)

    for n <- 1..3,
        do: assert(has_element?(view, "#recent-requests [data-card-message]", "Reply #{n}"))

    queries = drain_queries([])

    assert Enum.count(
             queries,
             &(String.contains?(&1, "FROM \"card_messages\"") and not String.contains?(&1, "max("))
           ) == 1

    refute Enum.any?(queries, &String.contains?(&1, "FROM \"sessions\""))
    refute Enum.any?(queries, &String.contains?(&1, "FROM \"planning_sessions\""))
  end

  defp drain_queries(queries) do
    receive do
      {:card_query, query} -> drain_queries([query | queries])
    after
      0 -> queries
    end
  end

  defp register(r) do
    Foreman.AgentSessionFixtures.asked_by(
      r,
      Foreman.AgentSessionFixtures.agent_session(name: "build", pane_id: "%42")
    )
  end

  test "Ask on an unknown source shows the copy field instead of sending", %{
    conn: conn,
    request: r
  } do
    {:ok, view, _} = live(conn, "/needs-you")
    ask(view, r, "Why?")

    assert has_element?(
             view,
             "#card-question-hint-#{r.id}",
             "The board cannot send this question, because it does not know which session asked."
           )

    refute has_element?(view, "#card-question-retry-#{r.id}")

    assert has_element?(
             view,
             ~s(#card-question-copy-#{r.id} input[value="[card question #{r.id}] Why?"][readonly])
           )

    assert CardMessages.list(r.id) == []
  end

  test "replies update the card and drawer without reload and survive withdrawal", %{
    conn: conn,
    request: r
  } do
    {:ok, view, _} = live(conn, "/needs-you")
    render_click(view, "open-request-drawer")
    {:ok, message} = CardMessages.reply(r.id, "pi", "build", "**Because**")

    send(
      view.pid,
      {:notification, :foreman_events, %{"kind" => "requests_changed", "key" => r.id}}
    )

    refute has_element?(view, "#request-drawer [data-card-message]")

    for entry <- [:page, :drawer] do
      if entry == :drawer, do: open_from_drawer(view, r.id)
      prefix = ""
      assert has_element?(view, "##{prefix}card-message-#{message.id} strong", "Because")

      assert view
             |> element("##{prefix}card-message-#{message.id} [data-card-message-author]")
             |> render()
             |> LazyHTML.from_fragment()
             |> LazyHTML.text()
             |> String.trim() == "build"
    end

    view
    |> form("#decision-#{r.id}", decision: %{note: "No longer needed"})
    |> render_submit(%{"action" => "withdraw"})

    assert has_element?(view, "#recent-requests [data-card-message] strong", "Because")
  end
end

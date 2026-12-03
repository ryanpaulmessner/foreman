defmodule ForemanWeb.CardSnoozeLiveTest do
  use ForemanWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  alias Foreman.{Requests, Snoozes}

  setup do
    Foreman.Beads.Projection.replace(
      "sample",
      Jason.encode!(%{id: "s-1", title: "Snooze ticket", issue_type: "task", status: "open"})
    )

    {:ok, request} =
      Requests.ask({"sample", "s-1"}, "decision", %{
        "actor" => "pi",
        "session" => "build",
        "facts" => Foreman.DecisionFacts.valid(%{"question" => "Ship now?"})
      })

    %{request: request}
  end

  test "snooze shows a result, folded group and empty state; Undo restores the card", %{
    conn: conn,
    request: request
  } do
    {:ok, view, _} = live(conn, "/needs-you")
    assert has_element?(view, "#snooze-menu-#{request.id}")
    view |> element("#snooze-hour-#{request.id}") |> render_click()
    refute has_element?(view, "#request-#{request.id}")
    assert has_element?(view, "#card-result-#{request.id}", "Snoozed until")
    assert has_element?(view, "#snoozed-cards:not([open])")
    assert has_element?(view, "#inbox-empty", "Nothing needs you now. 1 snoozed.")
    view |> element("#snooze-undo-#{request.id}") |> render_click()
    assert has_element?(view, "#request-#{request.id}")
    refute has_element?(view, "#snoozed-cards")
  end

  test "an old result timer cannot remove a second snooze result", %{conn: conn, request: request} do
    test_pid = self()

    Application.put_env(:foreman, :card_line_timer, fn pid, message, ms ->
      send(test_pid, {:timer, pid, message, ms})
    end)

    on_exit(fn -> Application.delete_env(:foreman, :card_line_timer) end)

    {:ok, view, _} = live(conn, "/needs-you")
    view |> element("#snooze-hour-#{request.id}") |> render_click()
    assert_receive {:timer, pid, old, 10_000}
    view |> element("#snooze-undo-#{request.id}") |> render_click()
    view |> element("#snooze-hour-#{request.id}") |> render_click()
    assert_receive {:timer, ^pid, current, 10_000}
    send(pid, old)
    assert has_element?(view, "#snooze-undo-#{request.id}")
    send(pid, current)
    refute has_element?(view, "#snooze-undo-#{request.id}")
  end

  test "the result expires after ten seconds and Wake still restores the card", %{
    conn: conn,
    request: request
  } do
    {:ok, view, _} = live(conn, "/needs-you")
    view |> element("#snooze-hour-#{request.id}") |> render_click()
    send(view.pid, {:line_expired, request.id})
    refute has_element?(view, "#snooze-undo-#{request.id}")
    render_click(view, "undo-snooze", %{"id" => request.id})
    assert Snoozes.open("card", request.id)
    view |> element("#wake-#{request.id}") |> render_click()
    assert has_element?(view, "#request-#{request.id}")
  end

  test "a failed snooze keeps the card and shows the error line", %{conn: conn, request: request} do
    {:ok, view, _} = live(conn, "/needs-you")
    render_click(view, "snooze-card", %{"id" => request.id, "preset" => "invalid"})
    assert has_element?(view, "#card-error-#{request.id}", "Not snoozed. Try again.")
    assert has_element?(view, "#request-#{request.id}")
  end

  test "another tab sees a snooze result rather than closure and both see early wake", %{
    conn: conn,
    request: request
  } do
    {:ok, first, _} = live(conn, "/needs-you")
    {:ok, second, _} = live(conn, "/needs-you")
    first |> element("#snooze-hour-#{request.id}") |> render_click()
    send(second.pid, :reconcile)
    assert has_element?(second, "#card-result-#{request.id}", "Snoozed until")
    refute has_element?(second, "#card-closed-#{request.id}")
    {:ok, _} = Foreman.CardMessages.reply(request.id, "pi", "build", "Ready now")

    for view <- [first, second] do
      send(view.pid, :reconcile)
      assert has_element?(view, "#request-#{request.id}")
      refute has_element?(view, "#snooze-undo-#{request.id}")
    end
  end

  test "an agent reply while the result line is visible brings back the card", %{
    conn: conn,
    request: request
  } do
    {:ok, view, _} = live(conn, "/needs-you")
    view |> element("#snooze-hour-#{request.id}") |> render_click()
    {:ok, _} = Foreman.CardMessages.reply(request.id, "pi", "build", "Ready now")
    send(view.pid, :reconcile)
    assert has_element?(view, "#request-#{request.id}")
    refute has_element?(view, "#snooze-undo-#{request.id}")
  end

  test "the ticket keeps the pending card with its snooze time", %{conn: conn, request: request} do
    now = DateTime.utc_now()
    {:ok, _} = Snoozes.put("card", request.id, DateTime.add(now, 3600), now: now)
    {:ok, view, _} = live(conn, "/?ticket=sample:s-1&tab=requests")
    assert has_element?(view, "#ticket-requests article", "pending")
    assert has_element?(view, "#ticket-requests [data-snooze-until]", "snoozed until")
  end

  test "timed wake restores the attention counts and drawer", %{conn: conn, request: request} do
    now = DateTime.utc_now()
    until = DateTime.add(now, 3600)
    {:ok, _} = Snoozes.put("card", request.id, until, now: now)
    {:ok, view, _} = live(conn, "/needs-you")
    assert has_element?(view, "#needs-you-badge", "0")
    Snoozes.reconcile(now: until)
    send(view.pid, :reconcile)
    assert has_element?(view, "#request-#{request.id}")
    assert has_element?(view, "#needs-you-count", "1")
    assert page_title(view) == "(1) foreman"
    render_click(view, "open-request-drawer")
    assert has_element?(view, "#drawer-row-#{request.id}")
  end

  test "wake notification snapshots have a durable per-wake identity", %{
    conn: conn,
    request: request
  } do
    now = DateTime.utc_now()
    {:ok, snooze} = Snoozes.put("card", request.id, DateTime.add(now, 3600), now: now)
    {:ok, _} = Snoozes.wake("card", request.id)
    {:ok, view, _} = live(conn, "/needs-you")
    assert_push_event(view, "notification_snapshot", %{requests: [notification]})
    assert notification.id == "#{request.id}:snooze:#{snooze.id}"
    assert notification.title == "Back from snooze: Ship now?"
    {:ok, reloaded, _} = live(conn, "/needs-you")
    assert_push_event(reloaded, "notification_snapshot", %{requests: [^notification]})
  end

  test "snoozed cards leave Needs you, drawer, title and notification snapshots", %{
    conn: conn,
    request: request
  } do
    now = DateTime.utc_now()
    {:ok, _} = Snoozes.put("card", request.id, DateTime.add(now, 3600), now: now)
    {:ok, view, _} = live(conn, "/needs-you")
    refute has_element?(view, "#request-#{request.id}")
    assert page_title(view) == "foreman"
    render_click(view, "open-request-drawer")
    refute has_element?(view, "#drawer-row-#{request.id}")
    assert_push_event(view, "notification_snapshot", %{requests: []})
    assert has_element?(view, "#needs-you-badge", "0")
    assert Enum.map(Requests.pending(), & &1.id) == [request.id]
  end
end

defmodule Foreman.PickerTest do
  use ExUnit.Case, async: true
  alias Foreman.Picker

  defp session(id, name, status, more) do
    %{
      key: "session:#{id}",
      type: :session,
      status: status,
      fields: [name: name] ++ more
    }
  end

  defp card(id, question),
    do: %{key: "card:#{id}", type: :card, status: nil, fields: [question: question]}

  defp page(name), do: %{key: "page:#{name}", type: :page, status: nil, fields: [name: name]}

  defp keys(rows), do: Enum.map(rows, & &1.key)

  defp items do
    Picker.arrange([
      page("Needs you"),
      card(1, "Which layout should we keep?"),
      session(1, "review-output", :idle, ticket: "fm-a.1", coordinator: "foreman"),
      session(2, "release-docs", :working, ticket: "fm-a.2", branch: "feat/docs"),
      session(3, "release-build", :waiting, coordinator: "foreman"),
      session(4, "foreman", :working, []),
      session(5, "finished-build", :done, coordinator: "foreman"),
      card(2, "Ship the release notes?"),
      page("Settings")
    ])
  end

  test "the list is Waiting, Done, Working, Idle sessions, then cards, then pages" do
    assert keys(items()) == [
             "session:3",
             "session:5",
             "session:4",
             "session:2",
             "session:1",
             "card:1",
             "card:2",
             "page:Needs you",
             "page:Settings"
           ]
  end

  test "an empty box keeps the list in order, with no marks" do
    rows = Picker.filter(items(), "", nil)
    assert keys(rows) == keys(items())
    assert Enum.all?(rows, &is_nil(&1.match))
  end

  test "three letters of a session name leave that session on top, letters marked" do
    for {query, top, positions} <- [
          {"doc", "session:2", [8, 9, 10]},
          {"out", "session:1", [7, 8, 9]},
          {"rbu", "session:3", [0, 8, 9]},
          {"rev", "session:1", [0, 1, 2]}
        ] do
      [first | _] = Picker.filter(items(), query, nil)
      assert first.key == top, "#{query} put #{first.key} on top"
      assert first.match == {:name, positions}
    end
  end

  test "letters that are not in order do not match" do
    assert Picker.filter(items(), "zzq", nil) == []
    assert Picker.match("tuo", "review-output") == nil
  end

  test "the ticket, branch, coordinator, card question and page name match" do
    assert [%{key: "session:1", match: {:ticket, [0, 1, 2, 3, 4, 5]}} | _] =
             Picker.filter(items(), "fm-a.1", nil)

    assert [%{key: "session:2", match: {:branch, [0, 1, 2, 3]}}] =
             Picker.filter(items(), "feat", nil)

    assert %{key: "session:1", match: {:coordinator, _}} =
             Enum.find(Picker.filter(items(), "foreman", nil), &(&1.key == "session:1"))

    assert [%{key: "card:1", match: {:question, [0, 1, 2, 3, 4]}} | _] =
             Picker.filter(items(), "which", nil)

    assert [%{key: "page:Settings", match: {:name, [0, 1, 2, 3]}} | _] =
             Picker.filter(items(), "sett", nil)
  end

  test "a session's own name ranks above the same letters in a coordinator" do
    assert [%{key: "session:4", match: {:name, _}} | _] = Picker.filter(items(), "foreman", nil)
  end

  test "equal matches keep the list order" do
    assert keys(Picker.filter(items(), "rel", nil)) |> Enum.take(2) == ["session:3", "session:2"]
  end

  test "case and spaces in the box do not matter" do
    assert [%{key: "session:2"} | _] = Picker.filter(items(), " Release D", nil)
  end

  test "a status filter keeps only sessions in that status" do
    assert keys(Picker.filter(items(), "", :waiting)) == ["session:3"]
    assert keys(Picker.filter(items(), "", :working)) == ["session:4", "session:2"]
    assert keys(Picker.filter(items(), "", :idle)) == ["session:1"]
    assert keys(Picker.filter(items(), "", :done)) == ["session:5"]
    assert keys(Picker.filter(items(), "fin", :done)) == ["session:5"]
    assert Picker.filter(items(), "doc", :done) == []
    assert keys(Picker.filter(items(), "doc", :working)) == ["session:2"]
    assert Picker.filter(items(), "doc", :idle) == []
  end

  test "status keys and labels" do
    assert Picker.status_for_key("w") == :waiting
    assert Picker.status_for_key("k") == :working
    assert Picker.status_for_key("i") == :idle
    assert Picker.status_for_key("d") == :done
    assert Picker.status_for_key("x") == nil
    assert Enum.map(Picker.statuses(), & &1.key) == ["w", "d", "k", "i"]
    assert Picker.status_label(:done) == "Done"
  end

  test "a session's state label sets its status group" do
    assert Picker.status("Waiting on you") == :waiting
    assert Picker.status("Working") == :working
    assert Picker.status("Idle") == :idle
    assert Picker.status("In review") == :idle
    assert Picker.status("Done") == :done
  end

  test "segments split a text into marked and plain runs" do
    assert Picker.segments("release-docs", [8, 9, 10]) == [
             {"release-", false},
             {"doc", true},
             {"s", false}
           ]

    assert Picker.segments("abc", []) == [{"abc", false}]
    assert Picker.segments("éa", [0]) == [{"é", true}, {"a", false}]
  end
end

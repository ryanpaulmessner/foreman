defmodule ForemanWeb.TimestampTest do
  # The board timezone is read from the board config, so this needs the database.
  use Foreman.DataCase, async: true
  import Phoenix.Component, only: [sigil_H: 2]
  import Phoenix.LiveViewTest

  defp stamp(at) do
    assigns = %{at: at}

    ~H"""
    <ForemanWeb.TicketDetail.timestamp at={@at} />
    """
    |> rendered_to_string()
    |> LazyHTML.from_fragment()
  end

  defp attr_of(document, selector, name),
    do: document |> LazyHTML.query(selector) |> LazyHTML.attribute(name)

  test "the hover title is the full human time in the board timezone; datetime stays ISO" do
    for at <- [~U[2026-12-07 15:04:00Z], ~N[2026-12-07 15:04:00], "2026-12-07T15:04:00Z"] do
      document = stamp(at)
      assert attr_of(document, "time", "title") == ["Monday, December 7, 2026 at 09:04 CST"]
      assert attr_of(document, "time", "datetime") == ["2026-12-07T15:04:00Z"]
    end
  end

  test "no time shows a dash and no time element" do
    document = stamp(nil)
    assert document |> LazyHTML.query("time") |> Enum.count() == 0
    assert document |> LazyHTML.query("span") |> LazyHTML.text() == "—"
  end
end

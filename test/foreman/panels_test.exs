defmodule Foreman.PanelsTest do
  use ExUnit.Case, async: true

  test "Keys closes only the top panel" do
    for {before, opened} <- [page_only: :keys_open, peek_open: :keys_over_peek] do
      assert Foreman.Panels.step(before, :keys, %{}) == {opened, []}

      for event <- [:escape, :keys, :close, :outside] do
        assert Foreman.Panels.step(opened, event, %{}) == {before, []}
      end

      assert Foreman.Panels.step(opened, :navigate, %{}) == {:page_only, []}
    end
  end

  test "opening a peek replaces the only open panel and closing returns to the page" do
    assert Foreman.Panels.__fsm__(:initial) == :page_only
    assert Foreman.Panels.step(:page_only, :peek, %{}) == {:peek_open, []}
    assert Foreman.Panels.step(:peek_open, :peek, %{}) == {:peek_open, []}

    for event <- [:escape, :close, :outside, :back, :navigate] do
      assert Foreman.Panels.step(:peek_open, event, %{}) == {:page_only, []}
      assert Foreman.Panels.step(:page_only, event, %{}) == {:page_only, []}
    end

    assert Foreman.Panels.browser_table()[:page_only][:peek] == :peek_open
  end

  # The spec's state table (decision 4) and the design pack's s3 and s5.
  test "the picker opens over the page or over the peek" do
    assert Foreman.Panels.step(:page_only, :picker, %{}) == {:picker_open, []}
    assert Foreman.Panels.step(:peek_open, :picker, %{}) == {:picker_over_peek, []}
  end

  test "Esc on the picker leaves what was open before it" do
    for {before, opened} <- [page_only: :picker_open, peek_open: :picker_over_peek],
        event <- [:escape, :close, :outside] do
      assert Foreman.Panels.step(opened, event, %{}) == {before, []}
    end
  end

  test "Enter on a row closes every panel; Shift+Enter on a session leaves only its peek" do
    for opened <- [:picker_open, :picker_over_peek] do
      assert Foreman.Panels.step(opened, :navigate, %{}) == {:page_only, []}
      assert Foreman.Panels.step(opened, :peek, %{}) == {:peek_open, []}
      assert Foreman.Panels.step(opened, :back, %{}) == {:page_only, []}
    end
  end

  test "while the picker is on top, the other panel keys do nothing" do
    for opened <- [:picker_open, :picker_over_peek], event <- [:picker, :keys] do
      assert Foreman.Panels.step(opened, event, %{}) == {opened, []}
    end

    for opened <- [:keys_open, :keys_over_peek] do
      assert Foreman.Panels.step(opened, :picker, %{}) == {opened, []}
    end

    table = Foreman.Panels.browser_table()
    assert table[:picker_over_peek][:escape] == :peek_open
    assert table[:picker_open][:keys] == :picker_open
  end
end

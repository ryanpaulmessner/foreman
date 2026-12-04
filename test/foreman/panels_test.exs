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
end

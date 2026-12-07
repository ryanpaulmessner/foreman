defmodule Foreman.SessionStatusRules do
  @moduledoc """
  Data-driven Claude Code prompt rules, embedded at compile time for the escript.
  Matching does no file I/O. The first matching rule returns the decision shape.

  Regions contain the last N non-empty lines, or non-empty lines after the last
  solid horizontal rule (`─`, at least three). Dashed diff fences (`╌`) are not
  dialog boundaries. A missing boundary gives an empty region. ANSI CSI codes
  are removed before matching; returned lines are the region that was read.
  """
  @external_resource Path.expand("../../priv/session_status_rules.json", __DIR__)
  @rules @external_resource
         |> File.read!()
         |> Jason.decode!()
         |> Enum.map(fn rule ->
           Map.merge(rule, %{
             "state" =>
               Map.fetch!(%{"waiting" => :waiting, "working" => :working}, rule["state"]),
             "kind" =>
               Map.fetch!(
                 %{"permission" => :permission, "question" => :question, nil => nil},
                 rule["kind"]
               ),
             "must_match" => Enum.map(rule["must_match"], &Regex.compile!(&1, "u")),
             "must_not_match" => Enum.map(rule["must_not_match"], &Regex.compile!(&1, "u"))
           })
         end)

  @doc "Whether the live bottom contains Claude's prompt box, including suggestion text."
  def prompt_box?(screen), do: not is_nil(prompt_box(lines(screen)))

  defp lines(screen) do
    screen
    |> String.replace(~r/\e\[[0-?]*[ -\/]*[@-~]/, "")
    |> String.split("\n")
  end

  defp prompt_box(lines) do
    bottom = Enum.reject(lines, &(String.trim(&1) == ""))
    oldest_base = max(length(bottom) - 12, 0)

    boundaries =
      bottom
      |> Enum.with_index()
      |> Enum.filter(fn {line, _} -> Regex.match?(~r/\A\s*─{3,}\s*\z/u, line) end)
      |> Enum.take(-2)

    case boundaries do
      [{_, top}, {_, base}] when base > top + 1 and base >= oldest_base ->
        if Regex.match?(~r/\A\s*❯/u, Enum.at(bottom, top + 1)) do
          %{above: Enum.take(bottom, top), footer: Enum.drop(bottom, base + 1)}
        end

      _ ->
        nil
    end
  end

  @spec match(String.t()) :: Foreman.SessionStatus.result() | nil
  def match(screen) do
    lines = lines(screen)

    Enum.find_value(@rules, fn rule ->
      region = region(lines, rule["region"])
      text = Enum.join(region, "\n")

      if Enum.all?(rule["must_match"], &Regex.match?(&1, text)) and
           not Enum.any?(rule["must_not_match"], &Regex.match?(&1, text)) do
        %{
          status: rule["state"],
          kind: rule["kind"],
          signal: :rule,
          rule_id: rule["id"],
          matched_lines: region
        }
      end
    end)
  end

  @doc "The current screen region read by a stored rule, even if it no longer matches."
  def read_region(screen, rule_id) do
    case Enum.find(@rules, &(&1["id"] == rule_id)) do
      nil -> []
      rule -> region(lines(screen), rule["region"])
    end
  end

  defp region(lines, %{"above_prompt" => count}) do
    case prompt_box(lines) do
      nil -> []
      box -> Enum.take(box.above, -count)
    end
  end

  defp region(lines, %{"prompt_footer" => true}) do
    case prompt_box(lines) do
      nil -> []
      box -> box.footer
    end
  end

  defp region(lines, %{"after_last_horizontal_rule" => true}) do
    case Enum.split_while(Enum.reverse(lines), &(not Regex.match?(~r/\A\s*─{3,}\s*\z/u, &1))) do
      {_region, []} -> []
      {region, _boundary} -> region |> Enum.reverse() |> Enum.reject(&(String.trim(&1) == ""))
    end
  end

  defp region(lines, %{"last_non_empty_lines" => count}) do
    lines |> Enum.reject(&(String.trim(&1) == "")) |> Enum.take(-count)
  end
end

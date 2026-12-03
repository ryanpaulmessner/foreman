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
             "state" => Map.fetch!(%{"waiting" => :waiting}, rule["state"]),
             "kind" =>
               Map.fetch!(%{"permission" => :permission, "question" => :question}, rule["kind"]),
             "must_match" => Enum.map(rule["must_match"], &Regex.compile!(&1, "u")),
             "must_not_match" => Enum.map(rule["must_not_match"], &Regex.compile!(&1, "u"))
           })
         end)

  @spec match(String.t()) :: Foreman.SessionStatus.result() | nil
  def match(screen) do
    lines = screen |> String.replace(~r/\e\[[0-?]*[ -\/]*[@-~]/, "") |> String.split("\n")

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

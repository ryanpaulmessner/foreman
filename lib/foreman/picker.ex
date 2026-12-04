defmodule Foreman.Picker do
  @moduledoc """
  The go-to picker's list, match and ranking (spec decision 3). Pure: the caller loads the
  rows.

  An item is `%{key, type, status, fields}`: `type` is `:session`, `:card` or `:page`,
  `status` is a session's status group (`:waiting`, `:working`, `:idle`) or nil, and
  `fields` is a keyword list of the texts the box matches, the first one being the row's
  name (a session's name, a card's question, a page's name).

  Match rule: the letters typed (case and spaces ignored) must appear in the text in the
  same order. A letter at the start of a word or right after the previous matched letter
  scores more; a gap costs a little. The best field of an item counts, and a name field
  scores a little more than the others. Ranking: best score first; equal scores keep the
  list order.
  """

  @statuses [
    %{key: "w", status: :waiting, label: "Waiting"},
    %{key: "k", status: :working, label: "Working"},
    %{key: "i", status: :idle, label: "Idle"}
  ]
  @group_order [:waiting, :working, :idle]
  @type_order [:session, :card, :page]
  @name_fields [:name, :question]
  @max_length 300

  @doc "The status filters, in chip order. The later `d` (Done) chip adds one entry."
  def statuses, do: @statuses

  def status_for_key(key), do: Enum.find_value(@statuses, &(&1.key == key && &1.status))

  def status_label(status), do: Enum.find_value(@statuses, &(&1.status == status && &1.label))

  @doc """
  A session's status group from its shared state label (`ForemanWeb.SessionState`). A Done
  session is in the Idle group until the Done group exists.
  """
  def status("Waiting on you"), do: :waiting
  def status(label) when label in ["Idle", "In review", "Done"], do: :idle
  def status(_), do: :working

  @doc "Sessions by status group and name, then cards and pages in their given order."
  def arrange(items) do
    items
    |> Enum.with_index()
    |> Enum.sort_by(fn {item, index} ->
      name = if item.type == :session, do: String.downcase(item.fields[:name] || ""), else: ""
      {rank(@type_order, item.type), rank(@group_order, item.status), name, index}
    end)
    |> Enum.map(&elem(&1, 0))
  end

  @doc """
  The rows to show for `query` and an optional status filter. Each row gains `match`:
  nil with an empty box, else `{field, positions}` with the matched letters' grapheme
  positions in that field.
  """
  def filter(items, query, status) do
    items = if status, do: Enum.filter(items, &(&1.status == status)), else: items
    query = normalize(query)

    if query == [] do
      Enum.map(items, &Map.put(&1, :match, nil))
    else
      items
      |> Enum.with_index()
      |> Enum.flat_map(fn {item, index} ->
        case best(item, query) do
          nil ->
            []

          {score, field, positions} ->
            [{-score, index, Map.put(item, :match, {field, positions})}]
        end
      end)
      |> Enum.sort()
      |> Enum.map(&elem(&1, 2))
    end
  end

  @doc "Matches `query` against one text: nil, or `%{score, positions}`."
  def match(query, text) when is_binary(query) and is_binary(text) do
    case score(normalize(query), text) do
      nil -> nil
      {score, positions} -> %{score: score, positions: positions}
    end
  end

  @doc "Splits `text` into `{part, marked?}` runs for the given grapheme positions."
  def segments(text, positions) do
    marked = MapSet.new(positions)

    text
    |> String.graphemes()
    |> Enum.with_index()
    |> Enum.chunk_by(fn {_, index} -> MapSet.member?(marked, index) end)
    |> Enum.map(fn [{_, index} | _] = run ->
      {Enum.map_join(run, &elem(&1, 0)), MapSet.member?(marked, index)}
    end)
  end

  defp best(item, query) do
    item.fields
    |> Enum.flat_map(fn {field, text} ->
      case is_binary(text) && score(query, text) do
        {score, positions} ->
          [{score + if(field in @name_fields, do: 3, else: 0), field, positions}]

        _ ->
          []
      end
    end)
    |> Enum.max_by(&elem(&1, 0), fn -> nil end)
  end

  defp normalize(query) do
    query |> String.downcase() |> String.replace(~r/\s+/u, "") |> String.graphemes()
  end

  # One pass per typed letter: the best way to end the match at each position of the text.
  defp score([], _), do: {0, []}

  defp score(query, text) do
    letters =
      text |> String.graphemes() |> Enum.take(@max_length) |> Enum.map(&String.downcase/1)

    starts = word_starts(letters)
    indexed = Enum.with_index(letters)

    [first | rest] = query

    initial =
      for {letter, j} <- indexed, letter == first, into: %{} do
        {j, {1 + start_bonus(starts, j) + if(j == 0, do: 4, else: 0), [j]}}
      end

    rest
    |> Enum.reduce(initial, fn letter, previous ->
      if previous == %{}, do: %{}, else: next_letter(previous, indexed, letter, starts)
    end)
    |> Map.values()
    |> Enum.max_by(&elem(&1, 0), fn -> nil end)
    |> case do
      nil -> nil
      {score, positions} -> {score, Enum.reverse(positions)}
    end
  end

  defp next_letter(previous, indexed, letter, starts) do
    {result, _best_before} =
      Enum.reduce(indexed, {%{}, nil}, fn {char, j}, {acc, best_before} ->
        acc =
          if char == letter do
            joined = previous[j - 1] && add(previous[j - 1], j, 1 + 6)
            jumped = best_before && add(best_before, j, 1 + start_bonus(starts, j) - 1)

            case Enum.max_by(Enum.reject([joined, jumped], &is_nil/1), &elem(&1, 0), fn -> nil end) do
              nil -> acc
              found -> Map.put(acc, j, found)
            end
          else
            acc
          end

        # Positions before j - 1 can reach j + 1 with a gap.
        before = previous[j - 1]

        best_before =
          if before && (is_nil(best_before) or elem(before, 0) > elem(best_before, 0)),
            do: before,
            else: best_before

        {acc, best_before}
      end)

    result
  end

  defp add({score, positions}, j, points), do: {score + points, [j | positions]}

  defp start_bonus(starts, j), do: if(MapSet.member?(starts, j), do: 8, else: 0)

  defp word_starts(letters) do
    letters
    |> Enum.with_index()
    |> Enum.reduce({MapSet.new(), nil}, fn {letter, j}, {set, prev} ->
      start? = is_nil(prev) or not word_char?(prev)
      {if(start? and word_char?(letter), do: MapSet.put(set, j), else: set), letter}
    end)
    |> elem(0)
  end

  defp word_char?(letter), do: String.match?(letter, ~r/^[\p{L}\p{N}]$/u)

  defp rank(list, value), do: Enum.find_index(list, &(&1 == value)) || length(list)
end

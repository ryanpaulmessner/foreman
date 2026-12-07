defmodule Foreman.PaneTyper do
  @moduledoc """
  One guarded attempt to type a line into a pane. Results are `:entered`,
  `:not_entered`, `:refused` (before any key), and `:failed_while_typing`.
  No result triggers a retry, and no command removes text.

  `run` accepts tmux arguments and returns `{:ok, output}` or `{:error, reason}`.
  The caller supplies the socket's runner and the same socket name for the lock.
  `:before_type` runs the caller's identity checks inside the lock and must return
  `:ok`. `:idle?` is a boolean or a zero-argument function, checked before typing
  and before Enter. It defaults to true for Continue and model-pin callers,
  which have their own eligibility rules. Message callers supply a fresh check.

  Claude uses styled captures and 20-grapheme chunks, 80 ms apart, to avoid
  collapsed pastes. Pi uses plain captures and one literal batch. `:chunk_delay`
  sets chunk pacing in milliseconds. After typing, read-back polls every 100 ms
  for up to 2000 ms, without sending keys. An equal read must still pass the idle
  check before Enter. `:readback_timeout`, `:readback_clock` (monotonic milliseconds)
  and `:readback_sleep` are injectable. There is no fixed final render sleep.

  The lock covers one attempt across processes on this board node, not across
  board instances. Owner death or a board restart releases it without replay.
  The existing queue saves its claim before calling this function and treats an
  unfinished claim as failed. This module stores no waiting messages.

  A screen check and the next key are not atomic with human typing.
  """
  @type result :: :entered | :not_entered | :refused | :failed_while_typing
  @spec type(String.t(), String.t(), String.t(), String.t(), function(), keyword()) :: result()
  alias Foreman.PromptBox

  def type(socket, pane, harness, text, run, opts \\ []) do
    if valid?(text) do
      with_lock(socket, pane, fn -> attempt(pane, harness, text, run, opts) end)
    else
      next(:checking, :blocked)
    end
  end

  @doc "Map an attempt to the existing callers' outcomes; tagged failures must not retry."
  def legacy_result(result, opts \\ [])
  def legacy_result(:entered, _opts), do: :ok
  def legacy_result(:refused, _opts), do: {:error, :prompt_busy}

  def legacy_result(result, opts) when result in [:not_entered, :failed_while_typing] do
    if opts[:tag_typing],
      do: {:error, {:typing, :tmux_unavailable}},
      else: {:error, :tmux_unavailable}
  end

  @doc "Serialize board callers for one socket and pane; the lock dies with its owner."
  def with_lock(socket, pane, fun) do
    :global.trans({{__MODULE__, socket, pane}, self()}, fun, [node()])
  end

  defp attempt(pane, harness, text, run, opts) do
    with :ok <- Keyword.get(opts, :before_type, fn -> :ok end).(),
         {:ok, ""} <- read(pane, harness, run),
         true <- idle?(opts) do
      :typing = next(:checking, :ready)
      type_checked(pane, harness, text, run, opts)
    else
      _ ->
        next(:checking, :blocked)
    end
  rescue
    _ -> next(:checking, :blocked)
  end

  defp type_checked(pane, harness, text, run, opts) do
    case type_chunks(pane, harness, text, run, opts) do
      {:ok, _} ->
        clock = Keyword.get(opts, :readback_clock, fn -> System.monotonic_time(:millisecond) end)
        sleep = Keyword.get(opts, :readback_sleep, &Process.sleep/1)
        deadline = clock.() + Keyword.get(opts, :readback_timeout, 2000)

        with true <- read_back(pane, harness, text, run, clock, sleep, deadline),
             true <- idle?(opts) do
          case run.(["send-keys", "-t", pane, "Enter"]) do
            {:ok, _} -> next(:typing, :submitted)
            _ -> next(:typing, :failed)
          end
        else
          _ -> next(:typing, :mismatch)
        end

      _ ->
        next(:typing, :failed)
    end
  rescue
    _ -> next(:typing, :failed)
  end

  defp read_back(pane, harness, text, run, clock, sleep, deadline) do
    equal? =
      case read(pane, harness, run) do
        {:ok, actual} -> PromptBox.equal?(actual, text)
        _ -> false
      end

    remaining = deadline - clock.()

    cond do
      equal? and remaining >= 0 ->
        true

      remaining <= 0 ->
        false

      true ->
        sleep.(min(100, remaining))

        if clock.() <= deadline,
          do: read_back(pane, harness, text, run, clock, sleep, deadline),
          else: false
    end
  end

  defp type_chunks(pane, harness, text, run, opts) do
    chunks =
      if harness == "claude",
        do: text |> String.graphemes() |> Enum.chunk_every(20) |> Enum.map(&Enum.join/1),
        else: [text]

    chunks
    |> Enum.with_index()
    |> Enum.reduce_while({:ok, ""}, fn {chunk, index}, _ ->
      if index > 0, do: Process.sleep(Keyword.get(opts, :chunk_delay, 80))

      case run.(["send-keys", "-t", pane, "-l", "--", chunk]) do
        {:ok, _} = ok -> {:cont, ok}
        error -> {:halt, error}
      end
    end)
  end

  defp valid?(text) do
    is_binary(text) and String.valid?(text) and byte_size(text) <= 2000 and
      String.trim(text) != "" and not Regex.match?(~r/[\x00-\x1f\x7f]/u, text)
  end

  defp idle?(opts) do
    case Keyword.get(opts, :idle?, true) do
      check when is_function(check, 0) -> check.() == true
      flag -> flag == true
    end
  end

  defp next(state, event) do
    {result, []} = Foreman.PaneTyping.step(state, event, %{})
    result
  end

  @doc "Read-only preflight. The typing attempt still checks again inside the lock."
  def empty?(pane, harness, run), do: read(pane, harness, run) == {:ok, ""}

  defp read(pane, harness, run) do
    flags = if harness == "claude", do: ["-e"], else: []

    with {:ok, screen} <- run.(["capture-pane", "-p", "-J"] ++ flags ++ ["-t", pane]),
         do: PromptBox.read(harness, screen)
  end
end

defmodule Foreman.QueuedNotes do
  @moduledoc "Durable pane messages, claimed before typing and never replayed after a key."
  import Ecto.Query
  alias Foreman.{AgentSession, QueuedNote, Repo}
  alias Foreman.QueuedNotes.Note

  @open ~w(waiting typing entered)
  @kinds ~w(answer relaunch card_question message note_to_all cli_send)

  @doc """
  Store a message. Target is a session, or `%{session: session, request_id: id}`
  (optionally `subject_id` and the original `question_text`). Sender is a session or
  nil for Ryan. Text includes its tag; question_text preserves line breaks for Cancel
  and the card thread.
  Hold is `:default`, `:infinity`, or seconds. Defaults: broadcast 600 s, CLI 60 s,
  otherwise unlimited. `:now` in opts supplies a clock for deterministic callers.
  """
  def enqueue(target, sender, kind, text, hold, opts \\ [])

  def enqueue(%AgentSession{} = target, sender, kind, text, hold, opts),
    do: enqueue(%{session: target}, sender, kind, text, hold, opts)

  def enqueue(%{session: %AgentSession{} = target} = attrs, sender, kind, text, hold, opts)
      when kind in @kinds do
    now = now(opts)

    with {:ok, text} <- Foreman.ChatPrompt.typed(text) do
      note =
        Repo.insert!(%Note{
          kind: kind,
          state: to_string(QueuedNote.__fsm__(:initial)),
          coordinator_id: target.id,
          sender_id: sender && sender.id,
          request_id: attrs[:request_id],
          subject_id: attrs[:subject_id],
          text: text,
          question_text: attrs[:question_text],
          hold_until: hold_until(kind, hold, now),
          inserted_at: now,
          updated_at: now
        })

      notify(note, notifier(opts))
      {:ok, note}
    end
  end

  defp hold_until("note_to_all", :default, now), do: DateTime.add(now, 600, :second)
  defp hold_until("cli_send", :default, now), do: DateTime.add(now, 60, :second)
  defp hold_until(_, hold, _) when hold in [:default, :infinity, nil], do: nil

  defp hold_until(_, seconds, now) when is_integer(seconds) and seconds >= 0,
    do: DateTime.add(now, seconds, :second)

  @doc "Compatibility entry point for answer and relaunch notes."
  def queue(%{kind: kind, coordinator: coordinator, text: text} = attrs)
      when kind in ["answer", "relaunch"] do
    case kind == "relaunch" && open_relaunch(attrs[:subject_id]) do
      %Note{} = note -> {:ok, note}
      _ -> enqueue(Map.put(attrs, :session, coordinator), nil, kind, text, :infinity)
    end
  end

  def get(id), do: Repo.get(Note, id)

  def question_text(%Note{question_text: text}) when is_binary(text), do: text

  def question_text(note),
    do: String.replace_prefix(note.text, "[card question #{note.request_id}] ", "")

  def waiting?(%{state: state}), do: state in ["waiting", "typing"]
  def waiting?(_), do: false

  @doc """
  Why a waiting message is held, for its waiting line: `:prompt_text` when the target is
  idle and a check in this idle spell found text in its prompt, else `:working` (also for
  a row no check has seen). Needs the target preloaded as `coordinator`.
  """
  def hold_reason(%Note{
        state: "waiting",
        prompt_text_at: %DateTime{} = seen,
        coordinator: %AgentSession{state_at: %DateTime{} = since} = target
      }) do
    if idle?(target) and DateTime.compare(seen, since) != :lt,
      do: :prompt_text,
      else: :working
  end

  def hold_reason(_), do: :working
  def open_relaunch(nil), do: nil

  def open_relaunch(subject_id) do
    Repo.one(
      from n in Note,
        where: n.kind == "relaunch" and n.subject_id == ^subject_id and n.state in @open,
        limit: 1
    )
  end

  @doc "The latest answer note for a card; card questions do not replace its result line."
  def for_request(request_id) do
    Repo.one(
      from n in Note,
        where: n.request_id == ^request_id and n.kind == "answer",
        order_by: [desc: n.id],
        limit: 1,
        preload: :coordinator
    )
  end

  def for_requests([]), do: %{}

  def for_requests(ids) do
    Repo.all(
      from n in Note,
        where: n.request_id in ^ids and n.kind == "answer",
        order_by: n.id,
        preload: :coordinator
    )
    |> Map.new(&{&1.request_id, &1})
  end

  @doc "Per card, its latest card question's version: a new hold reason re-renders the card."
  def question_versions(ids) do
    Repo.all(
      from n in Note,
        join: t in assoc(n, :coordinator),
        where: n.request_id in ^ids and n.kind == "card_question",
        order_by: n.id,
        preload: [coordinator: t]
    )
    |> Map.new(&{&1.request_id, {&1.id, &1.state, hold_reason(&1)}})
  end

  @doc "The latest card question, including its stored delivery result."
  def question_for_request(request_id) do
    Repo.one(
      from n in Note,
        where: n.request_id == ^request_id and n.kind == "card_question",
        order_by: [desc: n.id],
        limit: 1,
        preload: :coordinator
    )
  end

  def for_subject(subject_id) do
    Repo.all(
      from n in Note,
        where: n.subject_id == ^subject_id,
        order_by: [desc: n.id],
        preload: :coordinator
    )
  end

  @doc "Cancel a card's waiting questions in the transaction that closes it."
  def card_closed(request_id) do
    transaction(fn ->
      Repo.all(
        from n in Note,
          where:
            n.request_id == ^request_id and n.kind == "card_question" and n.state == "waiting",
          order_by: n.id,
          lock: "FOR UPDATE"
      )
      |> Enum.each(&move(&1, {:tick, %{card_closed: true}}, DateTime.utc_now(), []))
    end)
  end

  def withdraw(id) do
    transaction(fn ->
      case locked(id) do
        nil ->
          {:error, :not_found}

        note ->
          case move(note, :withdraw, DateTime.utc_now(), []) do
            ^note -> {:error, :invalid}
            updated -> {:ok, updated}
          end
      end
    end)
  end

  @doc "Recover unfinished attempts once at worker startup; never replay them."
  def recover(opts \\ []) do
    transaction(fn ->
      Repo.all(from n in Note, where: n.state in ["typing", "entered"], lock: "FOR UPDATE")
      |> Enum.each(&move(&1, :restart, now(opts), opts))
    end)
  end

  @doc """
  One check, at most one attempt per pane. :ready and :type replace external boundaries.
  `:ids` limits the check to those messages (a note to all checks its own notes at once).
  """
  def run(opts \\ []) do
    with :ok <- Foreman.Preview.allow_external_write() do
      opts = Keyword.merge(Application.get_env(:foreman, :session_controls_tmux, []), opts)

      notes =
        from(n in Note, where: n.state in @open, order_by: n.id, preload: :coordinator)
        |> only_ids(opts[:ids])
        |> Repo.all()

      {_, counts} =
        Enum.reduce(notes, {MapSet.new(), %{sent: 0, waiting: 0, failed: 0}}, fn note,
                                                                                 {tried, counts} ->
          key = pane_key(note.coordinator)
          result = check(note, opts, not MapSet.member?(tried, key))
          tried = if result == :attempted, do: MapSet.put(tried, key), else: tried

          counter =
            case get(note.id).state do
              state
              when state in ["entered", "sent_started", "sent_not_started"] and
                     result == :attempted ->
                :sent

              state when state in ["failed_while_typing", "not_entered"] ->
                :failed

              _ ->
                :waiting
            end

          {tried, Map.update!(counts, counter, &(&1 + 1))}
        end)

      counts
    end
  end

  defp only_ids(query, nil), do: query
  defp only_ids(query, ids), do: where(query, [n], n.id in ^ids)

  @doc """
  The queue's check without a claim: records a start, then moves the message on a tick
  that cannot type (hold time ended, session ended, start timeout, stale attempt).
  """
  def settle(id, opts \\ []) do
    note = get(id)
    if note.state == "entered", do: observe_target(note.coordinator_id, opts)

    transaction(fn ->
      current = locked(id)
      move(current, {:tick, tick(current, now(opts), false)}, now(opts), opts)
    end)
  end

  defp check(note, opts, may_type) do
    note = settle(note.id, opts)

    if note.state == "waiting" and may_type do
      target = Repo.get!(AgentSession, note.coordinator_id)
      source = Foreman.RequestSource.source(target)
      ready = Keyword.get(opts, :ready, &Foreman.SessionTmux.prompt_ready/2)

      cond do
        not idle?(target) ->
          :waiting

        ready.(source, opts) == :ok ->
          case claim(note.id, opts) do
            %Note{state: "typing"} = claimed ->
              attempt(claimed, Foreman.RequestSource.source(claimed.coordinator), opts)
              :attempted

            _ ->
              :waiting
          end

        true ->
          prompt_text(note, target, opts)
          :waiting
      end
    else
      :waiting
    end
  end

  # Saved once per idle spell of the target, so a draft that stays adds no write per tick.
  defp prompt_text(note, target, opts) do
    if hold_reason(%{note | coordinator: target}) != :prompt_text,
      do: transaction(fn -> move(locked(note.id), :prompt_text, now(opts), opts) end)

    :ok
  end

  defp claim(id, opts) do
    note = get(id)
    target = Repo.get!(AgentSession, note.coordinator_id)
    lock = Keyword.get(opts, :claim_lock, &Foreman.SessionTmux.with_source_lock/3)
    lock.(Foreman.RequestSource.source(target), fn -> claim_locked(id, target, opts) end, opts)
  end

  defp claim_locked(id, target, opts) do
    transaction(fn ->
      # Serialize claims for identities sharing a pane, without holding a transaction while typing.
      Repo.query!("SELECT pg_advisory_xact_lock(hashtextextended($1, 0))", [
        "message_queue:" <> inspect(pane_key(target))
      ])

      note = locked(id)

      occupied =
        Repo.exists?(
          from n in Note,
            join: s in AgentSession,
            on: s.id == n.coordinator_id,
            where:
              n.id != ^id and n.state in ["typing", "entered"] and
                s.tmux_server == ^target.tmux_server and
                fragment("COALESCE(?, ?::text)", s.pane_id, s.id) ==
                  ^(target.pane_id || target.id)
        )

      case move(
             note,
             {:tick,
              tick(note, now(opts), idle?(target) and same_target?(target) and not occupied)},
             now(opts),
             opts
           ) do
        %Note{state: "typing"} = claimed when note.state == "waiting" ->
          %{claimed | coordinator: target}

        _ ->
          nil
      end
    end)
  end

  defp attempt(note, source, opts) do
    type = Keyword.get(opts, :type, &Foreman.SessionTmux.type_source/3)
    result = type.(source, note.text, opts)

    transaction(fn ->
      current = locked(note.id)
      move(current, result, now(opts), opts)
    end)

    if result == :entered, do: observe_target(note.coordinator_id, opts)
  end

  @doc "Observe a target's stored working state; output alone is not a start."
  def observe_target(target_id, opts \\ []) do
    target = Repo.get!(AgentSession, target_id)

    if target.state == "working" do
      transaction(fn ->
        Repo.all(
          from n in Note,
            where: n.coordinator_id == ^target_id and n.state == "entered",
            lock: "FOR UPDATE"
        )
        |> Enum.each(fn note ->
          if DateTime.compare(target.state_at, note.claimed_at) != :lt do
            # The observer may run between Enter and saving its result.
            at =
              if DateTime.compare(target.state_at, note.entered_at) == :lt,
                do: note.entered_at,
                else: target.state_at

            move(note, {:started, %{now: at, entered_at: note.entered_at}}, now(opts), opts)
          end
        end)
      end)
    end

    :ok
  end

  defp tick(note, now, ready) do
    target = Repo.get!(AgentSession, note.coordinator_id)

    card_closed =
      note.kind == "card_question" and is_binary(note.request_id) and
        Repo.exists?(
          from r in Foreman.Requests.Request,
            where: r.id == ^note.request_id and r.state != "pending"
        )

    %{
      now: now,
      kind: note.kind,
      live: is_nil(target.ended_at),
      ready: ready and idle?(target),
      hold_until: note.hold_until,
      claimed_at: note.claimed_at,
      entered_at: note.entered_at,
      card_closed: card_closed
    }
  end

  defp move(note, event, now, opts) do
    case QueuedNote.step(QueuedNote.load(note.state), event, %{}) do
      {next, [{:save, reason} | _]} ->
        changes =
          case reason do
            :claim -> [claimed_at: now]
            :release -> [claimed_at: nil]
            :entered -> [entered_at: now]
            :prompt_text -> [prompt_text_at: now]
            _ -> [done_at: now, reason: to_string(reason)]
          end

        updated =
          note
          |> Ecto.Changeset.change([state: to_string(next), updated_at: now] ++ changes)
          |> Repo.update!()

        if updated.kind == "card_question" and is_binary(updated.request_id) and
             reason in [:entered, :card_closed] do
          Repo.insert!(%Foreman.CardMessage{
            request_id: updated.request_id,
            author: if(reason == :entered, do: "ryan", else: "foreman · Board"),
            body:
              if(reason == :entered,
                do: question_text(updated),
                else: "Not sent: the card was answered first."
              )
          })
        end

        if reason not in [:claim, :release], do: notify(updated, notifier(opts))
        updated

      _ ->
        note
    end
  end

  defp same_target?(target) do
    current = Repo.get!(AgentSession, target.id)

    Map.take(current, [:pane_id, :tmux_server, :harness]) ==
      Map.take(target, [:pane_id, :tmux_server, :harness])
  end

  defp idle?(%{ended_at: nil, state: state}), do: state in ["idle", "waiting.question"]
  defp idle?(_), do: false
  defp pane_key(target), do: {target.tmux_server, target.pane_id || target.id}
  defp now(opts), do: Keyword.get_lazy(opts, :now, &DateTime.utc_now/0)
  defp notifier(opts), do: Keyword.get(opts, :notify, &Foreman.Events.broadcast/2)
  defp locked(id), do: Repo.one(from n in Note, where: n.id == ^id, lock: "FOR UPDATE")

  defp notify(%Note{request_id: id}, notify) when is_binary(id),
    do: notify.(:requests_changed, id)

  defp notify(%Note{subject_id: id}, notify) when is_binary(id),
    do: notify.(:sessions_changed, id)

  defp notify(%Note{coordinator_id: id}, notify), do: notify.(:sessions_changed, id)

  defp transaction(fun) do
    {:ok, result} = Repo.transaction(fun)
    result
  end
end

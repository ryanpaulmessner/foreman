defmodule Foreman.CLIHelp do
  @moduledoc "Offline command reference. Parser-wide flag sets preserve the CLI's existing leniency."

  @board """
  name|string|Build or session name.
  parent|string|Parent session name.
  pi-session|string|Pi conversation UUID.
  all-coordinators|boolean|Queue a note to all coordinators; each waits up to 10 min. Prints targets with state sent, waiting or ended.
  pane|string|Tmux pane ID.
  reason|string|Withdrawal or session-wait reason.
  state|string|Reported session state: working, idle or waiting.
  kind|string|Waiting kind: question, permission or usage_limit.
  seq|integer|Non-negative session report counter; must increase within an agent run.
  started-at|string|Stable UTC ISO8601 agent start time; permits counter resets on restart.
  provider|string|Session provider.
  reset-at|string|Provider reset time.
  head|string|Pull request head branch.
  body-file|string|Read Markdown body from this file.
  pr|integer|Pull request number.
  worktree|string|Absolute worktree path.
  remote-branch|string|Push destination branch.
  question|string|Card question.
  step|keep|Chore step; repeat for more steps.
  item|keep|Batch item as id=label; repeatable.
  item-detail|keep|Batch detail as id=text; repeatable.
  key|string|Chore deduplication key.
  option|keep|Decision option; repeatable.
  option-detail|keep|Option detail as option=text; repeatable.
  recommendation|string|Recommended option.
  text|string|Card context or reply text.
  doc|keep|Linked Markdown document; repeatable.
  image|keep|Screenshot file or folder; repeatable.
  artifact|string|Screenshot artifact URL.
  url|string|Preview URL.
  walkthrough|string|Walkthrough JSON file.
  video|string|Walkthrough video file.
  look-at|string|What to check in the screenshots.
  scratchpad|string|Additional permitted image directory.
  timeout|integer|Wait timeout in seconds (default 300); for send, how long the message is held (default 60).
  wait|boolean|With send: after the message is typed, wait until the session is idle or waiting.
  any|boolean|Wait until any supplied request is final.
  json|boolean|Print JSON.
  actor|string|Actor (defaults to FOREMAN_ACTOR, then user).
  session|string|Session name (defaults to FOREMAN_SESSION).
  project|string|Configured project key.
  repo|string|Alias for project.
  window|string|Build window name or pane ID.
  coordinator|string|Dispatching coordinator name.
  harness|string|Agent harness: claude or pi.
  model|string|Agent model.
  workdir|string|Absolute working directory.
  branch|string|Local branch.
  base|string|Base commit or pull request base branch.
  base-ok|boolean|Allow an explained pull request base exception.
  expected-old-head|string|Expected remote head for a push update.
  force-with-lease|boolean|Request a guarded history replacement.
  no-try-it|string|Reason for a try-it exception.
  brief|string|Build brief path.
  report|string|Build report path.
  path|string|Report artifact path.
  sha|string|Commit SHA.
  title|string|Epic or pull request title.
  spec|string|Spec document path.
  design|string|Design document path.
  beads-epic-id|string|Published tracker epic ID.
  epic|string|Linked epic ID.
  epic-project|string|Linked epic project key.
  stage|string|Filter board stage.
  """
  @tickets """
  json|boolean|Print JSON.
  title|string|Ticket title.
  type|string|Ticket type.
  kind|string|Alias for ticket type.
  status|string|Ticket status.
  priority|integer|Ticket priority.
  parent|string|Parent ticket ID.
  blocked-by|string|Comma-separated blocker IDs.
  related|string|Comma-separated related IDs.
  supersedes|string|Comma-separated superseded IDs.
  discovered-from|string|Source ticket ID.
  labels|string|Comma-separated labels.
  body|string|Full ticket body.
  reason|string|Close reason.
  actor|string|Note author.
  """
  @answer """
  question|string|Question being answered.
  body-file|string|Nonempty UTF-8 Markdown file, at most 1 MiB.
  update|string|Answer UUID to version.
  repo|string|Repo key.
  ticket|string|Ticket ID.
  link|keep|Reference path or URL; repeatable.
  actor|string|Author identity.
  session|string|Author session.
  json|boolean|Print JSON.
  """
  @groups %{
    board: @board,
    tickets: @tickets,
    answer: @answer,
    session_explain: """
    file|string|Read a saved UTF-8 screen offline instead of a live session.
    title|string|Terminal title (required with --file).
    harness|string|Agent harness: claude or pi (required with --file).
    command|string|Foreground command; defaults to the harness name.
    json|boolean|Print the decision as JSON.
    """,
    doc: "next|boolean|Select the next free document round.\njson|boolean|Print JSON.",
    adopt: "json|boolean|Print JSON.",
    coordinator:
      "fresh|switch|Start a new conversation.\nadopt|string|Adopt a conversation UUID.",
    help: "check|switch|Check Markdown examples in the supplied files."
  }
  @commands [
    {"help", "[<command>] | --check <file>...", "Print usage or check Markdown examples.",
     [:help]},
    {"ask", "<kind> <ticket-id> [options]",
     "Create a card; kinds: decision, chore, batch, review_ui, push, open_pr, merge, session_waiting.",
     [:board]},
    {"ask decision", "<ticket-id> --question <text> [options]", "Ask for a decision.", [:board]},
    {"ask chore", "<ticket-id> --question <text> --step <text> [options]",
     "Ask for a human action.", [:board]},
    {"ask batch", "<ticket-id> --question <text> --item <id=label> [options]",
     "Ask one question about several items.", [:board]},
    {"ask review_ui", "<ticket-id> --question <text> [options]",
     "Ask for a screenshot or try-it review.", [:board]},
    {"ask push",
     "<ticket-id> --worktree <path> --branch <branch> --sha <sha> --remote-branch <branch> [options]",
     "Request approval to push a commit.", [:board]},
    {"ask open_pr",
     "<ticket-id> --head <branch> --sha <sha> --base <branch> --title <title> --body-file <file> [options]",
     "Request approval to open a pull request.", [:board]},
    {"ask merge", "<ticket-id> --pr <number> --sha <sha> [options]",
     "Request approval to merge a pull request.", [:board]},
    {"ask session_waiting", "<ticket-id> [options]",
     "Record a transient session-waiting card; does not spool.", [:board]},
    {"ask update", "<request-id> [options]", "Update your pending card.", [:board]},
    {"wait", "<request-id> [--timeout <seconds>] | --any <id>...",
     "Wait for a final card state; inspect the returned state and outcome.", [:board]},
    {"withdraw", "<request-id> --reason <text>", "Withdraw your pending card.", [:board]},
    {"send", "<session> <text> [--timeout <seconds>] [--wait] [--json]",
     "Send a one-line message to a live session through the board's message queue, and wait for the result. A coordinator may send to its builds and to other coordinators; a build may send to its own coordinator.",
     [:board]},
    {"card-reply", "<request-id> (--text <text> | --body-file <file>)",
     "Reply to a question on a card.", [:board]},
    {"answer", "--body-file <file> (--question <text> | --update <uuid>) [options]",
     "Save a reference answer or add a version.", [:answer]},
    {"dispatch", "<id> --name <build> [options]", "Record a build dispatch.", [:board]},
    {"progress", "<id> <text> [options]", "Record a build milestone.", [:board]},
    {"report", "<id> --path <file> [options]", "Record a build report.", [:board]},
    {"review", "<id> [options]", "Begin ticket review.", [:board]},
    {"changes", "<id> <text> [options]", "Request build changes.", [:board]},
    {"commit", "<id> --sha <sha> [options]", "Record an existing commit.", [:board]},
    {"abandon", "<id> [options]", "Stop a ticket build.", [:board]},
    {"revive", "<id> [options]", "Resume an abandoned build.", [:board]},
    {"epic", "<event> <id> [options]", "Record a draft epic event.", [:board]},
    {"epic create", "<slug> --title <title> [options]", "Create a draft epic.", [:board]},
    {"epic spec", "<id> [options]", "Begin epic specification.", [:board]},
    {"epic approve", "<id> [options]", "Record spec approval.", [:board]},
    {"epic ticket", "<id> --beads-epic-id <id> [options]", "Link the published tracker epic.",
     [:board]},
    {"epic abandon", "<id> [options]", "Abandon a draft epic.", [:board]},
    {"epic revive", "<id> [options]", "Revive a draft epic.", [:board]},
    {"attach", "<id> --epic <id> [options]", "Attach a ticket to a board epic.", [:board]},
    {"detach", "<id> --epic <id> [options]", "Detach a ticket from a board epic.", [:board]},
    {"session", "<register|report|capture|explain> [options]",
     "Register, report, capture or explain a session.", [:board]},
    {"session register", "--name <name> --workdir <path> --harness <claude|pi> [options]",
     "Register the current agent session.", [:board]},
    {"session report", "--state <working|idle|waiting> --seq <counter> [options]",
     "Report agent state; waiting requires --kind. Does not spool; keeps best-effort exit codes.",
     [:board]},
    {"session capture", "[--pane <%id>] [--name <name>]", "Save the session pane output.",
     [:board]},
    {"session explain",
     "<name> [--json] | --file <screen.txt> --title <title> --harness <claude|pi> [--command <command>] [--json]",
     "Explain a live session through the board, or a saved screen offline. Never queued.",
     [:session_explain]},
    {"session-hook", "<event> <ticket-id> [options]",
     "Read hook JSON on stdin and record session activity.", [:board]},
    {"coordinator", "[--fresh | --adopt <uuid>]",
     "Resume, replace or adopt a coordinator conversation.", [:coordinator]},
    {"adopt", "[<path>] [--json]",
     "Register a repo and create or migrate ticket files; does not commit.", [:adopt]},
    {"doc", "path <kind> <ticket-id> [--next] | path note <kind> <slug>",
     "Print a document path without creating it.", [:doc]},
    {"doc path", "<kind> <ticket-id> [--next] | note <kind> <slug>",
     "Resolve a document path in its repo's main checkout.", [:doc]},
    {"doc path note", "<kind> <slug> [--json]", "Resolve a dated note path.", [:doc]},
    {"new", "<title> [options]", "Create a ticket file.", [:tickets]},
    {"show", "<id> [--overlay] [options]", "Read a ticket file or its board overlay.",
     [:tickets, :board]},
    {"ls", "[--overlay] [options]", "List ticket files or board tickets.", [:tickets, :board]},
    {"ready", "[options]", "List open non-epic tickets whose blockers are closed.", [:tickets]},
    {"update", "<id> [options]", "Update ticket fields or body.", [:tickets]},
    {"close", "<id> --reason <text>", "Close a ticket file.", [:tickets]},
    {"reopen", "<id> [options]", "Reopen a ticket file.", [:tickets]},
    {"dep", "<add|rm> <blocked-id> <blocker-id>", "Change a ticket dependency.", [:tickets]},
    {"dep add", "<blocked-id> <blocker-id>", "Add a ticket dependency.", [:tickets]},
    {"dep rm", "<blocked-id> <blocker-id>", "Remove a ticket dependency.", [:tickets]},
    {"note", "<id> <text> | --all-coordinators <text> [options]",
     "Append a ticket note or notify coordinators.", [:tickets, :board]},
    {"tree", "[<id>] [options]", "Print a ticket hierarchy.", [:tickets]},
    {"renumber", "<old-id> <new-id>", "Rename a ticket and update local references.", [:tickets]},
    {"check", "[--json]", "Validate ticket files and document paths.", [:tickets]}
  ]

  def reference do
    commands =
      Enum.map_join(@commands, "\n\n", fn {name, usage, description, groups} ->
        "### #{name}\n\n#{description}\n\n```text\nforeman #{name} #{usage}\n```\n\nFlag sets: " <>
          Enum.map_join(groups, ", ", &to_string/1) <>
          ". Also accepts `--help`." <>
          if(name in ["show", "ls"], do: " `--overlay` selects board state.", else: "")
      end)

    groups =
      @groups
      |> Map.keys()
      |> Enum.sort()
      |> Enum.map_join("\n\n", fn group ->
        "### #{group} flags\n\n" <>
          Enum.map_join(flags(group), "\n", fn {name, type, description} ->
            "- `--#{name}` (#{type}): #{description}"
          end)
      end)

    "<!-- BEGIN GENERATED CLI HELP -->\n## Command reference\n\nGenerated by `MIX_ENV=test mix foreman.cli.docs`. Do not edit this section.\n" <>
      "`foreman help --check <file>...` checks inline code and fenced or indented code examples. Shell comments and prose are not invocations. The suite checks a named list of current CLI references, not specs, design packs, notes, tickets or builds. The command checks any files the caller supplies.\nShared parser flags are accepted even where they have no effect. Ticket and board flag sets are selected by routing, not combined; use `--overlay` for board reads.\n\n" <>
      commands <>
      "\n\n## Flag sets\n\nBoolean flags also accept `--no-<flag>`. Switch flags accept only the spelling shown.\n\n" <>
      groups <>
      "\n\n" <>
      String.trim(exit_codes("ask")) <>
      "\n\n" <>
      String.replace(String.trim(exit_codes("send")), "Exit codes:", "Exit codes of send:") <>
      "\n<!-- END GENERATED CLI HELP -->\n"
  end

  def commands, do: @commands

  def flags(group) do
    @groups
    |> Map.fetch!(group)
    |> String.split("\n", trim: true)
    |> Enum.map(fn line ->
      [name, type, description] = String.split(line, "|", parts: 3)
      {name, type, description}
    end)
  end

  def command_flags({name, _, _, groups}) do
    extra =
      if name in ["show", "ls"],
        do: [{"overlay", "switch", "Read board state instead of ticket files."}],
        else: []

    (Enum.flat_map(groups, &flags/1) ++
       extra ++ [{"help", "switch", "Print usage without running the command."}])
    |> Enum.uniq_by(&elem(&1, 0))
  end

  def run(["--check"]) do
    IO.puts("help --check requires at least one file")
    2
  end

  def run(["--check" | files]) do
    problems = Foreman.CLIExampleCheck.check(files)
    Enum.each(problems, &IO.puts/1)
    if files != [] and problems == [], do: 0, else: 2
  end

  def run(args) do
    name = Enum.join(args, " ")

    case Enum.find(@commands, &(elem(&1, 0) == name)) do
      nil when args == [] ->
        IO.puts(
          "Usage: foreman <command> [options]\n\n" <>
            Enum.map_join(@commands, "\n", fn {n, _, d, _} -> "  #{n}  #{d}" end)
        )

        0

      nil ->
        IO.puts(:stderr, "unknown command: #{name}")
        2

      command ->
        IO.puts(render(command))
        0
    end
  end

  def render({name, usage, description, _} = command) do
    flags =
      Enum.map_join(command_flags(command), "\n", fn {flag, type, text} ->
        value = if type in ["boolean", "switch"], do: "", else: " <value>"
        "  --#{flag}#{value}  #{text}"
      end)

    "#{description}\nUsage: foreman #{name} #{usage}\n\nFlags (shared parser; some apply only to other commands):\n#{flags}" <>
      exit_codes(name)
  end

  defp exit_codes("send") do
    "\n\nExit codes:\n  0 sent, started\n  2 usage\n  4 refused (not allowed, unknown or ended session, text or timeout out of range)\n  5 unknown: no answer or no end state in time; the message may have been typed\n  6 not_saved: the board did not get the message; nothing was typed\n  7 token_missing or token_rejected\n  8 too_large\n  10 unavailable: the board stopped answering during --wait\n  11 sent, not started\n  12 not entered: the text is in the prompt box without Enter\n  13 expired, nothing was typed\n  14 session ended, nothing was typed (with --wait: the session ended after the message)\n  15 failed while typing\n  16 cancelled, nothing was typed"
  end

  defp exit_codes(name) do
    if name in ~w(ask wait withdraw card-reply answer epic) or String.starts_with?(name, "epic ") or
         (String.starts_with?(name, "ask ") and name != "ask session_waiting") do
      "\n\nExit codes:\n  0 saved or queued; wait: any final state\n  2 usage\n  3 out_of_order\n  4 refused; wait: not found after 60 seconds\n  5 unknown\n  6 not_saved\n  7 token_missing or token_rejected\n  8 too_large\n  9 wait: unresolved at timeout\n  10 unavailable\nExcept ask session_waiting, which keeps its existing best-effort exit code."
    else
      ""
    end
  end
end

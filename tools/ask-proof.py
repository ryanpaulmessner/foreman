#!/usr/bin/env python3
"""Outside check of the CLI results (fm-y8g.6): send asks in a row and count the cards.

  ask-proof.py run --url URL --token-file FILE --database-url URL --ticket ID [options]
  ask-proof.py cleanup --results FILE

`run` sends --count `foreman ask decision` calls one after another, then counts the cards
in the board's database (read-only SELECT through `psql -X`), the duplicates and the
`not_saved` and `unavailable` results. Each question carries a run marker, so only this
run's cards are counted. By default it then withdraws every card it made; `--keep` skips
that, and `cleanup --results FILE` withdraws them later.

`--database-url` is required: it is the database the board reads, and the CLI spool
writes there too, so a queued ask lands on the same board. URL port 4747 (the live board)
needs `--allow-live`.

`--cases` adds one case for each old failure: a missing and a rejected token, a refusal
and its exit code, and (with --video and --image) a large review_ui ask.

Prints one summary line and the JSON result. Exits 0 when every count is right, 1 when
a count is wrong, 2 on a usage error.
"""
import argparse
from collections import Counter
from datetime import datetime
import json
import os
from pathlib import Path
import secrets
import subprocess
import sys
import tempfile
import time
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parent.parent
LIVE_PORT = 4747
ACTOR = "pi"
# Exit codes of `foreman ask` (docs/specs/cli-truth.md, decision 6).
SENT_KINDS = {"saved": 0, "queued": 0, "unknown": 5}
# The CLI's reply limit before fm-y8g: a reply later than this printed "event not saved".
OLD_REPLY_LIMIT_S = 2.0


def log(handle, message):
    line = f"{datetime.now().astimezone().strftime('%H:%M:%S')} {message}"
    print(line, file=sys.stderr, flush=True)
    handle.write(line + "\n")
    handle.flush()


def cli_env(run):
    """The CLI's environment: this run's board only, no inherited board or pane identity."""
    env = {key: value for key, value in os.environ.items()
           if not key.startswith(("FOREMAN_", "PG")) and key not in ("DATABASE_URL", "TMUX", "TMUX_PANE")}
    env.update(FOREMAN_URL=run["url"], FOREMAN_TOKEN_FILE=run["token_file"],
               FOREMAN_DATABASE_URL=run["database_url"], FOREMAN_ACTOR=ACTOR,
               FOREMAN_SESSION=run["session"])
    return env


def foreman(run, args, env=None, handle=None):
    command = [run["foreman"], *args]
    if run.get("project"):
        command += ["--project", run["project"]]
    started = time.monotonic()
    result = subprocess.run(command + ["--json"], env=env or cli_env(run), capture_output=True,
                            text=True, timeout=120)
    elapsed = round(time.monotonic() - started, 2)
    try:
        body = json.loads(result.stdout.strip().splitlines()[0]) if result.stdout.strip() else {}
    except (json.JSONDecodeError, IndexError):
        body = {}
    record = dict(args=args[:3], exit=result.returncode, elapsed=elapsed, kind=body.get("kind"),
                  request_id=body.get("request_id") or body.get("id"), error=body.get("error"),
                  message=body.get("message"), hint=body.get("hint"), stdout=result.stdout.strip(),
                  stderr=result.stderr.strip())
    if handle:
        log(handle, f"{' '.join(args[:2])}: exit {record['exit']}, kind {record['kind']}, "
                    f"id {record['request_id']}, {elapsed} s")
    return record


def decision_args(run, label, text=None):
    question = f"{run['marker']} {label}: keep this test card?"
    text = text if text is not None else (
        f"What: card {label} of the ask proof run {run['run_id']}\n"
        "Part of: fm-y8g, CLI truth\nWhy now: outside check of the CLI results; "
        "the script withdraws it")
    return ["ask", "decision", run["ticket"], "--question", question, "--text", text,
            "--option", "Withdraw", "--option-detail", "Withdraw=the script withdraws it"]


def cards(run):
    """This run's cards, read from the board's database with one SELECT."""
    marker = run["marker"].replace("'", "''")
    sql = ("SELECT coalesce(json_agg(json_build_object('id', id, 'state', state, "
           "'question', facts->>'question')), '[]') FROM approval_requests "
           f"WHERE facts->>'question' LIKE '{marker} %'")
    result = subprocess.run(["psql", "-X", "-At", "-v", "ON_ERROR_STOP=1", run["database_url"],
                             "-c", sql], capture_output=True, text=True, timeout=60)
    if result.returncode != 0:
        raise RuntimeError("psql failed: " + result.stderr.strip())
    return json.loads(result.stdout)


def tally(asks, rows, count):
    """Counts for the asks in a row: what a person checks, and whether every count is right."""
    kinds = Counter(ask["kind"] or "none" for ask in asks)
    ids = {ask["request_id"] for ask in asks if ask["request_id"]}
    questions = Counter(row["question"] for row in rows)
    matched = {row["id"] for row in rows} & ids
    counts = dict(
        asks=len(asks), cards=len(rows), duplicates=sum(n - 1 for n in questions.values()),
        not_saved=kinds.get("not_saved", 0), unavailable=kinds.get("unavailable", 0),
        without_id=sum(1 for ask in asks if not ask["request_id"]),
        missing=len(asks) - len(matched),
        after_old_limit=sum(1 for ask in asks if ask.get("elapsed", 0) > OLD_REPLY_LIMIT_S),
        unexpected_exit=sum(1 for ask in asks if SENT_KINDS.get(ask["kind"]) != ask["exit"]),
        kinds=dict(sorted(kinds.items())),
        exits=dict(sorted(Counter(str(ask["exit"]) for ask in asks).items())))
    counts["ok"] = (counts["asks"] == count and counts["cards"] == count
                    and counts["duplicates"] == 0 and counts["not_saved"] == 0
                    and counts["unavailable"] == 0 and counts["without_id"] == 0
                    and counts["missing"] == 0 and counts["unexpected_exit"] == 0)
    return counts


def settle(run, ids, wait_s, handle):
    """Cards of queued or unknown asks can land later, from the spool; wait for them."""
    deadline = time.monotonic() + wait_s
    while True:
        rows = cards(run)
        if ids <= {row["id"] for row in rows} or time.monotonic() >= deadline:
            return rows
        log(handle, f"waiting for {len(ids - {row['id'] for row in rows})} card(s) from the spool")
        time.sleep(5)


def expected_cards(item):
    """A result tells the truth when a card exists exactly when the result says it was sent or queued."""
    sent = item["kind"] in SENT_KINDS or "queued for replay" in (item["message"] or "")
    return 1 if sent else 0


def case_result(name, record, expect_kind, expect_exit, check=None):
    ok = record["kind"] == expect_kind and record["exit"] == expect_exit and (check is None or check)
    return dict(case=name, expect_kind=expect_kind, expect_exit=expect_exit, kind=record["kind"],
                exit=record["exit"], elapsed=record["elapsed"], request_id=record["request_id"],
                message=record["message"], hint=record["hint"], error=record["error"], ok=bool(ok))


def run_cases(run, args, handle):
    results = []
    env = cli_env(run)
    env.pop("FOREMAN_TOKEN_FILE")
    record = foreman(run, decision_args(run, "case token-missing"), env=env, handle=handle)
    results.append(case_result("token_missing", record, "token_missing", 7,
                        "FOREMAN_TOKEN_FILE" in (record["message"] or "")))

    with tempfile.NamedTemporaryFile("w", suffix=".token", delete=False) as wrong:
        wrong.write("ask-proof-wrong-token-" + secrets.token_hex(8) + "\n")
    try:
        env = cli_env(run)
        env["FOREMAN_TOKEN_FILE"] = wrong.name
        record = foreman(run, decision_args(run, "case token-rejected"), env=env, handle=handle)
        results.append(case_result("token_rejected", record, "token_rejected", 7))
    finally:
        os.unlink(wrong.name)

    record = foreman(run, decision_args(run, "case refused", text="no labels"), handle=handle)
    results.append(case_result("refused_card_unclear", record, "refused", 4,
                        record["error"] == "card_unclear" and bool(record["request_id"])))

    head = subprocess.run(["git", "rev-parse", "HEAD"], cwd=ROOT, capture_output=True,
                          text=True).stdout.strip()
    record = foreman(run, ["ask", "push", run["ticket"], "--worktree", str(ROOT), "--branch",
                           "ask-proof", "--sha", head, "--remote-branch", "ask-proof"],
                     handle=handle)
    results.append(case_result("refused_push", record, "refused", 4, record["error"] == "not_committed"))

    if args.video:
        size = Path(args.video).stat().st_size
        review = ["ask", "review_ui", run["ticket"], "--question",
                  f"{run['marker']} case video: does the test video play?", "--text",
                  f"What: a {size} byte video\nPart of: fm-y8g, CLI truth\nWhy now: ask proof",
                  "--video", str(Path(args.video).resolve()), "--look-at", "the video"]
        if args.image:
            review += ["--image", str(Path(args.image).resolve())]
        record = foreman(run, review, handle=handle)
        expect = "unknown" if record["kind"] == "unknown" else "saved"
        results.append(case_result("review_ui_video", record, expect, SENT_KINDS[expect]))
        results[-1]["video_bytes"] = size
    return results


def withdraw(run, handle):
    rows = [row for row in cards(run) if row["state"] == "pending"]
    done = []
    for row in rows:
        record = foreman(run, ["withdraw", row["id"], "--reason", "ask proof cleanup"],
                         handle=handle)
        done.append(dict(id=row["id"], kind=record["kind"], exit=record["exit"]))
    after = cards(run)
    attempted = {item["id"] for item in done}
    return dict(withdrawn=sum(1 for row in after if row["id"] in attempted and row["state"] == "withdrawn"),
                attempted=len(done), results=dict(Counter(str(item["kind"]) for item in done)),
                still_pending=[row["id"] for row in after if row["state"] == "pending"])


def parse(argv):
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    sub = parser.add_subparsers(dest="command", required=True)
    go = sub.add_parser("run")
    go.add_argument("--url", required=True, help="board URL, for example http://127.0.0.1:4848")
    go.add_argument("--token-file", required=True, help="file with the board's CLI token")
    go.add_argument("--database-url", required=True,
                    help="the board's database: counted read-only, and the CLI spool target")
    go.add_argument("--ticket", required=True, help="an open ticket the cards are asked on")
    go.add_argument("--project", help="configured project key, when the ticket prefix is ambiguous")
    go.add_argument("--count", type=int, default=20)
    go.add_argument("--foreman", default=str(ROOT / "foreman"), help="CLI to test (default: ./foreman)")
    go.add_argument("--out", default=".", help="folder for the log and the JSON result")
    go.add_argument("--settle", type=int, default=90, help="seconds to wait for spooled cards")
    go.add_argument("--cases", action="store_true", help="also run one case per old failure")
    go.add_argument("--video", help="webm under the ticket repo, for the review_ui case")
    go.add_argument("--image", help="screenshot for the review_ui case")
    go.add_argument("--keep", action="store_true", help="do not withdraw the cards at the end")
    go.add_argument("--allow-live", action="store_true", help="permit the live board's port 4747")
    clean = sub.add_parser("cleanup")
    clean.add_argument("--results", required=True, help="JSON result of an earlier run")
    args = parser.parse_args(argv)
    if args.command == "run" and args.count < 1:
        parser.error("--count must be at least 1")
    if args.command == "run" and urlsplit(args.url).port == LIVE_PORT and not args.allow_live:
        parser.error("port 4747 is the live board; add --allow-live to run there")
    return args


def main(argv=None):
    args = parse(sys.argv[1:] if argv is None else argv)
    if args.command == "cleanup":
        result = json.loads(Path(args.results).read_text())
        with open(Path(args.results).with_suffix(".cleanup.log"), "a") as handle:
            outcome = withdraw(result["run"], handle)
        print(f"cleanup {result['run']['run_id']}: withdrew {outcome['withdrawn']} of "
              f"{outcome['attempted']}; still pending {len(outcome['still_pending'])}")
        print(json.dumps(outcome))
        return 0 if not outcome["still_pending"] else 1

    run_id = datetime.now().strftime("%Y%m%d-%H%M%S") + "-" + secrets.token_hex(3)
    run = dict(run_id=run_id, marker=f"ask-proof {run_id}", session=f"ask-proof-{run_id}",
               url=args.url.rstrip("/"), token_file=str(Path(args.token_file).resolve()),
               database_url=args.database_url, ticket=args.ticket, project=args.project,
               foreman=str(Path(args.foreman).resolve()), count=args.count)
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    result_path = out / f"ask-proof-{run_id}.json"
    with open(out / f"ask-proof-{run_id}.log", "w") as handle:
        log(handle, f"run {run_id}: {args.count} asks on {args.ticket} at {run['url']}")
        load = os.getloadavg()[0]
        asks = []
        for index in range(1, args.count + 1):
            record = foreman(run, decision_args(run, f"ask {index} of {args.count}"), handle=handle)
            record["index"] = index
            asks.append(record)
        cases = run_cases(run, args, handle) if args.cases else []
        late = {ask["request_id"] for ask in asks if ask["kind"] in ("queued", "unknown")}
        late |= {item["request_id"] for item in cases
                 if item["request_id"] and expected_cards(item) and item["kind"] != "saved"}
        rows = settle(run, late, args.settle, handle)
        ask_rows = [row for row in rows if row["question"].startswith(run["marker"] + " ask ")]
        counts = tally(asks, ask_rows, args.count)
        waits = {}
        for ask in asks:
            if ask["request_id"]:
                record = foreman(run, ["wait", ask["request_id"], "--timeout", "1"])
                waits[ask["request_id"]] = (json.loads(record["stdout"] or "{}").get("state")
                                            if record["stdout"].startswith("{") else None)
        counts["wait_found"] = sum(1 for state in waits.values() if state == "pending")
        for item in cases:
            item["card"] = sum(1 for row in rows if item["request_id"] and row["id"] == item["request_id"])
            item["expect_card"] = expected_cards(item)
            item["ok"] = item["ok"] and item["card"] == item["expect_card"]
        cleanup = None if args.keep else withdraw(run, handle)
        result = dict(run=run, load_average_at_start=round(load, 2), counts=counts,
                      elapsed=dict(min=min(a["elapsed"] for a in asks), max=max(a["elapsed"] for a in asks)),
                      cases=cases, cases_ok=all(item["ok"] for item in cases), asks=asks,
                      cleanup=cleanup)
        result_path.write_text(json.dumps(result, indent=2))
        ok = counts["ok"] and result["cases_ok"]
        summary = (f"{'PASS' if ok else 'FAIL'} ask-proof {run_id}: {counts['asks']} asks, "
                   f"{counts['cards']} cards, {counts['duplicates']} duplicates, "
                   f"{counts['not_saved']} not_saved, {counts['unavailable']} unavailable; "
                   f"{counts['after_old_limit']} replies after the old 2 s limit; "
                   f"kinds {counts['kinds']}; replies {result['elapsed']['min']}-"
                   f"{result['elapsed']['max']} s; load average {result['load_average_at_start']} at start; cases {sum(c['ok'] for c in cases)}/{len(cases)} ok; "
                   + ("cards kept" if cleanup is None else
                      f"withdrew {cleanup['withdrawn']}, still pending {len(cleanup['still_pending'])}")
                   + (f"; to withdraw the rest: {sys.argv[0]} cleanup --results {result_path}"
                      if cleanup is None or cleanup["still_pending"] else ""))
        log(handle, summary)
    print(summary)
    print(json.dumps(dict(result_file=str(result_path), ok=ok, counts=counts, cases=cases,
                          cleanup=cleanup)))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())

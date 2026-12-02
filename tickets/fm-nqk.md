---
id: fm-nqk
title: "ask under load: CLI reports 'unavailable' while the board saves the card -> agent re-asks; ask must wait for the board's result"
type: chore
status: open
priority: 2
parent: null
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: ["lesson"]
created: 2026-11-24
closed: null
close_reason: null
---

check: better API, lib/foreman/cli_transport.ex (ask path)
blocks: 2026-11-24 ai-chat session, load average 40-65: foreman ask decision printed 'foreman and spool unavailable; event not saved' (receive_timeout 2_000 ms), but the board saved every card. The agent re-asked: Ryan got 5 copies of one question and 5 of a try-it card. A push ask refused with try_it_missing also came back only as 'unavailable', so the refusal was hidden.
passes: a normal ask on an idle machine returns {id, state: pending} as today.
Proposal: for ask (not telemetry events), use a longer receive_timeout or an idempotency key the client can query, so a timed-out ask reports 'sent, result unknown: check with foreman wait <request_id>' instead of 'not saved', and a refusal reaches the caller. Agent side meanwhile: after an 'unavailable' ask, check the request id (or approval_requests read-only) before asking again; never loop re-asks.
build state: filed

# fm-w7e.6: one hour of the board's status against the real panes (part 1 of 2)

Done by the coordinator on 2026-12-07, 17:36 to 18:28, on the live board after its update to main 818ad5a. Ryan allowed read-only captures for one hour (card 52b030cc). The script ran `tmux capture-pane` (last 30 lines, no keys) and SELECTs; it saved the status shape and the names of the marks it matched, never pane text. Script: `evidence/status-hour.py`; data: `evidence/comparisons.json`, `evidence/plan.json`.

## Method

- 5 live sessions: `main` (Claude, started by the board), `xstate-eval`, `app-watch`, `kpi-views` (Claude, no reports), `cms-builder` (Pi build, no reports).
- 12 random times in the hour. At each time: the board's state, signal and rule, and the pane's shape; the same again 10 s later. A comparison agrees when the board equals the pane at the look, or 10 s later (the board needs two reads for idle).
- Pane shape, Claude: waiting = a permission dialog; working = "esc to interrupt" or the spinner line with a timer; idle = a prompt box and none of these. Pi: working = the "Working" spinner line; else idle.

## Result: 60 comparisons, 59 agree, 1 differs

| Session | Pane | Board | Signal | Count |
| --- | --- | --- | --- | --- |
| main | idle | idle | screen | 12 |
| kpi-views | idle | idle | screen | 12 |
| xstate-eval | working | working | rule | 8 |
| xstate-eval | idle | idle | screen | 4 |
| app-watch | idle | idle | screen | 11 |
| app-watch | working | idle | screen | **1** |
| cms-builder | working | working | activity | 7 |
| cms-builder | pane gone | ended | activity | 5 |

The script printed "6 differ": it scored "pane gone" against "ended" as a difference. That is an agreement (the build ended and its pane closed), so the true count is 1.

## The one difference

`app-watch`, look 2 (17:44:21 and 17:44:31): the last 30 lines held "esc to interrupt" and a prompt box at both looks; the board said idle (signal screen) at both. The board's row moved to idle at 17:44:17 and did not move again in the hour.

Cause: not known. Two candidates, which this data cannot tell apart because no text was saved:
1. My check is looser than the board's rule: it matches the phrase anywhere in the last 30 lines, the board only in the footer under the prompt box. The phrase can be in the conversation text.
2. The board read idle while a turn (or a background task) still ran.

Follow-up ticket: fm-w7e.9.

## Limits of this run

- No waiting state was seen: no session had a permission dialog at a look.
- Only one Pi build, and it ended after look 7.
- No session sends reports, so signal `report` was not seen.

## Not done yet (acceptance line 2)

The four timings (idle within 10 s of a turn end, working within 5 s of a start, waiting within 5 s of a permission dialog on a no-hooks session, a Pi confirm prompt within 5 s). These need sessions that can be driven, so they will be measured on scratch sessions. fm-3c3.5 stays open until then.

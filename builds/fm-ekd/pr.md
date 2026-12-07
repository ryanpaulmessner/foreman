## Summary

Two fixes to the try-it push gate.

- **A merge of the base no longer asks for a second try-it.** The gate now compares only the branch's own page change (the page files that differ between the pushed commit and its merge-base with the base). An answered try-it at commit T covers a push when the branch's page files did not change after T, the set did not grow, and the base did not change one of those files. Before, a merge of main into the branch made every page file that changed on main count, and Ryan got a second card for pages he had passed.
- **Still refused:** a new page change of the branch after the tried commit, and a base change to a page file the branch also changes (also when the merge keeps the branch's side).
- **A base commit that is not in the local clone is fetched.** One read-only `git fetch origin <sha>` with a 10 s limit; no ref and no file changes. If the commit is still missing, the refusal says: "Run git fetch, then ask again."
- Anything git cannot decide is a refusal, as before. A criss-cross history is checked against every merge-base, the strict way.

## Evidence

- **Before:** 8 of the 13 new tests fail on the old gate. **After:** all pass, against real git repos (a remote, a clone, branches, merges, a criss-cross history, a commit that is not local, a remote that never answers).
- 62 gate, push and CLI result tests pass in my own run. Full suite: the same 27 failures as main.

## Merge Danger

**Door:** two-way

**Blast Radius:** board

This gate decides if a push needs Ryan's try-it, so a wrong pass would publish a page he did not see. Every failed git read refuses. The fetch runs inside a board request: it has a 10 s limit and a second guard in the gate, and it needs `timeout` and ssh access for the board process; without them the gate refuses with the fetch text.

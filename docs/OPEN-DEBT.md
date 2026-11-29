# Open decisions on declared debt

State on 2026-11-28 (updated 2026-11-29, rows checked one by one), after a triage of every declared-debt note in the pull requests merged so far (291 notes, from `pr-debt` blocks and the debt lists the reviews left). Each note was checked against `main`.

| Outcome | Notes |
|---|---|
| Already closed on `main` | 223 |
| Implemented in PRs #122 to #127 | 22 |
| Found done already or unreachable | 3 (PR 22 N2, PR 96 N3, PR 98 N6) |
| Accepted by design, nothing to do | 18 |
| Checked by hand on 2026-11-29 and closed | 6 (below) |
| Closed on 2026-11-29 by a decision or a change | 12 (below) |
| Waiting for the person | 4 (below) |

Three more notes the triage put under "decision" were decided and closed in those pull requests: the packed baseline runs (PR 118 N1, in #125), the argument-position substitution that the fixer-eval classifier keeps flagging (PR 89 N4, in #123) and the threat model of `push-guard.sh` (PR 81 N1, in #127).

## Checked by hand on 2026-11-29

Six notes the triage had put under "decision" were checked directly and closed:

- PR 19 N14: `gh run rerun <id> && gh run watch <id> --exit-status` on a real failed gate run waited 18 seconds for the new attempt and exited 0 on its result (attempt 2, success), so `watch` does not read the old attempt.
- PR 21 N6: `tests/fake-gh/run.sh` ran in a `debian:stable-slim` container (glibc 2.41): 363 passed, 0 failed, so the `LC_ALL=C.UTF-8` marker rows hold on glibc.
- PR 44 N3: both downloads of `update.sh` now carry `--max-filesize` (PR #130).
- PR 44, the AGENTS.md edit: lines 67 to 77 of AGENTS.md describe the update path, so the edit was applied.
- PR 44 N19: a real defect, not a decision. Inside a clone of this repository older than the latest release, `check-version.sh` asked a question that `update.sh` refused ("update it with git"). Fixed in PR #133: the notice stays silent there, with the test `update.sh` uses.
- PR 27 N13: GitHub's REST documentation for the collaborator permission endpoint says `permission` holds the legacy roles (`maintain` is mapped to `write`, `triage` to `read`) and `role_name` the role itself. `fetch-feedback.py` reads both fields, so `maintain` is write access and `triage` is not, in either reading, and `tests/feedback` models exactly that mapping.

## Decided and closed on 2026-11-29

The person confirmed the recommendations; each row says what was done.

- PR 44 N23: implemented. The three copies of `harness-loop.md` now say the dispatch brief also sets `PR_SKILLS_NO_UPDATE_CHECK=1`, so a sub-agent that ignores the clause still cannot print a notice or ask.
- PR 97 N13: implemented. The second `pkill -KILL -s` in `repro-sandbox.sh` is gone; a survivor is reported and the result is skipped, never killed by a pid that may have been reused. `tests/repro-sandbox` 66 passed, 0 failed (W5 included).
- PR 119 N1 (A5): the browser check was done on PR 119 and PR 132: alert, task list, table and Mermaid render in a comment. One defect (a blank table header bar) was found and fixed in PR #136.
- Decided not to build: PR 13 N2 (mention lint), PR 19 N13 (a subcommand for step 4 of the loop), PR 21 N18 (install manifest), PR 44 N10 (cache keyed by source), PR 78 N5 (noisy-probe handling), PR 90 N2 (coarse overlap metric).
- Decided to leave as it is: PR 97 N3 (the macOS job passed 59 of 66 on the hosted runner; PR 134, closed) and PR 97 N10 (a `TMPDIR` refusal under `/usr`, `/Library` or `/opt/homebrew` cannot be tested).
- PR 29 N5: wait until actionlint knows `queue:`; AGENTS.md line 132 asks for a clean actionlint run and 1.7.12 rejects the key.

## What is waiting

Each row names the pull request, the note and what has to be decided. The decision is the person's: a policy, a repository setting, a trade-off between two reasonable behaviours, a new feature, or a check that needs a human or a real GitHub run.

| PR | Note | Decision or check needed |
|---|---|---|
| #44 | N13 | Checked 2026-11-29: the humanizer skill AGENTS.md asks for is not installed in the user skills or in the repository, so the pass cannot run here. Install it, or drop the rule. |
| #70 | N2 | Checked 2026-11-29: `gh api repos/jonyfs/pr-reviewer-fixer/branches/main` says protected=false with no required checks. Whether main gets protection is the owner's repository setting. |
| #77 | N2 | Checked 2026-11-29: same state as PR 70 N2 (protected=false, no required checks), so review-gate is not a required check today. Whether it should become one is the owner's repository setting. |
| #98 | All 20 cases validated_by none | tests/golden/cases/*.json all validated_by none; only a person runs golden.py mark-validated |

## How to use this list

Settings (branch protection, the required `review-gate` check) need someone with admin rights on the repository. Checks on real GitHub (the `gh run watch` behaviour, the rendering of the verdict comment, the fetch of feedback with each role) need one run by a person. Validating the golden cases is `golden.py mark-validated` by a person; an agent never runs it.

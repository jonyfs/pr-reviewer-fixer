# Open decisions on declared debt

State on 2026-11-28 (updated 2026-11-29, rows checked one by one), after a triage of every declared-debt note in the pull requests merged so far (291 notes, from `pr-debt` blocks and the debt lists the reviews left). Each note was checked against `main`.

| Outcome | Notes |
|---|---|
| Already closed on `main` | 223 |
| Implemented in PRs #122 to #127 | 22 |
| Found done already or unreachable | 3 (PR 22 N2, PR 96 N3, PR 98 N6) |
| Accepted by design, nothing to do | 18 |
| Checked by hand on 2026-11-29 and closed | 6 (below) |
| Waiting for a decision | 16 (below) |

Three more notes the triage put under "decision" were decided and closed in those pull requests: the packed baseline runs (PR 118 N1, in #125), the argument-position substitution that the fixer-eval classifier keeps flagging (PR 89 N4, in #123) and the threat model of `push-guard.sh` (PR 81 N1, in #127).

## Checked by hand on 2026-11-29

Six notes the triage had put under "decision" were checked directly and closed:

- PR 19 N14: `gh run rerun <id> && gh run watch <id> --exit-status` on a real failed gate run waited 18 seconds for the new attempt and exited 0 on its result (attempt 2, success), so `watch` does not read the old attempt.
- PR 21 N6: `tests/fake-gh/run.sh` ran in a `debian:stable-slim` container (glibc 2.41): 363 passed, 0 failed, so the `LC_ALL=C.UTF-8` marker rows hold on glibc.
- PR 44 N3: both downloads of `update.sh` now carry `--max-filesize` (PR #130).
- PR 44, the AGENTS.md edit: lines 67 to 77 of AGENTS.md describe the update path, so the edit was applied.
- PR 44 N19: a real defect, not a decision. Inside a clone of this repository older than the latest release, `check-version.sh` asked a question that `update.sh` refused ("update it with git"). Fixed in PR #133: the notice stays silent there, with the test `update.sh` uses.
- PR 27 N13: GitHub's REST documentation for the collaborator permission endpoint says `permission` holds the legacy roles (`maintain` is mapped to `write`, `triage` to `read`) and `role_name` the role itself. `fetch-feedback.py` reads both fields, so `maintain` is write access and `triage` is not, in either reading, and `tests/feedback` models exactly that mapping.

## What is waiting

Each row names the pull request, the note and what has to be decided. The decision is the person's: a policy, a repository setting, a trade-off between two reasonable behaviours, a new feature, or a check that needs a human or a real GitHub run.

| PR | Note | Decision or check needed |
|---|---|---|
| #13 | N2 | Checked 2026-11-29: review-cycle.sh has no mention lint at all, so this is a new check. It could only know real logins from the pull request (its author and the marker authors); a pattern for any @word flags decorators, emails and code. Decide whether that narrower check is worth building. |
| #19 | N13 | Checked 2026-11-29: harness-loop.md line 272 still says step 4 (re-run the failed gate and watch it) is prose the loop agent follows, and review-cycle.sh has no subcommand for it. A subcommand is a new feature with its own tests; decide whether it is worth building. |
| #21 | N18 | Checked 2026-11-29: install.sh keeps no manifest (no mention of one), so an edited install is detected only by the limits the docs describe. A manifest is a new feature; decide whether it is worth it. |
| #29 | N5 | Checked 2026-11-29: `queue: max` exists (GitHub's concurrency docs: up to 100 pending runs; the default keeps one and cancels older pending ones). actionlint 1.7.12 rejects the key ('unexpected key queue') and AGENTS.md line 132 asks for a clean actionlint run, so it cannot be added until actionlint knows it. |
| #44 | N10 | check-version.sh keeps one cache line, `stamp tag link`, for any release source. Keying it by source changes the format that tests/version writes by hand in several rows, for a case that needs a custom source and the same cache folder. Decide whether that is worth the churn. |
| #44 | N13 | Checked 2026-11-29: the humanizer skill AGENTS.md asks for is not installed in the user skills or in the repository, so the pass cannot run here. Install it, or drop the rule. |
| #44 | N23 | Checked 2026-11-29: PR_SKILLS_NO_UPDATE_CHECK is named only in SKILL.md line 129 (prose); harness-loop.md does not pass it to sub-agents. Decide whether the loop agent should pass PR_SKILLS_NO_UPDATE_CHECK=1 in every brief instead of relying on the sentence. |
| #70 | N2 | Checked 2026-11-29: `gh api repos/jonyfs/pr-reviewer-fixer/branches/main` says protected=false with no required checks. Whether main gets protection is the owner's repository setting. |
| #77 | N2 | Checked 2026-11-29: same state as PR 70 N2 (protected=false, no required checks), so review-gate is not a required check today. Whether it should become one is the owner's repository setting. |
| #78 | N5 | Checked 2026-11-29: behaviour-diff.sh has no logic for noisy probes (the only 'twice' in it is a duplicate-id check). Running the base twice and saying how a noisy probe is reported is a new feature and a reporting policy. |
| #90 | N2 | Checked 2026-11-29: review-metrics.sh measures agreement as the Jaccard overlap of exact fingerprints only. A coarse file-and-dimension overlap is a second metric; decide whether the measure should have one. |
| #97 | N3 | Tried 2026-11-29 (PR 134, closed): the repository is public, so the hosted macOS runner costs nothing. With coreutils installed for gtimeout the suite passed 59 of 66 there; 7 rows fail on the hosted runner (the python3 the repro's PATH finds first, and the setsid and orphan-process rows). Making those rows portable is test work on the sandbox's process handling; decide whether the job is worth it. |
| #97 | N10 | repro-sandbox.sh makes its scratch folder under ${TMPDIR:-/tmp} and relies on it not sitting under a path the sandbox profile allows. A refusal for TMPDIR under /usr, /Library or /opt/homebrew is easy to write but cannot be tested without a writable folder there; decide whether to ship it untested or accept. |
| #97 | N13 | The two `pkill -KILL -s` calls clean up a session by its leader's pid, which can be reused after the leader exits. ours() and box_ok() exist only in the macOS helper, so guarding the shell calls means a different design on both platforms; decide between dropping the second call (then a survivor is only reported) and a guarded rewrite tested on macOS and Linux. |
| #98 | All 20 cases validated_by none | tests/golden/cases/*.json all validated_by none; only a person runs golden.py mark-validated |
| #119 | N1 | Condition A5 needs a person to open the verdict comment on GitHub and check alert, task list, Mermaid render in a browser |

## How to use this list

Settings (branch protection, the required `review-gate` check) need someone with admin rights on the repository. Checks on real GitHub (the `gh run watch` behaviour, the rendering of the verdict comment, the fetch of feedback with each role) need one run by a person. Validating the golden cases is `golden.py mark-validated` by a person; an agent never runs it.

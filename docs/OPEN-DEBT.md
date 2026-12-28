# Open decisions on declared debt

State on 2026-11-28 (updated 2026-11-29, rows checked one by one), after a triage of every declared-debt note in the pull requests merged so far (291 notes, from `pr-debt` blocks and the debt lists the reviews left). Each note was checked against `main`.

| Outcome | Notes |
|---|---|
| Already closed on `main` | 223 |
| Implemented in PRs #122 to #127 | 22 |
| Found done already or unreachable | 3 (PR 22 N2, PR 96 N3, PR 98 N6) |
| Accepted by design, nothing to do | 18 |
| Checked by hand on 2026-11-29 and closed | 6 (below) |
| Closed on 2026-11-29 by a decision or a change | 15 (below) |
| Waiting for the person | 0 |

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
- PR 44 N13: the rule is dropped. AGENTS.md no longer asks for the `humanizer` pass, since the skill is not installed.
- PR 70 N2 and PR 77 N2: `main` is protected on GitHub with `review-gate` as the required status check, no required human review, force pushes and deletions refused; administrators are held to it too (`enforce_admins` true).
- PR 29 N5: wait until actionlint knows `queue:`; AGENTS.md line 132 asks for a clean actionlint run and 1.7.12 rejects the key.

## What is waiting

Nothing. The 20 golden cases were validated by a person on 2026-11-29 (`golden.py mark-validated`).

## Notes from pull requests 149 to 158 (2026-12-01)

Checked against `main` after release 0.28.1.

- Closed in 0.28.1 or 0.28.2: PR 152 N5, N6 and N7; PR 156 N1 and N2 (the guard regex and the CODEOWNERS sentence, closed in PR 156); PR 157 N1 and N2 (the 0.28.1 bullets restyled and the pinned phrase listed here, the v0.28.1 release body corrected too); PR 154 N1 and N3 (closed in PR 155); PR 155 N1 and N2 (the changelog line; the GitHub release body of v0.28.0 was corrected too); PR 149 N2 (`REVIEW_GATE_MODE` in `docs/index.html` and `docs/llms.txt`); PR 151 N2 (the watch without `pr-fixer`); PR 151 N4 (step 7 no longer starts after a delivery, 0.28.0).
- Accepted by design, nothing to do: PR 149 N1 (the observe-mode notice says "no trusted PASSED marker"; exit 1 also covers a BLOCKED marker, and changing the text means editing the workflow, both templates and their test fixtures for no change in behaviour), PR 149 N3, PR 150 N3 and N4, PR 151 N1, N3 and N5, PR 152 N1 and N4, PR 153 N4 and N5, PR 155 N3 and N4, PR 154 N2, PR 156 N3 to N5, PR 157 N3 to N5, PR 158 N5. PR 158 N1 to N4 (pass 1) and N6 and N7 (pass 2) were closed in the pull request itself.

## Notes from pull requests 165 to 168 (2026-12-14)

Checked against `main` after release 0.31.1.

- Already closed on `main`: PR 165 N16, N17, N18 and N19.
- Closed in this change: PR 165 N8 and N11 to N15; PR 166 N3, N5, N7 and N10 to N13 (PR 166 N1, N2, N4 and N6 are not in its declared-debt block); PR 167 N3, N4 and N7; PR 168 N3.
- Accepted by design, nothing to do: PR 165 N5 (a dry run only reads the version and removes its scratch folder), N7 (the stub stays until a person deletes it) and N9 (the real 0.30.0 `update.sh` was run by hand); PR 166 N8 (skill text is guarded by wording) and N9 (the loop reads the labels again before a `fix` dispatch); PR 167 N1 (the row runs in every shard) and N6 (no timing threshold is loosened); PR 168 N1 (no effect) and N2 (no macOS CI job, see PR 97 N3).

## Notes from pull requests 169 to 171 (2026-12-14)

- Closed: PR 169 N1, N2 and N4 (in PR 170); PR 170 N1 for the one rule that is a command (`tests/run-all.sh`
  now runs the base-copy command of `conflicts.md`); PR 171 N2 (the `Unreleased` entry of `CHANGELOG.md`)
  and N6 for `lens-testing-04` and `lens-testing-09`.
- Accepted by design, nothing to do: the rest of PR 170 N1 (prose rules can only be run by a model, so
  their guards match wording).
- Decided on 2026-12-16: the golden entries named in PR 171 N6 (pr-73, pr-78, pr-79, pr-82, pr-92) grade
  untested script branches WARNING, and they stay as validated. The person added the project rule to
  AGENTS.md ("new script logic needs a test that fails without it"), so these grades now rest on it.

## Decisions from 2026-12-16

- PR 176 (review-depth catalog): X382 moved from defer to reject. Its triggers read PR text, which R#57 forbids.
- PR 177 N4 (closed on 2026-12-18, see the update below). Routing on the `linters` tag shipped before the held-out precision
  measurement of the review-depth study. The person chose to run that measurement later.

## Update on 2026-12-17

- The held-out sample of the study (S2) is drawn and its seeds are fixed in
  [evals/2026-12-17-held-out-sample.md](evals/2026-12-17-held-out-sample.md). No arm has run on it.
- PR 177 N4 stays open: the lens cases cannot measure it. They have no base, so `tool-step.py linters`
  prints nothing and no rule class is delegated in either arm. It needs seeded cases whose base runs
  shellcheck or ruff in CI.
- PR 177 N4 measured on such cases: [evals/2026-12-17-linter-routing.md](evals/2026-12-17-linter-routing.md).
  The routing changed nothing the reviewers did: they still reported every default-config linter defect, and
  several said the tool step printed nothing, with the `ci yes` line in their input. The pre-registered keep rule is not met
  (one twin more with a WARNING in run 2).
- Decided on 2026-12-18, PR 177 N4 closed: the person chose to drop the routing. In 0.38.0 the `linters`
  lines are coverage data only, and a defect a CI linter would also flag is reported; a style rule a linter
  enforces is still not a finding.

## Notes from pull request 187 (2026-12-19)

- Closed in 0.38.2: PR 187 N1 (a ruff syntax error is reason `syntax`, worded as such), N2 (shellcheck SC1xxx
  errors fail closed), N4 (`tool-error` names its reason) and N5 (tools run with colour off).

## Note from pull request 186 (2026-12-19)

- Closed in 0.39.0: PR 186 N3 (the fixer could add a lint suppression instead of fixing the code; `push-guard.sh`
  check 7 now refuses it, and a linter configuration change, with reason `suppression`).

## Notes from pull request 188 (2026-12-22)

- Closed in 0.39.1: PR 188 N1 and N2 (a sentinel line proves the tool checked the whole file, so no list of
  shellcheck codes decides that) and N3 (the tools run with an allowlisted environment). N4 is dropped: the tool step's
  own results on this repository that it lists are safe as written.

## Notes from pull request 189 (2026-12-21)

- Accepted by design on 2026-12-23: PR 189 N1. `push-guard.sh` check 7 pairs an added line with the removed line at the same place
  in the change block, so a kept directive is refused when the fix also inserts or deletes a line above it in that
  block, or resolves a conflict on that line by combining both sides. It fails closed, to a person; pairing with any
  removed line would let a directive move to other code.
- Accepted by design on 2026-12-23: PR 189 N5. A commit that only repairs the JSON syntax of `package.json` is refused as
  `lint-config`, since the file before it cannot be parsed and compared. It fails closed.
- Accepted by design on 2026-12-23: PR 189 N7, the one of the three that lets a suppression through. A directive still reads as quoted when an apostrophe stands on both sides of it and
  the first one sits in a JavaScript regex, a `--` comment or the inner line of a block comment. The reviewer's
  `tool-step.py suppressions` still lists the line. Closing it needs a parser for each language.
- Closed in 0.40.2: PR 189 N13 (rows for the six linter names and the nested inline table; and a row that holds `shellcheck`
  out of the directive words) and N14 (`rustfmt.toml`, `.rustfmt.toml` and `.scalafmt.conf`). The list of names stays exact:
  a linter file it does not name passes, and a name is added when one is found.

## Notes from pull requests 190, 200 and 203 to 207 (2026-12-24)

- Closed in 0.40.2: PR 190 N11, N12 and N13; PR 203 N6 to N11; PR 204 N1 and N2. PR 200 N11 to N17 were closed in 0.40.1.
- Closed in 0.40.3: PR 205 N14 to N19. One case of N14, the base-merge banner, was left and is closed in 0.40.4 (PR 206 N5).
- Closed in 0.40.4: PR 206 N1 to N8. N7 is closed as a stated limit: the check of the suites proves that a line is in the file,
  not that it runs before the first git call.
- Closed in 0.40.5: PR 207 N1 to N8.
- Accepted by design: PR 190 N2 (it fails closed).
- Issues 191 to 199, 201 and 202 were not debt: mutation runs of `tests/close-feedback` filed them by accident (see 0.40.2 in
  `CHANGELOG.md`). The label `tech-debt` came from the same runs and stays, since `close-feedback.py issue` uses it.

## Notes from pull requests 208 to 211 (2026-12-27)

- Closed in 0.42.1: PR 210 N7 to N10.
- Closed in 0.42.2: PR 208 N8 to N10, PR 209 N8 to N12 and PR 211 N1 to N5. PR 211 N2 is closed as a stated limit: by pull
  request number, GitHub shows no lines of a file it takes for binary.

## Notes of older pull requests this list had left out (2026-12-27)

A script compared the last findings block of every pull request from 159 to 211 with this file. Each note no section above
named was checked against `main`.

- Closed in 0.42.2: PR 159 N1 (a lead line for 0.28.2 in `CHANGELOG.md`) and N2 ("in this change", above); PR 160 N15 (rows for
  the deadline of `context-pack.py`); PR 172 N4 (`max_severity` in the lens cases), PR 175 N5 (the 0.32.0 bullet), PR 179 N4 (the link in
  `harness-loop.md`) and PR 180 N8 (the note on a list that may be cut).
- Already closed on `main`: PR 159 N4 and PR 161 N2 (v0.28.2 and v0.29.0 are published from the merge commits); PR 176 N1 (X382
  is a reject, see 2026-12-16); PR 177 N5 (`--inter-hunk-context=0`), N7 (`# ruff: disable[...]`) and N8 (`disable=all`); PR 181 N3 (a
  person merged that pull request).
- Accepted by design, nothing to do:
  - PR 159 N3: the severity table of `docs/index.html` is a summary; `docs/llms.txt` says the gate stays red on an error.
  - PR 160 N3: past the cap on edited rule files the constitution keeps its name and an omitted line, so the loss is seen.
  - PR 160 N13: a child of git that starts its own session can hold the pipes past the deadline. The author of a pull request
    cannot cause it, and it fails closed.
  - PR 161 N1: the ligature limit is part of the non-ASCII limit; the 0.29.0 text names both, and both are true.
  - PR 162 N2 and N4: `context-check.py` relies on `context-pack.py` to leave out tainted files; and its heading anchors differ
    from GitHub's in rare forms, where it refuses.
  - PR 164 N1: the headings of `CHANGELOG.md` carry no date; the GitHub releases do.
  - PR 164 N2: the four version strings agree through a check in `tests/run-all.sh`, which every release runs.
  - PR 174 N7: a plain-body review by the reviewer's login costs one comment-only cycle, and the loop then ends.
  - PR 175 N4: an assumption that was checked.
  - PR 177 N6 and PR 178 N1: `tool-step.py linters` can count an `echo`-like line as CI running a tool. Since 0.38.0 its lines
    are coverage data only, so no finding depends on them.
  - PR 178 N7: "Setting DRY in the env" reads as a principle name. It refuses only a WARNING with no `scenario:`, and says so.
  - PR 178 N8: a bare "clean code" is not read as a principle name; a wrong match would refuse a real defect.
  - PR 181 N4: the list of shared test logic in `AGENTS.md` gives examples; the rule covers all of it.
  - PR 182 N1 to N4: assumptions about a stall seen under load on macOS. Every fake of that suite is warmed.
  - PR 185 N6: that script fails loudly where `GIT_EXEC_PATH` is needed.
- Limits that stay as `CHANGELOG.md` states them: PR 160 N5, N7, N17 and N21 (0.29.0), PR 162 N10 and N11 (0.30.0).

## Notes from pull request 212 (2026-12-27)

- Closed in the pull request itself: PR 212 N1, N2 and N4 to N6. N4 is closed by a simpler rule: any word `init` of a command counts,
  and the comment above the stop check in `tests/run-all.sh` states what it does not see.
- Closed on 2026-12-28: PR 212 N7 (the same comment names two more forms the check accepts).
- Accepted by design: PR 212 N3. `sweep-prs.sh` reads a list of exactly 1000 as cut, since GitHub stops a search there. The two
  numbers stand side by side in the script and change together.

## Update on 2026-12-28

- The held-out sample of the study (S2) has been used, by the independent verifier (S67):
  [evals/2026-12-28-independent-verifier.md](evals/2026-12-28-independent-verifier.md). The verifiers refuted nothing, so the
  stage is dropped. Item 21 of the reviewer's catalog still names that sample; a new attempt needs a new one.

## How to use this list

Settings (branch protection, the required `review-gate` check) need someone with admin rights on the repository. Checks on real GitHub (the `gh run watch` behaviour, the rendering of the verdict comment, the fetch of feedback with each role) need one run by a person. Validating the golden cases is `golden.py mark-validated` by a person; an agent never runs it.

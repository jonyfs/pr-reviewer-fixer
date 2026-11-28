# Open decisions on declared debt

State on 2026-11-28, after a triage of every declared-debt note in the pull requests merged so far (291 notes, from `pr-debt` blocks and the debt lists the reviews left). Each note was checked against `main`.

| Outcome | Notes |
|---|---|
| Already closed on `main` | 223 |
| Implemented in PRs #122 to #127 | 22 |
| Found done already or unreachable | 3 (PR 22 N2, PR 96 N3, PR 98 N6) |
| Accepted by design, nothing to do | 18 |
| Waiting for a decision | 22 (below) |

Three more notes the triage put under "decision" were decided and closed in those pull requests: the packed baseline runs (PR 118 N1, in #125), the argument-position substitution that the fixer-eval classifier keeps flagging (PR 89 N4, in #123) and the threat model of `push-guard.sh` (PR 81 N1, in #127).

## What is waiting

Each row names the pull request, the note and what has to be decided. The decision is the person's: a policy, a repository setting, a trade-off between two reasonable behaviours, a new feature, or a check that needs a human or a real GitHub run.

| PR | Note | Decision or check needed |
|---|---|---|
| #13 | N2 | review-cycle.sh has no mention lint; only report-contract.md:324 prose rule. Decide whether lint-report warns on bare @login (false positives in code, emails) |
| #19 | N13 | harness-loop.md:~276 says no review-cycle.sh subcommand runs step 4 and no test covers it; owner decides whether to build a subcommand |
| #19 | N14 | review-gate.yml:33 still runs gh run rerun && gh run watch; whether watch reads the old attempt needs a hand test on real GitHub |
| #21 | N6 | CI runs only push-guard (suite-check.yml); someone must run tests/fake-gh/run.sh on a glibc host to confirm the LC_ALL=C marker row |
| #21 | N18 | Edited install and .git-above/mount limits are documented; owner decides whether an install manifest is worth adding |
| #27 | N13 | fetch-feedback.py:58 verified live only for admin; write/maintain/triage mapping unobserved; needs a person with those roles to test |
| #29 | N5 | release.yml concurrency has no queue:; decide whether to add it, needs a live Actions check and actionlint support |
| #44 | N3 | update.sh curl has --max-time but no --max-filesize; no attestation; checksum same origin |
| #44 | N10 | check-version.sh cache line is 'stamp tag link' with no source key (line ~179) |
| #44 | N13 | humanizer pass is a process step not recorded as done |
| #44 | N19 | check-version.sh still asks the question for older checkouts; no handling found |
| #44 | N23 | PR_SKILLS_NO_UPDATE_CHECK exists (check-version, tests/update) but dispatch brief rests on prose clause in SKILL.md:105 |
| #44 | AGENTS.md | agents-md2.patch not found in repo; AGENTS.md has since changed, cannot confirm edit applied |
| #70 | N2 | gh api branches/main protected=false still; live-tip exclusion assumes agent cannot write base |
| #77 | N2 | Whether review-gate stays required and main is protected is a GitHub repo setting; cannot be checked or set from code |
| #78 | N5 | Running base twice to mark noisy probes is a new feature and a policy on how to report them; not in code or docs |
| #90 | N2 | Add a coarse file-and-dimension overlap beside exact-claim fingerprints? New metric; docs only say embedding match 'can follow later' |
| #97 | N3 | suite-check.yml runs only --only push-guard; tests/repro-sandbox needs macOS sandbox-exec or user namespaces. Decide: add a CI job (macOS runner) or accept |
| #97 | N10 | repro-sandbox.sh:251 mktemp uses ${TMPDIR:-/tmp}; no guard for TMPDIR under /usr, /Library, /opt/homebrew. Verify on macOS or add a refusal: a design choice |
| #97 | N13 | repro-sandbox.sh:261 and :495 still run /usr/bin/pkill -KILL -s without ours()/box_ok(); pid-reuse risk. Decide: drop the pkill, or guard it |
| #98 | All 20 cases validated_by none | tests/golden/cases/*.json all validated_by none; only a person runs golden.py mark-validated |
| #119 | N1 | Condition A5 needs a person to open the verdict comment on GitHub and check alert, task list, Mermaid render in a browser |

## How to use this list

Settings (branch protection, the required `review-gate` check) need someone with admin rights on the repository. Checks on real GitHub (the `gh run watch` behaviour, the rendering of the verdict comment, the fetch of feedback with each role) need one run by a person. Validating the golden cases is `golden.py mark-validated` by a person; an agent never runs it.

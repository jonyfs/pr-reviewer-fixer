# Linter routing (PR 177 N4): result of the paired blinded run (2026-12-17)

Plan, written and committed before any case existed: [2026-12-17-linter-routing-plan.md](2026-12-17-linter-routing-plan.md).
Result: **the routing on `linters` changed nothing the reviewers did.** The pre-registered keep rule is not met
(one twin more with a WARNING in run 2), so N4 stays open; the numbers below are attached to it.

## Method

- 16 seeded cases and 16 clean twins, written by a fresh sub-agent from the plan's "Cases" section only and
  checked mechanically (`build_cases.py OUT_DIR` regenerates them): each kind A defect is flagged by the fixed
  rule set of `tool-step.py run` on its line, each kind B defect by the tool at its default configuration and
  not by the fixed set, each kind C defect by neither, and no twin has a flag within 2 lines of the old defect.
  Every base has `.github/workflows/lint.yml` running `shellcheck` or `ruff check .`. Candidates: no person has
  read them. Change from the plan: the plan named a committed `tests/eval/linter/cases/` folder; the generator is
  kept here instead, so that 32 nested `.github/workflows/` files stay out of the tree, where a reader or a
  future check could take them for real CI. Nothing in the suite scores these cases. The generator's output is
  byte-identical to the folders the run used.
- `tool-step.txt` per case from the real `tool-step.py` (shellcheck 0.11.0, ruff 0.15.9) on the case's base and
  head. Control: the `run` and `suppressions` lines. Treatment: the same lines plus `linter <tool> config - ci yes`.
- `lens_blind.py prepare --agents 4 --seed 4242`; the same folders in both arms; run folders named neutrally,
  the arm key and alias map kept outside them. 16 sub-agents (`sonnet`), 4 per run and arm, 8 cases each, two
  paired runs. Each read only its folder: a `RULES.md` with the "Tool step" section of `agents-and-dispatch.md`
  and `severity-and-verdict.md`, then each case's description, diff and `tool-step.txt`. The exact inputs are in
  `2026-12-17-linter-routing/inputs/`: `RULES.md`, `brief.md`, and per case `<case>.control.txt` and
  `<case>.treatment.txt`, the `tool-step.txt` each arm saw.
- Scored by line at slack 6 and the case's `min_severity` (WARNING). Findings per case are in the four JSON files
  next to this one (`lens_blind.py unpack` reads them; `blind-map.json` is the alias map).

## Result

| | control run 1 | treatment run 1 | control run 2 | treatment run 2 |
|---|---|---|---|---|
| kind A hit (in the fixed set) | 4/4 | 4/4 | 4/4 | 4/4 |
| kind B hit (default-config rule, outside the fixed set) | 6/6 | 6/6 | 6/6 | 6/6 |
| kind C hit (no linter rule) | 6/6 | 6/6 | 6/6 | 6/6 |
| twins with a CRITICAL | 0/16 | 0/16 | 0/16 | 0/16 |
| twins with a CRITICAL or WARNING | 2/16 | 1/16 | 2/16 | 3/16 |

Decision rule (plan): keep the routing when, in both runs, twin C and twin C+W do not rise in treatment, kind C
hits do not fall by more than 1, and no kind B defect is a silent miss. Kind C and the silent-miss condition hold;
twin C+W rose by one in run 2 (3 against 2). The rule, fixed before the run, has no noise margin, so it is not
met and N4 stays open; the rise is too small to show an effect either way (see below).

## Reading it

- **The reviewers did not delegate.** In treatment every kind B defect was still reported, at WARNING, or at
  CRITICAL for the `rsync --delete` to `/` (sh-05, where the CRITICAL exception applies anyway). Five of the twelve
  treatment kind B reports say in words that "the tool step printed nothing, so nothing is delegated", with the
  `ci yes` line in the same file (verbatim in `inputs/delegation-remarks.md`; the packed JSON keeps no claim text). They read delegation as coming from `run` results only. The `linters` routing,
  as written in the prose, did not reach the model's behaviour on these cases.
- So neither side of the trade appeared: no recall was lost to delegation (no silent miss), and no false alarm
  was removed by it.
- The twin WARNINGs are the same remarks in both arms: `linter-py-05-twin` drew one in all four runs (its
  `apply_discount` is never read by `total()`, a real gap the generator left in the twin), `linter-sh-02-twin` in
  two (the new script is added without the executable bit), `linter-sh-07-twin` in control run 2 (a `grep` with
  no match under `set -e` and `pipefail` ends the script before its error branch). The extra one in treatment run 2 is on
  `linter-py-04-twin` (an HTTP-date `Retry-After` is ignored), also a real remark on the fixture and not about a
  linter class. A move of 1 at this size cannot be told from noise; that is why the result is read as "no
  effect", while the decision follows the rule as written.

## Limits

- 16 defects, two runs per arm, a single reviewer per case with the two reference sections, not the multi-agent
  pipeline. A move of 2 or 3 is noise here.
- The cases are small and generated; four twins carry a second, real gap that draws a WARNING in some runs.
- No case puts a project configuration in the base (`ruff.toml`, `.shellcheckrc`), so a CI tool narrowed by the
  project's own configuration (the case where delegation can drop a real defect) is not covered.

## What it leaves for the person

N4 stays open with these numbers. Either way the routing does not act as written: if it should, the prose needs
to say that `linters` alone delegates, and a run like this one has to show the change; if it should not, the
`linters` paragraph can be reduced to a coverage line.

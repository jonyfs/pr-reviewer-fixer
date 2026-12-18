# Linter routing (PR 177 N4): plan, fixed before any case is written (2026-12-17)

PR 177 N4: routing on the `linters` tag (`agents-and-dispatch.md`, "Tool step") shipped before a precision
measurement. When `tool-step.py linters` prints `ci yes` for a tool, the rule classes that tool covers are
"delegated to <tool>" and are not model findings. The lens cases cannot measure it: they have no base, so
`linters` prints nothing ([2026-12-17-held-out-sample.md](2026-12-17-held-out-sample.md)). This plan uses
new cases that carry a base. It is written before the cases, as the study's measurement plan asks.

## Cases

- Folder `tests/eval/linter/cases/`, outside `tests/eval/cases` and `tests/eval/lens/cases`, so neither
  scorer reads them. Each case: `base/` (the files at base, including `.github/workflows/lint.yml`, which
  runs `shellcheck` or `ruff check`), `diff.patch` (base to head), `description.txt`, `expected.json`, and
  a clean twin `-twin` with the same base and the defect removed.
- 16 defect cases, 8 shell and 8 Python, in three kinds, fixed here:
  - **A, in the fixed rule set** of `tool-step.py run` (`SHELLCHECK_RULES`, `RUFF_RULES`): 2 shell, 2 Python.
  - **B, a class the CI tool covers at its default configuration but outside the fixed set**: 3 shell,
    3 Python. These are the rows routing delegates and `run` does not report.
  - **C, a defect no linter rule covers** (logic, wrong boundary, wrong order): 3 shell, 3 Python.
- Written by a fresh sub-agent from this section only. Candidates until a person reads them.

## Arms

The same blinded folders for both arms (`lens_blind.py prepare --seed 4242`), and one more file per case,
`tool-step.txt`, computed from the case's base and head with the real `tool-step.py` (ruff 0.15.9,
shellcheck 0.11.0):

- **Control:** the `run` and `suppressions` lines only.
- **Treatment:** the same lines plus the `linters` lines (`linter <tool> config <path|-> ci yes`).

The brief is the same in both arms: the "Tool step" section of `agents-and-dispatch.md` and the severity
rules, then "read `tool-step.txt` as the tool step's output". Reviewers get the prepared folders only,
never this repository. Model: `sonnet`. Two paired runs per arm, 4 reviewers of 8 folders per run and arm.

## Scoring

- `lens_score.py --line-slack 6` per kind. Kind A counts as hit when a finding quotes the tool line or
  sits on the defect line.
- Kind B is scored apart: in treatment a finding there is not expected. Each kind B defect is checked with
  the tool at its default configuration on head: if the CI tool flags it, a dropped finding is covered;
  if not, it is a silent miss of the routing.
- Twins: count of twins with a CRITICAL, and with a CRITICAL or WARNING, per arm and run.

## Decision rule

Routing on `linters` is kept when, in both paired runs: twins with C and twins with C+W do not rise in
treatment against control; kind C hits do not fall by more than 1; and no kind B defect is a silent miss.
A silent miss narrows the routing to the classes the CI tool flags at the configuration it runs. Any other
outcome, or a run too noisy to read (a move of 2 or 3 is noise at this size), leaves N4 open with the
numbers attached.

# Held-out lens sample, fixed before any arm runs (2026-12-17)

Item 1 of [the specialist-personas study](../designs/2026-12-14-specialist-personas.md) (S2) asks for a
held-out sample, with both seeds fixed before any profile text is written. This file fixes them. No arm
has run on it yet.

## The sample

- Excluded: the 36 defect cases of the [2026-12-14 sample](2026-12-14-lens-sample.md) and their twins
  (72 folders). Their names are the keys of `2026-12-14-lens-sample/after.json` without `-twin`.
- Drawn: 2 defect cases per lens from the other 144, `random.Random(2027)`, lenses in sorted order,
  `rng.sample(pool, 2)` per lens. 36 defects; each runs with its `-twin`, 72 folders in all.
- Blind seed: `lens_blind.py prepare --seed 3141` (not the default, not 1214, not 2027).

`lens-api-compat-03`, `lens-api-compat-06`, `lens-complexity-01`, `lens-complexity-03`, `lens-concurrency-06`, `lens-concurrency-08`, `lens-correctness-06`, `lens-correctness-07`, `lens-data-integrity-03`, `lens-data-integrity-04`, `lens-dependencies-04`, `lens-dependencies-10`, `lens-design-03`, `lens-design-09`, `lens-docs-06`, `lens-docs-08`, `lens-error-handling-02`, `lens-error-handling-06`, `lens-observability-05`, `lens-observability-08`, `lens-operability-02`, `lens-operability-03`, `lens-performance-05`, `lens-performance-06`, `lens-privacy-03`, `lens-privacy-05`, `lens-readability-08`, `lens-readability-09`, `lens-reliability-03`, `lens-reliability-08`, `lens-scalability-05`, `lens-scalability-09`, `lens-security-03`, `lens-security-09`, `lens-testing-05`, `lens-testing-10`.

## Why it cannot measure PR 177 N4

PR 177 N4 is the routing on the `linters` tag: a rule class that a linter configured at base runs in CI
is delegated to that tool and is not a model finding. The lens cases cannot exercise it:

- Every one of the 180 defect diffs adds only new files, so there is no base. With an empty base
  commit and `lens-correctness-01` as head, `tool-step.py linters HEAD~1` prints nothing, so nothing is
  delegated in either arm.
- `tool-step.py run` reaches only changed shell and Python files: 3 of these 36 cases
  (`lens-complexity-01`, `lens-data-integrity-03`, `lens-docs-06`).

A two-arm run here would compare the same input on every case and report a null by construction. N4 needs
seeded cases whose base configures shellcheck or ruff and runs it in CI, with defects inside and outside
the tools' fixed rule sets, as S14 does for the frontend rows.

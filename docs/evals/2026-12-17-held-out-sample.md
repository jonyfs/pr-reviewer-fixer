# Held-out lens sample, fixed before any arm runs (2026-12-17)

Item 1 of [the specialist-personas study](../designs/2026-12-14-specialist-personas.md) (S2) asks for a
held-out sample, with both seeds and the drop rules fixed before any profile text is written. This file
fixes the seeds. The drop rules, and the gate that the two judges agree on "named" for at least 80% of
defects before any arm runs, are the ones in section 4 of that study. The first arm to run on it was the
independent verifier, on 2026-12-28 ([result](2026-12-28-independent-verifier.md)). The sample is no longer unseen.

## The sample

- Excluded: the 36 defect cases of the [2026-12-14 sample](2026-12-14-lens-sample.md) and their twins
  (72 folders). Their names are the keys of `2026-12-14-lens-sample/after.json` without `-twin`.
- Drawn: 2 defect cases per lens from the other 144, `random.Random(2027)`, lenses in sorted order,
  each lens pool sorted by name, `rng.sample(pool, 2)` per lens (the same procedure with seed 1214 and no
  exclusion gives the 2026-12-14 sample). 36 defects; each runs with its `-twin`, 72 folders in all.
- Blind seed: `lens_blind.py prepare --seed 3141` (not the default 94, not 1214, not 2027). The seed is
  public, so the blind holds only when the reviewing agents cannot read this repository: give them the
  prepared folders and nothing else.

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
seeded cases with a base where a CI workflow runs shellcheck or ruff (a workflow alone gives
`config - ci yes`), with defects inside and outside the tools' fixed rule sets, seeded the way S14 seeds
cases for the stacks the lens set lacks.

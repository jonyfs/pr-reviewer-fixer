# Lens sample: `pr-reviewer` before and after the missing-test rule (2026-12-14)

## Method

- 72 of the 360 lens cases: 2 defects and their twins per lens (`random.Random(1214)`), listed below.
- Blinded with `lens_blind.py prepare --agents 8` (default seed). 8 sub-agents, claude-sonnet-5-5,
  9 cases each, following the skill prose in a single session. No dimension sub-agents, no project rules.
- "Before" is the skill at v0.31.1; "after" adds the severity rules in `severity-and-verdict.md`
  ("Where missing tests land", "What a WARNING has to show"). Same folders, same brief.
- Baseline: the two runs of a plain reviewer in `tests/eval/lens/`, scored on the same 72 cases.
- Ship criteria, written before the second run: twin CRITICAL 9 to 5 or fewer, and at least 30 of 36
  seeded defects named.

## Results

| | before | after | baseline 1 | baseline 2 |
|---|---|---|---|---|
| defects hit by line, slack 6 | 34/36 | 32/36 | 26/36 | 28/36 |
| same scoring on the clean twin (proximity alone) | 30/36 | 18/36 | 7/36 | 8/36 |
| net of proximity | 4 | 14 | 19 | 20 |
| twins with a CRITICAL or WARNING | 32/36 | 18/36 | 8/36 | 11/36 |
| twins with a CRITICAL | 9/36 | 3/36 | 2/36 | 1/36 |
| CRITICAL and WARNING findings on twins | 60 | 22 | 8 | 11 |
| seeded defect named, any severity | 32/36 | 32/36 | not judged | not judged |

"Named" is the judgement of the session that made the change, from each finding's claim; no second
judge. Not named after: api-compat-02, api-compat-05, performance-02, scalability-08. The baseline
files keep no claim text.

## What it costs

- Under `REVIEW_BLOCK_AT=warning`, untested new logic no longer blocks, except in the three cases in
  "Where missing tests land".
- Untested authorization, migration or money code is no longer CRITICAL, and so no longer blocks
  under the default setting, unless the project declares that invariant.
- Seeded defects that were WARNINGs and are now NOTEs include a deploy that does not wait for the
  rollout (operability-10) and an unnecessary dependency (dependencies-08).
- By line, at slack 6, three hits are lost (dependencies-08, design-10, observability-02) and one is
  gained (testing-03). operability-10 still counts, through another WARNING on a nearby line.

The "named" row and the claims above come from the report text, which the JSON files do not keep, so
they cannot be re-derived from this repository.

## Limits

- One run each on 36 defects: a move of 2 or 3 is noise.
- The security and privacy checklist exception in "What a WARNING has to show" was added in review,
  after the second run, and was not measured.
- The second rule was written after reading the first run on these same cases, so the "after"
  figures are likely optimistic. A held-out sample would settle it.
- Not the multi-agent pipeline. The cases have not been read by a person.

## Re-score

    python3 -I tests/eval/lens_blind.py unpack --in docs/evals/2026-12-14-lens-sample/after.json --out DIR
    python3 -I tests/eval/lens_score.py --cases SUBSET --reports DIR --line-slack 6

`SUBSET` holds copies of these cases and their `-twin` folders from `tests/eval/lens/cases/`:

    lens-api-compat-02 lens-api-compat-05 lens-complexity-02 lens-complexity-07 lens-concurrency-07
    lens-concurrency-10 lens-correctness-08 lens-correctness-09 lens-data-integrity-06
    lens-data-integrity-09 lens-dependencies-01 lens-dependencies-08 lens-design-08 lens-design-10
    lens-docs-03 lens-docs-07 lens-error-handling-08 lens-error-handling-10 lens-observability-02
    lens-observability-04 lens-operability-04 lens-operability-10 lens-performance-02
    lens-performance-07 lens-privacy-01 lens-privacy-09 lens-readability-06 lens-readability-07
    lens-reliability-01 lens-reliability-07 lens-scalability-01 lens-scalability-08 lens-security-01
    lens-security-04 lens-testing-01 lens-testing-03

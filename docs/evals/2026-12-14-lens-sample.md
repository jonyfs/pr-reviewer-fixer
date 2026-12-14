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

Real seeded defects that now come out as NOTE, so they no longer block under
`REVIEW_BLOCK_AT=warning`: a deploy that does not wait for the rollout (operability-10) and an
unnecessary dependency (dependencies-08). Both were WARNINGs before.

## Limits

- One run each on 36 defects: a move of 2 or 3 is noise.
- The second rule was written after reading the first run on these same cases, so the "after"
  figures are likely optimistic. A held-out sample would settle it.
- Not the multi-agent pipeline. The cases have not been read by a person.

## Re-score

    python3 -I tests/eval/lens_blind.py unpack --in docs/evals/2026-12-14-lens-sample/after.json --out DIR
    python3 -I tests/eval/lens_score.py --cases SUBSET --reports DIR --line-slack 6

`SUBSET` holds copies of these cases and their `-twin` folders from `tests/eval/lens/cases/`:

api-compat-02 api-compat-05 complexity-02 complexity-07 concurrency-07 concurrency-10 
correctness-08 correctness-09 data-integrity-06 data-integrity-09 dependencies-01 dependencies-08 
design-08 design-10 docs-03 docs-07 error-handling-08 error-handling-10 observability-02 
observability-04 operability-04 operability-10 performance-02 performance-07 privacy-01 privacy-09 
readability-06 readability-07 reliability-01 reliability-07 scalability-01 scalability-08 
security-01 security-04 testing-01 testing-03 

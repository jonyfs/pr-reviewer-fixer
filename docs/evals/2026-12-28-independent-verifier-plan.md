# Independent verifier (S67): plan, fixed before any review ran (2026-12-28)

Question: does a second agent, with a fresh context, that tries to refute each CRITICAL and WARNING lower
the false alarms without losing real defects? This is S67 of
[the specialist-personas study](../designs/2026-12-14-specialist-personas.md) (section 4, item 3) and item 21
of the reviewer's improvements catalog. This plan and `2026-12-28-independent-verifier/` (briefs and counting
script) are committed before the first review runs.

Only S67 is measured. The other half of item 3, the `known_fixes` rows of S64, was tested on 2026-12-15 and
[dropped](2026-12-15-known-fixes-ab.md).

## Sample

The held-out sample of [2026-12-17](2026-12-17-held-out-sample.md): 36 defects and their 36 clean twins,
`lens_blind.py prepare --agents 8 --seed 3141`. No arm has run on it. Both runs use the same assignment, in two
separate copies.

## Arms

The verifier only removes findings, so the two arms share the same reviews:

- **Control:** the reports of 8 fresh reviewers (`sonnet`), 9 cases each. They follow the skill at `5ee6e19` in a
  single session, with its own "Self-Verification Pass", so the verifier gets no credit for what the skill
  already does. They read `SKILL.md`, `dimensions.md`, `personas.md`, `severity-and-verdict.md`,
  `scale-and-verification.md` and the seven checklists.
- **Treatment:** the same reports without the findings a verifier refuted.

Two independent runs of 8 reviewers. Then, per run, 4 fresh verifiers (`sonnet`, the reviewers' tier), each
with the cases of two reviewers and never with a case and its twin. A verifier sees the description, the diff
and the claim, place and scenario of each CRITICAL and WARNING; not the severity, and not that some cases are
clean. It confirms or refutes. A refutation needs a quoted line, and `verifier_run.py apply` keeps the finding
when the quote is not in the diff. NOTEs are not sent. The script, not a model, applies the verdicts.

A file that does not parse or lacks a case goes back to the same agent for its format only. An agent that read
outside its folder is replaced by a new one, and the result says so.

## Judging and the gate

"Named" means that a finding describes the seeded defect. Two judges label the control findings of both runs
before any verifier starts, so there is no arm to be blind to: the session that runs this, and a fresh `sonnet`
agent. A defect is named when both judges pick the same finding. If they agree on named or not named for fewer
than 80% of the 72 items, the judge brief is corrected and the labels are made again before the verifiers run.

## Decision rule

1. **Section 4 of the study decides keep or drop.** Drop if twins with a CRITICAL or WARNING do not fall by
   more than 3 in both runs, or if defects hit at slack 6 fall by more than 2 in either run.
2. **The catalog asks for more: no defect lost.** If rule 1 passes but, in either run, a defect named in control is
   no longer named in treatment, the stage is not recommended by this run and the owner decides.
3. If control has 3 or fewer twins with a CRITICAL or WARNING in a run, rule 1 cannot be met: the result is
   "not decidable", not "no effect".

Reported as well: twins with a CRITICAL, the same scoring on twins (proximity), net of proximity, findings
dropped on defect cases and on twins, and tokens used.

## Known limits

- Every case adds only new files and has no base. The verifier cannot look at callers or guards outside the
  diff, which is where such a stage may help most. The result covers verification from the diff alone.
- One reviewer per case, not the multi-agent pipeline. 36 pairs: a move of 2 or 3 is noise.
- The study named claude-sonnet-5-5. If another model runs, only the paired comparison holds, not a comparison
  with the 2026-12-14 table.
- No person has read the cases. A twin may carry a second, real gap, and refuting it would be wrong.
- The sample is spent by this run. If the verifier fails, its brief is not tuned and run again on these cases.

Whatever the result, the stage is not built in this change.

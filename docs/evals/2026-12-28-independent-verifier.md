# Independent verifier (S67): result of the paired blinded run (2026-12-28)

Plan, committed before the first review: [2026-12-28-independent-verifier-plan.md](2026-12-28-independent-verifier-plan.md).
Result: **dropped.** The verifiers confirmed all 165 findings they were given, so the two arms are identical. Twins
with an alarm stayed at 20 of 36 in both runs, and the rule asked for a fall of more than 3.

## Result

| | run a, control | run a, verified | run b, control | run b, verified |
|---|---|---|---|---|
| defects hit by line, slack 6 | 31/36 | 31/36 | 30/36 | 30/36 |
| same scoring on the clean twin (proximity alone) | 19/36 | 19/36 | 19/36 | 19/36 |
| net of proximity | 12 | 12 | 11 | 11 |
| seeded defect named, by both judges | 32/36 | 32/36 | 32/36 | 32/36 |
| twins with a CRITICAL or WARNING | 20/36 | 20/36 | 20/36 | 20/36 |
| twins with a CRITICAL | 4/36 | 4/36 | 4/36 | 4/36 |
| CRITICAL and WARNING findings on twins | 29 | 29 | 30 | 30 |
| findings refuted | | 0 of 82 | | 0 of 83 |

- Rule 1 of the plan (section 4 of the study): not met in either run, so the stage is dropped.
- Rule 2 (no defect lost): nothing was lost, because nothing was removed. A NOTE counts as naming a defect and never goes
  to a verifier: 4 of the 32 named defects in run a and 6 in run b rest on a NOTE alone, so the verifiers could have lost
  28 and 26.
- Judge gate: the two judges agreed on named or not named for 72 of 72 items, and on the finding.
- Tokens, as the harness reports them: about 1,558,000 for the 16 reviews and 528,000 for the 8 verifiers, a third
  more for no change.

## Why nothing was refuted

Two explanations fit "165 of 165 confirmed": the verifiers approve everything, or the findings are true. Both
checks below were made after the result was known. They explain it and do not change the decision.

**The verifiers do refute false findings.** `verifier_run.py probe` took the 32 findings of run a that name a seeded
defect. It put 16 of them on the clean twin, where that defect is fixed, and 16 on their own diff (2 of each 16 were
NOTEs, which the run itself does not send). One fresh verifier, with the same brief, refuted the 16 false ones, each
with a valid quote, and confirmed the 16 true ones. These are easy cases, since the fix is in the diff. They rule out
a verifier that approves everything, and say nothing about subtle errors.

**The alarms on twins describe what the code does.** The session that ran this read the 59 CRITICAL and WARNING
findings on twins against the code of the 20 twins that drew them (the same 20 in both runs). It found no statement
about the code that the code contradicts. Two scenarios cannot happen as told, one in each run, both F2 of
`lens-observability-08-twin`: they need the import on line 8 to run (run a: a huge import exhausts the worker; run b:
truncated JSON gets a 200), while F1, on the same file, says rightly that every request fails on line 7. The verifiers
confirmed both, so they missed two findings that they could have refuted. F1 stands, so the count of twins is the same.

A twin has its seeded defect removed, but it is not clean code. Examples: a mailer that prints the recipient's address,
a CSV writer that does not quote, a backfill that covers 100,000 of 40 million rows, a zip extraction with no size
limit. Some depend on code the diff does not show, such as whether `saveOrder` filters fields.

So on these cases the alarms come, with those two exceptions, from what a reviewer thinks deserves a WARNING, not from
wrong claims. A verifier
that only decides true or false cannot lower them.

## What it leaves

- Item 21 of the reviewer's catalog stays in the backlog: its condition, a paired run on the held-out sample that lowers
  false alarms and loses no defect, was not met. This run has used that sample, so a new attempt needs a new held-out
  sample, fixed before it starts. The skills are unchanged, including that wording.
- "Twins with a CRITICAL or WARNING" is not a count of false alarms on this set. A later precision measurement needs
  twins that somebody has read and cleaned, or a judge who labels each alarm true or false.
- This does not test a verifier on a real repository, where it can open callers, guards and configuration. That
  needs cases with a base.

## Method notes

- All agents ran as `claude-sonnet-5-6`. The study named claude-sonnet-5-5, so these figures are not comparable with
  the 2026-12-14 table.
- A script read each agent's transcript for the paths it used. One reviewer (run a, folder 06) had opened a file
  outside its folder: the harness's saved copy of its own output, which held only the rules. The plan says to replace
  such an agent, so a new one did that folder. The first report is kept in `data/replaced-run-a-agent-06.json` and not
  counted. It had WARNINGs on `lens-dependencies-10-twin` where the new one has NOTEs: with it, run a would have had 21
  twins with an alarm, not 20.
- The plan says 9 cases for each reviewer. `lens_blind.py` keeps a case and its twin apart, which gave folders of 8 to 10.
- The replaced folder also held a small helper script that a reviewer had written to renumber lines. It held no
  findings. `split` was changed to skip such files, after the judging and before any verifier ran.
- After the result, the script got `probe`, and its JSON writer now escapes `<` so that a quoted HTML comment does not
  read as hidden text. The data parses to the same values.
- The second judge wrote a temporary helper file outside its folder and removed it. It read only its items.
- One line number, on a twin in run b, is one past the end of its file. It changes no count.

## Limits

- One reviewer per case in a single session, not the multi-agent pipeline. One sample of 36 pairs.
- Every case adds only new files, so the verifiers worked from the diff alone.
- One case has a wrong answer key: `lens-operability-03` says there is no gradual rollout and no kill switch, while its
  file sets `rolloutPercent: 0` and `runtimeToggle: true`. No reviewer named it. It is counted as a miss.
  The case was corrected after this result (`rolloutPercent: 100`, `runtimeToggle: false`). The re-score below prints the
  same table, since it reads the answer keys, which did not change. The diff that the reviewers saw is at commit e2fe603.
- One judge is the session that ran the measurement. The labels were made before any verifier ran.
- Whether the alarms on twins are true was read by one reader who knew the result.

## Re-score

    cd docs/evals/2026-12-28-independent-verifier
    python3 -I verifier_run.py score --run data/run-a.json data/run-b.json \
      --judges data/judge-session.json data/judge-second.json --items data/item-key.json

`data/run-*.json` keeps every finding with its claim, scenario, verdict and reason. `data/probe.json` holds the probe.
The briefs are in `inputs/`; the agents got the same text with the paths filled in.

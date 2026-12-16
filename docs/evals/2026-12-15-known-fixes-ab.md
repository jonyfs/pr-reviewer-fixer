# Known-fix rows: a paired blinded run (2026-12-15)

Item 8 of [the review-depth study](../designs/2026-12-14-review-depth.md) proposed "known fixes": a
table under each checklist that names the standard fix, so a finding is dropped when the fix is in the
change (catalog rows X136, X137, X140, X142, X147, X196, X209, X217, X218, X247, X76, X80). This run tested
that text before shipping it. Result: **dropped**. It did not lower false alarms on clean twins.

## Method

- Cases: the 60 lens cases of data integrity, reliability and scalability (30 defects, 30 clean twins),
  the lenses the rows target. These are the cases that motivated several rows, so the run is in-sample and
  optimistic; the held-out run of the study (prior study, item 1) has not been done.
- `lens_blind.py prepare --agents 3 --seed 2027`: three folders of 20, neutral names, a case and its twin in
  different folders. The same folders for both arms.
- Arms: control = the eight reference files the agents read, the same on `main` at 0.32.0 and 0.33.0;
  treatment = the same files plus the known-fix tables (13 rows, ids DM-K1..K6, RE-K1..K2, SC-K1, OP-K1..K2, AR-K1..K2). Six sub-agents (`sonnet`), one per
  folder and arm, each told to read the eight reference files with one command first and to return the
  line count it read (500 control, 558 treatment; all six returned the right count). One run per arm.
- A first attempt was discarded: one treatment agent said it had not read the checklists.
- Scored with `lens_score.py` at the default tolerance and with `--line-slack 6`.

## Result

| lens | defects hit, control | defects hit, treatment | twins with C or W, control | twins with C or W, treatment | twins with C, control | twins with C, treatment |
|---|---|---|---|---|---|---|
| data-integrity | 4/10 (slack 6: 6/10) | 4/10 (4/10) | 8/10 | 8/10 | 2/10 | 2/10 |
| reliability | 9/10 (9/10) | 8/10 (8/10) | 7/10 | 7/10 | 2/10 | 2/10 |
| scalability | 8/10 (9/10) | 9/10 (9/10) | 7/10 | 7/10 | 2/10 | 2/10 |
| **all** | **21/30 (24/30)** | **21/30 (21/30)** | **22/30** | **22/30** | **6/30** | **6/30** |

The study's drop rule for item 8: drop the set if twin C+W on the slice do not fall, or if hits fall by
more than 2. Twin C+W did not move (22 and 22); hits at slack 6 fell by 3. Both conditions drop it.

## Reading it

- The false alarms on these twins are not about the standard fixes the rows name. One treatment agent said
  it saw a constant-default `ADD COLUMN` and did not report it (DM-K1), and the twin count still did not
  move: the twins draw warnings on other code.
- One run per arm and 30 twins: a move of 2 or 3 is noise. A null result here does not prove the rows are
  useless; it shows no gain worth their context cost on the cases most likely to show one.
- The known-fix text is not shipped. The rows stay in the catalog as candidates for the held-out run.

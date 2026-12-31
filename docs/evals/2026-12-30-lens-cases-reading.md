# The lens cases, read one by one (2026-12-30)

An agent (`claude-opus-5-6`) read all 180 pairs of `tests/eval/lens/cases` and corrected the ones that were wrong:
81 pairs changed. No person has read them, so every case is still a candidate, as `tests/eval/lens/README.md` says.

## What each pair was asked

1. Is the claim of the answer key true, at that line, from what the diff shows?
2. Does the twin remove that defect, and does it still work?
3. Does the twin hold another defect with an input that fails?
4. Does `min_severity` follow the skill's own rules (`severity-and-verdict.md`)?

The answers come from the code. The recorded runs were used only to choose which pairs to read first. A key was never
lowered because reviewers had missed it.

## Answer keys that were wrong

| case | what was wrong | now |
|---|---|---|
| `scalability-08` | DynamoDB hashes the whole partition key, so a timestamp before the sensor id does not make a hot partition | the partition key is the date alone |
| `error-handling-06` | the `ArgumentError` was raised before `begin`, so the retry loop never caught it | raised inside the loop |
| `api-compat-01` to `-10` | each claims a change from an earlier version, and the diff added the file as new, so nobody could see that version | the diff shows the old lines |
| `data-integrity-06`, `reliability-09`, `concurrency-04` | rest on a column type, a client and a Go version that the diff did not show | the diff shows them |
| `complexity-01` | says six levels; there are five | five |
| `observability-01` | speaks of declined charges; the code caught only timeouts | the code catches declined charges |

## Twins that were not clean

- Did not work: `correctness-01` (used `start` before giving it a value), `scalability-06` (not every path returned, so it
  did not compile), `scalability-10` (the limit on waiting could never be reached).
- Still had the seeded defect: `readability-08` (another unused variable), `reliability-03` (liveness still asked the
  database), `observability-09` (the span stayed open on an exception), `performance-08` (still quadratic), `privacy-07`
  (still named a production export), `data-integrity-07` (still two writes with no transaction).
- Had a worse one: `data-integrity-02` (deleted users to remove duplicates), `security-07` (any user could edit any other,
  and an edit cleared `IsAdmin`), `security-05` (a request parameter still chose the file that ImageMagick reads),
  `security-03` (a tab after the slash got past the check), `data-integrity-04` (updated 100,000 of 40 million rows).

Defects that both files of a pair shared were removed from both, so the pair still differs by the seeded one: calls with no
timeout, retries with no pause, swallowed errors, a table index that blocks writes, input that is not checked.
Versions with a published advisory were raised or replaced in `dependencies-01`, `-02` and `-09`, `operability-01` (the
Node image) and `operability-04` (PostgreSQL, now the major version alone). The exact pins left in the twins had no known
advisory on 2026-12-30. They age: look them up again before a new run, or an alarm on an old pin counts as false.

## Severity

Nine keys went from WARNING to NOTE: `complexity-02`, `-04`, `-05`, `-08`, `-09`, `-10`, `design-06`, `dependencies-08` and
`data-integrity-08`. The first eight rest on "simpler would do" with no change that breaks, and the last asks for one more
check; the skill calls both a NOTE. They have no `max_severity`, so a WARNING with a scenario still hits. `reliability-09`
went from CRITICAL to WARNING, like the other missing timeouts.

This answers the question that `BASELINE.md` left open about complexity: six of its ten cases asked for more than the
skill itself would call a WARNING.

## What this changes in the recorded runs

The reports are about the old files; only the keys moved. Re-scored with the new keys:

| | recall, exact line | recall, slack 6 |
|---|---|---|
| run 1, before | 0.422 | 0.711 |
| run 1, now | 0.433 | 0.739 |
| run 2, before | 0.472 | 0.728 |
| run 2, now | 0.461 | 0.733 |

Some defects now sit a few lines lower in their file, so a recorded finding on the old line can miss. That costs run 2 one hit.

The [sample of 2026-12-14](2026-12-14-lens-sample.md) reads the same keys. At slack 6 its second run now scores 0.917 (0.889
before) and its first stays at 0.944.

The share of twins with an alarm does not move, since it reads no key. This says nothing about how good the reviewer is.
The next run will likely alarm on fewer twins because the twins are cleaner, so its figures cannot be compared with the
recorded ones. A new baseline needs a new run.

## Left as they are

- Alarms that depend on code the diff does not show: who may call an endpoint, what a session object holds
  (`security-04`), which other tables keep personal data (`privacy-03`).
- `reliability-10`: the twin's callers now give up after two seconds, but the server still makes one slow call at a time.
- `design-10`: the twin leaves out a task that has no id.
- `concurrency-03`: a sync that takes over 30 seconds overlaps the next one, in both files.
- Style in the fixtures, such as Go files that `gofmt` would reformat.

## How it was checked

Every patch of the 360 was applied to a scratch repository. The Python, Ruby, JavaScript, TypeScript, Go, Rust, Swift,
Java, JSON and shell files were parsed, and Python was also checked for undefined names. The two `poller.ts`
files of `concurrency-03` were only read, since the parser used does not take their syntax. So were C#, Kotlin, PHP, Scala, Elixir,
SQL and the configuration files. `lens_check.py` and `lens_selftest.sh` pass.

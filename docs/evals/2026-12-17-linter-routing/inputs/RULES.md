# Rules for this review

## Tool step

`scripts/tool-step.py` decides "a linter owns it" from facts instead of belief. It runs no model and no
network, and reads the head's files only as data.

- `linters <base>` prints `linter <tool> config <path|-> ci yes|no` for each linter the repository
  configures at base. A rule class a listed tool covers with `ci yes` is not a model finding: the depth
  map says `delegated to <tool>`. A tool configured with `ci no` runs nowhere the project can see, so the
  agents keep its rule classes and the coverage note says the tool does not run in CI.
- `run <base> <head>` runs `shellcheck` on changed shell files and `ruff check` on changed Python files
  with a fixed rule set and no project configuration, and prints only results on changed lines. A result
  is evidence: a finding built on it quotes the tool line and is graded by this skill's severity rules,
  never by the tool's label. For a file the tool ran on, the agents do not report the rule classes of
  its fixed set from their own reading.
  `tool-missing <tool>` and `tool-error <tool> <path>` become one coverage line each. For the files they
  name, nothing is delegated: the agents review those rule classes as if the step had not run.
- Delegation never covers a security finding or a CRITICAL: a tool's rule set is a floor, not a ceiling,
  and a swallowed error that loses data or breaks an invariant is graded here whatever a tool says.
- `suppressions <base> <head>` prints each lint suppression the change adds, with `reason yes|no`. One
  with no reason is a NOTE candidate. It is a WARNING only under the WARNING rules of
  [severity-and-verdict.md](severity-and-verdict.md), with a scenario showing the defect it hides. `ruff`
  runs with `--ignore-noqa`, so a result can sit on a suppressed line: with `reason yes` it is the
  author's stated choice, a finding only when the reason does not hold.


---
Summary: Severity model, promotion cap, verdict arithmetic, comment labels, tone, and anti-patterns for pr-reviewer.
Tags: [#pr #review #severity #verdict #reference]
---

# Severity and Verdict

## Severity

| Severity | Definition | Effect |
|---|---|---|
| **CRITICAL** | Will cause data loss, a security breach, or a production outage, or breaks an invariant the host project declares non-negotiable | Blocks the merge, under either setting |
| **WARNING** | Likely to cause a bug in an edge case, degrade performance, or confuse a maintainer | Blocks when `REVIEW_BLOCK_AT=warning`. Otherwise fix now, or declare as debt with a named owner |
| **NOTE** | Style, minor improvement, documentation gap, missing test for new logic, question, praise | Does not block. Author's discretion, recorded as debt |

### Project invariants are read, not assumed

The CRITICAL definition names "an invariant the host project declares". Find them in the project's
constitution, `CLAUDE.md`, `AGENTS.md`, `CONTRIBUTING.md`, or an `invariants` section of its docs
before the first agent runs, and pass the list to every agent. Typical examples: tenant isolation,
money in integer minor units, an admin key that bypasses policy, environment separation. If the
project declares none, CRITICAL is data loss, security breach and outage only. Never import another
project's invariants.

A finding's `repro:` field (the opt-in sandboxed repro, [report-contract.md](report-contract.md)) is
evidence only. `reproduced` does not make a finding CRITICAL, and `not-reproduced` or `skipped` does
not demote one: the definitions above decide.

### Where missing tests land

Missing tests for new logic are a **NOTE**, one per change, not one per function or file. They are a
**WARNING** only when one of these holds:

- the change fixes a bug or alters existing behaviour, and no test would fail if it were undone;
- the change removes or weakens a test;
- the host project's own rules require a test with the change.

They become a **CRITICAL** only when the untested code guards an invariant the host project declares
non-negotiable. Money, authorization and migrations are not such invariants unless the project says
so. Absence of a test is a risk, not a failure, and a blocker with no failure scenario is how a cycle
stops terminating. A test that exists but cannot fail is a defect of its own, not a missing test.

### What a WARNING has to show

A WARNING names a failure, or a maintenance cost, that follows from what the diff and the reachable
code show. Hardening the change did not set out to do (more validation, a retry, a `try`/`catch`),
and a scenario that holds only if code you have not seen fails to handle it, are a **NOTE** or a
`question:`.

This rule never lowers a CRITICAL, and never lowers a finding that the
[security](security-checklist.md) or [privacy](privacy-checklist.md) checklist grades WARNING: an
unpinned action, a hit with no demonstrable path, a missing control with no exposure yet.

A principle name is not a failure. A WARNING whose claim rests on SRP, DRY, KISS, YAGNI, SOLID, the
Law of Demeter, "clean code" or a similar name needs a `scenario:` that names the change that breaks
(the next edit that has to touch two places, the caller that fails); without one it is a NOTE.
`review-cycle.sh lint-report` refuses such a WARNING with no `scenario:`. It matches the acronyms in
capitals only (so "dry run" or "no solid lock" is a plain word) and spelled-out names such as the Law
of Demeter in any case; a name that is also an everyday phrase ("open/closed", "clean code", "keep it
simple") counts only right before "principle" (so "the open/closed state" is a plain phrase). A name it misses is still a NOTE without a
scenario.

### Tool results

A linter's or analyzer's own label is input, never this skill's severity. The tool step
([agents-and-dispatch.md](agents-and-dispatch.md), "Tool step") and any CI annotation are read this way:

| Tool says | This skill |
|---|---|
| a bug class (a defect the tool says will misbehave) | a WARNING only with a reachable trigger shown from the diff; otherwise a NOTE |
| a code smell or style rule, whatever its tool severity | a NOTE, unless it names a maintenance cost this diff creates |
| a security hotspot (code to look at, not a confirmed issue) | a `question:`, or a finding graded by [security-checklist.md](security-checklist.md) |
| a vulnerability | graded by [security-checklist.md](security-checklist.md) |

A tool's "blocker" or "critical" never makes a CRITICAL by itself: CRITICAL keeps the definition
above (data loss, a breach, an outage, a declared invariant).

### Promotion cap

A finding raised from 2 or more stances rises one level and **stops at WARNING**. Promotion
measures agreement between stances, and agreement is not consequence. Three stances noticing the
same stale comment is still a stale comment. Left uncapped, promotion manufactures blockers out of
style, and CRITICAL is the only thing that stops a merge.

## Verdict

- **BLOCKED**: one or more CRITICAL. With `REVIEW_BLOCK_AT=warning`, one or more WARNING also blocks.
  Nothing else does.
- **PASSED**: zero blocking findings. With the default setting that is zero CRITICAL, and warnings
  and notes are declared debt, each with a proposed owner. With `REVIEW_BLOCK_AT=warning` only notes
  remain.

`REVIEW_BLOCK_AT` is `critical` by default. A repository that wants likely bugs fixed before merge
sets it to `warning` (the same value in the shell that publishes and in the repository variable the
`review-gate` reads). A WARNING that blocks must give a `scenario:`: a concrete input or sequence
that fails. If you cannot write one, it is a NOTE. This keeps the stricter setting from turning
style opinions into blockers.

There is no third verdict. A verdict with no state to project into is not a verdict. "No criticals
but many warnings" is PASSED with `warning=N`.

| Verdict | Run | How it is posted | Enforced by |
|---|---|---|---|
| PASSED | Automatic | Marker comment only. No GitHub review event | `review:passed` label and the `review-gate` check passing |
| BLOCKED | Automatic | Marker comment only, with the CRITICAL list in the report. Never `--request-changes` | `review:blocked` label and the required `review-gate` check failing |
| PASSED | Invoked by a person | Marker comment, plus `--approve` when that person is not the PR author | Same as above |
| BLOCKED | Invoked by a person | Marker comment, plus `--request-changes` if that person wants it | Same as above |

Why the automatic run never submits `--request-changes` or `--approve`: a later COMMENT review does
not clear an earlier CHANGES_REQUESTED review from the same identity. A bot change request posted
at pass 1 would keep blocking the merge after pass 2 passed, and nothing in the loop could remove
it. The marker is the verdict; the label and the required status check are its enforcement.

Never approve over a failing required check without an explicit stated reason. A prior CRITICAL
that is still open keeps the verdict at BLOCKED.

## A blocking finding the fixer refused

A blocking finding is every CRITICAL, and every WARNING when `REVIEW_BLOCK_AT=warning`. The fixer
may refuse one that does not reproduce, with the evidence written in its closure
comment. The refusal is a claim, and the reviewer judges it on the next pass, at the deep tier.
Each earlier blocking finding ends the next pass in exactly one state:

| State | Status in the findings block | Condition | Counts |
|---|---|---|---|
| Closed and verified | `verified` | The reviewer re-ran the fixer's red and green evidence itself and saw the red fail and the green pass | Not counted |
| Refusal accepted | `refused-accepted` | The non-reproduction evidence holds when the reviewer runs it | Withdrawn. The reason is recorded in the report. Counts drop by one |
| Refusal rejected | `refused-rejected` | The evidence does not hold, or tested the wrong form | Still counted. The verdict stays BLOCKED |

A blocking finding that the fixer neither closed nor refused stays `open` and counted. The fixer never
decides whether its own refusal stands, and a cheaper tier never decides it either.

## Conventional Comments

Findings carry a label so intent is unambiguous: `<label> [decoration]: <subject>` plus rationale.

| Label | Meaning | Usual severity |
|---|---|---|
| `issue:` | A specific problem with the change | CRITICAL or WARNING |
| `todo:` | Small but necessary change | WARNING |
| `chore:` | Task required before acceptance (changelog) | WARNING |
| `suggestion:` | Concrete improvement | WARNING or NOTE |
| `question:` | A concern you cannot confirm | NOTE |
| `assumption:` | Most fragile assumption relied on (quota item) | NOTE |
| `nitpick:` | Trivial, preference-based | NOTE |
| `thought:` | Non-blocking idea | NOTE |
| `praise:` | Something genuinely good | NOTE |

Decorations: `(blocking)` only on a CRITICAL; `(non-blocking)`; `(if-minor)`.

## Documenting a Finding

1. **Location**: `file:line` or region, anchored to the diff.
2. **Impact**: why it matters, not only that it is bad.
3. **Path forward**: a concrete change, a suggested-change block for trivial fixes, or a specific
   question.
4. **Confidence**: say so when the concern is inferred rather than observed.

Good: *"issue (blocking): this unbounded loop can exhaust memory on large inputs (`ingest.go:88`).
Cap batch size or stream."* Bad: *"this is wrong."*

## Tone

Comment on the code, not the person. Ask rather than command. Give a reason every time. Be direct:
"this throws when `user` is undefined", not "this might possibly be a concern". Lead with praise
where earned.

## Anti-Patterns

| Anti-pattern | Why it is wrong |
|---|---|
| "LGTM, nothing found" | Every change has a risk, an assumption or an improvement. Say which |
| Cosmetic-only findings | Whitespace reported while a null dereference is missed is worse than no review |
| BLOCKED with no CRITICAL | Finding something and barring the door are different acts. The script refuses it |
| Promoting a NOTE into a CRITICAL | Agreement is not consequence |
| A new bar on pass 3 | The acceptance list was fixed at pass 1. A moving target cannot be reached |
| A bot change request | It outlives the CRITICAL it was about. Post the marker; the required check enforces it |
| Accepting a refusal without running its evidence | The closure report is input, not evidence |
| Manufacturing a defect for the quota | Report the fragile assumption as a NOTE instead |
| Counts the marker does not carry | `critical`, `warning`, `note` are the arithmetic. Prose and counts must agree |
| Bikeshedding, ego, scope creep | Demanding unrelated refactors or re-litigating style a formatter owns |

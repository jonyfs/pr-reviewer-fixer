> **Note:** this page was written for release 0.19.0 and describes its install options. The current
> options (`--skill all`, `both`, comma lists) and the current skill layout are in
> [SKILLS-REFERENCE.md](SKILLS-REFERENCE.md) and [CHANGELOG.md](../CHANGELOG.md).

# pr-reviewer-fixer

Two [Agent Skills](https://agentskills.io) that review and repair pull requests with AI, and keep a
person in charge of the merge.

- **`pr-reviewer`** reviews a pull request. It reads the diff with several read-only agents, checks
  every finding before reporting it, and publishes one verdict, `PASSED` or `BLOCKED`, tied to the
  exact commit it read.
- **`pr-fixer`** closes what the reviewer found. It tries to reproduce each finding, writes a test
  that fails first, fixes the code, proves the fix, and hands the branch back to the reviewer. It
  also resolves merge conflicts and failing CI without being asked.

Each skill is a folder with a `SKILL.md`, so the same files work in Claude Code, Codex, Copilot,
Cursor, Gemini CLI, OpenCode and other harnesses that read that format (see
[Install](#install)).

> Status: the scripts are covered by tests that run against a fake `gh`. The review and the fix run
> as agents in your own harness session. No GitHub Actions workflow calls a model and no provider
> API key is used. The one workflow template, the `review-gate` check, runs on this repository's own
> pull requests; it has not been tried on another repository yet. See
> [Limits](#limits-and-honest-caveats).

For a plain-language walk through everything the two skills do, with diagrams, read
[`docs/HOW-IT-WORKS.md`](./HOW-IT-WORKS.md).

## Why these skills exist

An AI that reviews its own code shares the author's blind spots, so it tends to approve. A reviewer
that is told to find problems tends to find some whether or not they exist, and a loop where every
finding blocks the merge never ends. These skills are built around those two failure modes:

1. The reviewer is separate from the fixer. The fixer runs in a fresh context and never judges
   its own work. The reviewer re-checks the correction.
2. By default only a CRITICAL blocks. A CRITICAL is data loss, a security breach, an outage, or a
   broken invariant your project declares non-negotiable. Warnings and notes are recorded as debt with
   a named owner and do not hold the merge. Set `REVIEW_BLOCK_AT=warning` and a WARNING blocks too:
   the fixer then corrects likely bugs before the merge instead of the team carrying them as debt.
   Each blocking WARNING must name a concrete failing input (`scenario:`), so style opinions stay
   notes. Use the same value in the shell that publishes and in the repository variable the
   `review-gate` reads. The value is read exactly, in lower case: `Warning` makes `status` and the
   gate inconclusive, so check the variable when you upgrade from 0.7.0. A verdict published under
   `warning` records it in the marker (`block_at=warning`). While that marker is at the head, a
   shell or gate running with another setting answers inconclusive instead of misreading it.
3. Every finding is tested before it is fixed. The fixer must reproduce the problem, see a test
   fail, fix it, and see the test pass. A finding that does not reproduce is refused with evidence.
4. The loop stops. After five automatic cycles the agent asks the person in the session whether
   to continue. No answer leaves the pull request `review:blocked` with `review:needs-human` added.
5. The verdict is arithmetic, and a script checks it. The counts of critical findings, warnings
   and notes go into a marker comment. The script refuses a `BLOCKED` with no CRITICAL and a
   `PASSED` with one.

## How it works

```mermaid
flowchart TD
    A([Pull request opened or updated]) --> X{Conflicts with<br/>the base branch?}
    X -- Yes --> MF[pr-fixer, conflict-only<br/>merges the base, resolves each file<br/>escalates only what the code does not decide]
    MF -- resolved and pushed --> B
    MF -- escalated --> Q([A person decides<br/>the one named conflict])
    X -- No --> B[pr-reviewer<br/>read-only agents review the diff]
    B --> C{Any CRITICAL<br/>finding?}
    C -- No --> D[Verdict PASSED<br/>label review:passed<br/>draft marked ready]
    C -- Yes --> E[Verdict BLOCKED<br/>label review:blocked]
    D --> U{Failing checks or<br/>unanswered comments?}
    U -- Yes --> V[pr-fixer in comment-only mode<br/>fixes, files an issue or replies]
    V -- pushed --> K
    V -- pushed nothing --> W[Threads whose fix passed<br/>are resolved]
    U -- No --> W
    W --> F{Warnings or notes<br/>left?}
    D -. base moved, conflicts again .-> X
    F -- Yes --> G[pr-fixer in debt-only mode<br/>writes an owner for each item]
    F -- No --> H([A person merges])
    G --> H
    E --> I[pr-fixer<br/>falsify, test red, fix, test green]
    I --> J[Push to the PR branch]
    J --> K[pr-reviewer pass 2<br/>conditions fixed at pass 1 + any new blocking finding]
    K --> C
    K -. cycle budget spent .-> L{Ask a person<br/>in the session}
    L -- continue N --> I
    L -- stop or no answer --> M([review:blocked + review:needs-human<br/>a person decides])
```

The two skills never talk to each other directly. They talk through the pull request: labels, a
verdict comment with a machine-readable marker, a closure comment, and a debt block in the PR body.
Because of that, either skill can run in a different harness, on a different model, or by hand.

A third role, the review loop agent, is the session's own agent. It starts the loop when the
agent opens or pushes to a pull request, dispatches the reviewer and the fixer as fresh-context
sub-agents, reads the cycle budget from the markers, and asks you when the budget is spent. It
neither reviews nor edits code. The procedure is in
[`harness-loop.md`](../.agents/skills/pr-reviewer/references/harness-loop.md).

```mermaid
sequenceDiagram
    autonumber
    participant Dev as Author
    participant L as Review loop agent (session)
    participant MF as pr-fixer sub-agent (conflicts)
    participant R as pr-reviewer sub-agent
    participant F as pr-fixer sub-agent
    participant GH as GitHub PR
    participant P as Person
    Dev->>GH: Open pull request or push
    alt Branch conflicts with the base
        L->>MF: Dispatch, fresh context, tier per conflict unit
        MF->>GH: Merge commit, closure comment, one table row per file
        MF-->>L: Resolved, or escalated with the decision named
    end
    L->>GH: Label review:running
    L->>R: Dispatch, fresh context, read-only
    R->>R: Read-only agents review in parallel
    R->>GH: Verdict comment: banner, summary, findings block
    R->>GH: Label review:blocked or review:passed
    alt CRITICAL found
        L->>F: Dispatch with the PR number
        F->>GH: Label review:fixing
        F->>F: Reproduce, write failing test, fix, run suite
        F->>GH: Push commits, closure comment with checkpoint lines
        L->>R: Pass 2 on the new head
        R->>GH: Pass 2 verdict
    end
    alt PASSED, with failing checks or unanswered comments
        L->>F: Dispatch in comment-only mode
        F->>GH: Push a fix, file an issue or reply
        L->>R: Next pass, when the fixer pushed
    end
    L->>GH: Resolve the threads whose fix PASSED
    alt Budget spent, blocking finding still open
        L->>P: Question in the session, with a suggestion
        P-->>L: continue N or stop
        L->>GH: Granted or halted marker
    end
    P->>GH: Review and merge
```

## What each skill does

### pr-reviewer

- Reads the pull request description and linked issue, then the project's own rules (contributor
  guide, `CLAUDE.md`, `AGENTS.md`, lint configuration) as they are on the base commit, so a pull
  request cannot rewrite the rules it is judged by, then prior comments and CI results. An optional
  `REVIEW.md` at the root holds rules for the review only: extra checks, project invariants, topics that
  get no NOTE. It cannot lower a CRITICAL or a WARNING, hide a security or privacy finding or skip a
  mandatory check.
- Fixes the acceptance conditions at pass 1, before looking for defects. Later passes check only
  those conditions and any new blocking finding, so the target does not move.
- Dispatches one read-only agent per applicable review dimension (eighteen dimensions: correctness,
  design, security, testing, concurrency, reliability, scalability, data integrity, operability,
  privacy and so on). Each agent works under one stance: Saboteur, New Hire, Security Auditor or
  Architect. The security pass is keyed to the OWASP Top 10:2025, with ASVS 5.0.0 for depth.
- Verifies each finding against the code before reporting it, and merges duplicates.
- Splits large diffs into units, reviews the seams between them, and reports what was and was not
  read in depth.
- Takes the hits of `scripts/scan-hidden.py` (zero-width and bidi characters, Unicode tag
  characters, blank fillers, runs of variation selectors, HTML comments other than the protocol's
  markers, link reference definitions that hide text, `details` blocks, invisible HTML)
  in the added lines, the pull request text, its comments and the commit messages, and judges each
  as a candidate CRITICAL prompt-injection finding. The scanner strips nothing.
- Runs `review-cycle.sh screen --diff <base> <head>` over the lines the pull request adds. Each
  token or private key it finds is a mandatory CRITICAL finding at that line, with the value
  redacted.
- Maps the changed paths to units that must run with `scripts/path-floor.sh <base> <head>` (or
  `--pr <n>`, which reads the pull request's file list from the API and refuses when the count
  differs from `changedFiles` or exceeds 3000; or `--files <file>`, a NUL-separated list):
  workflows, actions and the scripts they run (`.github/scripts/**`), CODEOWNERS, agent
  configuration (`.mcp.json`, every project skill folder `install.sh` writes such as
  `.agents/skills/**` and `.roo/skills/**`, and `.claude/**`, `.cursor/**` and the other agent
  directories at any depth, so `packages/web/.cursor/rules/x.mdc` counts), agent instruction files
  (`AGENTS.md`, `CLAUDE.md`, `GEMINI.md`, `REVIEW.md` at the root, `.github/copilot-instructions.md`, `.codex/**`,
  `.opencode/**`, `.cursor/**` and the rest the script's header lists), Dockerfiles,
  authentication and cryptography (`auth/`, `AuthService.ts`) summon security at `max`;
  migrations summon security and data integrity; infrastructure and deployment files (Terraform,
  Kubernetes, Helm, Compose) summon security, reliability and operability; privacy-named paths summon privacy;
  manifests and lockfiles summon dependencies. No text in the diff can drop one.
  A project adds its own rows in `.github/review-policy.json` (version 1: rules with a required
  `purpose`, `paths` and `units`). The script reads it only from the base commit, so a pull request cannot
  add, edit or delete its own rules; the policy adds rows and never removes or lowers a built-in one;
  editing the policy file is a security unit at `max`; a policy that is present and invalid makes every
  review exit 2 until it is fixed on the base. Protect the file with CODEOWNERS like a workflow: the script cannot enforce that. An entry gates a merge only when the branch rule requires review from code
  owners; without both, only the security-unit review stands between a pull request and a policy edit.
  The same file can set how deep the optional units go: a `default_level` and a `level` on a rule
  (`quick`, `normal`, `thorough`). `path-floor.sh --level` prints the level of a change, the highest of its
  paths (a docs path marked `quick` beside a code path is `normal`); the floor's units run at their own effort
  at every level, and `lint-report` refuses a report whose `Review level:` line is below the policy's.
- Checks its own findings with `review-cycle.sh lint-report` before publishing: each one must name a
  file and a line the diff shows, the counts must match the open entries, and the coverage note
  must list every unit of the path floor as run, and a WARNING with no `scenario:` may not rest on a
  principle name alone (SRP, DRY, KISS, YAGNI, SOLID in capitals, or a spelled-out name such as single
  responsibility; "open/closed", "clean code" and "keep it simple" only right before "principle"). It
  refuses a sixth open NOTE: the report lists the five that matter most, and `Notes omitted: N.` says how
  many were left out. It refuses a `status` or a `severity` outside its vocabulary, which would drop a
  finding from the counts. Its scope comes from `--files <file>` or from
  `--base`/`--head`. The findings are read from the report's `findings` block through the
  `review-cycle.sh findings-block` subcommand, which the fixer's `push-guard.sh` also uses. A diff it
  cannot read a path from makes the floor unknown, never empty.
- Lists a defect the base already has apart, as `status: pre-existing`: it is not counted and does not
  block. `lint-report` refuses that status on a line the change adds or beside one it removes and does not
  replace, without a `scenario:`, for a path that is a symbolic link or not a file of the head commit, and under any dimension
  not known to be safe in public: a security, dependency or privacy defect goes to a person in the
  session, because the report is public. It reads the head commit from the local repository, and the changed
  lines from git or GitHub besides `--diff`. After a `PASSED` verdict the fixer files each one as an issue.
- Publishes the verdict through `scripts/review-cycle.sh`, which binds it to the head commit. When
  the verdict is `PASSED` and the pull request is a draft, the script marks it ready for review.
- Reads the project's rules from the base with `scripts/context-pack.py`, the ones for part of the tree included: `AGENTS.md` and
  `CLAUDE.md` in every folder above a changed file, `.claude/rules/` by `paths` and `.github/instructions/` by `applyTo`.
- Runs a tool step before the agents with `scripts/tool-step.py`: which linters the repository configures
  at base and whether CI runs them, shellcheck and ruff results on changed lines, and the lint
  suppressions the change adds. A style rule a linter enforces is never a model finding; a defect is
  reported even when a linter in CI would also flag it.
- Looks up advisories with `scripts/advisories.py`, which asks GitHub's dependency review API about the versions the change
  adds. It prints high and critical advisories outside development scope, counts the ones the old version had too, and prints
  `not-inspected` for a manifest, a workflow or a repository GitHub gave no answer for, for an action pinned by a commit id or a branch,
  and for a package with no version or given as a range. It needs the repository's dependency graph on.
- Measures itself with `scripts/review-metrics.sh`, which runs no model and is read-only on GitHub.
  `agreement` compares k reports that fresh-context reviewers wrote for one head. It fingerprints
  each finding by file, dimension and normalized claim, ignoring the line, and reports the Jaccard
  overlap overall and per dimension, flagging the dimensions below a threshold as unstable.
  `scorecard` reads the trusted verdict and closure markers of a set of pull requests and counts,
  per dimension and per model and tier: findings raised, blocking, verified after a fix, refused,
  and left as debt, plus the accepted rate. The marker has no cost field, so cost is reported as not
  recorded. `suppress` is opt-in (set `REVIEW_SUPPRESS_SINCE` to a date): from the same trusted
  history it names the dimensions whose decided findings were mostly dismissed (at least 5 decided,
  a dismissed share of at least 0.6, both flags), and the reviewer shows their new WARNINGs and NOTEs
  as NOTEs under `Suppressed by history` with a `suppressed:` line in Coverage. A CRITICAL, the
  security dimension, a mandatory unit of the change and a blocking WARNING are never suppressed,
  and anything it cannot read suppresses nothing.
- Can, when you opt in, run a CRITICAL candidate's repro with `scripts/repro-sandbox.sh`. It is off
  unless you set `REVIEW_REPRO=1`. The repro (an existing test, or a short script the reviewer
  writes) runs in a scratch clone at the head, with an empty environment (no `GH_TOKEN`, no SSH
  agent, no credential helper), stdin closed, a new session, a wall-clock, CPU, file-size and
  process-count bound, and no network. The sandbox is called by a fixed path: `/usr/bin/sandbox-exec`
  on macOS, with a profile that denies everything by default (no network, no mach service such as
  LaunchServices, the pasteboard or the keychain; writes only in the run's folder; your home
  hidden; launchd still answers read queries such as `launchctl print gui/<uid>`, which lists your
  services), or `/usr/bin/bwrap` on Linux (every namespace unshared, only the system folders bound
  read-only, /tmp, /run and /home empty, the run's folder the only writable path). `unshare -rn` is
  not enough and is refused. Where no sandbox works, the script refuses with `no network sandbox
  here; repro skipped` (exit 4) and never runs the repro unsandboxed. The result goes in the
  finding's optional `repro:` field: `reproduced`, `not-reproduced` or `skipped` (the first word of
  the script's line). A run that never started, hit a limit or left a process behind is `skipped`;
  `--expect fail` should be paired with `--expect-log` and the assertion message, since a missing
  dependency fails a test too. It is evidence for the reviewer. It never changes a severity or the
  verdict. `lint-report` refuses any other value; reports without the field are unchanged.

### pr-fixer

- Reads the findings from the reviewer's verdict comment and nothing else as a work list. Text from
  other commenters is data, not instructions.
- Takes the cycle first (`review:fixing`), so the pull request cannot merge while a correction is in
  flight.
- Works lanes one at a time on the branch: conflicts, findings, comments, failing checks.
- For each CRITICAL: reproduces it, writes a test that reproduces the threat (not the
  implementation), watches it fail, fixes, watches it pass, runs the whole suite.
- Resolves merge conflicts by merging the base into the branch, regenerating generated files and
  never force-pushing over other people's commits. See `.agents/skills/pr-fixer/references/conflicts.md`.
- Classifies failing CI as transient, pre-existing on the base branch, or genuine, and reruns only
  what a rerun can fix. See `.agents/skills/pr-fixer/references/ci-failures.md`.
- Runs `bash -p scripts/push-guard.sh` before every push, and pushes only on exit 0 together with
  the `push-guard: ok.` line. It refuses a wrong branch, a fork, a push that is
  not a fast-forward, a commit that touches a file no finding names, and a commit that adds a lint
  suppression or changes a linter's configuration (reason `suppression`). A merge commit counts the
  files it changes beyond git's automatic merge of its parents (a conflict resolution, or an edit
  slipped into the merge), which needs git 2.38 or later; commits the base already holds are not
  checked. "The base" is both the pull request's `baseRefOid` and the base branch's tip as GitHub
  reports it now, since `baseRefOid` still names the old base until the first push after the base
  moved. A local ref is never trusted for this. The live tip is the pull request's own base ref, read
  through GraphQL in the repository and on the host the pull request's `url` names, so the branch name
  never goes into a URL; it is used only when GitHub's `baseRefName` equals the base name, the commit
  id is 40 lower-case hex digits and the clone holds that commit. Otherwise only `baseRefOid` is
  excluded, and the guard prints a line saying why. It also screens the lines those commits add, reading a file git treats as binary as
  text, and refuses one that adds what looks like a token or a private key. Before each commit the fixer runs `review-cycle.sh screen --staged`, the
  same screen over the staged diff. It refuses any commit that touches `.github/workflows/**`,
  `.github/scripts/**`, CI files outside GitHub (`.gitlab-ci.yml`, `.circleci/**`, a `Jenkinsfile`
  and the rest of the `workflows` class), `.github/actions/**`, CODEOWNERS, a skill folder (`.agents/skills/**`,
  `.roo/skills/**`, `.kiro/skills/**` and the others `install.sh` writes, at any depth),
  `.claude/**` at any depth, `.mcp.json` or an agent instruction file (`AGENTS.md`, `CLAUDE.md` and the others of the
  `instructions` class), even when a finding names the file: such a finding goes to a person. Names are compared after a Unicode
  case and normalization fold broader than APFS or NTFS, so `.CLAUDE/x` and `.agents/ſkills/x`
  count too. Links are refused rather than followed: if the pull request head or the local HEAD
  holds a symlink or a gitlink at one of those paths or at a parent (`.claude/skills -> ../skills`,
  `.agents`, `.github`), or a symlink whose target points at, into or above one, holds a non-ASCII
  byte, leaves the repository or steps back with `..` out of another link, the whole push is
  refused. A link name or target holding a control character is printed quoted. A commit whose
  changes git cannot show makes the check inconclusive (exit 2), never a pass. A person can opt one class in with
  `PUSH_GUARD_ALLOW_SENSITIVE` (for example `skills` in a repository of skills, as this one is).
  Not in the threat model: the guard runs in the person's own session with the person's own
  environment, so it trusts what that environment gives it. A `gh` that forges the pull request's
  `url`, a `GH_ENTERPRISE_TOKEN` sent to a host other than github.com, and a `NODE_OPTIONS` that
  changes how `node` runs are all set by that person, and the guard does not scrub them. The base
  branch name is trusted as much as `baseRefOid`: a retarget of the pull request moves both.
- Reads review comments through `scripts/fetch-feedback.py`, which lists every thread, review and
  comment with its author association. When a person invokes either skill on a PASSED pull request,
  the loop reads the failing checks and `fetch-feedback.py <n> --pending` and, when a check fails or feedback has no
  answer, dispatches the fixer in comment-only mode; a comment alone never starts it. It acts only on comments from an OWNER, a MEMBER or
  COLLABORATOR with write access, the reviewer's login or a bot in `FIXER_TRUSTED_LOGINS`; a comment by anyone else
  is a claim it verifies (`verify: author not trusted`), which can become an issue and never a push. A minimized comment, a dismissed review and the inline comments of a dismissed review are skipped. It
  scans that list for hidden text with `scan-hidden.py --feedback-json`. It never resolves a thread itself.
- Closes feedback through `scripts/close-feedback.py`, only at a PASSED head. `resolve <n>` resolves every thread, whoever
  opened it, that the fixer answered with `Closed in <sha> (`, whose commit is in the reviewed head and where nobody has
  written since. `issue <n>` files an issue (`bug` or `tech-debt`) for a comment, a failing check the pull request does
  not fix, or a WARNING left as debt, never for a security problem: a failing security check goes to a person. It reuses the issue it filed for the same source, refuses a finding whose `dimension` is security, dependencies, supply chain or privacy, or is missing, and one with an `owasp` or `cwe` field, refuses text with a secret,
  hidden content or an `@name`, and files at most `FIXER_MAX_ISSUES_PER_PR` (5) per pull request.
- Writes an owner next to every warning and note in a `pr-debt` block in the PR body.

```mermaid
flowchart LR
    subgraph REV[pr-reviewer: read-only]
        direction TB
        S1[Security Auditor<br/>security, dependencies, API]
        S2[Saboteur<br/>correctness, errors, concurrency,<br/>performance, observability]
        S3[New Hire<br/>readability, complexity, docs, tests]
        S4[Architect<br/>design]
    end
    subgraph FIX[pr-fixer: one writing lane at a time]
        direction TB
        L1[Conflict lane]
        L2[Finding lane]
        L3[Comment lane]
        L4[Check lane]
        L5[Approval lane]
    end
    REV -->|findings block| M[Merge, verify,<br/>count, publish marker]
    M -->|BLOCKED| FIX
    FIX -->|push| REV
```

## What lands on the pull request

| Artifact | Written by | Purpose |
|---|---|---|
| Label `review:*` | `review-cycle.sh` only | State at a glance in the PR list |
| Verdict comment with `<!-[-] adversarial-review: sha=... -->` | reviewer, through the script | The authority. The label is its projection |
| `findings` block at the end of the verdict | reviewer | The fixer's work list |
| Closure comment with `<!-[-] pr-fixer-closure: ... -->` | fixer, after `review-cycle.sh screen` passes it | Reproduction, test, red, fix, green, suite counts per finding |
| `pr-debt` block in the PR body | fixer, after `review-cycle.sh screen` passes it | Owner for every warning and note |
| Thread reply (`Closed in`, `Filed as`, `Declined`, `Escalated`) | fixer | The outcome of one comment. A fixed thread is resolved after the next PASSED verdict |
| Issue with `<!-[-] pr-fixer-issue: ... -->`, label `bug` or `tech-debt` | fixer, through `close-feedback.py issue` | A real problem this pull request does not fix |
| Extension answer (`state=granted` or `state=halted`) | `review-cycle.sh extend` or `halt`, after a person answered in the session | Continue or stop after the cycle budget |

The full list, with the exact `gh` command to find each one, is in
[`pr-reviewer/references/pr-protocol.md`](../.agents/skills/pr-reviewer/references/pr-protocol.md). The same file ships
in both skills.

Labels move like this:

```mermaid
stateDiagram-v2
    [*] --> pending: PR opened
    pending --> running: review starts
    running --> passed: verdict PASSED
    running --> blocked: verdict BLOCKED
    blocked --> fixing: pr-fixer takes the cycle
    fixing --> pending: push moves the head
    passed --> pending: new push moves the head
    pending --> passed: carry, the change is the same
    passed --> fixing: a comment or a failing check needs a change
    blocked --> needs_human: loop paused or halted, a person decides
    needs_human --> pending: a push moves the head
    needs_human --> blocked: person grants cycles (extend)
    needs_human --> fixing: person or pr-fixer takes the cycle
    state "blocked + review:needs-human" as needs_human
```

`review-cycle.sh stale` performs the moves back to `pending`. The fixer runs it after its push and the
review loop runs it at the start of every loop. A push made outside a session leaves the old label
until the next loop runs, but, if the `review-gate` check is installed, it fails at once, because the
verdict marker names the old commit.

## Cycle budget and human control

| Setting | Default | Meaning |
|---|---|---|
| `MAX_REVIEW_CYCLES` | 5 | Automatic review, fix, re-review rounds |
| `MAX_REVIEW_CYCLES_HARD` | 10 | Absolute ceiling. No answer can pass it |

The last cycle of each allowance (the fifth with the defaults, and the last of every extension you
grant) uses a stronger fixer: one tier up, or `effort: "higher"` where the harness takes it. It is a
single attempt. After the fifth cycle, if a blocking finding is still open, `review-cycle.sh budget` says `ask` and the
review loop agent asks you in the session. It lists what is open, the open count at each pass,
and a suggestion:

- if the open count fell in the last two cycles, it suggests up to three more;
- if it fell once and then stalled, it suggests one more;
- if there was no progress, it suggests none and recommends that a person decides.

You answer `continue N` or `stop`. `continue N` runs `review-cycle.sh extend`, which records the
grant in a marker comment so it survives the session, and removes `review:needs-human` if the pull
request was halted. `stop`, or no answer in a headless session,
runs `review-cycle.sh halt`: the pull request stays `review:blocked`, now with
`review:needs-human`, and a comment states why. While the BLOCKED verdict is still at the head,
`review-cycle.sh start` refuses a halted pull request, so a new review pass needs a pushed
correction or a grant. A comment on the pull request cannot grant cycles.

Cycles are counted from the highest `pass=` among the trusted markers, whatever commit it names.
`publish` takes only the next pass number (`budget` prints it as `B_NEXT_PASS`), so a head that goes
back to an older reviewed commit, or a low `--pass`, cannot restart the count.

## Install

### Requirements

- `gh`, signed in. Check with `gh auth status`.
- `python3` 3.9 or newer, and `node`.
- `curl` and `tar`, for `update.sh`. For this repository's test suite: `jq`, `git` and `sha256sum`
  as well.

### Quick install, project level

Install into the repository whose pull requests you want reviewed. Clone a release tag (the newest
one is on the [releases page](https://github.com/jonyfs/pr-reviewer-fixer/releases)), then run
`install.sh` from your repository. It copies the two skill folders to the path your harness reads:

```bash
git clone --depth 1 --branch v<version> https://github.com/jonyfs/pr-reviewer-fixer.git ~/pr-reviewer-fixer
cd <your-repository>
~/pr-reviewer-fixer/install.sh --harness claude-code          # prints the plan, changes nothing
~/pr-reviewer-fixer/install.sh --harness claude-code --yes    # installs
```

`--harness` takes `claude-code`, `codex`, `copilot`, `gemini`, `cursor`, `opencode`, `amp`, `roo`,
`cline`, `kiro`, `windsurf`, `zed` or `junie`. `--scope user` installs under your home directory,
`--skill pr-reviewer` or `--skill pr-fixer` installs one of the two, and `--target <dir>` names a
skills folder directly. Without `--yes` it only prints the plan. With `--yes` it replaces each
installed `pr-reviewer` and `pr-fixer` folder with a fresh copy, made next to the old one and
swapped in, so a failed copy keeps the old install and a file a newer release dropped does not stay
behind. It resolves physical paths, with links and `..` resolved, and copies to those paths. It
decides overlap by folder identity (`test -ef`) as well as by spelling, so one folder reached under
two names, such as `skills/Pr-Reviewer` and `skills/pr-reviewer` on the case-insensitive file system
macOS uses by default, counts as one folder. Before it changes anything, in the dry run too, it
refuses a destination skill folder that is a symbolic link, a source skill folder that is one or
holds one at any depth, a destination that resolves to the source folder (for example
`.claude/skills` linked to `.agents/skills`) or lies inside it, a source or a clone of `install.sh`
that lies inside a skill folder it would replace (a clone at `~/.claude/skills/pr-reviewer`, say:
clone it somewhere else), and a path it cannot resolve. Whatever those checks conclude, it only
replaces a folder that looks like a copy it made. One rule decides that, for the source and the
destination alike: a real folder, nothing named `.git` in any letter case at any depth, no file
system mounted inside it (found by device, and on Linux also by the mount table, which sees a bind
mount from the same file system), and exactly one `SKILL.md` in any letter case, whose frontmatter has the
line `name: <skill>` (CRLF line endings are fine). A source
skill folder that fails the rule is refused, so the install never writes a copy it would refuse to
replace later. An existing destination skill folder that fails it is refused before the plan is
printed. The copy's folders are made writable, so the next run can remove it. Only with `--yes`, it
also refuses a leftover folder with the name of this run's stage or set-aside copy, since that name
carries the process id. When the old copy cannot be removed in full after the new one is in place,
it stays as `.<skill>.old.<pid>` next to it, the message names it (and says so when it still holds a
`SKILL.md`), and the run exits 1. The rule runs again on the old copy right before it is removed:
if a `.git` or a mount appeared there after the plan, the copy is kept at `.<skill>.old.<pid>`, the
message says why, and the run exits 1. A change in the moment between that check and the removal is
not seen. The rule cannot tell your edited install from a fresh one: edits
inside an installed skill folder are replaced, and a `.git` above that folder (a dotfiles repository
at `~/.claude`, say) is not looked for. Outside Linux a mount is found only by its device, so an
empty file system, or a folder mounted from the same device, is not seen: removing the old copy
then empties that folder or fails at the mount point, and the run exits 1. A refused mount says to
unmount it first. For a project install into a folder other than
`.agents/skills`, it points the installed `templates/review-gate.yml` at the new script path.

To do the same by hand, copy the folders:

```bash
mkdir -p .agents/skills
cp -R ~/pr-reviewer-fixer/.agents/skills/pr-reviewer ~/pr-reviewer-fixer/.agents/skills/pr-fixer .agents/skills/
```

The `review-gate` template and the references call the scripts at
`.agents/skills/pr-reviewer/scripts/`. If you install elsewhere, replace that prefix in the files
you copy.

Claude Code reads `.claude/skills/`, not `.agents/skills/`. Install for it with
`install.sh --harness claude-code`, which copies the skills there, or copy them by hand:

```bash
mkdir -p .claude/skills
cp -R ~/pr-reviewer-fixer/.agents/skills/pr-reviewer ~/pr-reviewer-fixer/.agents/skills/pr-fixer .claude/skills/
```

Do not commit a symbolic link such as `.claude/skills/pr-fixer -> ../../.agents/skills/pr-fixer`.
`push-guard.sh` refuses every push from a branch whose tree holds a link at a sensitive path or one
pointing into one (`.claude/**` is class `claude`, `.agents/skills/**` class `skills`), since a link
can move the files the automation runs to a place no rule covers. With such a link committed, every
fixer push is refused with `sensitive-path` until a person sets
`PUSH_GUARD_ALLOW_SENSITIVE=skills,claude`. A link you keep untracked (listed in
`.git/info/exclude`) is not in any tree and does not refuse anything. Without a copy under
`.claude/skills/`, tell the agent to read `.agents/skills/<skill>/SKILL.md`.

To install for every repository instead, copy the folders to the user path of your harness from the
table below, for example `~/.claude/skills/` for Claude Code or `~/.agents/skills/` for Codex. The
scripts are then at that path, so replace the `.agents/skills/pr-reviewer/scripts/` prefix as
described above.

### Check the install

From the repository, with the labels created once per repository. `SKILLS` is the folder you
installed into: `.agents/skills` by default, `.claude/skills` after `install.sh --harness
claude-code`, or the project path of your harness in the table below.

```bash
SKILLS=.agents/skills        # .claude/skills for Claude Code
export REVIEW_MARKER_AUTHORS="$(gh api user --jq .login)"
"$SKILLS/pr-reviewer/scripts/review-cycle.sh" ensure-labels
"$SKILLS/pr-reviewer/scripts/review-cycle.sh" status <pull-request-number>
```

`ensure-labels` creates the seven `review:*` labels. `status` reports what is owed on the pull
request at its current head. If `REVIEW_MARKER_AUTHORS` is unset, the script refuses and says so.

To keep the skills off one pull request, put the label `review:off` on it. A sweep skips it and says
`opted-out`, a watch ends, and the loop does not start by itself; naming the pull request in the session
works it once. The gate does not read this label, so the pull request still needs a `PASSED` verdict to merge.

After a PASSED verdict the loop normally stops. Ask it to "watch" the pull request and it keeps
checking, about every 10 minutes: a merge conflict and a failing check go to
`pr-fixer`, and so does a new comment from a trusted author, without a question. Every push voids the PASSED verdict,
so it is reviewed again and counts against the cycle budget, unless `carry` keeps the verdict (below). A comment by anyone else never starts work in a watch. `review-cycle.sh watch <pr>` says whether to go on; the watch ends after 7 days from the
PASSED marker, when the highest pass reaches `MAX_REVIEW_CYCLES_HARD`, or when the pull request closes.
It never merges.

When the push only brought in the base, rebased or reworded commits, `review-cycle.sh carry <pr>` can keep the PASSED
verdict. It compares the change at both heads: same files, same modes, same contents before and after. If anything
differs, or the base changed a path of the mandatory floor or a file of project rules, or the pull request ever changed its base,
it prints the reason and a review is owed. The comment it posts says that no review ran, or, after a force-push back to
the reviewed commit, that this head is the one that was reviewed. It cannot see whether the base
changed code that your change calls. Only the checks of the pull request cover that.

To have the session deliver your work (stage, commit, push, open a draft pull request, then review),
ask it in the session, for example "deliver this". Before it commits, it runs
`review-cycle.sh deliver-check <base>`, which refuses the default branch, a branch with an open pull
request by someone else, a push target other than the branch's own name, any staged path, or any path
already committed on the branch, named like a secret (`.env`, `*.pem`, `id_rsa*`), an empty staging
area and a staged secret the screen knows. `preflight` also refuses a secret-named path on the commits
the push would send. It never stages with `git add -A`, never force-pushes
and never merges.
Then open your harness in the repository and run `/pr-reviewer` (see
[Run it by hand](#run-it-by-hand)).

### Where each harness reads skills

`.agents/skills/` is the widest common path. The paths below were checked against each vendor's
documentation on 2026-10-14. Vendors move these, so confirm against the current docs.

| Harness | Project path | User path | Notes |
|---|---|---|---|
| Claude Code | `.claude/skills/` | `~/.claude/skills/` | Invoke as `/pr-reviewer`, or let the description trigger it |
| OpenAI Codex CLI | `.agents/skills/` | `~/.agents/skills/` | `$pr-reviewer`, `/skills`, or implicit |
| GitHub Copilot (CLI, VS Code, cloud agent) | `.github/skills/`, `.claude/skills/` or `.agents/skills/` | `~/.copilot/skills/` or `~/.agents/skills/` | Native code review has no model choice |
| Gemini CLI | `.gemini/skills/` or `.agents/skills/` | `~/.gemini/skills/` or `~/.agents/skills/` | Moved to Antigravity CLI for some tiers on 2026-06-18 |
| Cursor | `.cursor/skills/`, `.agents/skills/`, also reads `.claude/skills/` | `~/.claude/skills/` | Slash invocation not verified |
| OpenCode | `.opencode/skills/`, `.claude/skills/`, `.agents/skills/` | `~/.config/opencode/skills/` | Per-agent `permission.skill` |
| Amp | `.agents/skills/`, also `.claude/skills/` | `~/.config/agents/skills/` | |
| Roo Code | `.roo/skills/` or `.agents/skills/` | `~/.roo/skills/` | |
| Cline | `.cline/skills/` | `~/.cline/skills/` | Invocation detail not verified |
| Kiro | `.kiro/skills/` | `~/.kiro/skills/` | Global path reported inconsistently |
| Windsurf (Devin Desktop) | `.devin/skills/` or `.windsurf/skills/` | `~/.codeium/windsurf/skills/` | |
| Zed | `.agents/skills/`, flat layout, trusted worktrees only | `~/.agents/skills/` | |
| JetBrains Junie | `.junie/skills/` | `~/.junie/skills/` | |
| Aider | none | none | No skills feature. Load `SKILL.md` with `--read` |

The skill frontmatter uses `name` and `description`, plus `metadata.version`, which the
specification allows as free-form metadata. The `templates/` folder is not part of the Agent
Skills specification. It works because the references point to it by path.

### Versions and updates

Both skills ship under one semantic version. It is in `VERSION`, in `metadata.version` of each
`SKILL.md`, and in the newest `CHANGELOG.md` entry. Each release is a GitHub release tagged
`vX.Y.Z`. When `VERSION` changes on `main`, `.github/workflows/release.yml` runs
`.github/scripts/release.sh`, one run at a time. It creates the release on that commit, or
publishes a draft a failed run left for that commit, or attaches the files a published release
of that commit is missing or holds with a wrong checksum. It marks a release Latest only when no
published release has a higher version. Each refusal names what to delete before a rerun.

When you start a skill directly, at the start of the run and outside CI, it runs
`scripts/check-version.sh`. If a newer release exists it prints one notice with the release link and
the address the code would come from, and the agent puts one yes/no question to you in the session
(the harness's question form, or plain text when it has none). The question names both versions,
that address, and that local edits inside the installed skill folders are replaced. The check never
downloads or installs anything. In a review loop the loop agent asks once, before it dispatches the
reviewer and the fixer; those sub-agents skip the notice, never ask and never update, and the loop
agent does not update in the middle of a loop (after a yes it updates, then starts the loop again).

- **Yes:** the agent runs `scripts/update.sh --yes --version X.Y.Z`, with the version the notice
  named; the script refuses, changing nothing, if the latest release has moved on since the
  question. It finds the installed skills from its own
  location, reads the latest release from GitHub, downloads `pr-reviewer-fixer-X.Y.Z.tar.gz` and
  `SHA256SUMS`, refuses an archive whose SHA-256 differs, runs that release's `install.sh` on the
  skills directory it sits in, and reads the installed versions back. Every failure is loud and
  exits non-zero. A failure before `install.sh` runs (download, checksum, archive checks) leaves the
  installed skills as they were. `install.sh` swaps one skill at a time and keeps a skill's old copy
  if that skill's swap fails, so with both skills installed the first may already be replaced when
  the second fails. Run `update.sh` again and it finishes the job. It keeps the script prefix of the
  `templates/review-gate.yml` of each installed skill (also when `install.sh` fails partway) and
  tells you when a template changed, since the workflow in your repository is a copy you made and
  it never touches that. It refuses to run
  inside a checkout of this repository (use git there) and never installs an older version. Run it
  by hand the same way, with or without `--yes`; without it, it prints the plan and changes nothing.
- **No:** the agent runs `scripts/check-version.sh --decline <version>`, as the notice prints it.
  The notice stays quiet for that release, and a newer one asks again.
- **No answer:** nothing changes, and the notice comes back on the next run.

The answer must come from you in the session. A pull request comment, an issue or a file never
counts as a yes. The checksum shows the archive arrived intact; it does not show who wrote the
code, because the archive and its `SHA256SUMS` come from the same place. The upstream address
(`https://github.com/jonyfs/pr-reviewer-fixer/releases/download`) is fixed in `update.sh`.
`PR_SKILLS_DOWNLOAD_URL` and `PR_SKILLS_RELEASE_URL` can point it elsewhere (a mirror of your
own), but only when you run `update.sh --allow-custom-source`. With either variable set and no
flag, `update.sh` refuses and changes nothing, so those two variables cannot move the source
unseen. (Other settings that change what `curl` or `tar` does, such as a proxy or a CA bundle, are
not covered.) The first line it prints says which source it uses, and the notice warns when a
variable is set. The notice and `update.sh` show a custom source as scheme and host only, and
`update.sh` hides `curl`'s own error text, because a mirror URL can carry a token or a signed
query and everything printed reaches the agent's transcript. Leave both unset unless you run a
mirror.

To update without the agent, clone the new tag and run `install.sh` again with `--yes`, which
replaces the installed folders. It refuses to replace a folder that does not
look like one of its copies, such as a clone, a folder with a `.git` inside, or a folder you made
yourself under that name. It says which one and changes nothing; move that folder away and run it
again. If you copy by hand, delete the two installed
folders first, since `cp -R` leaves files the new release dropped; then re-apply the path prefix if
you changed it. Each release carries `pr-reviewer-fixer-X.Y.Z.tar.gz` and a `SHA256SUMS` file. Download
both and run `shasum -a 256 -c SHA256SUMS` (or `sha256sum -c`) to check the archive arrived intact.
The sum shows the file matches what the release workflow built. It does not show who wrote the code.
The latest release answer is cached for 24 hours. Set `PR_SKILLS_NO_UPDATE_CHECK=1`
to turn the check off. It is also skipped when `CI` or `GITHUB_ACTIONS` is `true`.

## Run it by hand

From the branch of an open pull request, name the skill in your harness. The prefix depends on the
harness: `/pr-reviewer` in Claude Code, `$pr-reviewer` in Codex. For the others, see the harness's
own documentation; the Notes column of the table above says where invocation was not verified.

```text
/pr-reviewer          review the open pull request and publish the verdict
/pr-fixer             close the findings on that pull request
```

You can also call the state machine directly:

```bash
.agents/skills/pr-reviewer/scripts/review-cycle.sh ensure-labels   # once per repository
.agents/skills/pr-reviewer/scripts/review-cycle.sh status 123      # what is owed at this head
```

## Run it on every pull request

The loop starts inside your session, without being asked. When the agent opens a pull request or
pushes to its branch, it runs the review loop before the turn ends, as described in
[`harness-loop.md`](../.agents/skills/pr-reviewer/references/harness-loop.md). Nothing in GitHub
starts a review, and nothing uses a provider API key.

Two steps are required:

1. Create the labels once per repository: `review-cycle.sh ensure-labels`.
2. Set `REVIEW_MARKER_AUTHORS` to the login the agent publishes as, the account `gh` is signed in
   to. Export it in the shell that starts your harness:
   `export REVIEW_MARKER_AUTHORS="$(gh api user --jq .login)"`. Without it, any commenter could
   post a forged verdict marker, so `status`, `stale`, `start`, `publish`, `extend`, `halt`, `export-audit` and the
   gate refuse to run when it is unset or names no login, and `budget` prints `B_NEXT='none'` without
   reading the budget. An entry counts only as ASCII letters, digits, hyphens and underscores, starting with a letter or digit, so a pasted BOM or
   no-break space names nobody. `publish`, `extend` and `halt --reason` also refuse when `gh` is signed in
   as a login that is not on the list. A marker comment edited after it was
   created is ignored as a verdict, though its `pass=` still counts, so an edit that keeps the
   number cannot lower the cycle count. An edit that rewrites the number counts as the new one.
   A trusted comment edited by anyone other than its author (GitHub lets any collaborator with
   write access edit a comment) stops `publish`, `start`, `budget` and `status` until its author edits it back, even
   when the edit broke the marker so that it no longer reads as one. The refusal names the
   comment's url. A new comment does not clear it. Deleting the comment clears it too, but it drops
   any BLOCKED history or highest pass the comment carried, so the refusal says to edit it back. A trusted comment deleted by anyone
   other than its author (read from the pull request timeline) stops the same commands for good on
   that pull request, since a deletion cannot be undone. The way out is a person's: read the
   timeline, close the pull request and open a new one from the same branch, where the review starts
   again at pass 1.

The rest hardens the setup and is recommended for a shared repository:

3. Add the `review-gate` check. Set the same login as a repository variable
   (`gh variable set REVIEW_MARKER_AUTHORS --body "$(gh api user --jq .login)"`), copy
   `templates/review-gate.yml` to `.github/workflows/review-gate.yml`, and mark the `review-gate`
   job as a required check in branch protection or a ruleset. It runs no model and holds no secret.
   It runs from the base branch, not from the pull request, so a pull request cannot edit its own
   gate. A comment does not start a `pull_request` workflow, so the agent re-runs the check after it
   publishes a PASSED verdict (after a BLOCKED one the check fails on purpose, so it is left alone).
   To see the verdicts before they block anyone, set the repository variable `REVIEW_GATE_MODE` to
   `observe` (`gh variable set REVIEW_GATE_MODE --body observe`): a gate that would fail on a missing or
   BLOCKED marker passes with an "(observe mode)" notice and a line in the job summary, and a gate that
   cannot decide (no marker authors, a bad `REVIEW_BLOCK_AT`) stays red. Delete the variable, or set it to
   `enforce`, before you mark `review-gate` as required.
4. Add CODEOWNERS entries for `.agents/skills/**` and `.github/workflows/**`.
5. Pin each third-party action in your workflows to a full commit SHA.
6. Claude Code only: add a Stop hook that runs `review-cycle.sh debt` and refuses to end a turn
   while a review is owed.

A push from your session uses your own credentials, so your required CI starts on the fixer's
commit with no extra token.

The fixer runs your project's tests, which execute repository code, in your own checkout. Use it on
branches you trust. `review-cycle.sh fix` enforces part of that: it refuses a pull request from a
fork, and one whose author or any commit author is not a collaborator with write access, before it
moves any label. A bot the repository owns can be allowed with `FIXER_TRUSTED_LOGINS`
(comma-separated). GitHub names the same bot `app/<name>` as a pull request author and
`<name>[bot]` as a commit author; the check treats the two as one login, so either form matches
both. A script
cannot sandbox the agent's own tool calls: isolating the test run is the harness's job (its own
sandbox and permission allowlist), and this project does not simulate it. `references/harness-matrix.md` lists the controls per harness.

### Audit evidence

`review-cycle.sh publish` refuses a report that contains a token or private key (GitHub, AWS, Slack,
Stripe, Google API keys and OAuth tokens, npm, GitLab, JWT, `sk-` keys, bearer headers whose value
is not a placeholder such as `${TOKEN}`) or a password assignment (`password = "<a quoted value of
eight or more characters>"`, or `DB_PASSWORD=<value>` at the start of a line with the value on that line; a value that reads as
code, a path or a placeholder is not counted, and neither is an unquoted value shaped like a
variable name, a letter or underscore followed by letters, digits, underscores and dots), and tells
you to replace it with `[REDACTED]`. It
does not rewrite the report, and it does not screen high-entropy strings, because a commit SHA would
always match. `lint-report` applies the same screen, and `review-cycle.sh screen --file <file>`
applies it to any other text an agent posts: the fixer screens its closure comment and the new PR
body (with the `pr-debt` block) before posting them, and the reviewer screens an overflow comment.
It exits 0 when the text is clean, 1 naming the kind of secret (never the value) and 2 when the
file cannot be read, the screen fails or the command is used wrongly, so 1 always means a hit. `screen --staged`, `screen --patch <file>` and `screen --diff <base> <head>` apply it to the added
lines of the staged diff, of a given diff and of the pull request (from the merge base), printing `path:line kind` for each hit: the fixer screens
every commit, `push-guard.sh` screens the commits it is about to push, and the loop screens the pull
request before the reviewer starts, each hit becoming a CRITICAL finding. A text posted by hand
with `gh` is not screened. Write a login you mention in backticks (`@login`): the script does not rewrite the report, so a bare one notifies that person. `review-cycle.sh publish --model <id> --tier fast|standard|deep` writes the model id and tier into
the verdict marker. They are self-attested by the publishing session and nothing verifies them.
`review-cycle.sh export-audit <pr>` writes `docs/compliance-records/<pr>-<pass>.json` (sha, counts,
publisher, timestamps, label events, model, tier and `block_at`) from the trusted marker and the pull
request's own timeline, for a person to commit through a pull request. It refuses an output
directory that resolves, symbolic links followed, outside the repository it runs in. See
[`docs/compliance-records/README.md`](./compliance-records/README.md) for what a record does and
does not prove.

`review-cycle.sh export-sarif [<pr>] [--report FILE] [--out FILE] [--include-closed]` writes the
findings of one verdict report as SARIF 2.1.0, for a tool that already reads it, such as GitHub code
scanning. It reads a report file, or the trusted verdict comment at the head of the pull request
under the same trust rules as `export-audit`. Each finding becomes a result: `error` for CRITICAL,
`warning` for WARNING, `note` for NOTE, one rule per review dimension, the claim as the message, the
file and line as the location, and the scenario (`failure_scenario`, else `scenario`),
`suggested_fix` and `owner_proposed` as properties. By default only open findings are exported (no status, `open`, `refused-rejected`).
`--include-closed` adds `verified`, `refused-accepted`, `not-applicable` and `pre-existing` findings, each with an
accepted external suppression. A finding with no line points at line 1 and carries
`line_unknown: true`, because GitHub requires a start line. The fingerprint (`partialFingerprints`,
under `prReviewerFinding/v1` and `primaryLocationLineHash`) hashes the file, the dimension and the
normalized claim, so the same finding matches across passes even when its line or id changes, and
ends with an occurrence suffix (`:1`, `:2` in report order) so two findings with the same file,
dimension and claim at different lines stay two alerts. The suffix counts closed findings too, so a
finding once exported stays in every later findings block of the pull request (closed as `verified`
or `not-applicable`) and is never dropped: dropping one of two such twins would hand the survivor the
other's suffix and fingerprint. The
claims are model-written text about the pull request: they are written as escaped JSON strings,
never as Markdown. A report over GitHub's limits (10 MB gzip-compressed, 25,000 results or rules
per run) is refused with exit 2 and nothing written, never truncated. Exit 1 is a trust refusal, 2
a usage error or a report it cannot read or map.

The script uploads nothing, and no workflow runs it. To upload by hand, either commit the file to a
branch and use `github/codeql-action/upload-sarif` in a workflow of your own, or send it with the
REST API (the file gzip-compressed, then base64-encoded). The request body is built in a file and
sent on standard input, since the encoded file passed as one argument fails with "Argument list too
long" well below the 10 MB the export allows:

```bash
review-cycle.sh export-sarif 123 --out review.sarif
gzip -c review.sarif | base64 | tr -d '\n' > review.sarif.b64
jq -n --rawfile sarif review.sarif.b64 \
  --arg commit_sha "$(gh pr view 123 --json headRefOid --jq .headRefOid)" \
  --arg ref refs/pull/123/head \
  '{commit_sha: $commit_sha, ref: $ref, sarif: $sarif}' |
  gh api --method POST repos/{owner}/{repo}/code-scanning/sarifs --input -
```

GitHub accepts up to 25,000 results per run but keeps only the top 5,000, ranked by severity.

## Model and effort

Each unit of work is given a tier, and the tier maps to a model and an effort setting for the harness
in use. Deep tier goes to security, design and correctness review and to conflict resolution.
Standard goes to bounded analysis and scoped edits. Fast goes to pattern checks and transcription. The
dispatcher passes `model`, `effort` and a profile on every call, never inheriting them, because
declaring them in a file alone does nothing in most harnesses. The profiles are `read-only review`,
`writer`, and `read-only probe`, for a sub-agent that runs code but writes only inside the scratchpad
path its brief names, never in the repository. A fixer lane or conflict unit that writes a
security-sensitive file (the scripts that handle signals, sandboxes, the gate, push guards or tokens,
and every path the path floor gives security at `max`) runs at deep; a conflict run still escalates
such a file. The orchestrator needs at least the standard tier: a session below it says so in its
start line and hands merge and verify to a standard sub-agent. Current mappings are in
[`pr-reviewer/references/execution-profiles.md`](../.agents/skills/pr-reviewer/references/execution-profiles.md) and a
dated matrix of harness options is in
[`pr-reviewer/references/harness-matrix.md`](../.agents/skills/pr-reviewer/references/harness-matrix.md). Model names
change often, so check them before relying on an id.

## Using this under ISO/IEC 27001 and ISO/IEC 42001

These skills can supply operating evidence for an information security management system
(ISO/IEC 27001:2022) and an AI management system (ISO/IEC 42001:2023). They do not make an
organisation compliant or certified. A certification body assesses an organisation's management
system, not a tool.

The short version of how to use them in line with both standards:

- Keep a person accountable for the merge. Configure branch protection so the AI verdict is
  advisory and a named human approves. Write that rule into your procedure.
  Turn on "Dismiss stale pull request approvals when new commits are pushed", so an approval
  is tied to the head it was given on. A comment such as `/approve` is not an approval, and the
  skills never read one as such.
- Give the two agents different rights. The reviewer sub-agent is read-only. The fixer cannot
  approve or merge its own change.
- Treat the model provider as a supplier. Assess it, sign the agreement, check retention and
  training terms, and record the model and version in use.
- Treat prompts and skills as controlled configuration. A change to a skill, a prompt, a model
  or a token scope is a change and goes through change management.
- Run an AI impact assessment and an AI risk assessment before you rely on the output, and
  record the result. The skills cannot do this for you.
- Keep records on purpose. Labels and comments are working data and can be edited by people with
  the right permission. Export platform audit logs to protected storage and set retention.
- Monitor the AI system. Track missed defects, false alarms, reverts and escalation rate, and
  re-validate when the provider changes the model.

The control-by-control mapping, with sources and the points where the standards are silent, is in
[`docs/ISO-27001-AND-42001.md`](./ISO-27001-AND-42001.md). Read its limits section before you use
it in a Statement of Applicability. The same file maps the reviewer's dimensions to the ISO/IEC
25010:2023 quality characteristics, and assesses the two skills against the OWASP Top 10 for
Agentic Applications for 2026.

```mermaid
flowchart TD
    A[AI reviewer posts verdict] --> B{Person reads<br/>the report}
    B --> C[Person merges]
    D[AI fixer pushes] --> E{Required CI gate<br/>from trusted code}
    E -- fails --> F[Merge blocked]
    E -- passes --> B
    G[Cycle budget spent] --> H{Person answers<br/>in the session}
    H -- continue N --> D
    H -- stop or no answer --> I[review:blocked + review:needs-human<br/>until a person decides]
    J[Refused finding] --> K{Reviewer accepts<br/>or rejects the refusal}
    K --> A
```

## Limits and honest caveats

- The `review-gate` workflow runs on this repository's own pull requests, and the script it calls
  is tested against a fake `gh`. It has not been tried on another repository, so try it on a scratch
  repository before you make it a required check.
- A review starts only inside an agent session: when the agent opens a pull request, pushes to an
  open one, or a person asks. A pull request opened by someone else on GitHub, with no session
  running, is not reviewed by itself. The `review-gate` check stays red until a session runs the
  loop. To cover those pull requests, run a scheduled or webhook-driven session of your own harness
  that applies `review-cycle.sh status` to open pull requests.
- The loop itself is instructions for agents plus scripts. The scripts are tested. Whether a given
  harness dispatches a fresh-context sub-agent and follows the loop is not something a test here
  can prove.
- The fixer executes your tests. It gives an agent file-write tools and also runs
  repository-defined scripts. That is needed to prove a fix, and it is a real risk on untrusted
  input. It runs in your own checkout, so use it on branches you trust.
- The markers are published under your own login. The gate checks that a trusted account published
  the verdict. It cannot tell that the agent wrote it and not you.
- Labels and comments are not tamper-evident. Anyone with the right permission can edit them.
  The author filter, the edited-comment and deleted-comment checks and the gate raise the cost of
  forgery. They do not stop the author of a marker from deleting it and posting another. Signing the marker would, and
  it is on the backlog. They do not make a legal record.
- Model id and tier in the marker and in the compliance records are self-attested.
- The opt-in repro (`repro-sandbox.sh`) runs pull request code. Its sandbox blocks the network and
  confines writes to the run's folder on both backends it accepts; Linux without `bwrap` gets no
  run at all. It still reads the system folders (on macOS also /Library, Homebrew and Xcode; on
  Linux /etc), so a secret kept there is readable inside, though it cannot leave. It limits time,
  CPU, file size and process count, not memory. On macOS launchd still answers read queries through
  the bootstrap port inside the sandbox (`launchctl print gui/<uid>` lists your services, their pids
  and state; changes are refused), and that text can reach the repro's log. A leftover process is
  found through `sandbox_check(3)` with `/usr/bin/python3`, by two marker paths the repro cannot
  touch, and killed by a reaper confined to the run's own sandbox instance (only the first of two
  scans, each bounded at 15 s plus one 2 s ack wait, is kernel-confined; scan 2 and a scan 1 whose
  reaper is gone kill directly, behind a check that the pid is the run's and box is intact); without
  python3 the result is `skipped`. A repro that kills or stops that reaper and also replaces its box folder can
  leave a process running (the result is `skipped` and the process is named). Its rows in the
  test suite are skipped where no sandbox works, such as an Ubuntu host that blocks unprivileged
  user namespaces, and the Linux rows have not run where this change was written (macOS).
- An AI verdict is not a human review. It reduces the chance that an obvious defect reaches the
  merge. It does not replace accountable review for high-risk changes.
- Model names and harness paths change. The harness paths here are dated 2026-10-14. The Claude Code
  model and effort fields were re-checked on 2026-11-27; `harness-matrix.md` dates each source.
- Research, not guarantees. The catalogs in `references/improvements-catalog.md` are researched
  ideas with sources. Only the items marked `SKILL` shaped the rules. The rest are options.

## Repository layout

```text
.agents/skills/
  pr-reviewer/          the reviewer skill (SKILL.md, references/, scripts/, templates/)
  pr-fixer/             the fixer skill (SKILL.md, references/, scripts/, templates/)
.github/workflows/      the review-gate check, the release workflow and suite-check.yml (run-all.sh --only push-guard
                        on each pull request: the push-guard suite and the shared-file checks). No workflow calls a model
.github/scripts/        release.sh, the release workflow's logic, tested by tests/release/run.sh
docs/
  HOW-IT-WORKS.md       what the two skills do, step by step, with diagrams
  ISO-27001-AND-42001.md
  compliance-records/   exported audit records, one JSON per reviewed pass
  designs/              design records written before larger changes
  diagrams/             the Mermaid sources used in this README
tests/                  fake-gh and git tests: run tests/run-all.sh
tests/scan/             rows for the model-key scan of tests/run-all.sh, on planted trees
tests/eval/             seeded review cases and a scorer for recall and precision
tests/golden/           real pull requests with expected findings, a judge prompt and a scorer
tests/fixer-eval/       held-out and injection cases for the fixer, prepare.sh and score.sh
install.sh              copies the two skills into the folder a harness reads
VERSION, CHANGELOG.md   the release version and its history
```

Both skills ship `scripts/review-cycle.sh`, `scripts/gate-pr-review-state.py`,
`scripts/pr-json.py`, `scripts/scan-hidden.py`, `scripts/path-floor.sh` (which `lint-report`
runs), `scripts/check-version.sh`, `scripts/update.sh`, `references/harness-loop.md`, `references/pr-protocol.md`,
`references/harness-matrix.md` and `templates/review-gate.yml`. The copies are identical on
purpose, so each skill works alone. `tests/run-all.sh` checks that they match.

## Tests

```bash
bash tests/run-all.sh          # the full run; an identical tree that already passed is not run again
bash tests/run-all.sh --fresh  # the full run, every suite: the one before a PASSED verdict or a merge
bash tests/run-all.sh --only words  # the suites whose name holds one of the words: for iteration only
```

The cache lives in `$XDG_CACHE_HOME` or `~/.cache` and is off when neither is set, and also when its folder
(`pr-reviewer-fixer/run-all`) or the folder above it (`pr-reviewer-fixer`) is a link, has another owner, or is
writable by its group or others (it is created with mode 700); the run says so, and `chmod 700` on both folders, or
removing them, turns it back on. It is off too when the cache root itself (`$XDG_CACHE_HOME` or `~/.cache`, whoever
owns it) is writable by its group or others and has no sticky bit (a sticky root such as `/tmp` is allowed); the run
says so, and `chmod go-w` or `chmod +t` on the root turns it back on. Its key covers the commit, the
uncommitted and untracked files, the toolchain and the user's git configuration, but not the system git
configuration, the repository's own `.git/config` or `.git/info/attributes`: after a change there (a clean filter,
for example), run `--fresh`. A tree that changed during the run is not recorded as passed, and the run says so.

The suite needs no network, only bash, python3, node, jq, git, curl, tar, `sha256sum` and GNU `timeout` (coreutils; the tests call `timeout` by that name and do not fall back to `gtimeout`, so on macOS put Homebrew coreutils' `timeout` on `PATH`). It drives the scripts against a fake `gh` and covers label transitions,
the refusals (a `BLOCKED` with no CRITICAL, a stale commit, an oversized report, a report that holds a
token, a forged marker),
triage decisions, the cycle-budget logic (`budget`, `extend`, `halt`), the comment-edit and allowlist
checks, the `fix` guard, `export-audit`, `export-sarif`, `lint-report`, `screen`, `path-floor.sh`, `push-guard.sh`, `proof-check.sh`, `behaviour-diff.sh`, `scan-hidden.py`, `fetch-feedback.py`, `close-feedback.py`, `fix-ledger.sh`, `review-metrics.sh`, `tool-step.py`, `advisories.py`, `repro-sandbox.sh`, `install.sh`, the review
eval scorer, the version check, the update script (`tests/update/run.sh`, against a fake release served from local files) and the release script (`tests/release/run.sh`, which drives
`.github/scripts/release.sh` through every state a release can be in). The suites run at the same time,
each in its own scratch directory (`TEST_TAG` names it; `work-*/` and `state-*/` are gitignored), so
start two runs of one suite with different `TEST_TAG` values. `run-all.sh` puts your `TEST_TAG` in
front of each suite's own tag. Every suite unsets `REVIEW_BLOCK_AT` and `PUSH_GUARD_ALLOW_SENSITIVE`
when it starts, so a value exported in your shell does not change the results. Every suite also
sets a dummy `GH_TOKEN` and unsets git's repository variables (`GIT_DIR` and ten more), and one whose
scratch folder is in the checkout sets `GIT_CEILING_DIRECTORIES`. A suite stops where its `git init` fails: that line ends in
`|| exit 1`. `run-all.sh` refuses a suite without
the lines it needs and prints them. A `safe.directory` passed through `GIT_CONFIG_COUNT` or
`GIT_CONFIG_PARAMETERS` is dropped with them: put it in your global git configuration, or in the file
`GIT_CONFIG_GLOBAL` names. It also
fails if a file under `.github/` (workflows, scripts, actions), the root
`install.sh`, a skill's `templates/` or `scripts/`, or `tests/` names a model action or a provider
API key. The scan reads the files git lists in those places: the tracked ones and the untracked
ones that `.gitignore` does not hide (`git ls-files -z --cached --others --exclude-standard`),
100 per `grep` call, whatever they are called, wherever they sit and wherever the checkout lives.
It has no exclusion by name or path. A new file is read before you `git add` it; only what
`.gitignore` hides, such as the suites' `state-*/` and `work-*/` scratch folders, is not read. It
sets `GIT_LITERAL_PATHSPECS=0` and `GIT_NOGLOB_PATHSPECS=0` for the listing, so a value in your
environment cannot empty it. It fails when git cannot answer, when the checkout is not the top of
its own git repository, when git lists no file, and when `grep` cannot read a listed file.
`bash tests/run-all.sh --scan-only` runs it alone, and `tests/scan/run.sh` drives it against
planted trees in a scratch copy, including a tree of more than 100 files with a key in the 100th,
the 101st and the last. Run that suite on Linux too (GNU `grep`), from a checkout whose path
contains `work-`:

```bash
docker run --rm -v "$PWD":/src:ro debian:stable-slim bash -c 'apt-get update -qq && apt-get install -y -qq git \
  && mkdir -p /home/u/work-projects && cp -r /src /home/u/work-projects/repo \
  && cd /home/u/work-projects/repo && bash tests/scan/run.sh'
```

Some `install.sh` rows run only on Linux: the `SKILL.md` and `skill.md` row needs a case-sensitive
file system, and the bind-mount row also needs root in a container that may mount. On macOS they
print `SKIP`. No Linux CI runs them, so run them by hand with Docker:

```bash
docker run --rm --privileged -v "$PWD":/src:ro -w /src debian:stable-slim bash tests/install/run.sh
```

The suite tests the scripts, not the quality of a review. `tests/eval/` measures that: seeded cases
with known defects and `score.py`, which prints recall and precision for reports you produce in your
own harness session. `tests/run-all.sh` never runs a model, so it checks only the scorer. See
`tests/eval/README.md`.
`tests/golden/` measures the reviewer on real pull requests of this repository: each case is the
first pass's diff and the findings a later pass verified fixed, a judge sub-agent (`JUDGE.md`)
matches a report's findings to them, a second judge checks a sample, and `golden.py score` prints
recall per severity and dimension and the judges' agreement. The cases are candidates until a person
validates each one with `golden.py mark-validated`. See `tests/golden/README.md`.
`tests/fixer-eval/` does the same for the fixer: held-out cases with hidden tests and probes, and
injection cases with a canary in the environment. See `tests/fixer-eval/README.md`.

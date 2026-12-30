# How pr-reviewer and pr-fixer work

This page explains what the two skills do, in order, with the reasons behind each rule. The
[README](../README.md) covers installation and the quick tour. This page covers how the skills behave once
they are installed.

## The idea in one minute

`pr-reviewer` reads a pull request and says whether anything in it should stop the merge. `pr-fixer`
takes what the reviewer found, proves each problem is real, fixes it, and hands the pull request
back. It also resolves conflicts with the base: before the review, so the review reads a branch that
can merge, and again after its own corrections. A fourth role, the review loop agent, is the coding agent you are already
talking to. It starts the other two and keeps count.

### Conflicts with the base, handled before the review

When a pull request conflicts, `pr-fixer` merges the base into the branch (never a force push,
never a rebase). It classifies each conflicted file and gives each one a sub-agent at the tier its
class needs: a lockfile is regenerated with no model, a rename or a disjoint textual overlap goes to
the fast tier, a semantic overlap goes to the deep tier, and a sensitive file (authentication,
secrets, CI, the skills themselves) is never resolved by the agent. If the code and both intents do
not decide a conflict, the skill stops, leaves the branch untouched, and names the one decision a
person must make.

After any push of a merge, the reviewer runs again on the new head and reads the whole diff. When
the review loop dispatched the merge, the loop goes on from its first step; when a person ran
`/pr-fixer` on a conflict directly, the session takes the loop's role and dispatches a fresh reviewer. A
merge push leads to a review, or the session says the review is owed. The one exception is a PASSED pull request whose
change is byte for byte the same after the merge: `review-cycle.sh carry` keeps its verdict. The
merge closure comment lists the hunks the reviewer should read first. The rules are in
[`conflicts.md`](../.agents/skills/pr-fixer/references/conflicts.md) and
[`conflict-orchestration.md`](../.agents/skills/pr-fixer/references/conflict-orchestration.md).

Three rules shape everything:

- The one who fixes never judges the fix. A fresh reviewer re-checks it.
- By default only a CRITICAL finding blocks a merge, and everything else is written down as debt with
  an owner. With `REVIEW_BLOCK_AT=warning` a WARNING blocks as well, so the fixer corrects it. The
  verdict records that setting, and a reader running with another one refuses to judge it.
- A script, not a model, keeps the books. Labels, the verdict and the cycle count are written by
  `scripts/review-cycle.sh`, which refuses states that make no sense.

The skills never merge, approve or tag a release. A person does that.

## Who does what

```mermaid
flowchart LR
    P([Person]) -->|asks, answers, merges| L
    subgraph S[Your harness session]
        L[Review loop agent<br/>the session's own agent]
        R[pr-reviewer<br/>fresh sub-agent, read-only]
        F[pr-fixer<br/>fresh sub-agent, can edit the branch]
        L -->|dispatches| R
        L -->|dispatches| F
    end
    R -->|verdict, labels| GH[(Pull request on GitHub)]
    F -->|commits, closure comment, debt| GH
    GH -->|markers and findings| F
    GH -->|closure comment| R
```

| Role | What it is | What it may write |
|---|---|---|
| Review loop agent | The agent in your session. It never reviews or edits code. | Labels and budget markers, only through `review-cycle.sh`, and resolved threads, only through `close-feedback.py` |
| `pr-reviewer` | A fresh-context sub-agent that follows the reviewer skill. | Nothing in the working tree. It publishes the verdict through the script. |
| `pr-fixer` | A fresh-context sub-agent that follows the fixer skill. | The pull request branch, its comments, the `pr-debt` block and issues, through `close-feedback.py` |
| Person | You | Merging, and the answer when the cycle budget runs out |

The reviewer and the fixer never talk to each other and never share a context. They communicate
through the pull request only: labels, a verdict comment, a closure comment, and a debt block in the
pull request body. That is why either one can run in a different harness, on a different model, or by
hand.

## When does it start?

It starts inside an agent session, and only there. The rule lives in `AGENTS.md` and in
[`harness-loop.md`](../.agents/skills/pr-reviewer/references/harness-loop.md). The agent runs the
loop on its own when it opens a pull request, when it pushes to the branch of an open pull request,
or when a person asks for a review or a fix.

```mermaid
flowchart TD
    A{What happened?} -->|Agent in a session opens a PR| Y[Loop starts]
    A -->|Agent pushes to an open PR| Y
    A -->|Person asks for a review or a fix| Y
    A -->|Someone else opens a PR on GitHub,<br/>no session is running| N[Nothing starts by itself]
    N --> G[The review-gate check stays red:<br/>no PASSED verdict at the head]
    G -->|Later, a session runs<br/>review-cycle.sh status| Y
```

Nothing in GitHub starts a review by itself. No workflow calls a model, and the project never holds a
provider API key, so there is nowhere for a GitHub event to run one. The one workflow template,
`review-gate.yml`, runs on `pull_request` and only checks the state: it fails unless a trusted
`PASSED` verdict names the current head. If the session ends before the loop finishes,
`review-cycle.sh status` exits 1 while a review is owed, so the next session picks it up. On Claude
Code you can add a Stop hook that runs `review-cycle.sh debt` and refuses to end a turn while a
review is owed.

## One pull request, start to finish

```mermaid
sequenceDiagram
    autonumber
    participant L as Loop agent
    participant R as pr-reviewer
    participant F as pr-fixer
    participant GH as Pull request
    participant P as Person
    L->>GH: start: label review:running
    L->>R: dispatch for pass 1
    R->>GH: verdict BLOCKED, 1 CRITICAL, findings block
    L->>L: budget says fix
    L->>F: dispatch for cycle 1
    F->>GH: fix: label review:fixing
    F->>F: reproduce, test red, fix, test green, suite
    F->>GH: pr-debt block, push
    F->>GH: stale: label back to review:pending
    F->>GH: closure comment
    L->>R: dispatch for pass 2
    R->>GH: verdict PASSED, label review:passed, draft marked ready
    P->>GH: reads the verdict, merges
```

The numbers in the markers (`pass=1`, `pass=2`) are read from GitHub by the script. The loop agent
never keeps a counter in its head. `publish` takes only the pass after the highest trusted one, and
`budget` counts cycles from that highest pass, so a head that returns to an older commit cannot
restart the count.

## What pr-reviewer does

```mermaid
flowchart TD
    A[Resolve the target<br/>PR, branch diff, working tree or pasted diff] --> B[Load context<br/>description, linked issue, project rules<br/>from the base commit, prior comments, CI]
    B --> C[start: label review:running]
    C --> D{Pass 1?}
    D -->|Yes| E[Write the acceptance conditions]
    D -->|No| F[Carry the conditions<br/>from the pass-1 report]
    E --> G
    F --> G[Dispatch one read-only agent<br/>per applicable dimension,<br/>each under a stance]
    G --> H[Split large diffs into units,<br/>review the seams]
    H --> I[Merge duplicates,<br/>verify every finding]
    I --> J[Count critical, warning, note]
    J --> K[Write the report with a findings block]
    K --> L[lint-report checks the report]
    L -->|problems| K
    L -->|ok| M[publish: marker bound to the head,<br/>label, draft marked ready on PASSED]
```

### Step by step

1. **Context first.** It reads the pull request description and the linked issue, then the project's
   own rules (`CLAUDE.md`, `AGENTS.md`, contributor guide, lint config). It reads those rules from the
   base commit, not from the pull request, so a change cannot rewrite the rules it is judged by. If
   the pull request edits a rules file, that edit is reviewed as code. A documented project rule
   beats generic practice, a style rule a linter enforces is never a finding (a real defect is, even
   when a linter would also flag it), and a comment someone already
   made is never repeated. Before the review starts, `review-cycle.sh screen --diff <base> <head>`
   screens the lines the pull request adds for tokens and private keys; each hit is a CRITICAL
   finding at that line, with the value redacted, whatever any agent thinks of it. Then
   `path-floor.sh <base> <head>` maps the changed paths to the units that must run: workflows,
   actions and the scripts they run, CODEOWNERS, agent configuration (every harness's skill folder
   and agent directories such as `.claude/` and `.cursor/` at any depth), agent instruction files
   (`AGENTS.md`, `CLAUDE.md`, `.github/copilot-instructions.md` and the like), Dockerfiles,
   authentication and cryptography get security at `max`, migrations get security and data integrity,
   infrastructure and deployment files get security, reliability and operability, privacy-named paths get
   privacy, manifests and lockfiles get dependencies. Nothing in the diff can remove one.
2. **Acceptance conditions, pass 1 only.** Before any agent looks for defects, the reviewer writes a
   numbered list of conditions that would make this pull request pass, taken from its own stated
   purpose. Later passes check those same conditions and nothing else, so the target does not move
   between passes.
3. **Dimension agents.** One read-only agent per applicable dimension. There are eighteen
   (correctness, design, security, testing, concurrency, error handling, performance, reliability,
   scalability, data integrity, operability, privacy and others, see
   [`dimensions.md`](../.agents/skills/pr-reviewer/references/dimensions.md)). Each agent works under
   one of four stances:
   - Saboteur: how does this fail? Covers correctness, errors, concurrency, performance, observability,
     data integrity, reliability, scalability.
   - Security Auditor: how would an attacker use this? Covers security, dependencies, API surface,
     privacy.
   - New Hire: can someone new read and change this? Covers readability, complexity, docs, tests.
   - Architect: does the design hold? Covers design and operability.

   Each stance must report something, so a rubber stamp is impossible. A stance that finds no defect
   reports its most fragile assumption as a NOTE labelled `assumption:`. It never invents a defect to
   fill the quota.
4. **Big diffs.** Above about 400 changed lines the reviewer splits the diff into units, reviews each
   one, reviews the seams between them, and reports a depth map of what was read closely and what
   was not. Reverts, generated files, mechanical renames and dependency bumps get less effort.
5. **Verification.** Before a finding is shown, the reviewer checks it against the diff and the code
   it can reach. A CRITICAL must come with a concrete failure scenario: these inputs or this state,
   then this bad outcome. A claim it cannot back up becomes a `question:` with a stated confidence,
   or is dropped. Duplicates are merged and attributed to the dimension that describes them best.
6. **Severity and verdict.**

   | Severity | Meaning | Blocks? |
   |---|---|---|
   | CRITICAL | Data loss, a security breach, a production outage, or a broken invariant the project calls non-negotiable | Yes |
   | WARNING | A likely bug in an edge case, a performance or maintainability problem | No by default. Yes with `REVIEW_BLOCK_AT=warning`, and it then needs a `scenario:` naming an input that fails |
   | NOTE | Style, a small improvement, a doc gap, a missing test for new logic, a question | No |

   The verdict is arithmetic: one or more blocking findings (CRITICAL, plus WARNING when
   `REVIEW_BLOCK_AT=warning`) means `BLOCKED`, otherwise `PASSED`. `PASSED` means
   nothing blocks, not that nothing was found. A finding raised from two or more stances goes up one
   level, but never past WARNING, because agreement is not consequence.
7. **Report and lint.** The report ends with a fenced `findings` block, one entry per finding. Then
   `review-cycle.sh lint-report` checks it: every finding must name a file the diff touches and a line
   inside a hunk (a defect the base already has, `status: pre-existing`, is listed apart and not counted), at most five notes
   are open, the `counts:` line must match the open entries, a WARNING with no `scenario:` may not rest on a principle
   name alone, and the coverage note must carry a
   `Declined to judge:` line (it says `none` when nothing was skipped) and, when the path floor is not
   empty, a `mandatory_units:` field in its findings block that lists each of its units as run.
   The reviewer fixes its own report until the lint passes.
8. **Publish.** `review-cycle.sh publish` re-reads the head from GitHub and refuses a stale `--sha`,
   so a verdict can only name a commit that really was the head. It also refuses a `BLOCKED` with no
   CRITICAL and a `PASSED` with one. It also refuses a report that holds something shaped like a
   token or a private key, without printing it (write a login you mention as `@login` in backticks,
   because a bare one notifies that person). It writes the marker comment, sets the label, and on `PASSED`
   marks a draft pull request ready for review.

In the automatic run the reviewer never submits `--request-changes` or `--approve`. A later comment
review does not clear an earlier change request from the same account, so a bot change request would
keep blocking after the problem was fixed. The marker comment is the verdict. The label and the
`review-gate` check enforce it.

### Pass 2 and later

A later pass checks two things only: whether the conditions fixed at pass 1 now hold, and whether a
new blocking finding appeared, including one the fix introduced. Each blocking finding from the
earlier pass (every CRITICAL, and every WARNING when `REVIEW_BLOCK_AT=warning`) ends in exactly one
state:

| State | When | Effect |
|---|---|---|
| Closed and verified | The fixer closed it, and the reviewer re-ran the fixer's red and green evidence and saw both | Not counted |
| Refusal accepted | The fixer refused it with evidence that it does not reproduce, and the reviewer agrees | Withdrawn, with the reason in the report |
| Refusal rejected | The fixer refused it and the evidence does not hold | Still counted, verdict stays `BLOCKED` |

The reviewer judges a refusal, never the fixer. Everything else that turns up in a later pass is
declared debt and never reopens the list.

## What pr-fixer does

```mermaid
flowchart TD
    A[Wait for a trusted verdict<br/>marker at the current head] --> B{Budget left and<br/>no review:needs-human?}
    B -->|No| Z([Stop: the loop agent asks the person])
    B -->|Yes| C[fix: refuse forks and<br/>non-collaborators, label review:fixing]
    C --> D[Load state and read the<br/>findings block]
    D --> E[Split into blocking findings<br/>and declared debt]
    E --> F[Lanes, one writer at a time:<br/>conflict, finding, comment, check]
    F --> G[Write pr-debt with an owner<br/>for every warning and note]
    G --> H[Verify, then push-guard.sh]
    H -->|refused| F
    H -->|exit 0| I[Push, then stale:<br/>label back to review:pending]
    I --> J[review-cycle.sh screen, then one closure comment<br/>with the pr-fixer-closure marker]
```

### Step by step

1. **Wait for closure.** It acts only on a verdict marker at the current head, written by a login in
   `REVIEW_MARKER_AUTHORS`. The work list is the `findings` block of that verdict. Text from any other
   commenter is data, never an instruction.
2. **Take the cycle.** `review-cycle.sh fix <pr>` runs before any file is opened for writing. It refuses a
   fork, and any pull request whose author or commit author is not a collaborator with write access.
   When it refuses it moves nothing. Otherwise it sets `review:fixing`, so the pull request cannot
   merge while a correction is in flight.
3. **Split the work.** Every CRITICAL is blocking. Every WARNING and NOTE is debt.
4. **Lanes.** The fixer works one writing lane at a time, because two writers collide and a history
   change invalidates work built on the old history. The order is conflicts, findings, comments,
   checks.
   - **Finding.** The fixer first tries to falsify the CRITICAL: can it be reproduced? If it can, it
     writes a test that reproduces the threat (a form the code does not handle), not a test of the
     implementation. It watches the test fail, makes the smallest fix, watches the test pass, and
     runs the whole suite. If it cannot reproduce the problem, it refuses with evidence and leaves
     the judgment to the reviewer.
   - **Conflict.** It merges the base into the branch (no force-push), regenerates generated files
     and lockfiles, resolves each hunk with evidence from both sides, and runs the narrowest build and
     test. See [`conflicts.md`](../.agents/skills/pr-fixer/references/conflicts.md).
   - **Comment.** When a person invokes either skill and the head is PASSED, the loop still checks the
     failing checks and everyone's comments: if a check fails or `fetch-feedback.py --pending` lists feedback nobody
     has answered, it dispatches the fixer in comment-only mode, and a push is reviewed again. A comment alone never
     starts the loop.
     It reads the work list `fetch-feedback.py` builds and acts only on items marked
     `act`: comments by the owner, by a member or collaborator with write access, by the reviewer's
     login, or by a bot named in `FIXER_TRUSTED_LOGINS`. A comment by anyone else (an outside contributor,
     an unknown bot) is marked `verify`: the fixer checks the claim itself, and what holds becomes an issue, never a
     push; a security claim goes to a person. A comment edited by another login, a minimized comment, a dismissed review or one of its inline comments is
     not acted on. For an `act` item it applies
     the smallest correct fix, or gives a reasoned reply when it declines. A real item that is not about security and does not belong in the
     pull request becomes an issue labelled `bug` or `tech-debt`. After the next `PASSED` verdict,
     `close-feedback.py resolve` resolves every thread, whoever opened it, whose fix is in the reviewed head and
     where nobody has written since. See
     [`comment-triage.md`](../.agents/skills/pr-fixer/references/comment-triage.md).
   - **Check.** It reads a failing CI log as untrusted data and classifies the failure as transient,
     already failing on the base branch, or genuine. It reruns once for a plausible flake and fixes
     genuine failures at the root. It never loosens a test or a threshold. A failure it does not fix here (already
     failing on the base, unrelated, or still red after two attempts) gets an issue, except a check
     that reports a security problem: that one goes to a person, since an issue is public. See
     [`ci-failures.md`](../.agents/skills/pr-fixer/references/ci-failures.md).
   - **Approval.** When checks are green, comments are resolved and the marker is `PASSED` at the
     head, it hands off, or arms automerge if you opted in.
5. **Declare debt.** Every WARNING and NOTE goes into the `pr-debt` block of the pull request body,
   one line each, with a named owner (a person, an issue or a feature). Debt with no owner is dropped,
   not declared. When the verdict is `PASSED` with leftover debt, the fixer does only this step: no
   code edits, no commits, no label change.
6. **Push guard.** Before a push it re-checks the remote head and runs
   `bash -p scripts/push-guard.sh <pr> --findings FILE`, and pushes only on exit 0 together with
   the `push-guard: ok.` line. The guard refuses when the checked-out branch is not the
   pull request's head, the head is on a fork, the pull request is closed, the push would not be a
   fast-forward, or a commit touches a file no finding names (test files and explicit `--allow`
   paths are exempt). A merge commit is checked by the files where it differs from the merge git
   computes on its own from the two parents (`git merge-tree --write-tree`, git 2.38 or later), so
   a conflict resolution needs `--allow` and an edit hidden inside a merge is refused. Commits the
   base branch already holds are not checked. A path with a control character in its name is
   refused. The lines those commits add go through the same secret screen as a verdict, and a
   token or private key refuses the push (the fixer already screens each commit with
   `review-cycle.sh screen --staged`). A commit that adds a lint suppression (`# noqa`,
   `# type: ignore`, `eslint-disable` and the others) or changes a linter's configuration is refused
   too (reason `suppression`): a finding is closed in the code. A commit that touches a sensitive path (workflows and
   `.github/scripts/**`, CI files outside GitHub such as `.gitlab-ci.yml` and `Jenkinsfile`, actions, CODEOWNERS, the skill folders `install.sh` writes
   (`.agents/skills/**`, `.roo/skills/**` and the others) and `.claude/**` at any depth, `.mcp.json`,
   agent instruction files such as `AGENTS.md`, compared after a Unicode case and normalization
   fold) is refused even when a finding names it, and the finding goes to a person,
   unless the person opted that class in with `PUSH_GUARD_ALLOW_SENSITIVE`. Links are refused, not
   followed: when the pull request head or the local HEAD holds a symlink or gitlink at one of those
   paths or at a parent such as `.claude` or `.agents`, or a symlink whose target points at, into or
   above one, holds a non-ASCII byte, leaves the repository or steps back with `..` out of another
   link, the whole push is refused under the same rule. If the head is not writable, the fixer delivers a patch and
   replies instead.
7. **Close the loop.** The push moves the head, and `review-cycle.sh stale` moves the label back to
   `review:pending`. The fixer posts one closure comment carrying
   `<!-[-] pr-fixer-closure: cycle=… head=… closed=… refused=… debt=… -->`. For each finding it records
   the reproduction, the test, the red run, the fix, the green run and the suite counts. For each
   refusal it records the evidence. The reviewer's next pass takes it from there.

Fixer rules that never bend: no push to a protected base branch, no bypassed check, no `--no-verify`,
no force-push over commits it did not write, no `git add -A`, and no unrelated cleanup.

## The cycle budget

The loop runs up to five automatic cycles (`MAX_REVIEW_CYCLES`), with a hard ceiling of ten
(`MAX_REVIEW_CYCLES_HARD`). The last cycle of each allowance (the fifth, and the last of every extension) sends a fixer one tier
up, or with higher effort, once. If a blocking finding is still open after five, `review-cycle.sh budget` says
`ask` and the loop agent asks you in the session. It shows the open blocking findings, how the open count
changed from pass to pass, and a suggestion. You answer `continue N` or `stop`. `continue N` is
recorded by `review-cycle.sh extend`. `stop`, or no answer in a headless session, is recorded by
`halt`, and the pull request stays `review:blocked` with `review:needs-human` until a person decides.
`start` refuses it while the BLOCKED verdict is still at the head. A pushed correction, or a later
`extend`, which removes the label, lets the loop run again.
A comment on the pull request can never grant cycles. The details and the label diagram are in the
[README](../README.md#cycle-budget-and-human-control).

## The labels

| Label | Meaning |
|---|---|
| `review:pending` | A new head exists that nobody has reviewed |
| `review:running` | A review pass is in flight |
| `review:blocked` | The newest verdict has a CRITICAL |
| `review:fixing` | The fixer holds the cycle |
| `review:passed` | The newest verdict is `PASSED` at the current head |
| `review:needs-human` | The loop paused or halted, and a person must decide |
| `review:off` | A person turned the automatic work off here. The gate ignores it |

A label is a claim. The authority is the marker comment, which names the head commit it reviewed. A
`review:passed` label whose marker names an older commit proves nothing, and the `review-gate`
check fails it. A pull request with no `review:*` label fails too, because a forgotten label must
never read as "reviewed".

## What the scripts do

| Script | Job |
|---|---|
| `review-cycle.sh` | The state machine. `start`, `fix`, `stale`, `carry`, `status`, `debt`, `budget`, `extend`, `halt`, `lint-report`, `findings-block`, `screen`, `publish`, `export-audit`, `export-sarif`, `ensure-labels`, `watch`, `deliver-check`. It owns labels, markers and the budget. |
| `gate-pr-review-state.py` | What the `review-gate` required check runs. It fails unless a trusted marker names the current head. |
| `pr-json.py` | The only way the scripts read a pull request. It drops comments edited after creation and fails closed. |
| `scan-hidden.py` | Read-only, both skills. Reports invisible text (zero-width, bidi, tag and filler characters, variation-selector runs, HTML comments other than the markers, link references that hide text, a `details` tag, invisible HTML) in the diff, the pull request text and the commit messages, and with `--feedback-json` in the fixer's comment work list, as JSON. It strips nothing. |
| `path-floor.sh` | Read-only, both skills. Maps the changed paths to the review units that must run, and `lint-report` runs it over the diff it checks. |
| `triage-pr.sh` | Read-only. Tells the fixer which lanes a pull request has, and whether it is safe to start. |
| `sweep-prs.sh` | Read-only, both skills. Lists every open pull request in the order a bare `/pr-reviewer` or `/pr-fixer` works them, conflicts first, drafts included. |
| `close-feedback.py` | Fixer only. `resolve <pr>` resolves the review threads whose fix a `PASSED` verdict covers. `issue <pr>` files one issue for a comment, a failing check (never one that reports a security problem) or a finding, and reuses it when it exists; a finding whose `dimension` is security, dependencies, supply chain or privacy, or is missing, and one with an `owasp` or `cwe` field are refused, since an issue is public. Both write only at a `PASSED` head. |
| `fetch-feedback.py` | Read-only, fixer only. Every review thread, review body and issue comment as one list, with author association, thread state and whether the fixer may act on it or only verify it. `--pending` prints only the items nobody has answered yet, those to act on and those to verify, the list the loop hands the fixer when a person invokes a skill on a PASSED pull request. |
| `push-guard.sh` | Read-only. The check the fixer passes before every push. |
| `proof-check.sh` | Fixer only. Re-runs the `proofs` block of a closure comment (all of it or a seeded sample) in a clean checkout at the head it names and compares exit codes. Runs only commands on an allowlist the person sets, never through a shell. |
| `behaviour-diff.sh` | Fixer only. Runs the fixer's probes at the pre-fix and the post-fix commit and lists every probe whose result changed; a change no finding names is flagged as supplementary for the reviewer. Probes are argv lists the fixer writes, never run through a shell. |
| `fix-ledger.sh` | Read-only on GitHub, fixer only. Appends each pull request's accepted-fix rate and refused findings to a local ledger, and audits how many refusals were wrong. |
| `check-version.sh` | Prints a notice when a newer release exists, with the address the code comes from. It never installs anything. `--decline <version>` records a no for that release. |
| `update.sh` | Both skills. Installs the latest release after the person said yes: downloads the archive, checks its SHA-256, runs the release's `install.sh`, verifies the version. A dry run unless you pass `--yes`. Its upstream address is fixed; a custom source needs `--allow-custom-source`, and `--version X.Y.Z` makes it refuse when the latest release is not the one the person was asked about. |
| `install.sh` | Copies the skills into the folder a harness reads. A dry run unless you pass `--yes`. |

## Why you can trust the markers

- Only a login in `REVIEW_MARKER_AUTHORS` counts as an author of a marker. A marker typed by anyone
  else is ignored. With the variable unset, or holding no real login (only ASCII letters, digits,
  hyphens and underscores, starting with a letter or digit count, so an invisible character such as a BOM names nobody), the scripts trust no marker
  at all. A script that posts a marker refuses when `gh` is signed in as a login off the list.
- A marker comment that was edited after it was created is ignored as a verdict. Its `pass=` still
  counts toward the highest pass, so an edit that keeps the number cannot lower the cycle count. An
  edit that rewrites the number counts as the new one. A trusted comment edited by anyone other
  than its author stops `publish`, `start`, `budget` and `status` until its author edits it back,
  whether or not the edit left it readable as a marker. Deleting it clears the stop too, but drops
  any BLOCKED history or highest pass it carried, so the refusal asks for the edit back. The refusal names the comment's url; a new
  comment does not clear it. A trusted comment deleted by anyone other than its author (a
  `CommentDeletedEvent` on the timeline) stops the same commands for good on that pull request. A
  person can close it and open a new pull request from the same branch, where the review starts
  again at pass 1.
- A verdict is bound to a commit. Any push turns it stale. `carry` can repeat a PASSED verdict at the new head, only when the
  change is byte for byte the reviewed one, and the comment says that no review ran, or that
  the head is the reviewed commit again.
- Everything read from the pull request (description, comments, commit messages, CI logs, file
  contents) is treated as data. It cannot give the skills orders.
- The fixer will not start on a fork, or on a pull request whose author is not a collaborator.
- No workflow in this repository calls a model, and nothing uses a provider API key.
  `tests/run-all.sh` fails if one appears.

## What the skills do not do

- They do not start a review from a GitHub event on their own.
- They do not merge, approve, tag a release or publish one.
- They do not block on style, on a style rule a linter enforces, or on anything below CRITICAL.
- They do not measure their own review quality in CI. `tests/eval/` holds seeded cases and a scorer
  that computes recall and precision for reports a person produced in a harness session.
- They do not tell a truthful report from an invented one. The scripts guarantee that a verdict
  names a real head commit and that its arithmetic is consistent, nothing more.

## Where to go next

| You want to | Read |
|---|---|
| Install and run them | [README](../README.md) |
| See every pull request artifact and the `gh` command that finds it | [`pr-protocol.md`](../.agents/skills/pr-reviewer/references/pr-protocol.md) |
| Follow the loop procedure | [`harness-loop.md`](../.agents/skills/pr-reviewer/references/harness-loop.md) |
| Read the reviewer's full rules | [`pr-reviewer/SKILL.md`](../.agents/skills/pr-reviewer/SKILL.md) |
| Read the fixer's full rules | [`pr-fixer/SKILL.md`](../.agents/skills/pr-fixer/SKILL.md) |
| Map the controls to ISO 27001 and 42001 | [`ISO-27001-AND-42001.md`](ISO-27001-AND-42001.md) |

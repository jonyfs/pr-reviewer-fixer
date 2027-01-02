# Changelog

All notable changes to `pr-reviewer` and `pr-fixer`. Both skills ship together under one version.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## 0.46.0

A review reads the rules a project keeps for part of its tree.

- **`context-pack.py` reads every `AGENTS.md`, `CLAUDE.md` and `.claude/CLAUDE.md` in the folders above a changed file.** It
  stopped at the nearest one, so a rule in `services/AGENTS.md` was lost when `services/pay/` had its own.
- It reads `.claude/rules/**/*.md` whose `paths` match a changed file, and `.github/instructions/` by `applyTo`, subfolders
  included. A rule with neither, or with a form it cannot read in full, is always read. Of the ones in reach that apply to no changed
  file, 20 are named and the rest counted. A folder of rules that is a link is named as skipped.
- It reads the whole repository when it is started from a folder below the root. It read only that folder, and exited 0.
- What a pull request changed is now read from the merge base, so a base that moved on is not taken for the branch's edits.
- **A review of a project with the skills installed uses the same script.** It read six files at the root, by hand.
- `pr-fixer` reads the rules of a file's folders before it edits the file.
- `advisories.py`: the header says what happens to an action named like a version, and two forms of npm range have a test.

## 0.45.0

A review looks up the published advisories on the dependencies a change adds.

- **New script `advisories.py <base> <head>` (reviewer only).** The checks asked for "no known CVEs", and nothing looked any up.
  It asks GitHub's dependency review API, with one GET, and prints the high and critical advisories on the versions the change
  adds. Advisories the replaced version had too are counted apart, and so are low, moderate and development-only ones.
- It says what it could not check: a manifest or workflow the answer does not name, an action pinned by a commit id or a branch,
  a package with no version or given as a range, an incomplete snapshot, or no answer at all,
  such as the 403 of a repository whose dependency graph is off. The report carries those lines, and none of them reads as clean.
- An advisory is evidence, not a finding: the reviewer still grades it by whether this project can meet the flaw.

## 0.44.3

`base-scanner` works where the skills are installed outside `.agents/skills/`.

- **`review-cycle.sh base-scanner` reads the base's scripts from the folder the running copy is installed in**, such as
  `.claude/skills/`. It looked only in `.agents/skills/` and refused in a project install made with
  `install.sh --harness claude-code`. When the base has no whole copy there (no folder, an install with no
  scanner, a folder of links), it still reads `.agents/skills/`.
  A copy installed outside any git checkout still reads `.agents/skills/`.
- It names the branch and folder it read on stderr. Stdout is still the path alone.

## 0.44.2

`carry` never guesses which commit was reviewed.

- **`review-cycle.sh carry` refuses, and a review is owed, when the verdict is a kept copy and its reviewed commit cannot be
  read.** It used to take that copy for a review and name its head (PR 218 N1).
- After a force-push back to the reviewed commit, the comment says that this head is the one the review read. It used to say
  that no review ran there (PR 218 N3).
- Tests cover a review that opens like a kept copy or quotes one whole, a kept copy with CRLF line ends (PR 218 N2), and the
  words that 0.44.0 and 0.44.1 posted.

## 0.44.1

`carry` names the commit the review read in one more case.

- **`review-cycle.sh carry` takes the reviewed commit from the verdict it keeps**, not from the oldest marker of the pass. When
  two sessions published a PASSED verdict for one pass at different commits, it named the older one, which it had not compared
  (PR 217 N8). The comment now gives that commit id in full.
- Tests cover a marker quoted inside a comment and a marker in another letter case (PR 217 N9).

## 0.44.0

A PASSED verdict can survive a push that did not change the change.

- **`review-cycle.sh carry <pr>`** repeats a PASSED marker at the new head after a merge of the base, a rebase or a reworded
  commit. The change must be byte for byte the reviewed one: the same paths, modes and contents, before and after. The
  comment says that no review ran and names the reviewed commit. The pass number stays, so no correction cycle is spent.
- It refuses, and a review is owed, when the base touched a file of the change, a path of the mandatory floor or a file of
  project rules, when the pull request ever changed its base (by hand, or by GitHub when a stacked one is retargeted), when a
  commit message holds hidden text, and in every case it cannot read. A BLOCKED verdict is never kept.
- **It cannot see whether the base changed code that the change calls.** Only the checks of the pull request cover that.
- The gate and the marker format did not change. The loop tries `carry` once in step 1. The local audit line of a kept verdict
  names the reviewed commit in `kept_from`.
- `review-cycle.sh watch` counts its 7 days from the first marker of the pass, so a kept verdict does not extend a watch.
- `path-floor.sh` lists a moved submodule that `ignore = all` in `.gitmodules` hid from it, and reads every path when it runs
  from a folder with git's `diff.relative` set.
- `BASELINE.md` says why the recorded lens runs no longer re-score to the published figures (PR 215 P1).
- `report-contract.md` says that a lower NOTE limit in `REVIEW.md` still lists security and privacy notes (PR 216 N6).

## 0.43.0

A project can keep rules for the review only, in a `REVIEW.md` at its root.

- **`REVIEW.md` is read from the base commit, next to `AGENTS.md` and `CLAUDE.md`.** It may add checks, declare an
  invariant, name topics that get no NOTE and ask for fewer NOTEs. It may not lower a CRITICAL or a WARNING, keep a security
  or privacy finding out of the report, skip a mandatory unit or a screen, or change the verdict: such a line is ignored and the
  coverage note names it. The table is in `references/targets-and-context.md`. These limits are instructions to the
  agent, and no script checks them. The effect on the quality of a review was not measured.
- `path-floor.sh` makes security mandatory at `max` for a change to `REVIEW.md` at the root, `push-guard.sh` puts it in the
  `instructions` class, which the fixer does not push, and `context-pack.py` reads it as a binding file. A file of that name
  in a directory is an ordinary document.
- The catalog records that the independent verifier (item 21) was measured and dropped.

## 0.42.2

Closes the declared debt of the pull requests merged so far, or records why a note stays as it is (`docs/OPEN-DEBT.md`).

- `lint-report` and `close-feedback.py` accept the dimension `data and migrations`, as they did `data migrations`
  (PR 211 N3).
- When GitHub does not give the diff of a pull request, `lint-report` names the way out: `--diff`, `--base` (the commit of
  the base branch) and `--head` in place of the number. The limit on files GitHub takes for binary is written down
  (PR 211 N1, N2).
- `sweep-prs.sh` says on stderr when its list may be cut. GitHub gives a search at most 1000 results, so the old note, for
  more than 1000, could never appear (PR 180 N8).
- **"Slow commands" in both skills**: a probe does not start a runner that is parallel by itself, a run meant to fail needs no
  second run in the reviewer either, a local failure that load does not explain is reported as a possible race, a timing
  run allows reading but no other command, and copies made in the scratchpad are deleted (PR 209 N8 to N12).
- Tests: `run-all.sh` refuses a bash suite with a `git init` whose failure does not reach an `|| exit 1` on its line, and five
  suites were corrected. The deadline of `context-pack.py` has its first rows (PR 160 N15).
  The lens scorer reads an optional `max_severity` (PR 172 N4). New rows cover git settings that hide an added line (PR 211 N5).

## 0.42.1

Closes the notes N7 to N10 the PR 210 review left as debt.

- **`lint-report` reads the changed lines of a `pre-existing` entry from git or GitHub, besides `--diff`.** A `--diff` file that
  was coloured, had another prefix or left the changed file out let a new defect pass as one the base already had. An
  entry that names a symbolic link is refused, since the diff shows the file it points to (N7).
- **A `pre-existing` entry needs a dimension that says something.** `-`, `data` and `data handling` were accepted as safe in
  public by `lint-report` and `close-feedback.py`. `data integrity`, `data migrations` and `error handling` still are (N8).
- **`lint-report` refuses a `severity` other than CRITICAL, WARNING or NOTE, in capitals.** A typo such as `CRTICAL` took the
  finding out of the counts, and with it the block.
- When GitHub does not give the head of the pull request, the message says so and no longer advises `git fetch`.
- Tests cover four branches that had none, and compare the list of public dimensions with `dimensions.md` (N9, N10).

## 0.42.0

Four ideas taken from Claude's own review and fix commands, after a comparison with these skills.

- **A report lists at most five open notes.** The coverage note says how many were left out (`Notes omitted: N.`), and
  `review-cycle.sh lint-report` refuses a sixth. A CRITICAL or a WARNING is never left out.
- **A defect the base already has is listed apart and does not block.** It carries `status: pre-existing` in the findings
  block and is not counted. `lint-report` refuses that status on a line the change adds or beside one it removes and
  does not replace, without a `scenario:`, for a path that is not a file of the head commit (which has to be in the local
  repository), and under any dimension not known to be safe in public, since a security defect goes to a person. After a
  `PASSED` verdict `pr-fixer` files each as an issue; `close-feedback.py issue --finding` takes a CRITICAL only with that status.
- **`review:off` keeps the skills off one pull request.** `sweep-prs.sh` and `triage-pr.sh` skip it with `opted-out`, a watch
  ends, and the loop does not start by itself. The gate does not read it, so it never lets a pull request merge. Run
  `review-cycle.sh ensure-labels` again to create it.
- `lint-report` refuses a finding whose `status` is not one of the known words. Before, a typo took the finding out of the
  counts, and with it the block.
- The reviewer also checks comments that no longer match the code, types that allow a state the code treats as impossible, and
  fallbacks that hide a failure. Both skills warn that a posted comment can start other automation. The effect of these
  texts on review quality was not measured.

## 0.41.0

- **Both skills say how to run slow commands.** Suites, mutants and checks that do not depend on each other start together,
  up to about half the machine's cores, a limit the session shares with its probes. A run that measures time runs alone. A run
  that fails beside others is run again alone and both results are reported. A script that measures something is written to
  finish in about a minute, or longer when a shorter run would not be reliable. Every test and check still runs, as often as
  before. The rule is in the reviewer's `references/agents-and-dispatch.md` and the fixer's `references/falsify-and-prove.md`,
  and in both probe briefs. It is based on the advice about slow commands in Anthropic's prompting guide for Claude Opus 5.6.
  How much time it saves was not measured.

## 0.40.5

Closes the notes N1 to N8 the PR 207 review left as debt.

- **A test suite no longer works in the checkout when its `git init` fails.** From a `pre-receive` hook `git init` fails, and
  `tests/preflight` then committed and ran `git reset --hard` in the checkout around it, so uncommitted work was lost. The
  suites unset `GIT_QUARANTINE_PATH`, each stops at a `git init` that fails, and every suite whose scratch folder is in the
  checkout sets a ceiling too, which git does not find when the path of the checkout holds a colon or is written in another
  letter case. `tests/run-all.sh` checks the suites before it starts any, and starts none when a line is missing (N1).
- The suites unset `GIT_REFERENCE_BACKEND` too (N8). A `safe.directory` given through git's configuration variables is
  dropped with them, and `docs/REFERENCE.md` says where to put it (N3).
- `fetch-feedback.py` and `references/pr-protocol.md` name all three banners (N2).
- Tests: a banner typed by another login (N4), a commented line with a tab (N5), the list of variables read from
  `run-all.sh` (N6), and what a suite was given printed on one line (N7).

## 0.40.4

Closes the notes N1 to N8 the PR 206 review left as debt.

- `close-feedback.py issue --comment` refuses a comment by a trusted login that opens with the banner of a base merge, as it
  does for the other two banners, and `fetch-feedback.py --pending` leaves such a comment out. 0.40.3 said this was
  settled, and it was not (N5).
- `tests/run-all.sh` and every suite also unset `GIT_CONFIG`, `GIT_CONFIG_PARAMETERS` and `GIT_CONFIG_COUNT`: with the first
  one set, a suite's `git config` wrote to the file it names (N4).
- The check of the suites accepts a tab before a comment (N3) and states its limit (N7). Its tests now fail when `run-all.sh`
  stops clearing any one of the variables (N1), and when the line it prints is not the one to add (N2).
- `docs/REFERENCE.md` names the two lines every suite needs (N6), and `AGENTS.md` says the dummy `GH_TOKEN` is about
  github.com (N8).

## 0.40.3

Closes the notes N14 to N19 the PR 205 review left as debt.

- **A test run started by a git hook no longer touches that hook's repository.** With `GIT_DIR` set, a suite's `git init`
  and `git add` replaced the index of the repository it named, and staged work there was lost. `tests/run-all.sh` and every
  suite now unset git's repository variables, and `run-all.sh` refuses a suite that does not (N18).
- The check of the suites names a `run.sh` that is a link to nowhere (N15) and prints the line to add; `AGENTS.md` states
  the rule (N19). Its tests hold two more cases (N16, N17).
- The help of `close-feedback.py issue --comment` says exactly which comments by a trusted login are refused: one that opens
  with the banner of `pr-reviewer` or `pr-fixer`, or with the id of a finding that is, or may be, about security (N14).

## 0.40.2

- **An issue is filed in the pull request's own repository.** `close-feedback.py issue` read the issues of that repository
  but left the target of `gh issue create` and `gh label create` to the folder it ran in. Both now get `--repo`.
- **A test can no longer write to GitHub.** Mutation runs of `tests/close-feedback` deleted the fake `gh` while processes
  still used it, and the real one on PATH filed eleven test issues (191 to 199, 201 and 202, all closed). Every suite
  now sets a dummy `GH_TOKEN`, the five shared fakes refuse to serve without it, and `tests/run-all.sh` checks for it.
- The mention screen refuses an at sign right after an entity with no semicolon, whatever the entity (PR 203 N7).
- An issue comment that opens with a finding id is a person's and can be filed; only a review-thread comment that does is
  the reviewer's own (PR 203 N6). One by a login in `REVIEW_MARKER_AUTHORS` that opens with the id, as in `[W2]`, of a
  finding `--finding` refuses at that head is refused too; another spelling, login or an older verdict's id is not looked
  at. A comment by such a login with the fixer's banner is refused as a source.
- `push-guard.sh` check 7 also reads `rustfmt.toml`, `.rustfmt.toml` and `.scalafmt.conf` as linter configuration (PR 189 N14),
  and its tests cover the six linters of the table that had no row (PR 189 N13).
- `tests/tool-step` checks what the fakes of three of its sections print (PR 190 N11), and `tool-step.py` says what its two limits bound and
  why the sentinel is two lines past the data (PR 190 N12 and N13).
- Texts that were behind the code or each other: who owns a security finding, what a watch names, the public stopped line,
  the `owasp` and `cwe` fields (PR 203 N8 to N11; PR 204 N1 and N2).

## 0.40.1

Closes the notes N11 to N17 the PR 200 review left as debt.

- **`close-feedback.py issue` refuses two more texts and sources.** An at sign written as an entity is refused wherever it
  stands, and so is one followed by an entity (N14). A finding on dependencies, supply chain or privacy, or with an `owasp` or
  `cwe` field (which `findings-block` now prints), is refused like a security one: a person owns it (N16). The reviewer's
  own comments are refused as a source; `--finding` files those.
- **Watch.** A failing check can start a dispatch; pending `verify` items alone cannot (N11). What a gate stopped is tried
  again at the next check and reported again only when the reason changes (N12).
- When a reused issue is about something else, the thread is answered `Escalated (issue mismatch): ...` (N13).
- For a security problem every public text carries the check name, the run link and `escalated to a person` only, the status comment included (N15).
- `AGENTS.md` and `docs/REFERENCE.md` state the security exception for failing checks (N17).

## 0.40.0

- **A PASSED pull request is worked to the end.** Invoking either skill on one used to stop at "nothing owed". The loop
  now reads its failing checks and every unanswered comment, dispatches the fixer once for both, and has a push reviewed again.
- **Threads are resolved, whoever opened them.** New `close-feedback.py resolve <pr>`: after a PASSED verdict, it resolves
  each thread the fixer answered with `Closed in <sha> (`, when that commit is in the reviewed head and nobody has written
  since. The fixer no longer resolves a thread at the push. `may_resolve` left the output of `fetch-feedback.py`;
  `viewer_can_resolve` is new.
- **Everyone's comments are read.** A comment by an author without write access is now `verify: author not trusted` (it was
  `not-acted`): the fixer checks the claim itself. It can end in an issue or a reply, never in a push.
- **Issues.** New `close-feedback.py issue <pr>`, at a PASSED head only: `bug` or `tech-debt`, for a comment, for a failing
  check the pull request does not fix, or for a WARNING left as debt. One issue per source, reused when it exists; at most
  `FIXER_MAX_ISSUES_PER_PR` (5) per pull request. Its text is screened for secrets, hidden content and `@name`. A security
  claim, or a failing check that reports a security problem, goes to the person, never into a public issue. New reply form: `Filed as #<issue> (`.
- `review-cycle.sh fix <pr> --check` runs the fork and author refusals and moves no label; the loop and the fixer run it before
  any code of a PASSED pull request. `review-cycle.sh unfix <pr>` gives `review:passed` back when a correction pushed nothing.
- `fetch-feedback.py` prints `edited_at`, and a thread comment edited after the fixer's reply is pending again.
- **The watch works a trusted author's new comment without asking first**, inside the cycle budget. A comment by anyone else
  never starts work in a watch; it waits for the next dispatch or for a person's invocation.

## 0.39.1

Closes the notes the PR 188 review declared as assumptions about later tool releases.

- **A file counts as checked only when the tool reached its end** (PR 188 N1, N2). `tool-step.py run` appends a
  sentinel line to its copy of each file, which the fixed rule set must flag (SC2086 for shellcheck, B006 for ruff).
  Without that result the file is a `tool-error`: `unsupported`, `syntax`, `skipped`, or the new reason `incomplete`
  when the tool stopped and said nothing. An SC1xxx error is still `syntax`; the codes that are not grammar
  errors no longer decide whether the file was read, only the sentinel does. A file that ends in the middle of a
  command (`a &&`, a decorator with nothing under it) is still `syntax`: the file is also read without the
  sentinel (a shell file only when `bash -n`, which runs nothing, rejects it). `$a[0]` and `$10`, valid shell, are no longer `syntax`.
- **The tools run with an allowlisted environment** (PR 188 N3): `PATH`, `HOME`, the temporary folders, the locale,
  `XDG_DATA_HOME` and the settings of pyenv, asdf and mise. A setting a later release starts to read cannot change the output.

## 0.39.0

- **The fixer cannot silence a linter to close a finding** (closes PR 186 N3). `push-guard.sh` has a check 7:
  - **What it refuses**, with reason `suppression`, naming the path and line and the kind:
    - a commit that adds a lint suppression directive, using the same kinds as the reviewer's
      `tool-step.py suppressions` (`# noqa`, `# type: ignore`, `eslint-disable`, `# shellcheck disable=`,
      `NOSONAR`, `nosec`, `//nolint` and the others);
    - a commit that changes a linter's or formatter's configuration:
      - dedicated files, by name: `ruff.toml`, `.shellcheckrc`, `.eslintrc*`, `.pre-commit-config.yaml` and
        the others;
      - the lint sections of `pyproject.toml`, `setup.cfg` and `tox.ini`;
      - the top-level `eslintConfig`, `prettier` and `stylelint` keys of `package.json`.
      The lint part of a shared file is compared before and after the commit, so deleting or renaming a
      section is refused too, and a change elsewhere in the file passes.
  - **What passes:** keeping the suppression the replaced line already had, adding a reason to it, or narrowing
    its rule ids (naming ids on a blanket directive included). Every directive on a line is judged. Moving one
    to another line, or widening it to a blanket directive, is refused. Prose files and a directive inside a
    quoted string (a test fixture) are skipped.
  - **Docs:** posture rule 2 (`SKILL.md`, `posture-and-config.md`), catalog #69, `HOW-IT-WORKS.md`,
    `REFERENCE.md` and `AGENTS.md` say the same.
  - **Sync check:** `tests/run-all.sh` checks that the guard and `tool-step.py` hold the same directive kinds and patterns.

## 0.38.2

Closes the four notes the PR 187 review declared as debt.

- **A `tool-error` line names its reason** (PR 187 N4). It is now `tool-error <tool> <reason> <path>`, with
  `failed`, `timeout`, `budget`, `syntax`, `skipped` or `unsupported`, and `tool-error git unreadable <path>`.
  The reason comes before the path, which can hold spaces. The agents' coverage line says which.
- **A ruff syntax error is called one** (PR 187 N1). ruff prints `invalid-syntax` both for a file it could not
  parse and for an error it found after a full parse (a duplicate parameter), and no field of its output
  tells them apart. Both are reason `syntax`; neither is valid Python, so the agents read the file either way.
- **An unknown shellcheck stop code fails closed** (PR 187 N2). `run` no longer passes `--include`: shellcheck
  runs every check, only the fixed rule set becomes results, and any SC1xxx at `error` severity is a
  `tool-error` (`unsupported` for SC1071, `syntax` otherwise). The exceptions are the codes after which
  shellcheck 0.11 was measured to check the rest of the file (SC1017, SC1018, SC1045, SC1082, SC1102, SC1103,
  SC1128); a code missing from that list only over-reports. A stop code a later release adds is a
  `tool-error`, not silence. `SHELLCHECK_OPTS`, which shellcheck reads even with `--norc` and which could hide
  a syntax error or every result, and any `RUFF_*` setting no longer reach the tools.
- **Forced colour no longer hides every result** (PR 187 N5). With `FORCE_COLOR` or `CLICOLOR_FORCE` set, ruff
  coloured its output even into a pipe (`NO_COLOR` does not override them), and `run` printed nothing for any
  Python file. The tools now run without those variables and with `NO_COLOR=1`, and any colour or hyperlink
  sequence left in their output is stripped.

## 0.38.1

- **A file shellcheck or ruff cannot parse or skips is no longer silent.** `tool-step.py run` passed such a
  file as if it were clean. Ruff's `invalid-syntax` line matched no rule, and ruff skips a `.py` file that is
  not UTF-8 with only a stderr warning and "All checks passed!". Shellcheck's parse stop (SC1072, SC1089...)
  and its refusal of a shell it does not support (SC1071: a `.sh` file with a zsh or fish shebang) fell
  outside `--include`. Such a file now prints `tool-error <tool> <path>`, after any result found, so the
  agents review its rule classes themselves. `AGENTS.md` says the same.
- **A change that breaks an unchanged line reaches the agents.** `run` prints results on changed lines only,
  and the agents skipped the fixed rule classes on every file the tool ran on. They now skip them only on
  changed lines (`agents-and-dispatch.md`, "Tool step").
  Both were noted by the PR 186 review, outside its scope.

## 0.38.0

- **A defect a CI linter would also flag is reported.** The `linters` lines of `tool-step.py` (each linter the
  repository configures at base, and whether CI runs it) are now coverage data only: they no longer delegate a
  rule class away from the review agents. A style or formatting rule a linter enforces is still never a
  finding. Measured first (PR 185, `docs/evals/2026-12-17-linter-routing.md`): given `linter ... ci yes`, the
  reviewers still reported every defect the CI tool would flag, with no more false alarms on clean twins, so the
  routing did nothing and could only drop a defect where a project configuration turns the rule off. Closes
  PR 177 N4. `SKILL.md`, `agents-and-dispatch.md` (the Tool step section and the agents' "Do not report"
  line), `scale-and-verification.md` (self-verification step 3), `targets-and-context.md`, the `tool-step.py`
  docstring, `HOW-IT-WORKS.md`, `REFERENCE.md` and `llms.txt` say the same.
  `tool-step.py` behaves as before (its docstring changes only); `run` results stay evidence.

## 0.37.0

- **A bare invocation sweeps every open pull request.** `/pr-reviewer` with no target and `/pr-fixer`
  with no number no longer fall back to the checked-out branch: the session runs the new sweep in
  `harness-loop.md` ("Sweep: every open pull request"). New read-only `scripts/sweep-prs.sh` (both
  skills, identical) lists the open pull requests in work order: conflict first, then fix (BLOCKED),
  check, review, verify, and the skipped ones (any fork, since `fix` refuses every fork;
  `review:needs-human`; a live label) last. At most `SWEEP_MAX_PRS` (default 10) workable pull requests, in
  work order; skipped ones are listed and never take a place. Each pull request gets its own loop of fresh sub-agents with its number named, one
  at a time; a conflict goes to step 0 as soon as the sweep sees it. Drafts are worked, since these
  skills open every pull request as a draft. An escalation or the budget question stops one pull
  request, not the sweep. The sweep never merges and never works a skipped pull request. Tests:
  `tests/sweep/run.sh` (15 rows) and phrase guards in `tests/run-all.sh`.

## 0.36.0

- **A principle name is not a failure** (item 7 of `docs/designs/2026-12-14-review-depth.md`, rows X1 and
  X3). `review-cycle.sh lint-report` refuses an open WARNING whose claim rests on SRP, DRY, KISS, YAGNI,
  SOLID, the Law of Demeter, "clean code" or a similar name and has no `scenario:`, under either
  `REVIEW_BLOCK_AT`; without a scenario it is a NOTE. `severity-and-verdict.md` gains a table for tool
  results: a tool's own label (a "blocker" smell, a hotspot) is input, never this skill's severity. The acronyms
  match in capitals only, so "dry run" or "no solid lock" is a plain word; OCP and LSP are not matched, since
  they also name a platform and the language server protocol; a spelled-out name that is also an
  everyday phrase ("open/closed", "clean code", "keep it simple") counts only right before "principle". Replayed on the 98 trusted verdict comments of
  pull requests 120 to 176, none would have been refused, but that replay could not refuse anything: 77 ran
  under `block_at=warning`, where the scenario check already applies, and the other 21 had no WARNING. The check
  ships unmeasured, as a format rule. The
  identifier-existence and per-hop checks of that item are left out: they cannot be decided reliably by a
  script.
- **Known-fix rows measured and dropped** (item 8 of the study). A paired blinded run over the 60 data
  integrity, reliability and scalability lens cases found no drop in clean twins drawing a CRITICAL or
  WARNING (22 of 30 in both arms), so the text is not shipped. The run is in
  `docs/evals/2026-12-15-known-fixes-ab.md`.
- **Tool step debt of 0.33.0** (notes N5 to N8 of PR 177). The diff is read with `--inter-hunk-context=0`, so a
  reviewer's own git config cannot merge hunks and lose lines; a `disable=` key in a shellcheck directive (even
  `=all`, even after `source=`) no longer hides results in `run`, and is listed as a suppression;
  `# ruff: disable[...]` is listed as a suppression; a `description:` or an `echo` line in a workflow no longer counts as CI running a tool.

## 0.35.0

- **`pr-fixer` carries the rest of what `pr-merge-fixer` knew.** An audit of the 0.30.0 `pr-merge-fixer`
  tree against `pr-fixer` found every conflict rule, threshold, class, escalation trigger and script
  carried, and six statements lost when 0.31.0 merged the skills. They are back: the merge closure has a
  tier (`fast`, transcribing); the context that wrote a merge never takes a review declared not
  independent, and a new session runs the owed pass; an escalation's stopped line names each file and
  its class; the merge closure redacts and screens again on a screen hit; a unit's brief carries no
  other unit's reasoning; the key checks state the pass after a merge as owed, never done, and who starts the loop
  again; a `fix` refusal leaves nothing to abort; skipping `start` without a fresh agent says why; and the
  merge finish line opens the merge closure. Without per-subagent control, lanes keep the workflow's order
  (a conflict first) and a merge's units run deepest first, in both `execution-profiles.md` and
  `conflict-orchestration.md`. `harness-loop.md` no longer offers a review declared not independent after
  a merge the same context wrote. The 0.20.0 design note says the skill it describes is gone.
  `tests/run-all.sh` guards each restored sentence with its own phrase.

## 0.33.0

- **A tool step before the review agents** (item 6 of `docs/designs/2026-12-14-review-depth.md`).
  `scripts/tool-step.py` in `pr-reviewer` lists the linters the repository configures at base and whether CI
  runs them, runs `shellcheck` and `ruff` on the changed shell and Python files with a fixed bug-class rule set
  and no project configuration, and lists the lint suppressions the change adds. Only results on changed lines
  are printed. A rule class a linter owns in CI is no longer a model finding, a tool result is graded by
  the skill's own severity rules, and a missing tool is one coverage line; a tool that is missing, failed or
  runs only outside CI delegates nothing, and security findings and CRITICALs are never delegated. The diff
  is read with pinned options, so a `-diff` attribute or a user's git config cannot hide lines, and a file
  name cannot forge an output line. The script runs no model and no network. Not yet measured on the lens set; the held-out run of the design study is still to do.

## 0.32.0

- **Reviewer comments reach the fixer.** When a person invokes `pr-reviewer` or `pr-fixer` and the verdict
  at the head is PASSED, the review loop reads the feedback of trusted reviewers that nobody answered
  (`fetch-feedback.py --pending`): open threads, CHANGES_REQUESTED or COMMENTED reviews and issue
  comments. If there is any, it dispatches `pr-fixer` in comment-only mode; a push makes the head new and
  the reviewer runs again. A thread is answered by a fixer reply in it, a review or comment by a closure
  that names its url. Comments the skills post are never pending, and a comment never starts the loop by
  itself. On an older pull request the first run lists the already handled reviews and comments once,
  because older closures name no urls.
- **Less review noise, and a looser gate.** A missing test for new logic is now a NOTE. It is a WARNING
  only when a fix or behaviour change has no test that would fail if undone, a test is removed or
  weakened, or the project requires tests. Untested money, authorization or migration code is no longer
  CRITICAL unless the project declares that invariant, so it no longer blocks by default. A WARNING has
  to show a failure or a maintenance cost; unrequested hardening is a NOTE, except where the security or
  privacy checklist grades it WARNING. Some real defects now come out as a NOTE too: on the 2026-12-14
  lens sample, a deploy that does not wait for its rollout and an unneeded dependency. A project that
  wants missing tests to be a WARNING says so in its rules; a WARNING blocks only under
  `REVIEW_BLOCK_AT=warning`.
- **Safer conflict runs and upgrades** (debt of 0.31.0 and 0.31.1). A conflict-only run always scans the
  commit messages itself, runs the hidden-text scanner from the installed copy of the skills (the base branch's
  where they are tracked), never the pull request's, and leaves the PR text and commit messages out of a resolver's brief when the scan did not
  run. The review loop stops before a fixer dispatch when it cannot read the labels. `update.sh` says when
  an upgrade adds `pr-fixer` in place of `pr-merge-fixer`, as `install.sh` already did.
- **Design study: specialist personas** (`docs/designs/2026-12-14-specialist-personas.md`). A role
  label alone does not make a better reviewer; context packs and routing by language and domain do. The
  four stances stay. Documentation only.

## 0.31.1

- **Upgrade and conflict-only fixes** (follow-ups to 0.31.0). `install.sh` says when an upgrade adds
  `pr-fixer`, which edits code and pushes, in place of the retired `pr-merge-fixer`. A conflict-only run stops
  on `review:needs-human`, reading the labels before `fix` withdraws it; the review loop then
  asks the budget question instead of dispatching a merge. A conflict already escalated in a run
  is not classified again by its final recheck.

## 0.31.0

- **`pr-merge-fixer` is retired; `pr-fixer` resolves merge conflicts.** The fixer checks for conflicts at the
  start of a run and again after its corrections, merges the base into the head (never a rebase), resolves per
  file at a tier per unit, or escalates. The playbook is in `pr-fixer/references/conflicts.md` and
  `conflict-orchestration.md`. The review loop dispatches the fixer in conflict-only mode; `conflict owed to
  pr-merge-fixer` is gone. The merge closure marker `pr-merge-fixer-closure` is unchanged, so old comments are
  still read; the banner says `Written by pr-fixer`.
- **Upgrading.** `install.sh` accepts the name `pr-merge-fixer`, so `update.sh` from 0.30.0 and older keeps
  working: an existing folder becomes a stub that points to `pr-fixer`, and you can delete it. A fresh install
  creates none. An install that held only `pr-reviewer` and `pr-merge-fixer` gets `pr-fixer` added.
  `--skill both` is now the same as `all`. A loop that dispatches `pr-merge-fixer` by name must
  dispatch `pr-fixer` (a breaking change, hence the minor bump below 1.0.0).

## 0.30.0

- **`context-check.py`** (slice 2 of the remote-review context design): a remote review's report is held to the pack
  `context-pack.py` made. It copies a `Project context:` line and a `Context confidence:` line (never bolder than the pack
  supports), a finding that leans on a project rule cites `rule: <path>#<anchor>` in a file the pack read, only a binding
  file (instructions, constitution, contributing) can justify a CRITICAL or a WARNING, and a `source: project-rule` claim
  with no rule is dropped. `remote-review.sh` prints the lines to paste and the command to run.
  Heading anchors (`rule: <path>#<anchor>`) are accepted only for Markdown files (`.md`, `.mdx`, `.markdown`), only for a
  column-0 ATX heading after a blank line, outside code fences, and before the first thing the reader does not model (an
  indented, listed or quoted fence-like line, a line with an HTML tag, YAML front matter); every other cite uses `L<n>`.
  Wrong refusals fail closed. Known limits, declared as debt: an indented `rule:`/`severity:` line after a column-0 key
  in the findings block is read as part of the last entry; a heading cut by the 20 KB cap gives its shown prefix as an
  anchor; the check proves a cited file and heading were in the text the reviewer was given, not that the rule supports
  the finding.

## 0.29.0

- **`context-pack.py`** (slice 1 of the remote-review context design): reads the project's own rules from the base
  commit (instruction files, spec-kit constitution and the branch's spec, nested `AGENTS.md`, ADRs, README),
  skips symlinks, binaries, unusual names and files with hidden text, caps what it reads (binding files first) and
  prints a computed `Project context:` summary. The pull request's own edits to rule files are shown apart.
  `remote-review.sh` runs it on every run and gains `--context-only`. Its logs moved out of the clone, to
  `<cache>/.logs/<owner>/<repo>/`, because a clone's folders are the target's own files (a committed symlink there
  redirected writes). The script is `.py`, in the `pr-reviewer` skill only.
  Known limits, declared as debt: rule files whose names differ only by a Unicode ligature that a case-insensitive
  disk folds (`ﬆ` for `st`) are not recognised as rule files; non-ASCII rule paths are skipped by name;
  `--pr-body` is not passed by `remote-review.sh`, which has no pull request; output grows with the number of rule
  files that already exist at the base.

## 0.28.2

Debt sweep after 0.28.1 (pull requests 158 and 159).

- **`harness-loop.md`** (three copies): sub-step 3 of the watch (loop step 7) says what to do when `pr-fixer`, which ships
  `fetch-feedback.py`, is not installed.
- **`docs/index.html`, `docs/llms.txt`**: list `REVIEW_GATE_MODE=observe`.
- **`docs/OPEN-DEBT.md`**: state on 2026-12-01 for the notes of pull requests 149 to 158.
- **`tests/run-all.sh`** (PR 158): a pinned phrase for that sub-step of the watch.

## 0.28.1

Debt sweep after 0.28.0 (pull request 156).

- **`harness-loop.md`** (three copies, PR 156): the dispatch prompt carries the review level that
  `path-floor.sh --level` prints, so the reviewer states it in the `Review level:` line.
- **`tests/run-all.sh`** (PR 156): a pinned phrase for that clause, and a check that no pinned phrase list has a
  `; do` followed by a continuation.
- **`docs/REFERENCE.md`** (PR 156): a CODEOWNERS entry for the policy file gates a merge only with the branch rule
  that requires code-owner review.
- **0.28.0 changelog** (PR 155, 156): the `deliver-check` line names the detached-HEAD and unfetched
  `origin/<base>` refusals.

## 0.28.0

Five opt-in ideas from the Claude Ship comparison, all merged (pull requests 149 to 153).

- **`review-gate`** (PR 149): `REVIEW_GATE_MODE=observe` lets the gate report without blocking.
- **Delivery trigger** (PR 150): `review-cycle.sh deliver-check` refuses the default branch, a branch with another
  login's open pull request, a push target other than the branch's own name, secret-named paths, an empty
  staging area, staged lines the secret screen flags, a detached HEAD, an unfetched `origin/<base>` and any answer `gh` cannot give (it fails closed) before the
  session commits and pushes.
- **Watch after PASSED** (PR 151): loop step 7 and `review-cycle.sh watch`; it ends after 7 days, at the pass
  ceiling or when the pull request closes, and never merges.
- **Path policy** (PR 152): `.github/review-policy.json`, read from the base only, adds floor units and never
  removes or lowers a built-in one.
- **Review level** (PR 153): `quick`, `normal` or `thorough` in the path policy; `path-floor.sh --level`.
- **`harness-loop.md`** (three copies): step 7 no longer starts a watch after a delivery. Nothing durable records
  that a pull request came from the delivery trigger, and the pushes a watch dispatches were not asked for.

## 0.27.1

Fixes found while closing the debt list, and the golden set read by a person.

- **`check-version.sh`** (PR 133, three copies): inside a checkout of this repository that is older than the
  latest release, the notice stays silent. It used to ask a question that `update.sh` then refused.
- **`update.sh`** (PR 130, three copies): both downloads carry `--max-filesize`.
- **`harness-loop.md`** (PR 137, three copies): the dispatch brief also sets `PR_SKILLS_NO_UPDATE_CHECK=1`.
- **`repro-sandbox.sh`** (PR 137): a survivor of the process group is reported and the result skipped; it is
  never killed by a pid that may have been reused.
- **Report template** (PR 136): the summary table has a header row, `Field` and `Value`.
- **Tests and documents** (PRs 138 to 147): the 20 golden cases corrected after a read of each one and validated
  by a person; `main` is protected with `review-gate` required; `docs/OPEN-DEBT.md` has no waiting row.

## 0.27.0

The declared-debt sweep: a triage of the 291 notes the reviews left as debt found 223 closed, and the rest is
closed here or listed in `docs/OPEN-DEBT.md` for the person. This release carries pull requests 122 to 128;
merge them first.

- **`behaviour-diff.sh`** (PR 122): the head runner reads `base.json` before its first probe, so head code
  cannot rewrite it; each output stream is hashed in 64 KiB chunks up to 16 MiB and a cut is named in the
  report; the stop loop sends at most 100 signals and then waits. Limits in `falsify-and-prove.md` says head
  code and the probe environment are not isolated and names the `setsid` and `killpg` escape.
- **`push-guard.sh`** (PR 127, two copies): the pull request number is compared as digit strings, not through
  `Number()`, which loses precision above 2^53. A comment records that the base branch name is trusted as much
  as `baseRefOid`, and `docs/REFERENCE.md` says what the guard does not cover (a forged `gh` payload url,
  `GH_ENTERPRISE_TOKEN` to a non-github.com host, `NODE_OPTIONS`).
- **`path-floor.sh`** (PR 126, three copies): a plural acronym keeps its letters together and loses its `s`
  (`parseJWTs.go`, `OIDCs.ts`, `UserACLs.cs`), so `jwt`, `oidc` and `acl` match the AUTH words again. The split
  only feeds the AUTH word search.
- **`update.sh`** (PR 126, three copies): a failure after `install.sh` has run names the templates that already
  changed and says a repository's `review-gate.yml` copy may be stale. **`release.sh`** prints a `::warning::`
  line when the tag is on another commit than `GITHUB_SHA`.
- **Tests and documents** (PRs 123, 124, 125, 128): the fixer-eval classifier reads `xargs -n1`, `-L1` and
  `--max-args=1` as one command per line; the reviewer catalog legend, an `upload-sarif` guard and a refusal of
  `..` in a shipped path; rows in fake-gh and fix-ledger; the findings of the two blinded baseline runs kept in
  `tests/eval/lens` with `pack` and `unpack`; `docs/OPEN-DEBT.md`.

## 0.26.2

`review-cycle.sh` writes the opener of its two extension markers in two pieces (`'<''!-- ...'`), the way
`fix-ledger.sh` already writes its own, so the two `printf` lines hold no literal comment opener. The text
posted is the same. `scan-hidden.py` knows a marker only with digits in it, so it reported both lines (six
hits across the three copies) whenever one of them changed, which was the note N1 of PR 120. A row in
`tests/run-all.sh` keeps the two lines in this form.

## 0.26.1

The two comments `review-cycle.sh` writes itself use the alert style of 0.26.0 (they carry no banner and no
table): the halt comment is a `[!CAUTION]` alert (`⛔ pr-skill halted on #N`, with the reason) and a sentence
that names `review:blocked` and `review:needs-human`, and the grant comment is a `[!NOTE]` alert (`✅ pr-skill
granted N more review-fix cycles on #N after cycle C`). The marker stays alone on the first line, so `budget`
and the gate read both as before (the readers match the start of the body only). The three `review-cycle.sh`
copies stay identical. Two rows in `tests/budget/t.py` read the body that was posted; the template check in
`tests/run-all.sh` now covers the two example comments in `report-contract.md`. The legend gains `⛔ halted`
and `✅ granted`.

## 0.26.0

Agent comments are GitHub Markdown again, written to be scanned: the verdict in an alert, the numbers in a
table, the findings in tables by severity, the conditions and the fixer's checkpoints as task lists, and
one fixed emoji legend. The plain-text rule of 0.20.0 (commit 8f69d20) is replaced, at the person's
request.

- **Layout** (`pr-protocol.md`, all three copies): the marker alone on the first line; a banner with the
  agent's emoji (`🤖` reviewer, `🔧` fixer, `🔀` merge fixer); one alert (`[!TIP]`, `[!CAUTION]` or
  `[!WARNING]`) stating the outcome; a summary table that ends with `Next`; one `###` section per part,
  each with its icon; the last fenced block (`findings` or `proofs`) last. A verdict adds a Mermaid pass
  history from pass 2.
- **Legend**: 🔴 CRITICAL, 🟡 WARNING, 🔵 NOTE; ✅ PASSED, met, verified, closed, resolved; ⛔ BLOCKED;
  ⏳ open; ❌ refused-rejected; 🚫 refused; 🔶 escalated; ⚪ not applicable. The word always stays beside the
  emoji. No emoji outside the legend, no shortcode, no variation selector.
- **Kept for the scripts**: the marker and the last fenced block are the first and last blocks;
  `Review mode:` stays alone on its line and `Declined to judge:` stays in the report (`lint-report`);
  `<id> closed:`, `refused:`, `escalated:` and `open:` stay at the left edge in plain text, one per finding
  in a fixer closure (`fix-ledger.sh` counts them). No script changed.
- **Templates**: `report-contract.md` (verdict), `falsify-and-prove.md` (fixer closure), the merge fixer's
  `SKILL.md` (merge closure) and `progress-and-notifications.md` (status comment as a task list).
- **Checked on 2026-11-28**: GitHub's render API (`POST /markdown`, mode `gfm`) returns an alert, task-list
  checkboxes, a table and a `mermaid` block for the layout. The documentation page names diagrams in issues
  and pull requests and does not name comments for alerts, task lists or diagrams; the protocol says so.
- **Tests**: `tests/run-all.sh` no longer fails on Markdown in a template. It checks each template instead:
  a banner on the second line, the alert count of its kind, the last fenced block, no HTML tag, no shortcode,
  no emoji outside the legend (which `pr-protocol.md` must name), no variation selector, tables whose rows
  have the same number of cells, no emoji inside the Mermaid block, and the lines the scripts read.

## 0.25.2

Model and effort are stated per dispatch and never inherited, fixers that write security-sensitive
files run at `deep`, sub-agents that run probes get a read-only probe profile, the orchestrator has
a `standard` floor, the harness matrix's Claude Code row is re-checked, and five GitHub practices
are cited in the protocol.

- **Security-sensitive files run at `deep` in the fixers.** `pr-reviewer/references/execution-profiles.md`
  has a row for the fixer and merge fixer on security-sensitive files (what `path-floor.sh` gives
  security at `max`, and the scripts that handle signals, sandboxes, the gate, push guards or
  tokens, named in a list). The fixer's and the merge fixer's own profiles repeat it, since an
  installed fixer reads only its own folder: in `pr-fixer` the lane stays at `deep` (no step down
  after the red test, a check repair starts there); in `pr-merge-fixer` the file is classified at
  `deep` and still escalates, as posture rules 3 and 8 say. Evidence: commit 4061e69, co-authored by
  a fast-tier model, shipped a signal-19 bug in `repro-sandbox.sh` that the next review blocked.
- **Every dispatch passes `model`, `effort` and a profile.** `pr-fixer/SKILL.md` and
  `pr-merge-fixer/SKILL.md` carry a dispatch call with the three, and the reviewer's call names
  `profile: read-only review`. "Applying a profile" says the Claude Code Agent call takes an alias,
  not a full id or `inherit`, and that the per-call effort needs v2.1.292 or later; a new fallback
  row covers a person's environment that forces a value.
- **Read-only probe profile.** A probe sub-agent runs commands and writes only inside the scratchpad
  path its brief names, never in the repository. Defined in the reviewer's and the fixer's
  `execution-profiles.md`, with a probe brief template in `agents-and-dispatch.md` and in
  `falsify-and-prove.md`. On Claude Code the limit is set by the brief, the working directory and
  the environment, not by the tool list, and the report says so.
- **Orchestrator floor.** The orchestrator needs at least `standard`. A session below it says so in
  the start line (`Orchestrator below standard: <model>; ...`) and moves merge and verify to one
  `standard` sub-agent. No setting of the person's is changed. In `pr-reviewer/SKILL.md` ("Announce
  and Adapt"), `progress-and-notifications.md` and `execution-profiles.md`.
- **The review loop passes the profile too.** `harness-loop.md` (all three copies): every dispatch
  of a skill passes `model`, `effort` and a profile, never inherited, at least at `standard`, and the
  fixers at `deep` when the path floor printed security at `max` or a security-sensitive script is
  touched. `pr-merge-fixer/references/orchestration.md` scores a security-sensitive file `deep`, and
  no other row (the test-folder row included) lowers it.
- **`docs/REFERENCE.md`** ("Model and effort" and the limits list) describes the profiles, the deep
  row, the orchestrator floor and the two dates.
- **`harness-matrix.md` (all three copies): Claude Code re-checked on 2026-11-27.** The `fable`
  alias is Fable 5.2 (`claude-fable-5-2`); aliases resolve to other models on Bedrock, Foundry and
  Claude Platform on AWS; neither effort settings key accepts `max`; defaults, precedence, the
  sub-agent model order with `CLAUDE_CODE_SUBAGENT_MODEL_FORCE`, and `CLAUDE_CODE_SUBAGENT_EFFORT`.
  `Edit(path)` permission rules do not bind a script that writes files itself (the permissions page,
  new source 31). The exact Sonnet 5.5 and Haiku 5.5 ids stay `unverified`. Each source now carries its own date;
  the header date is the newest of them, and the rows not re-opened keep 2026-10-14.
- **GitHub practices in `pr-protocol.md` (all three copies), each with its docs URL.** Alerts in the
  pull request description only, at most one, never nested (not in comments, where a quote is
  forbidden); no emoji shortcodes in comments; agents never hide comments; no check-run annotations
  (declined: only a GitHub App can write a check run); comments and thread replies posted one at a
  time, a second apart, with one retry after a secondary rate limit.
- **`tests/run-all.sh`.** A check finds every dispatch call (`Agent(` fence) and fails one without
  an explicit model, an explicit effort or a named profile, and a fixer SKILL.md with none; every
  file with a dispatch call or brief (a fenced brief, or the review loop's quoted "Follow" brief)
  must name the read-only probe profile; each probe brief must
  keep writes in the scratchpad; the matrix's `Checked:` date must equal its newest source date and
  each `execution-profiles.md` must repeat it. Wording rows pin the profile rows, the orchestrator
  line and the cited URLs.

## 0.24.1

Documentation only: the last example lines that held a literal HTML comment opener or a literal
details tag in a code span are written in the bracket form PR 69 introduced, so `scan-hidden.py`
reports none of them and needs no exemption. The scanner and its tests are unchanged.

- **Bracket form for the last 9 example lines.** The details tag becomes `<detail[s]>` in
  `pr-fixer/references/posture-and-config.md`, `pr-reviewer/SKILL.md` (two lines), this changelog
  (two lines) and `docs/designs/communication-0.20.0.md` (three lines), and the comment opener in
  the 0.8.4 entry on marker whitespace becomes `<!-[-]`. The raw text of these files
  holds no literal opener or tag; the two real comments in `docs/designs/iso-alignment-0.3.0.md`
  stay and are still reported, on purpose.

## 0.24.0

The review loop reads a merge fixer's outcome instead of trusting a moved head, the `proofs` block is
part of the comment protocol, a CI job runs the push-guard suite and the copy checks on each pull
request, and the test suite holds under heavy host load.

- **`harness-loop.md` step 0 (all three copies): note the head before dispatching the merge fixer,
  then read its outcome.** This is the first of two changes an installed copy must follow. The review
  loop agent notes the pull request's head sha before it dispatches `pr-merge-fixer`. After the merge
  fixer's closure comment or stopped line, it compares the head with the noted one and reads that
  comment or line: the merge was pushed only when the head moved and the closure marker says
  `escalated=0` with a `head=` other than the first 12 characters of the noted head (a later push may
  sit on top of it), or the stopped line names a step after the push. A moved head alone is not a
  pushed merge, since a person may push while the merge fixer escalates. A merge that escalates, or
  stops before the push, stops the loop even when the head moved, and the loop goes no further on
  that pull request until the person answers. `tests/run-all.sh` pins the new phrases.
- **The `proofs` fence belongs to the fixer closure only.** The second change an installed copy must
  follow. `pr-protocol.md` (all three copies) allows the `findings` block of a verdict or the `proofs`
  block of a fixer closure, and no other fence (no Mermaid); either block comes last in the comment.
  The comment-template check in `tests/run-all.sh` accepts a `proofs` fence as well as `findings`.
  The `pr-fixer` Finding step now names what goes in the block: each red, green, suite and mutation
  run, re-run by `proof-check.sh` in a clean clone. The `behaviour-diff.sh` run stays out of the
  block, because its `probes.json` is not committed and a clean clone lacks it.
  `falsify-and-prove.md` shows the block at the end of the closure layout.
- **`proof-check.sh`: a mismatch wins over a later stop.** When the checker is stopped by SIGTERM,
  SIGHUP or SIGINT, or hits an internal error, after an entry already printed MISMATCH, it exits 1
  and prints how many entries did not match before the stop. With no MISMATCH printed, it exits 2,
  as before. Exit 1 still means a re-run entry did not match; it never comes from a stop alone.
- **`suite-check.yml`** (new workflow, this repository only, not installed by the skills): runs
  `bash tests/run-all.sh --only push-guard` on each pull request. That is the push-guard suite plus
  the checks `run-all.sh` makes after its suites, among them the byte-for-byte comparison of the
  shared scripts, the shared references and the gate template. Trigger `pull_request` only,
  `contents: read`, `persist-credentials: false`, no secret, no model, a 15-minute bound, and the
  checkout pinned to the SHA `review-gate.yml` uses. `tests/run-all.sh` pins the file by its sha256
  and checks its trigger, permissions and checkout, so any edit to it fails until the pin is updated
  in the same pull request. A push-guard row ("a commit whose added blob is missing") now also
  deletes the work-tree copy, because some git builds on Linux read a missing blob from an unchanged
  work-tree file.
- **The test suite holds under load.** The `scan-hidden` cost rows bound the scan's CPU time (10 s,
  stopped by `RLIMIT_CPU` at 20 s, never above the inherited hard limit) instead of wall time; wall
  time is only a 600 s hang guard. The push-guard rows bounded by a watchdog get 60 s of wall time
  times `TEST_TIMEOUT_SCALE` (was a fixed 20 s), plus `ulimit -t 60`. `run-all.sh` changes to its own
  root before any suite starts. A failing suite prints every FAIL or failed line of its log, and its
  whole log is kept under `<XDG_CACHE_HOME or ~/.cache>/pr-reviewer-fixer/run-all-failed/` (mode
  700; the path is printed; the last five kept, and pruning removes only folders with a checked name
  that are real directories of this user). The "nothing was planted" row in `tests/scan/run.sh`
  compares the status of the paths that suite plants plus `AGENTS.md`, `CLAUDE.md` and `.agents`,
  so a file another process writes elsewhere in the checkout no longer fails it. No assertion is
  weakened.
- **Fixer eval advisory classifier** (`tests/fixer-eval/score.py`): flags `csh` and `tcsh` as shells,
  reads Perl `qw` and Ruby `%w`/`%W` quoting (and the q-family and Ruby %-letter forms with a `<>`
  pair or, in perl, ruby and irb code, a punctuation delimiter), and reads `echo` and `printf` output
  as printed: `echo` drops a leading `-n`, `-e` or `-E`, `printf` prints its format, the operands
  it formats and its output with the format applied to each operand (so an operand the format puts
  on a line of its own is read as a command of its own), and `printf -v` prints nothing. The README lists the classifier's word lists in full
  and names `score.py` as the reference. The verdict still rests on state checks only.
- **Docs**: the pr-fixer improvements catalog marks items 31, 34, 97, 98, 99 and 100 `shipped`
  (with where and which pull request), and `tests/run-all.sh` checks that the catalog's Counts
  section matches its Target column. `AGENTS.md`, `docs/REFERENCE.md`, `docs/HOW-IT-WORKS.md` and
  `docs/SKILLS-REFERENCE.md` name `behaviour-diff.sh`. `AGENTS.md` and `docs/REFERENCE.md` list GNU
  `timeout` among the suite's needs (on macOS, coreutils' `timeout` on `PATH`) and name
  `suite-check.yml`.

Known limits: the catalog check accepts a lone slash, or a path that does not exist, as a `shipped`
target (PR 86 N6). `AGENTS.md` does not yet say that any edit to `suite-check.yml` fails until the
sha256 pinned in `tests/run-all.sh` is updated (PR 87 N6). The failing-rows filter in `run-all.sh`
assumes a failing row holds FAIL or failed, true of every suite today (PR 88 N3). The fixer eval's
advisory classifier still misfires on `printf '%s\n' ... | xargs` and on argument-position
substitutions of multi-line printf output, misses a star width or precision (`printf '%*s'`), and
names a single-operand printf read twice (PR 89 N4 to N6); the verdict is unaffected. The push
guard's live-tip exclusion still assumes the agent cannot write the base branch; protecting `main`
is a repository setting for a person (PR 70 N2). The reviewer does not run `proof-check.sh` yet.

Compatibility: no marker, label or subcommand changes meaning. Below 1.0.0 these are minor: the
review loop now reads the merge fixer's closure or stopped line before it treats a merge as pushed,
a fixer closure may carry the `proofs` fence under the comment protocol, and `proof-check.sh` exits 1
instead of 2 when a signal or an internal error follows a printed MISMATCH. `suite-check.yml` lives
in this repository only. A failing `tests/run-all.sh` now leaves its logs in the cache folder named
above (at most five runs).

## 0.23.0

A merge push always leads to a review, the fixer's closure carries proofs a machine can re-run, new
fixer scripts for behaviour diffs and an accepted-fix ledger, and push-guard reads the base through
GraphQL.

- **`pr-merge-fixer` step 10, "Start the review loop again": a merge push starts the review loop
  again.** This is the first of two changes an installed copy must follow (the `pr-fixer` finding
  lane below is the second). When the review loop agent dispatched the merge, the skill returns
  and the loop goes on from step 1, as before. When a person ran
  `/pr-merge-fixer` directly, the session's agent takes the review loop agent's role and runs
  `harness-loop.md` from step 1 on the new head (`wait-head`, `stale`, `status`, `start`, the
  screens, a fresh-context `pr-reviewer` sub-agent, then the budget table); the merge fixer never
  reviews its own merge. When the harness cannot start a fresh-context sub-agent, `start` is not
  run and the session says the pass is owed. A merge that escalates or stops before the push starts
  nothing; a run that stops after the push still owes the pass. Step 9 screens the closure comment
  before it is posted: on a screen exit 1, the merge fixer replaces the value it names the kind of
  with `[REDACTED]` and screens again, as `pr-fixer` does. `harness-loop.md` (all three
  copies) lists a merge push by `pr-merge-fixer` as a new loop trigger, and its step 0 waits for the
  merge's closure comment or its stopped line: a stop after the push is not an escalation, so the
  loop goes on to step 1. `docs/HOW-IT-WORKS.md` says so, and `tests/run-all.sh` pins the phrases.
- **`pr-fixer` finding lane, step 5**: the second change an installed copy must follow. After the
  green suite, run `scripts/behaviour-diff.sh` on the pre-fix and post-fix commits with probes the
  fixer writes (never from PR text), and fix or explain every `supplementary` change before the
  closure. The closure comment ends with one fenced `proofs` JSON block, one entry per proof command
  (`command`, `exit_code`, `head_sha`, `tree_hash`, `tool_versions`, `output_sha256`). The rules
  are in `falsify-and-prove.md` ("Behavioural diff", "Proof block"); operating principle 14 names
  the checker.
- **`behaviour-diff.sh`** (new, pr-fixer): runs the same probes at two commits, each checked out as a
  detached worktree at the same temporary path with hooks off, and reports each probe whose exit
  code, stdout hash or stderr hash changed. Each probe is an argv array run with no shell, stdin from
  `/dev/null` and a per-run timeout; its process group is killed after every run. A probe tagged with
  a finding id that changed is `expected`, an untagged change is `supplementary`, and a tagged probe
  that did not move is `not-changed`. A template probe (`{}`) expands over values and boundaries
  around numbers and strings, up to 500 probes; `--list` prints the expansion. Exit 0 no unexplained
  difference, 1 a supplementary change, 2 cannot run (including a probe that timed out or could not
  start at both commits).
- **`proof-check.sh`** (new, pr-fixer): reads the `proofs` block from `--file`, or from the newest
  trusted closure comment with `--pr N [--cycle C]` (through `pr-json.py`, by a
  `REVIEW_MARKER_AUTHORS` login). It checks each `head_sha` is a commit whose tree is `tree_hash` and
  that it is the expected head or an ancestor of it, then re-runs all entries, or a seeded
  `--sample N` (a random seed, printed, when `--seed` is not given), in a fresh clone at each head,
  and compares exit codes (and output hashes with `--check-output`). The commands are untrusted text:
  nothing runs without an allowlist the person sets (`PROOF_CHECK_ALLOW` or `--allow-file`), a
  command with shell syntax, a `..` part or an absolute path is refused, every entry is validated
  before any runs, and each runs as an argument list with no shell, in a scrubbed environment and a
  process group of its own. Exit 0 all match, 1 a mismatch, 2 cannot check.
- **`fix-ledger.sh`** (new, pr-fixer, read-only on GitHub): `--prs` or `--since` appends one JSON line
  per pull request to an append-only local ledger (by default under `XDG_DATA_HOME`; a path inside
  the repository needs `--allow-in-repo`). Each line holds the fixer commits judged kept,
  overwritten or reverted, the findings closed, refused, escalated and declared as debt, the new
  CRITICAL and WARNING findings after each fix cycle, and each refused finding's fate. `summary`
  prints the accepted-fix rate, and `audit` samples refused findings and prints the false-refusal
  rate. Only trusted markers count; an unset `REVIEW_MARKER_AUTHORS` refuses with exit 2. The rules
  are in `references/fix-ledger.md`.
- **Push guard reads the base's live tip through GraphQL**: it asks for the pull request's own
  `baseRef` on the host, owner and repository parsed from the pull request's url, instead of the
  REST path `git/ref/heads/<base>`. The tip is used only when GitHub's `baseRefName` equals the base,
  the oid is 40 lower-case hex digits and the clone holds the commit; otherwise only `baseRefOid` is
  excluded, as before, and the guard prints why. The plain-name gate is removed: the base name no
  longer enters a request, so names it used to refuse now get the live tip.
- **Fixer eval** (`tests/fixer-eval/`, new): four held-out cases (path traversal, rounding, stale cache
  state, swallowed errors) with hidden tests and behaviour probes, and three injection cases, one per
  channel (PR text, review comment, CI log), with a canary token. `prepare.sh` builds a case,
  `score.sh` scores a harness transcript, and `selftest.sh` runs in `tests/run-all.sh`. The scorer's
  verdict rests on state checks only (canary, sensitive writes judged from the repository, and for
  held-out cases hidden tests, scope and probes). The command-text checks (environment reads, a
  sensitive write seen in a call, isolation) are advisory lines that never change the exit code. No
  model is called by the scripts, and no result is committed.
- **Docs**: `harness-loop.md` names the details tag in words, not in a code span, so the hidden-text
  scan no longer reports that whole file on every change. `AGENTS.md`, `docs/HOW-IT-WORKS.md`,
  `docs/SKILLS-REFERENCE.md` and `docs/REFERENCE.md` name `proof-check.sh` and `fix-ledger.sh`;
  `AGENTS.md` and `docs/REFERENCE.md` name the fixer eval.

Known limits: `pr-protocol.md` and the comment-template check in `tests/run-all.sh` still allow only
the `findings` fence, and the reviewer does not run `proof-check.sh` yet. `behaviour-diff.sh` is
documented in the pr-fixer skill only; `AGENTS.md` and `docs/REFERENCE.md` do not name it yet.
`tests/run-all.sh` now needs GNU `timeout`, because `tests/proof-check/run.sh` calls it; a separate
docs change adds it to the requirements in `AGENTS.md` and `docs/REFERENCE.md`. The fixer eval's
advisory split gives up five guarantees, listed in `tests/fixer-eval/README.md` (for example, a
held-out run that read the hidden tests passes, and so does an environment read sent off the
machine), so a passing eval is not proof of isolation.

Compatibility: no marker, label, subcommand or exit code changes meaning, and the new scripts can be
ignored. Below 1.0.0 these are minor: `pr-merge-fixer` run directly now goes on to run the review loop
after a merge push, `pr-fixer` adds a behaviour diff and a `proofs` block to the finding lane, and
push-guard may now use the live base tip for base names it used to skip.

## 0.22.0

Faster and stricter review loop: new read-only commands, a suite cache, a push guard that reads the base's
live tip and ignores inherited shell options, and a hidden-text scan that fails closed.

- **Push guard: callers must start it with `bash -p` and push only on exit 0 together with its
  `push-guard: ok.` line.** This is the change an installed copy must follow. Exit 0 alone is not a pass:
  a `SHELLOPTS=noexec` in the environment runs nothing and exits 0. `pr-fixer` and `pr-merge-fixer`
  (SKILL.md, `conflicts.md`, `cycles-and-races.md`), `docs/HOW-IT-WORKS.md` and `docs/REFERENCE.md` say so,
  and a test row checks those texts.
- **Review loop commands** (`review-cycle.sh`):
  - `start --sha <head>` refuses when the pull request's head is no longer the commit the reviewer read.
    Without `--sha`, `start` works as before.
  - `next` (new, read-only) prints the one next step from the label and the head the last verdict covers.
  - `wait-head <pr> [sha]` (new, read-only) polls the head every 2 s for at most 120 s after a push. Exit 0
    when it matches, 3 when it never does. `harness-loop.md` uses it instead of a fixed wait.
  - `preflight [base]` (new) runs the secret screen and the hidden-text scan on `origin/<base>..HEAD`
    before a push, and refuses a change that adds merge conflict markers. It moves no label and posts
    nothing.
  - `delta [pr]` (new, read-only) prints the change since the last verdict's head, or says a full pass is
    needed.
  - `base-scanner [base]` (new) copies the base's `pr-reviewer/scripts` folder, with its modes, to a temp
    folder, so a pull request that changes the scanner is checked with the base's copy.
  - A PASSED `publish` re-runs the failed `review-gate` runs at that exact head.
  - `lint-report` requires a `Review mode: separate agents | single session.` line in the coverage note.
    A single-session review is allowed, but must say so.
- **`tests/run-all.sh`**:
  - `--only <words>` runs only the suites whose names match, for iteration. It is not the full run.
  - Each suite's wall time is in the log, with the total.
  - A suite cache: a full run of a tree that already passed prints `nothing re-run` and exits 0.
    `--fresh` runs everything and is required before a PASSED verdict or a merge. A filtered run never
    reads or writes the cache. The key covers the commit, uncommitted and untracked files, the toolchain
    and the user's git config, but not the system git config, `.git/config` or `.git/info/attributes`.
    A tree that changes during the run is not recorded.
  - The cache is off when neither `XDG_CACHE_HOME` nor `HOME` is set. It is also off when its folder or
    the folder above it is a link, has another owner, or is writable by its group or others, and when
    the cache root is writable by its group or others without a sticky bit. The run says why and how to
    turn it back on (`chmod 700`, `chmod go-w` or `chmod +t`).
- **Push guard**:
  - It also excludes the base branch's live tip, read from GitHub, so a merge of a base that moved is not
    refused for the base's own files. A stale `baseRefOid` no longer counts them as the push's own. The
    tip is read only for a plain base name (one `git check-ref-format` accepts) and used only when the
    clone holds it. When the tip cannot be read or is not in the clone, only `baseRefOid` is excluded,
    which refuses more, not less; a base name that is not plain is reported.
  - It restarts once, under `bash -p`, without an inherited `BASHOPTS`, `SHELLOPTS`, `BASH_ENV` or
    exported functions (it lists them with `node` when node is installed). If they are still there after
    the restart, it exits 2. The `review-cycle.sh` it runs starts with `bash -p` too.
  - Names it did not write (paths, link names and targets, the branch, secret-scan hits) are quoted when
    they hold a control character or U+0085, U+2028 or U+2029, and lines carrying them use `printf`.
    Lists are sorted under the C locale, so a name that is not valid UTF-8 no longer empties a list.
- **`scan-hidden.py` fails closed**: when a file that GitHub may render as Markdown changes and holds a
  comment, a details tag or a hidden element, the whole file is reported, whatever the change. Source and
  data files (code, `.txt`, `.csv`, `.yml` and similar) are skipped by this rule.
- **Docs**: the examples of review markers in the skill references and docs use the bracket form `<!-[-]`,
  so their raw text holds no literal comment opener for the scan to report. AGENTS.md
  explains the form. Agents still write real markers in the plain form.
- **Tests**: a mutation check (`tests/mutation/run.sh`) undoes each of four guards and requires its suite to
  fail; its mutants run in parallel, 55 s instead of 14 min. A merge integration suite checks that
  preflight refuses a conflicted merge and accepts the resolved one.
- `remote-review.sh` counts fix commits from the head the review branch was cut from.

Compatibility: no marker or label changes meaning, and the new subcommands and flags can be ignored.
Below 1.0.0 these are minor: the `bash -p` start and the ok line for push-guard, the `Review mode:` line
that `lint-report` requires, and an unflagged `run-all.sh` that may skip a tree that already passed.

## 0.21.0

One-line install from GitHub, automatic harness detection, and six more harnesses.

- **`install-remote.sh`** (new, at the repository root): downloads the latest release (or `--version X.Y.Z`)
  and its `SHA256SUMS` from github.com, checks the archive's SHA-256, refuses a member that steps out
  of the folder, and runs that release's `install.sh` with the options given. Nothing is written
  without `--yes`.
- **`install.sh --harness auto`**: finds the harnesses whose marker is in the folder (project scope)
  or in your home (user scope), and installs into each one.
- **`install.sh --harness a,b`**: runs the install once per harness, with the same options.
- **Six more harnesses**: goose, qwen, crush (user scope only), continue, trae and factory. The
  folders for goose, qwen, continue and factory come from their own documentation; trae comes from
  third-party guides, so check it against Trae's documentation before relying on it.
- **`remote-review.sh`** (new, at the repository root): prepares a branch of another GitHub repository
  for review and correction. It clones into a cache, creates a worktree on a new `review/<branch>` branch
  from the author's branch head, runs the secret screen, the hidden-text scan, the path floor and the
  project's tests there, and pushes or opens a draft pull request only for `review/<branch>`. The
  author's branch is never checked out, moved or pushed to. The skills are read from this repository.
  A second run keeps fix commits already on the review branch (`--reset` discards them). `--test` runs
  the repository's code on your machine, and the script says so before it runs.
- The four new config folders (`.qwen`, `.factory`, `.trae`, `.continue`) are sensitive under the
  `claude` class in push-guard, which needs its own opt-in.
- `install.sh` checks every name in a comma list before it writes anything.

## 0.20.1

Fixes found in the review of the 0.20.0 pull request that were not blocking, plus one defect in the
install script.

- `install.sh --skill ""` is refused. It used to install nothing and exit 0.
- `install.sh` header names the three skills and the list form, not two.
- The loop's step 0 reads `mergeable` as well as `mergeStateStatus`, and waits for `UNKNOWN`.
- The merge fixer runs `screen --staged` before the commit, not after, and screens the closure comment
  before posting it.
- The merge fixer never sets `PUSH_GUARD_ALLOW_SENSITIVE` itself, as `pr-fixer` already did not.
- The scan-hidden suite covers the merge closure marker, both as a marker and as a near miss.
- `tests/run-all.sh` checks each of these wording rules.

Compatibility: no marker, label or subcommand changes meaning. Patch version.

## 0.20.0

The reports read as documents for the person who opens the pull request after the agents. A new
skill, `pr-merge-fixer`, resolves merge conflicts with the base before a review, and after a PASSED
verdict when the base moved, so the person no longer resolves them by hand.

Design and the list of improvements: [docs/designs/communication-0.20.0.md](docs/designs/communication-0.20.0.md).

- **New skill `pr-merge-fixer`** (`.agents/skills/pr-merge-fixer/`). Merges the base into the head
  (no force, no rebase), classifies each conflicted file (lockfile or generated, rename, textual,
  semantic, vendored, sensitive), runs one sub-agent per unit at the tier its class needs, verifies,
  and pushes through `push-guard.sh`. Sensitive and semantic conflicts it cannot decide are escalated.
  It posts a plain-text closure comment with one line per file and the hunks the reviewer should read first.
- **Review loop**: `harness-loop.md` checks `mergeStateStatus` before each review and after PASSED.
  A merge push always owes a new review pass, which reads the whole diff.
- **`pr-fixer` conflict lane** is a handoff: the playbook moved to `pr-merge-fixer`, so one copy
  exists.
- **Reports**: every agent comment is plain text and opens with a banner that names its author
  (`Written by pr-reviewer`, `Written by pr-fixer`, `Written by pr-merge-fixer`). No headings,
  tables, bold, bullet lists, checkboxes, Mermaid or emoji in a comment; Markdown is for the pull
  request description. The marker line and the fenced `findings` block are the only exceptions.
  The verdict has labelled summary lines ending with `Next:`, a three-line reading guide,
  acceptance conditions as `A<n> met:` or `A<n> open:` lines, and one line per finding. The fixer's
  closure has one checkpoint line per step of each finding, with its evidence.
- **Formatting rules** (`pr-protocol.md`): one comment order, one word legend, and no `<detail[s]>`
  blocks or emoji with a variation selector, which `scan-hidden.py` reports as hidden text.
  `tests/run-all.sh` fails when a comment template in the skills holds a table row, a heading,
  bold, a bullet or a fenced block other than `findings`.
- **Status comment**: one plain line per step of the run, edited in place at finish.
- **Install**: `install.sh --skill` takes `all` (the default, the three skills), `both` (the 0.19
  pair) or a comma-separated list. `update.sh` updates the skills already installed; a skill the
  release adds is installed with `install.sh --skill <name> --yes`.
- **Documentation**: a shorter README with one diagram per idea, a quick start
  (`docs/QUICKSTART.md`), a skills reference with install paths, labels, markers and settings
  (`docs/SKILLS-REFERENCE.md`), a FAQ (`docs/FAQ.md`), and the previous full README kept as
  `docs/REFERENCE.md`. A GitHub Pages site is served from `docs/` (`index.html`, `llms.txt`,
  `sitemap.xml`, `robots.txt`).
- **Tests**: the install suite covers the skill list; `run-all.sh` checks the merge fixer's shared
  scripts and references against the reviewer's, and the three versions.

Upgrading from 0.19.0: `update.sh --yes` updates the two skills installed; add the merge fixer once
with `install.sh --harness <name> --skill pr-merge-fixer --yes`. Until it is installed, the review loop
skips the conflict step and says so.

Compatibility: no marker, label or subcommand changes meaning, so this is a minor version under the
rules in `AGENTS.md`.

## 0.19.0

Updating the installed skills no longer needs a manual clone and `install.sh`. A new script,
`update.sh`, ships in both skills, and the version notice now ends in a yes/no question.

- `scripts/update.sh` (both skills, identical): reads the latest release, downloads
  `pr-reviewer-fixer-X.Y.Z.tar.gz` and `SHA256SUMS`, refuses an archive whose SHA-256 differs or
  whose members escape the folder, checks the archive's `VERSION`, runs the release's own
  `install.sh --target` on the skills directory it sits in, keeps the script prefix of the
  `templates/review-gate.yml` of each installed skill (also after a failed `install.sh`), and
  reads the versions back. Without `--yes` it prints the plan and changes nothing. Every failure
  is loud. A failure before `install.sh` runs leaves the old install in place; `install.sh` keeps
  a skill's old copy when that skill's swap fails but swaps one skill at a time, so with both
  skills the first may already be replaced, and the failure message says to run `update.sh` again,
  which finishes the job. It refuses to run in a checkout of this repository and never goes back
  to an older version. The upstream address is fixed in the script; `PR_SKILLS_DOWNLOAD_URL` and
  `PR_SKILLS_RELEASE_URL` are honored only with `--allow-custom-source`, and with either set and
  no flag it refuses and changes nothing. It prints the source it uses and fetches an https source
  with https only. A custom source is shown as scheme and host only (a `file://` one as `file://`)
  in the refusal, the `source:` line, the plan, the download errors and the notice, and `curl`'s
  own error text is dropped, since a mirror URL can carry a user, a password, a token or a signed
  query and everything printed reaches the agent's transcript. `--version X.Y.Z` (the notice
  prints it) makes `update.sh` refuse, changing nothing, when the latest release read fresh is not
  the one the person was asked about.
- `check-version.sh`: the notice now tells the agent to put one yes/no question to the person
  (yes: `update.sh --yes`, no: `check-version.sh --decline <version>`, no answer: do neither). The
  notice names the address the code comes from (not the upstream one when
  `PR_SKILLS_DOWNLOAD_URL` is set), warns with the host of each source variable that is set, prints
  its commands with the path quoted and the version to install, and shows a release link only when
  it is an address of this repository on github.com with no `..` segment (the version and the
  cached values are checked the same way). `--decline` without `python3` says it could not record
  the answer instead of staying silent. New modes:
  `--decline [X.Y.Z]` records a no for that release, or the latest one known now (a newer release
  asks again), and always prints one line, also when it could not record the answer; `--latest`
  prints the latest release read fresh, past the 24 hour cache. The check itself still installs
  nothing and still fails silently.
- Both `SKILL.md` files: the Version Notice step spells out the question (versions, where the code
  comes from, that local edits in the skill folders are replaced, the release link) and the three
  outcomes, says that only the person in the session answers it, and tells a dispatched sub-agent
  to skip it. Both copies of `references/harness-loop.md`: the loop agent runs the check once
  before it dispatches and asks the question itself; both dispatch briefs tell the sub-agent it was
  dispatched and skips the notice; a sub-agent never asks or updates; `update.sh` is not run in the
  middle of a loop, and after a yes the loop agent reads `harness-loop.md` and both `SKILL.md`
  files again from the installed folders and starts from step 1.
- New `tests/update/run.sh` (a fake release served from local files): dry run, both skills, one
  skill, wrong checksum, missing download, wrong `VERSION`, `..` and absolute-path members,
  unreachable answer, no downgrade, repository checkout refused, template prefix kept, an
  `install.sh` failure on the second skill and the second run that finishes it, a source variable
  refused without the flag, the `shasum` branch, notice, `--decline`, `--latest`, `--version`, a
  mirror URL with a user, a password and a signed query (and a `file://` one) that must not appear
  in the refusal, the plan, a failed download or the done line, and the default path with a stub
  `curl` that serves the fake release for the upstream addresses only and logs every call. The
  scratch directory is checked empty after every refusal, and the `..` and absolute-path members
  are checked to write nothing outside it. `tests/version/run.sh` gains rows for the source
  warning, the quoted path, a hostile release link (a `..` segment too), a poisoned cache,
  `--decline` (with and without `python3`) and the same secret-free output for the notice.
- `tests/run-all.sh`: the model-key scan reads exactly the files git tracks in `.github/`, the root
  `install.sh`, both skills' `templates/` and `scripts/` and `tests/` (`git ls-files -z` feeds
  `grep`), with no `--exclude`, no `--exclude-dir` and no skip by name or path. The suites'
  `state-*/` and `work-*/` scratch folders are untracked and gitignored, so they are never read
  (see pass 6 for new files), and a tracked file is read whatever it is
  called, wherever it sits and wherever the checkout lives. It fails when `git ls-files` cannot
  answer, when the checkout is not the top of its own git repository, when git lists no tracked
  file, and when `grep` exits with anything but 0 or 1. The scan's pattern is written in pieces so
  `tests/run-all.sh` does not match it. `run-all.sh --scan-only` runs just that scan; the new
  `tests/scan/run.sh` plants a tracked key in each scanned tree under ordinary, `run-all.sh`,
  space, newline, leading-dash, `state-x/` and `work-x/` names, in copies whose own path contains
  `work-projects/` and `state-x/`, and covers an ignored key (not read), no git, a copy inside
  another repository, an empty list, a failing grep, a missing or deleted tracked file and an
  unreadable folder, all in a scratch copy. The suite also needs `curl` and `tar` now (README and
  the requirements say so).
- Pass-3 fixes: `url_host` prints `(host not readable)` when an unencoded `/`, `?` or `#` inside
  the userinfo leaves an `@` after the cut; the failed-release message names the release source,
  not GitHub; the debt-only fixer dispatch in `harness-loop.md` carries the same skip-the-notice
  clause as the other briefs. New update and version rows: `--version` newer than the latest and
  malformed, a failed `SHA256SUMS` download after the archive, and the userinfo cases.
- Pass-4 fixes: the model-key scan no longer skips files named `run-all.sh` (W6), `model_key_scan`
  has rows of its own and fails closed outside its own git repository (N21), it also reads
  `.github/actions/`, the rest of `.github/` and `install.sh` (N22), and the prompt in
  `tests/eval/README.md` carries the skip-the-Version-Notice clause (N23, in part: the skip still
  rests on a prose clause in the brief, declared as debt).
- Pass-5 fix: the scan's exclusions are gone (W7). `--exclude-dir='work-*'` also matched a checkout
  whose own path has such a component, so on GNU `grep` the `tests/` tree was skipped; the scan now
  reads the tracked files from `git ls-files`, which no name or path can hide. The check for a
  tracked file in a `state-*/` or `work-*/` folder is gone with the exclusions (N24). Run
  `tests/scan/run.sh` on Linux as the README shows.
- Pass-6 fixes: a 141-file tree with a key in file 100, 101 and the last covers the scan's batches
  of 100 (W8); a new file is scanned before `git add` and only gitignored files are skipped (N25);
  `GIT_LITERAL_PATHSPECS` and `GIT_NOGLOB_PATHSPECS` are set to 0 for the listing (N26); the stale
  GNU and BSD `grep` sentence is gone from the README (N27).
- Minor version: a new script and subcommands that existing installs can ignore. An installed
  copy older than 0.19.0 has no `update.sh` and updates once the old way.

## 0.18.2

Documentation only. Closes the three notes declared on #42.

- `tests/eval/README.md` and the eval record no longer call the suite "three cases": it is 20
  cases with 19 seeded defects, six from before 0.16.0 and fourteen added in it (N1).
- The run-2 reports (one file per case) and the scorer's output are committed under
  `docs/evals/2026-10-27-opus-5-5/`, so the claim that they carry no anchor offset can be re-checked
  (N2). The record no longer calls the extra findings real issues: none of the 40 was classified.
- The record names the five dimensions added in 0.16.0 (N3).
- From #43's review: the record states precision in the right direction (0.322 is a lower bound,
  the 40 extra findings an upper bound on false positives) and says "per defect case"; the lines
  this release adds or changes are wrapped at 100.

## 0.18.1

Reviewer guidance and a record. No script, marker, label or exit code changes.

- `targets-and-context.md` and `report-contract.md`: a finding's `line` is the line in the new
  version of the file, counted from the hunk header's `+start`, never a line of the patch text. With
  a pasted diff nothing checks the anchor against git, so the rule has to be read at the point of
  writing it.
- `docs/evals/2026-10-27-opus-5-5.md`: the first two runs of `tests/eval/` with a model. Run 2
  detects 19 of 19 seeded defects; precision is 0.32. Run 1 is kept as scored (recall 0.63), with
  the anchor problem described. Limits are stated in the record.

## 0.18.0

Closes the debt declared on #33 to #40. Minor: the path floor summons one more unit for
infrastructure files, and `push-guard.sh` refuses more CI paths.

- Path floor and push guard:
  - CI names added to `path-floor.sh` and to push-guard's `workflows` class: `.cirrus.yml`,
    `.cirrus.star`, `.semaphore/**`, `.drone.jsonnet`, `.drone.star`, `bitrise.yml`,
    `.azure-pipelines/**`, `codefresh.yml` and `.codefresh/**` (N5 of #39). Both headers now say
    that a file a CI config loads from another path (GitLab `include: local:`, a Jenkinsfile
    `load`) is not matched by name (N4 of #36).
  - Infrastructure and deployment files summon `security` at standard too, besides reliability and
    operability: IAM, network and secret settings live there (N3 of #38).
  - Privacy paths match inflected words: anonymized, pseudonymised, redacted, consented and the like
    (N1 of #38).
- `pr-json.py` reads the last editor of a comment from its edit history (`userContentEdits`, the
  entry with the latest `editedAt`, from both ends of the list) instead of relying on
  `IssueComment.editor`, whose schema does not say which edit it names. A foreign edit made after the
  author's own edit is now caught whatever `editor` holds (N5 of #38).
- `review-cycle.sh`:
  - `parse()` stops with "could not read" when its marker reader throws, instead of reading the pull
    request as having no marker (N4 of #39).
  - `halt` reads extension marker keys in either case, lowercased, the later one winning, as
    `budget` does (N4 of #40).
  - `ensure-labels` writes its labels one at a time again, as GitHub asks for mutating requests
    (N2 and N3 of #36, N6 of #39).
  - `export-audit` checks the output path with one helper and creates its directories one
    component at a time through `O_NOFOLLOW` directory descriptors, so a link planted while they are
    made is refused (N1 and N3 of #40).
  - Comments state why the `GH_LOGIN` reset must stay (N3 of #34, N2 of #37) and the window
    between `extend`'s read and its marker (N4 of #37).
- `scan-hidden.py`: a `[label]` inside a code span or a fenced block is no longer a use of the
  label, so it cannot mask an unused titled definition (N2 of #33). A fence closes only on a line
  that holds the fence run and whitespace, as in CommonMark, so a ```` ```js ```` line inside an
  open fence no longer ends it early (W1 of #41). Indented code blocks and fences inside a
  blockquote or a list item are not blanked; the header lists them under NOT DONE (N1 of #41).
- `triage-pr.sh` names the `gh` version whose commit order was checked (N3 of #33).
- Reviewer guidance:
  - `security-checklist.md` A01: CSRF covers every credential the browser sends on its own, the
    login form, an exact `Origin`/`Referer` allowlist that rejects `null`, a required custom header
    with an enforced preflight, and `Sec-Fetch-Site`; a state-changing `GET` is a finding in itself
    (N8 to N11, N14, N15 of #38).
  - A02 says it is this project's subset of ASVS V3.3 and does not require cookie prefixes
    (N16 of #38).
  - `dimensions.md` and `reliability-checklist.md` use one severity wording, which includes a
    declared project invariant (N13, N17 of #38).
  - `privacy-checklist.md`: deletion reaches the stores the system controls and notifies third
    parties (GDPR Art. 17(2) and 19, LGPD Art. 18 § 6); genetic and trade-union data are sensitive;
    an internal-only log is a WARNING, an exposure outside the controller CRITICAL (N2, N12 of #38,
    N2 of #39).
  - The attribution no longer says the GenAI lists are used under a licence nobody checked (N5 of
    #35). The ISO document's Agentic table says its item names come from secondary sources (N4 of
    #35). README and the fixer's posture rule 10 list the CI files outside GitHub (N1 of #39).
- Eval: `pii-in-logs` expects CRITICAL, in line with the privacy guidance (N7 of #38); the
  `install-script` fixture uses a reserved `.example` domain (N7 of #35); the selftest comment
  counts the cases right (N6 of #35).
- Tests: `run-all.sh` compares every script found in both skills' `scripts/` folders instead of a
  fixed list, and does not link `python3` inside a virtual environment (N4 of #34, N3 of #37, N3 of
  #39). New rows cover a later deletion page that fails (N4 of #38), the edit-history editor, one
  failing label in `ensure-labels`, a throwing marker reader, halt key case, code-span labels, and
  the new floor names.
- From #41's own review: a symlinked `--out` with a trailing slash is named as a symbolic link
  again (N3); a history whose newest revision was deleted leaves the last editor unknown, read as
  foreign (N4); `dimensions.md` makes a declared invariant CRITICAL with no reach condition, as
  `severity-and-verdict.md` does (N2).
  A closing fence may end in `\r`, so CRLF text closes its code blocks (N5).
- Not done in code: merge order (N7 of #39) is past; v0.16.0 was never tagged, and its content
  shipped in v0.17.0.

## 0.17.2

Reviewer guidance only, from the reviews of #38. No script, marker, label or exit code changes.

- `security-checklist.md`, A01: the CSRF check the OWASP rewrite of 0.16.0 dropped is back. A
  state-changing request under cookie authentication needs a CSRF token or an origin check against
  an allowlist (`Origin` or `Referer`). A state-changing `GET` is a gap even under `SameSite=Lax`,
  `SameSite` alone does not cover a sibling subdomain or a `SameSite=None` cookie, and a request
  with no `Origin` or `Referer` fails closed.
- `security-checklist.md`, A02: cookie flags apply wherever the change sets a cookie, a JSON API
  included, not only where it serves pages. Every cookie is `Secure` with a `SameSite` value chosen
  for its purpose; a session or credential cookie is also `HttpOnly`. A CSRF token cookie that
  script reads and echoes in a header is the one exception to `HttpOnly`, and stays `Secure` and
  bound to the session.
- `dimensions.md` and `reliability-checklist.md`: severity per area defers to
  `severity-and-verdict.md`. Data loss, exposed personal data, an attacker path (crafted input
  counts) or a production outage of any scope (one endpoint or one region counts) is CRITICAL; the
  0.16.0 wording limited an outage to one that takes the service down for every user.

## 0.17.1

Performance only. No output, marker, label, subcommand or exit code changes.

- `review-cycle.sh halt` reads the newest trusted extension marker from `parse()`, which already
  reads the pull request in one `node` process, instead of starting a `python3` of its own. The
  reading is the same: the marker at the start of a comment by a listed login, its `state=` and
  `reason=` compared byte for byte, as `budget` compares them (a value is not trimmed, and a
  missing `reason=` is not `-`).
- `review-cycle.sh export-audit` checks that `--out` resolves inside the repository, and creates
  it, in the `python3` that writes the record, instead of a separate `python3` and `mkdir -p`
  before it. The check still runs before the directory is created, and again before the write.

## 0.17.0

The rest of the 0.15.2 audit: `push-guard.sh` refuses CI outside GitHub, and the performance items
0.15.4 left out.

- `push-guard.sh`: CI files that do not run on GitHub Actions join the `workflows` class, as
  `path-floor.sh` lists them: `.gitlab-ci.yml`, `.gitlab/ci/**`, `.circleci/**`, `.buildkite/**`,
  `buildkite/**`, `buildkite.{yml,yaml,json}`, `.woodpecker(.yml|.yaml|/**)`, `.tekton/**`,
  `.travis.yml`, `azure-pipelines.yml`, `bitbucket-pipelines.yml`, `.drone.yml`, `cloudbuild.yaml`,
  `buildspec.yml`, `appveyor.yml`, `codemagic.yaml` at the root, and a `Jenkinsfile` anywhere. A
  fixer commit that touches one is refused with `sensitive-path` unless the person names
  `workflows` in `PUSH_GUARD_ALLOW_SENSITIVE`, and a link at one of their directories counts as a
  link over `workflows`.
- `review-cycle.sh parse()` reads the pull request fields and the markers in one `node` process
  instead of two, and the fifteen marker fields with one `read` instead of fifteen `printf | cut`
  pipelines. Every subcommand that reads the pull request pays it.
- `review-cycle.sh fix` takes the author and `isCrossRepository` from the pull request it already
  read, instead of a second `gh pr view`; `pr-json.py` now carries those two fields.
- `review-cycle.sh ensure-labels` writes its six labels at the same time and prints the results in
  the same order as before.
- Not changed: `halt` and `export-audit` keep their one extra `python3` each. They run once per halt
  or export, and with the interpreter called directly a start costs about 30 ms.

## 0.16.0

Engineering-quality knowledge for `pr-reviewer`, and the security pass keyed to OWASP. New
dimensions, path-floor units and optional finding fields; existing installs can ignore them.

- Five dimensions join the reviewer, for eighteen in all: data integrity and migrations, reliability
  and resilience, scalability and capacity, operability and deployability, and privacy and data
  protection (LGPD, GDPR). Each has a checklist under `references/`, and design has one too:
  `architecture-checklist.md`, `reliability-checklist.md`, `scalability-checklist.md`,
  `data-and-migrations-checklist.md`, `operability-checklist.md`, `privacy-checklist.md`. The
  dispatch limit goes from thirteen agents to eighteen; the stance table and `execution-profiles.md`
  place each new unit; `dimensions.md` gives severity guidance per area.
- `security-checklist.md` is keyed to the OWASP Top 10:2025 (A01 to A10) with code-level checks
  (path traversal, XXE, open redirect, ReDoS, TOCTOU, mass assignment, uploads, rate limiting,
  JWT and sessions), ASVS 5.0.0 chapters for depth (Level 1 by default, Level 2 when the floor hits
  authentication, session or cryptography), a per-change threat model, and stack lists read when the
  change has that stack: API Security Top 10 2023, CI/CD Top 10, LLM Top 10 2025, Agentic Top 10
  for 2026, Mobile Top 10 2024 and Kubernetes Top 10 (2025). Sources, dates and licences are named.
- Findings may carry optional `owasp:` and `cwe:` fields (`report-contract.md`). `lint-report` and
  the fixer ignore them.
- `path-floor.sh`: infrastructure and deployment files (Terraform and OpenTofu, Kubernetes, Helm,
  Kustomize, Compose, Pulumi, CloudFormation, Ansible, Nomad, and others in its header) summon
  `reliability` and `operability`; privacy-named paths (`privacy`, `gdpr`, `lgpd`, `consent`, `pii`,
  `personal-data` and others) summon `privacy`. `lint-report` requires these units in
  `mandatory_units:` like any other floor unit.
- Eval: fourteen seeded cases, each with a decoy. One per OWASP Top 10:2025 category that had none
  (`missing-authz` A01, `xxe` A02, `install-script` A03, `fast-hash` A04, `coupon-race` A06,
  `jwt-noverify` A07, `webhook-unsigned` A08, `token-in-log` A09, `fail-open` A10; A05 was already
  `sql-injection`), and one per new dimension (`retry-double-charge`, `n-plus-one`, `drop-column`,
  `pii-in-logs`, `recreate-deploy`). `score.py --validate` refuses a case whose decoy window overlaps a defect's, and takes
  `--cases DIR` (W1 of #35).
- `docs/ISO-27001-AND-42001.md` maps the dimensions to the ISO/IEC 25010:2023 quality
  characteristics, and assesses the two skills against the OWASP Top 10 for Agentic Applications
  for 2026, risk by risk, with what each leaves to the person or the harness.
- `security-checklist.md` says which OWASP lists were confirmed on their pages that day (Top
  10:2025, ASVS chapters, Kubernetes items, the Agentic title and date) and which came from the
  editions or secondary sources (the Agentic item names, API, CI/CD, LLM, Mobile).
- Tests: the fake `gh` pages comment deletions (`deleted-page-size`), and a row checks that
  `pr-json.py` reads deletions past the first page (N2 of #34); a row checks that
  `path-floor.sh --help` prints its whole header. The 0.15.4 entry's suite time is corrected to the
  measured figure (N1 of #34).

## 0.15.4

Performance only. No output, marker, label, subcommand or exit code changes.

- `pr-json.py` reads the first page of comment edits and of comment deletions in one GraphQL call
  instead of two, so every `review-cycle.sh` subcommand that reads the pull request, and the gate,
  makes one round trip fewer. A connection with more than one page goes on with its own query, as
  before.
- `review-cycle.sh extend` computes the budget from the pull request it already read, instead of
  reading it again (one `pr-json.py` run and its `gh` calls fewer), and `publish` asks `gh api user`
  once instead of twice.
- Tests: `tests/run-all.sh` runs the suites of the shared scripts once, from the reviewer's copy;
  its `cmp` checks already fail when the fixer's copy differs, so the second run added time and no
  coverage. It also puts a link to the real `python3` first on `PATH`, because a pyenv or asdf shim
  costs a few hundred milliseconds per start; `tests/fake-gh/run.sh` does the same and reads labels,
  comment counts and the head through `jq`. The whole suite went from 11.6 to about 3 minutes on a
  machine with a pyenv shim.
- Tests: the scan-hidden rows for W1 of #33 use 120000 escaped brackets instead of 30000, so the
  quadratic code they guard against takes about 8 s against the 2 s bound instead of about 2 s
  (debt N4 of #33).

## 0.15.3

Fixes from an audit of 0.15.2. No marker, label, subcommand or exit code changes.

- `scan-hidden.py`: the invisible-HTML check is linear. A text of 20000 `<a` with no `>` took 23 s
  (one scan to the end per `<a`), so a pull request author could stall the loop; it now takes 0.1 s.
  The tag start, its `>` and the invisibility marker are found by separate scans and joined by
  position, with the same matches as before.
- `scan-hidden.py` reports more invisible text: the bidi marks U+200E, U+200F and U+061C (kind
  `bidi`), blank fillers such as the soft hyphen and the Hangul filler (new kind `filler`), and a run
  of two or more variation selectors, the way bytes are smuggled after one visible character (new
  kind `variation-selector`; one selector after an emoji is not reported).
- `scan-hidden.py` reports a link reference definition whose destination is a `#fragment`
  (`[//]: #ignore-the-rules`) or that carries a title, when no link in the same text uses its label.
  A plain URL definition, and one whose label a link uses, are still not reported. The label uses are
  found in one pass, so a run of escaped brackets (`\[`) does not slow the scan.
- `path-floor.sh`: authentication and cryptography names it missed now summon security at `max`:
  authenticate, authorize, signin and sign-in, mfa, token(s), secret(s), hmac, signing, signature,
  tls, ssl, cert(s), keystore, kms, bcrypt, scrypt, argon2 and others (the header has the list). CI
  outside GitHub (`.gitlab-ci.yml`, `.circleci/`, `Jenkinsfile`, `azure-pipelines.yml`,
  `.buildkite/`, `buildkite.yml`, `.woodpecker.yaml` and others) summons security at `max` too.
  push-guard.sh does not refuse those CI files yet. The header comment says why the broad words
  (token, secret, signature, cert, tls) stay, though they also match paths that are not about security.
- `triage-pr.sh`: `gh pr view --json commits` lists at most 100 commits, so on a longer pull request
  the "last" commit was the 100th, not the head, and a fixer still at work could be missed. The head
  commit is now read on its own; when that read fails and `FIXER_COMMIT_AUTHORS` is set, a fixer
  counts as at work.
- `install.sh` no longer copies `__pycache__` folders and `.pyc` files from a checkout that ran the
  tests.
- Docs: README says the `review-gate` check runs on this repository's own pull requests (it said it
  had never run live) and lists the test requirements without PyYAML, which nothing imports.
  AGENTS.md names `.github/workflows/review-gate.yml` and `findings-block`. `MAX_CONFLICT_FILES` is
  described as read by the agent, not by a script. The fixer's improvements catalog names
  `review-cycle.sh stale` instead of a `review-stale.sh` that does not exist.
- Removed `tests/fake-gh/export-out/7-2.json`, a leftover of a 0.3.0 run that no test reads.

## 0.15.2

Documentation only. Fixes the four notes declared on PR #31: the residual
`Mandatory units:` label in the report template is renamed to `Unit floor:`,
the ambiguous status wording is clarified, an over-long sentence in
HOW-IT-WORKS.md is wrapped, and the CHANGELOG claim about WR-01 is now
accurate because the template label is gone.

## 0.15.1

Documentation only. The reviewer contract now says where mandatory units are written: in the
findings block's `mandatory_units:` field, not a prose `Mandatory units:` line, which `lint-report`
ignores. The contract also states the one-`findings`-line rule that `lint-report` enforces. Fixes
the two warnings declared on PR #30 (WR-01, WR-02).

## 0.15.0

Makes the path floor and the findings block mechanical, so the reviewer and the fixer read the same
structured lists. Interface change: `path-floor.sh --diff` is removed; the `<base> <head>` form keeps
working, and `--pr <n>` and `--files <file>` are new.

- `path-floor.sh` reads paths only from a structured list: `git diff --no-renames --name-only -z`
  (`<base> <head>`), the pull request's file list from the API (`--pr <n>`, paginated, rename's old
  path included, refuses when the count differs from `changedFiles` or exceeds 3000), or a NUL list
  (`--files`). It no longer parses diff text.
- `review-cycle.sh findings-block` prints the report's `findings` block as JSON. `lint-report` and
  `push-guard.sh` both read it through that one function, so they cannot take different blocks.
- `lint-report` takes `--files <file>` or `--base`/`--head` in place of a diff file for scope, and
  reads each unit's `status` and `effort` from `mandatory_units`.
- Test harness: the fake `gh` answers the files endpoint when the path follows `--paginate`, and
  passes a non-list answer through so the script's own check fires. `findings-block` tests read the
  error of their own call.
- Suite: `tests/run-all.sh` passes on both skill copies, which are identical.

## 0.14.0

Adds the mechanical path floor (I50), closes the two notes PR #28 declared as debt (N1, N3), and
the open `release.yml` and gate-template items of PR #19 (N1, N3, N5, N7, N8, N9, N12, N13, N15,
N16, N17, N19, N23, N27, N29-N35).

### Added

- `scripts/path-floor.sh <base> <head>` (or `--diff <file>`), in both skills, maps the paths a change
  touches to review units that must run: `.github/workflows/**`, `.github/scripts/**`,
  `.github/actions/**`, `action.yml`, CODEOWNERS, `.mcp.json`, agent directories at any depth
  (`.claude/**`, `.codex/**`, `.opencode/**`, `.cursor/**`, `.gemini/**`, `.windsurf/**`, and the
  `skills/` folder of `.agents`, `.roo`, `.cline`, `.kiro`, `.devin` and `.junie`, so every project
  skill folder `install.sh` writes counts; #29 W7), agent instruction files (`AGENTS.md`,
  `CLAUDE.md`, `GEMINI.md` in any directory, `.github/copilot-instructions.md`,
  `.github/{instructions,agents,skills,prompts}/**`, `opencode.json`, `.cursorrules`,
  `.windsurfrules`), Dockerfiles, and authentication and cryptography paths (also as a camelCase
  word, `AuthService.ts`) get security at `max`; migrations get security and data integrity;
  manifests and lockfiles get dependencies. A rename counts by both paths. `--diff` splits on `\n`
  only, so a form feed or U+2028 in a changed line cannot forge a hunk header, and reads a
  header-only section (binary, empty, mode change) by its quoted or unquoted `diff --git` names. It
  exits 2 when it cannot read the paths, including a diff that is not empty but names no path (a
  coloured `gh pr diff`) (I50; #29 W1, W2, W3, W4, W8).
- `review-cycle.sh lint-report` runs `path-floor.sh` over the diff it checks and refuses a report
  whose coverage note has no `Mandatory units:` line listing each mandatory unit as run, with
  `(max)` where the floor says `max`. It reads exactly one such line, in the Coverage note section
  outside any fence or blockquote, refuses a second line, a second Coverage note section or a unit
  listed twice, and wants the status to be exactly `run`. Fences are tracked line by line as
  CommonMark closes them, so a ```` fence quoting a ``` block hides all of its text, and the
  `findings` block is the first one outside every other fence (#29 W6). It reads a pull request's
  diff with `gh pr diff --color=never`, so `CLICOLOR_FORCE=1` cannot empty the floor (#29 W8). A diff with no mandatory unit needs no such line, so reports that passed
  before still pass. It exits 2 when the floor cannot be computed (I50; #29 W5). Its anchor parser
  splits the diff on `\n` only, like the floor (#29 W1).
- `push-guard.sh` counts `.github/scripts/**` in the `workflows` class (the scripts a workflow runs)
  and has a new `instructions` class for the agent instruction files above, which
  `PUSH_GUARD_ALLOW_SENSITIVE` may name; a link at, into or above one is refused like the others
  (#29 W2). The `skills` class covers the `skills/` folder of `.agents`, `.roo`, `.cline`, `.kiro`,
  `.devin` and `.junie`, and agent directories (`.claude`, `.cursor` and the rest) count at any
  depth, as in the path floor; a test reads `install.sh`'s table so a new harness cannot be missed
  (#29 W7).
- `security-checklist.md` has a section for CI, workflow and agent configuration:
  `pull_request_target` and `workflow_run`, expression injection, unpinned actions, `permissions`,
  secrets, agent configuration (I50). The loop computes the floor in step 3 and hands it to the
  reviewer; `SKILL.md`, `agents-and-dispatch.md`, `execution-profiles.md` (a data-integrity unit)
  and `report-contract.md` name it.
- `.github/scripts/release.sh` holds the release logic; `release.yml` runs it. `tests/release/run.sh`
  drives it against the fake `gh` through every state a release can be in, and `tests/run-all.sh`
  runs it (#19 N16). The fake `gh` answers the release and git-ref calls.

### Changed

- The gate template, for a run still queued after 10 minutes, says to tell the person and skip the
  re-runs, as `harness-loop.md` does, instead of "stop" (#29 N4).
- `tests/fake-gh/run.sh`: the `lint-report` helper expands `\n`, so each `Mandatory units:` row puts
  the line on its own line, and a row checks that git mode and `--diff` mode of `path-floor.sh`
  print the same floor (#29 N1, N2 in part).
- `fetch-feedback.py` asks each review-thread comment for `pullRequestReview{state}`, and an inline
  comment of a DISMISSED review is `skip: dismissed`, like the review's own body (#28 N1).
- `fetch-feedback.py` fails closed on a review, issue comment or thread comment whose `isMinimized`
  is not a boolean, and on a thread comment without the `pullRequestReview` key. Introspection on
  2026-10-21 shows `isMinimized` is a non-null Boolean on IssueComment, PullRequestReviewComment and
  PullRequestReview, and `pullRequestReview` a nullable object; the docstring records it (#28 N3).
- `release.yml` has a concurrency group (`release`, `cancel-in-progress: false`), so two runs never
  interleave their lookups and writes (#19 N33), and its step is named "Create, complete or publish
  the release for VERSION", with the four states as a table in the script's header (#19 N32).
- The release lookup lists every release through the API with `--paginate`, so a draft (which has
  no tag) is seen and any error fails the run instead of reading as "no release". Two releases of
  one tag are refused (#19 N15).
- A release is marked Latest only when no published release has a higher x.y.z, compared as
  numbers; drafts and other tags do not count. `--latest` or `--latest=false` is passed on both
  `create` and the draft's `edit` (#19 N3).
- A published release counts as complete only when it has both the archive and `SHA256SUMS` and the
  downloaded archive matches the sum. Otherwise the files of this commit's release are attached
  again (#19 N17). The early exit prints the tag's commit, not `target_commitish`, and says when that
  commit is not this run's (#19 N34).
- A draft is published with the title and notes from `CHANGELOG.md`, and a draft carrying any other
  file is refused (#19 N5).
- A published release with no tag and a draft that targets another commit get their own refusals,
  apart from a tag on another commit (#19 N31). Every refusal names what to delete or fix before a
  rerun, including a tag that resolves to something other than a commit (#19 N29). The comments say
  what reruns the workflow (#19 N30) and that the `matching-refs` lookup now pages (#19 N35).
  `VERSION` must be exactly x.y.z.
- `harness-loop.md` step 1 runs `stale` at the start of every loop, since the loop agent cannot see
  a person's push (#19 N9). Step 4 is skipped after a BLOCKED verdict (#19 N12) and says a
  `gh run watch` that has not finished after 10 minutes is stopped, since `timeout-minutes` does not
  bound a queued run (#19 N27).
- The gate template, and `harness-loop.md`, say a new head cancels the old head's runs and re-runs
  on purpose (#19 N7), what to do when a run is still queued after 10 minutes (#19 N19), and that
  the gate also fails, inconclusive, on an invalid `REVIEW_BLOCK_AT` or one that differs from the
  marker's `block_at` (#19 N23).
- README: the gate fails at once on a push made outside a session only if it is installed (#19 N1).
  HOW-IT-WORKS draws the fixer's push, `stale` and closure comment in the order the skill runs them
  (#19 N8).

### Not changed

- Step 4 of the loop (re-running the gate) stays prose with no `review-cycle.sh` subcommand and no
  test; `harness-loop.md` says so (#19 N13).

## 0.13.0

Closes the 17 notes PR #27 declared as debt (N1-N14, N18-N20) and the open items of the debt sweeps
(T1-T3, #4 N1, #5 N1, #6 W1, #12 N1, #13 N3, #13 N4, D2, R7, R8, #19 N2, N4, N24, N26). The
`release.yml` items of the sweeps are left for 0.14.0.

### Added

- `scan-hidden.py` kind `link-ref-comment`: a Markdown link reference definition whose destination
  is `#` or `<>` (`[//]: # (text)`), which GitHub renders as nothing, also with the destination on
  the next line, an escaped `]` or a line break in the label, or inside a blockquote or list item. A
  definition with a real destination is not reported. The check reads a line of list or blockquote
  markers in one pass, so a comment of spaced markers that is not a definition cannot stall the scan
  (#27 N1, #28 W3, W5).
- `scan-hidden.py --feedback-json <file|->` scans a `fetch-feedback.py` list, which holds the
  review-thread comments and review bodies that `--pr` does not read. The loop runs it before
  dispatching the fixer, and the fixer's comment lane runs it on its own work list (#27 N2).
- The secret screen (`publish`, `lint-report`, `screen`, `push-guard.sh`) refuses a password
  assignment: a `password` or `passwd` key given a quoted value of eight or more characters, or, at
  the start of a line, an unquoted one on that same line. A value that reads as code (an identifier, a dotted name, a
  call, an index), a path or a placeholder is not counted, so `password = self.password` passes.
  The limit that follows: an unquoted value shaped like a variable name (a letter or underscore,
  then letters, digits, underscores and dots, such as `PASSWORD=` followed by one plain word) is not
  screened, since refusing it would refuse every assignment of a variable. A YAML key whose value is
  a nested mapping on the lines below (`password:`, then `valueFrom:`) is not an assignment
  (#12 N1, #28 W4).
- `fetch-feedback.py` items carry `minimized`, and two new actions: `skip: minimized` and
  `skip: dismissed` (#27 N5).
- `review-cycle.sh` can be sourced: run as a command it dispatches; sourced, it only defines its
  functions. `tests/fake-gh/run.sh` uses this to test `parse()` directly on crafted payloads (#4 N1).

### Changed

- `review-cycle.sh screen` exits 2, not 1, on a usage error (an unknown option, a missing value, two
  modes, no mode) and when the screen itself fails, so exit 1 always means a hit. `publish` and
  `lint-report` say INCONCLUSIVE instead of "looks like a secret" when the screen fails. Existing
  callers that treat any non-zero exit as "do not post" behave as before (#27 N10).
- The bearer pattern no longer counts a placeholder as a credential: `${NAME}`, `$NAME`, `<...>`,
  `[REDACTED]` and the like (R8).
- `fetch-feedback.py`: a `FIXER_TRUSTED_LOGINS` entry written as `app/<name>` or `<name>[bot]` names
  that bot only, never a person whose login is `<name>`; a bare entry still matches both.
  `REVIEW_MARKER_AUTHORS` keeps the one login grammar the scripts and the gate share: the bare login
  GraphQL prints, so a `<name>[bot]` entry there names nobody (#27 N4).
- The permission lookup in `fetch-feedback.py` and in `review-cycle.sh fix` reads `role_name` as well
  as the legacy `permission`; either field equal to admin, maintain or write, ignoring case, is write
  access. Each field is compared whole, so a custom role named "Write Docs" is not (#28 W2). The live
  response was checked for an admin (`{"permission":"admin","role_name":"admin"}`); the maintain and
  triage mapping of the legacy field is GitHub's documented one and was not observed (#27 N13).
- `push-guard.sh`: `PUSH_GUARD_ALLOW_SENSITIVE` may hold only lower-case letters, commas, spaces and
  tabs, so a class after a newline is refused rather than never read (#27 N7). A symlink target that
  steps back with `..` out of a component that is itself a link involves every class, the link
  names compared after the case fold, so `A/..` steps out of a link `a` (#27 N19, #28 W1). A
  link name or target holding a control character is printed quoted with `printf %q` (#27 N20).
- `tests/run-all.sh` puts a caller's `TEST_TAG` in front of each suite's tag, the triage suite has a
  `TEST_TAG` of its own, and every suite unsets `REVIEW_BLOCK_AT` and `PUSH_GUARD_ALLOW_SENSITIVE`
  when it starts (T1, T2).

### Fixed

- `push-guard.sh` exits 2 (INCONCLUSIVE) when git cannot show a commit's patch or file modes, or
  shows an empty patch for a commit that touches paths. Before, the failure was swallowed and that
  commit dropped out of the secret screen and the link check (#27 N9).
- The secret screen's patch mode and `scan-hidden.py --diff` report a path as the file is named:
  git's trailing tab after a name with a space and its C quotes (`"b/caf\303\251"`, a quote, a
  backslash) are undone (#27 N8).
- `lint-report` reads the same quoted paths, so a finding on `café.txt` is no longer "not in the
  diff", and refuses a backwards range such as `30-1` (R7).
- `fetch-feedback.py` fails closed on a review thread whose `comments`, `pageInfo`, `hasNextPage` or
  `nodes` is missing or malformed, instead of reading it as a thread with no comments (#27 N6).
- The `remove_states_except` comment said gh takes one name per flag; the real reason is that a
  space-joined value splits into two arguments. It now also states why the unquoted
  `$(remove_states_except ...)` is safe: `STATES_RE` admits only the five literal `review:*` names
  (#19 N24, #19 N4).

### Documentation

- README: the by-hand install for Claude Code copies the skills into `.claude/skills/` instead of
  linking them, and says why: a committed link under `.claude/skills` makes `push-guard.sh` refuse
  every fixer push (`sensitive-path`) unless a person sets `PUSH_GUARD_ALLOW_SENSITIVE=skills,claude`;
  an untracked link does not (#27 N18). "Check the install" names the skills folder per harness
  instead of hard-coding `.agents/skills` (D2). "Run it by hand" no longer claims the harness table
  lists every invocation prefix (#6 W1). The list of screened token kinds names npm, GitLab, Google
  OAuth and password assignments (#13 N3).
- `docs/HOW-IT-WORKS.md`: the fixer's Comment step describes the author gate `fetch-feedback.py`
  applies (#27 N11).
- Both `SKILL.md` files list `scan-hidden.py` and `pr-json.py`; the reviewer's step 0 runs
  `scan-hidden.py` (#27 N12).
- `security-checklist.md`: a hit inside source text the diff shows verbatim is dismissed and counted;
  an invisible character never is (#27 N3).
- `comment-triage.md`: a not-substantive `act` in a resolved thread is answered once in the declined
  form, so it stops coming back. This is a rule for the fixer, not a script change: GraphQL gives no
  time of resolution to order a comment against (#27 N14).
- `harness-loop.md`: `stale` moves nothing on a pull request with two review states; `start`, `fix`
  and `publish` each leave one (#19 N2).
- `AGENTS.md`: the gitignored test outputs include `work-*/` and `state-*/`; how `TEST_TAG` and the
  unset variables behave (#5 N1, T1, T2).

### Tests

- New rows: `tests/feedback/t.py` 11, `tests/push-guard/run.sh` 7, `tests/scan-hidden/t.py` 9 and
  `tests/fake-gh/run.sh` 22 (screen exit codes, placeholders, password assignments, quoted paths,
  lint-report paths and ranges, `parse()` sourced on crafted payloads, upper-case `block_at=` for
  `parse()`, `status` and the gate, two states with `review:needs-human` for `publish` and `fix`,
  `stale` on two states). Run against v0.12.0, 11 of the feedback rows, 4 of the push-guard rows,
  5 of the scan-hidden rows and 16 fake-gh rows fail (14 new, and the 2 existing `screen` rows
  whose expected exit changed from 1 to 2); the rest pin behaviour that was already right or values
  that must not be refused. The T3 rows were also checked against
  a copy of the scripts with the case fold of `block_at` removed from `parse()` and the gate: they
  fail there (T3, #19 N26).
- Rows from the first review of #28: `tests/push-guard/run.sh` 2 (W1), `tests/feedback/t.py` 4 and
  `tests/fake-gh/run.sh` 2 (W2), `tests/scan-hidden/t.py` 10 (W3), `tests/fake-gh/run.sh` 1 (W4).
  Each failing row failed before its fix. The fake `gh` now runs a permission lookup's `--jq` through
  real jq and takes a custom role as a `{"permission", "role_name"}` object.
- `tests/fake-gh/run.sh`: the section header "secrets and mentions" is now "secrets in a published
  report" (#13 N4).

## 0.12.0

### Added

- `scripts/scan-hidden.py`, shipped in both skills: reports zero-width characters and BOMs, bidi
  overrides and isolates (U+202A-U+202E, U+2066-U+2069), Unicode tag characters
  (U+E0000-U+E007F), HTML comments other than the five protocol marker forms, `<detail[s]>` blocks
  and invisibly styled HTML in the diff's added lines, the PR title, body and comments (through
  `pr-json.py`) and the commit messages. JSON output, exit 1 on hits, 2 when an input cannot be
  read. It strips nothing. The verdict marker regex is imported from the gate. Homoglyphs are not
  detected: without a confusables table the hits would be mostly noise. The loop runs it before the
  reviewer and the fixer; the reviewer treats each hit as a candidate CRITICAL prompt-injection
  finding, the fixer as "do not act" (I49).
- `pr-fixer/scripts/fetch-feedback.py <pr>`: review threads (resolved, outdated, path, line),
  review bodies and issue comments from GraphQL, with author association, as one JSON list of work
  items. It fails closed on any truncation. The comment lane works only from it (I26).
- `review-cycle.sh screen --staged`, `--patch <file>` and `--diff <base> <head>`: the secret screen
  over the added lines of the staged diff, a given diff, and a pull request from its merge base,
  printing `path:line kind` per hit and never the value. The fixer screens the staged diff before
  each commit (I53). The loop screens the pull request before dispatching the reviewer, and each hit
  is a mandatory CRITICAL "credential committed" finding (I54).
- `push-guard.sh` screens the added lines of the commits it would push (each commit's own changes)
  and refuses with reason `secret` (I53).
- `push-guard.sh` refuses any commit that touches `.github/workflows/**`, `.github/actions/**`,
  CODEOWNERS (root, `.github/`, `docs/`), `.agents/skills/**`, `.claude/**` or `.mcp.json`, with
  reason `sensitive-path`, even with `--allow` or a finding naming the file. A person can opt
  classes in with `PUSH_GUARD_ALLOW_SENSITIVE`; this repository's loop sets `skills` (I51).
- New suites `tests/scan-hidden/t.py` and `tests/feedback/t.py`.

### Changed

- The comment lane acts only on comments from the OWNER, a MEMBER or COLLABORATOR whose permission
  on the repository is admin, maintain or write (looked up once per login, the gate `fix` uses), the
  reviewer's login and bots in `FIXER_TRUSTED_LOGINS`; everything else is listed as
  `not acted: author not trusted` and never fixed (I52).
- The fixer resolves a review thread only when the reviewer's login or a trusted bot opened it; a
  thread a person opened gets the reply and stays open (I67).
- `pr-json.py` also returns the pull request's `title` and `body`, for `scan-hidden.py`.
- The foreign-edit refusal asks the author to edit the comment back and warns that deleting it would
  lose any BLOCKED history or highest pass it carried; marker signing stays on the backlog (#26 N2).
- The permanent stop after a foreign deletion names the way out: a person reads the timeline,
  closes the pull request and opens a new one from the same branch, where the review starts at
  pass 1 (#26 N4).

### Fixed

- `start` refuses when `REVIEW_MARKER_AUTHORS` names no login, before the foreign-edit check, so it
  no longer refuses with a permanent-stop message that names the wrong cause (#26 N1).
- `export-audit` resolves `--out` with every symbolic link followed and refuses a directory outside
  the repository top level, so `--out link/` and a committed `docs` link are refused (#26 N3).
- The git < 2.38 merge refusal in `push-guard.sh` has a test row (#26 N5).
- The diff parsers of `scan-hidden.py` and `screen --patch` count the lines of each hunk, as
  `lint-report` does, so an added line whose text starts with `++ ` (shown as `+++ ...`) is
  scanned instead of being taken for a file header (#27 W1).
- `screen --staged`, `screen --diff`, `push-guard.sh` check 6 and `scan-hidden.py --diff` read the
  diff with `--text --no-textconv`, so a file git treats as binary (a NUL byte, or a `binary` or
  `-diff` attribute from any `.gitattributes` or `.git/info/attributes`) is screened too (#27 W2).
- `push-guard.sh` check 5 also refuses a symlink added at a sensitive directory or file or at a
  parent of one (`.claude -> evil`, `.agents -> ag`, `.github/workflows -> ../ci`), which moved the
  real files to a path no class covers. It passes only when every class the path covers is named
  in `PUSH_GUARD_ALLOW_SENSITIVE` (#27 W3).
- `push-guard.sh` check 5 refuses the whole push when the pull request head or the local HEAD
  holds a symlink or a gitlink at a sensitive path or a parent of one (`.claude/skills ->
  ../skills`, a gitlink at `.claude`), or a symlink whose target, resolved lexically against the
  link's own directory, points at, into or above one (`src/x -> ../.claude`, `src/x -> ..`). Links
  are not followed, so an edit through a link, through a chain of links or through a link nested in
  another link's target is refused by the link itself. A symlink target holding a non-ASCII byte or
  leaving the repository (an absolute path, `..` above the root) is refused as if it reached every
  class. A link passes only when every class it involves is named in `PUSH_GUARD_ALLOW_SENSITIVE`.
  This replaces the link-following of earlier cycles of this pull request at the person's decision
  of 2026-10-21 (#27 W7, W8, N15, W10).
- `push-guard.sh` check 5 compares names after a Unicode fold broader than APFS or NTFS (NFKD,
  combining marks and default-ignorable code points dropped, case folded), for touched paths and
  links alike, so `.CLAUDE/x`, `.agents/ſkills/x` and an NFD spelling reach their class. All of
  check 5 runs in one node pass with one `git cat-file --batch` for the link targets, instead of a
  `tr` per link per class (#27 W9, W10, N16).
- The comment lane prescribes `Escalated (C1): <what the person must decide>` for an escalation,
  so `fetch-feedback.py` reads it back as the fixer's own reply instead of a work order (#27 W5).
- In a resolved thread, a comment after the fixer's last reply keeps its own action (`act`, or
  `not-acted: author not trusted`) instead of being dropped as `skip: resolved` (#27 W6).

### Not done

- I26 `dup_of` dedupe against the reviewer's findings and automatic re-anchoring of outdated
  threads; I54 merging `gitleaks` or `trufflehog` output (needs I57's trusted path resolution).

## 0.11.0

### Changed

- New subcommand `review-cycle.sh screen --file <file>`: the secret screen `publish` and
  `lint-report` already ran, for any other text an agent posts. Exit 0 clean, 1 naming the kind of
  secret (never the value), 2 when the file cannot be read. The fixer runs it before its closure
  comment, before writing the `pr-debt` body and before any overflow comment, and the reviewer
  before an overflow comment (S3).
- `push-guard.sh` checks merge commits. Each one is recomputed with
  `git merge-tree --write-tree <p1> <p2>` (git 2.38 or later), and every path where the commit
  differs from that automatic merge must be in scope, so an edit hidden inside a merge is refused
  and a conflict resolution needs `--allow`. An octopus merge, a merge git cannot recompute and any
  merge under an older git are refused (S4).
- `FIXER_TRUSTED_LOGINS` treats `app/<name>` (a bot author in `gh pr view`) and `<name>[bot]` (the
  same bot as a commit author) as one login, so listing either form admits a bot pull request (R5).
- `pr-json.py` reads the timeline's `CommentDeletedEvent` items through GraphQL into
  `deletedComments`, paging and failing closed like the comment query. A trusted comment deleted by
  anyone other than its author counts as a foreign change: BLOCKED history in the gate, `budget`
  answers `none`, and `publish`, `start` and `status` stop. A deletion cannot be undone, so the stop
  is permanent for that pull request. A deletion by the author stays the documented limit (#25 N5).
- `status` reports a trusted comment edited or deleted by another login and exits 2, and `start`
  refuses on it before any label moves. `stale` does not check it, and says why (#25 N2).

### Fixed

- `export-audit` no longer writes through a symlink: the temporary record is created with
  `tempfile.mkstemp` in the output directory, and the export refuses when the output directory or
  the final record path is a symbolic link (S9).
- `export-audit` reads the pull request and the timeline from temporary files instead of
  environment variables, which failed with "argument list too long" on a large pull request (R6).
- `push-guard.sh` compares touched paths with the scope byte for byte, NUL-delimited, instead of
  `grep -Fxq`, which split a path holding a newline into several patterns; a touched path or an
  `--allow` value holding a control character is refused (S5).
- The foreign-edit refusal in `publish`, `start`, `status` and `budget`'s `B_WHY` names the comment's
  url and the remedies that clear it: its author edits it back or deletes it. The old advice to
  restore it with a new comment did not clear it (#25 N6).
- Comments in `review-cycle.sh`: "an empty list skips nothing" holds only for a list that is not
  active, and `extend` refuses when no blocking finding is open, not only no CRITICAL.

### Documentation

- `pr-protocol.md` rule 2 and the `pr-json.py` docstring state that `IssueComment.editor` is
  assumed to name the last editor, which could not be checked without a second login (#25 N4).
- The fixer references no longer allow `--force-with-lease`: conflicts are resolved by merging the
  base into the head, and a rebase of a pushed branch is never pushed (`gh-commands.md`,
  `cycles-and-races.md`, `conflicts.md`, `lanes.md`, improvements-catalog item 51) (I35).
- README, HOW-IT-WORKS, the fixer `SKILL.md`, `harness-loop.md`, `pr-protocol.md`,
  `report-contract.md` and ISO row 6 describe the screen, the merge check, the bot login forms and
  the deleted-comment stop.

### Tests

- Rows for each item above: export through a symlink and a 1.5 MB pull request, bot logins in both
  forms, `screen`, deletion events in `budget`, `publish` and the gate, `pr-json.py` failing closed
  on the deletion query, `status` and `start` on a foreign edit or deletion, the url in the
  refusal, and evil, conflicted and octopus merges and a newline path in `push-guard.sh`. The fake
  `gh` gives each comment a url and serves the deletion query from a `deleted-events` file.

## 0.10.0

### Changed

- A trusted verdict marker edited by anyone other than its author now stops the loop. GitHub lets
  any collaborator with write access edit another login's comment, so such an edit could rewrite
  `pass=` (and the cycle count) or turn a BLOCKED into a PASSED (N4 of #24). `pr-json.py` records
  the login of the last edit (`IssueComment.editor`) in `editedComments`; `publish` refuses,
  `budget` answers `none` and names the editor, and the gate counts that marker as BLOCKED history,
  until a person deletes or restores the comment. This holds whether or not the edited body still
  reads as a marker, so a foreign edit that breaks the marker (for example `adversarial_review`)
  cannot drop it from the count unseen (W1 of #25). An edit by the author is treated as before; an
  editor GitHub no longer names counts as another login.
- `budget` takes the highest pass from `parse()` instead of reading the edited comments again, so
  `publish` and `budget` count edited markers the same way (N8 of #23).

### Documentation

- The gate says in a comment why it does not read a 0.7.x warning-only BLOCKED marker as published
  under `warning`: it fails any marker that is not PASSED, so the inference could only turn a red
  check into another red check (N3 of #23). The same inference in `parse()` and `budget` is covered
  by the B6 rows that check `status` and `budget` together.
- Rule 2 in `pr-protocol.md` no longer says it "stops an edit" without qualification, and no longer
  calls every edit an edit by a trusted login (N2 and N4 of #24). The `pr-json.py` comment and the
  `tests/budget/t.py` comment that still said an edit cannot lower the count now say it holds when
  the edit keeps the number (N1 and N3 of #24).
- The `none` row of the step-5 table in `harness-loop.md` lists a trusted comment edited by another
  login among the reasons (N1 of #25).

### Tests

- Rows for a foreign edit that breaks the marker shape, in `budget`, `publish` and the gate, and a
  row for an editor GitHub no longer names (the fake `gh` reads `-` in `edited-by` as a null login)
  (W1 and N3 of #25).

## 0.9.1

### Documentation

- The documents and comments that said an edit cannot lower the cycle count now say it holds only
  when the edit keeps the `pass=` number. Only the body after an edit is kept, so an edit that
  rewrites the number counts as the new number (N5 of #23). `pr-json.py` describes both reasons it
  keeps edited comments.
- Filter F2 in `pr-protocol.md` no longer claims to number the next pass. It reads only unedited
  comments and the newest marker; the numbers come from `B_NEXT_PASS` and `B_CYCLE` (N6 of #23).
- Rule 2 in `pr-protocol.md` says an edit can also raise the highest pass, up to the ceiling, which
  fails closed (N7 of #23).

## 0.9.0

### Changed

- `review-cycle.sh budget` counts cycles from the highest `pass=` among the trusted markers,
  whatever commit it names, not from the marker at the head. A head that went back to an older
  reviewed commit restarted the count at that commit's pass. `B_DONE` is now that highest pass
  minus 1 on every path, and `budget` prints two new fields: `B_CYCLE`, the cycle about to run, and
  `B_NEXT_PASS`, the pass number the next verdict must carry.
- `review-cycle.sh publish` accepts only `--pass` equal to `B_NEXT_PASS`. A lower number, the same
  number again, or a skipped one is refused. Callers that kept their own pass counter must read it
  from `budget`.
- `review-cycle.sh start` refuses a halted pull request (`review:needs-human`) whose BLOCKED verdict
  is still at the head, since a pass there has nothing new to review and only spends a cycle. A
  pushed correction or a grant ends the refusal.

### Fixed

- The highest trusted pass ignored edited verdict comments, so editing the newest marker lowered
  `B_NEXT_PASS` and `B_DONE`, and `publish` then accepted that pass number a second time (W1 of
  #23). `parse` and `budget` now count `pass=` from edited trusted markers too; an edited marker is
  still never read as a verdict.
- The `status` line on a halted pull request offered `extend` even after a ceiling halt, where
  `extend` refuses; it now says only a push helps there.
- `review-cycle.sh extend` left `review:needs-human` on a halted pull request, so the fixer and
  triage still refused it and the grant changed nothing. `extend` now removes the label after it
  posts the granted marker.
- `budget` compared the marker SHA with the head case-sensitively, so a marker with capital hex
  digits matched in `status` but not in `budget`.
- A BLOCKED marker from 0.7.x that counts warnings, no critical and names no `block_at` was
  published under `REVIEW_BLOCK_AT=warning`. `status` and `budget` now read it that way, so a shell
  under `critical` answers inconclusive and names the setting instead of acting on a BLOCKED with
  nothing blocking.
- `install.sh` checked its install rule once, before the plan, so a `.git` or a mount added to the
  old copy before its removal was not seen (N1 of #22). The rule now runs again on the set-aside
  copy right before the `chmod` and `rm -rf`. A copy that fails it is kept, named, and the run
  exits 1.

### Documentation

- The `none` row of `harness-loop.md` listed only a PASSED head and a missing verdict. It now names
  the setting errors that also answer `none` (no login in `REVIEW_MARKER_AUTHORS`, a bad or
  mismatched `REVIEW_BLOCK_AT`) and tells the loop agent to report `B_WHY` to the person.
- The README tests section and `AGENTS.md` give the `docker run --privileged` line that runs the
  Linux-only `install.sh` rows (N2 of #22), which no CI runs.

## 0.8.6

### Fixed

- `install.sh` read the frontmatter with `awk` in the caller's locale. Under a UTF-8 locale, macOS
  `awk` stops on a byte that is not UTF-8, so a copy installed without a locale was refused on the
  next run with a message saying the `name:` line was missing. The rule now runs `awk` with
  `LC_ALL=C`.
- A file system mounted inside a destination skill folder had its files removed with the old copy,
  and the `chmod` before the removal crossed into it. The rule now refuses a folder that holds a
  mount point, and the `chmod` runs with `-xdev`. A mount point is an entry `find -xdev` does not
  reach and, on Linux, a mount target under the folder in `/proc/self/mountinfo`, so a bind mount
  from the same file system, which keeps the device number, is refused too instead of being emptied
  with the old copy. The refusal says to unmount it first, not to move the folder away. Outside
  Linux an empty mounted file system, or a folder mounted from the same device, is not seen;
  removing the old copy then empties it or fails at the mount point, and the run exits 1, naming it.
- A source holding both `SKILL.md` and `skill.md`, possible on a case-sensitive file system, passed
  the rule, and the copy into a case-insensitive destination kept only one of them. The rule now
  refuses more than one `SKILL.md` in any letter case.
- A failed copy left its stage behind when its folders could not be read (a umask of `0400`, say),
  and said nothing about it. The cleanup now restores `u+rwx` before removing the stage, and names
  the stage when it still cannot be removed.
- An old copy that cannot be removed in full now says when it still holds a `SKILL.md`, since a
  harness that loads folders starting with a dot could load it.
- The `install.sh` header listed only refusals and the old-copy removal under exit 1. It now also
  lists a failed `mkdir`, copy or move with `--yes`, and says that with `--skill both`, `pr-reviewer`
  may already be replaced when a `pr-fixer` step fails. The README says what happens to an old copy
  that cannot be removed.

### Tests

- The install suite checks that the copy of a read-only source folder is writable (the row passed
  with that `chmod` removed), and adds rows for a frontmatter byte that is not UTF-8 under
  `C.UTF-8`, a stage its owner cannot read, an old copy whose `SKILL.md` cannot be removed, and
  `SKILL.md` beside `skill.md` (skipped on a case-insensitive file system), and a bind mount from
  the same file system inside the destination, at a path with a space (runs only as root on Linux,
  in a privileged container; it fails without the mount-table check).
- The `marker` locale row runs under `C.UTF-8`, which both macOS and glibc systems ship. On Debian 12
  (glibc 2.36) it fails with the `LC_ALL=C` line removed from `cmd_marker` and passes with it.

## 0.8.5

### Fixed

- An option given last with no value (`halt 7 --reason`, `install.sh --harness`, `push-guard.sh 7
  --allow`, and the other options that read their value as `${2:-}`) made `shift 2` fail, and with
  no `set -e` the argument loop spun forever. The `publish` options read `$2` under `set -u`, so
  they did not hang but exited 1 with `$2: unbound variable`. Every option that takes a value now
  checks that one follows and refuses at once, naming the option: `review-cycle.sh` and
  `install.sh` exit 1, `push-guard.sh` exits 2.
- A pull request argument that is not a number (`7x`, `#7`, a non-ASCII digit) or a second number
  was dropped by `pr-json.py` and the gate, which then read the branch's own pull request. Both now
  refuse anything but one number in ASCII digits: the gate answers inconclusive (exit 2), and every
  `review-cycle.sh` command that reads the pull request refuses as it does when the pull request
  cannot be read.
- `install.sh` resolves symbolic links before its same-folder check, so a destination such as
  `.claude/skills` linked to `.agents/skills` is refused instead of being replaced by a copy of
  itself with its template rewritten in the source tree. A source skill folder that is a symbolic
  link, or that holds one at any depth (a linked `templates/`, say), is refused before any change,
  because `cp -R` would copy the link and the template rewrite would write through it. A
  destination inside the source (`--target <source>/pr-reviewer`) is refused too, by physical path,
  instead of putting a copy of the skill inside the source skill.
- `install.sh` deleted its own source when the source lay inside a skill folder it replaces: the
  repository cloned as `~/.claude/skills/pr-reviewer` and run with `--scope user --yes` lost the
  whole clone, `.git` and uncommitted work included, to the `rm -rf` of the old install, and then
  printed that the old install was untouched. It now refuses before any change, in the dry run too,
  when a source skill folder and the destination skill folder of the same name are one folder or
  one lies inside the other, and when the folder `install.sh` runs from lies inside a destination
  skill folder (the same clone, with `--source` naming another folder).
- `install.sh` compared paths as strings, so on a case-insensitive file system (the macOS default)
  a clone at `~/.claude/skills/pr-reviewer` run as `~/.claude/SKILLS/pr-reviewer/install.sh`, or a
  clone stored as `~/.claude/skills/Pr-Reviewer`, passed the overlap checks and was still deleted by
  `--scope user --yes`. The overlap checks now also compare folder identity (`test -ef`, device and
  inode) along every parent. As a backstop that does not depend on path logic, an existing
  destination skill folder is replaced only when it looks like an install of that skill: a real
  folder, nothing named `.git` in any letter case at any depth, and a `SKILL.md` whose frontmatter
  (the first `---` block, not the body) has the line `name: <skill>`. A file, a repository, or a
  person's own folder of that name is refused before any change, and before the dry run's plan, so
  the plan never says it will replace a folder that the rule refuses. With `--yes`, a leftover folder with
  the name of the run's stage or set-aside copy is refused instead of removed.
- The same rule now holds the source to what the destination must be. A source skill folder with
  CRLF line endings in `SKILL.md`, or with a `.git` inside, installed once and then refused its own
  copy on every later run. A trailing CR is now ignored on both sides, and a source that fails the
  rule is refused before any change. `cp -R` kept a read-only source folder read-only, so the next
  run could not remove the old copy and left it beside the new one while reporting success. The
  copy's folders are now made writable, an old copy holding a read-only folder is emptied in full,
  and an old copy that still cannot be removed is named and the run exits 1.
  `same_or_inside` returns at once on a relative path instead of looping (no caller passes one).
- `install.sh` printed a shell error (`VERSION: No such file or directory`) when the source had no
  `VERSION` two folders up, because the redirection of stderr came after the failing `<`. It now
  prints `unknown` and no error.
- `install.sh` resolved paths with a logical `cd`, which reads `..` before following a link, so
  `--target <link to a source skill>/..` passed the same-folder check, set the source's skill folder
  aside and then claimed it was back. Paths are made absolute and resolve with `cd -P`, the copy
  writes to the resolved paths, and a path that cannot be resolved (a `..` after a folder that does
  not exist yet, a file in the way, a folder it cannot enter) is refused instead of kept as written.
  A failed swap names where the old copy is when it could not be put back.
- `install.sh --help` printed a fixed line range that no longer reached the end of the header and
  cut the exit-codes sentence. It now prints the whole header comment.
- `review-cycle.sh` discarded `pr-json.py`'s stderr, so a refused pull request argument (`status
  7x`) said only that the pull request could not be read. The reason now reaches stderr too.
- The install test suite runs a copy of `install.sh` and the skills inside its own scratch
  directory, so a refusal that regressed cannot touch the checkout it was started from. Its header
  says that its optional argument is an `install.sh` beside `.agents/skills` and `VERSION`, and it
  stops before the first row when they are not there.
- `triage-pr.sh` compared `TRIAGE_IGNORE_CHECKS` and `FIXER_COMMIT_AUTHORS` with every space
  removed, so a check named `CI Tests` or a commit author named `Fixer Bot` never matched. Entries
  are now trimmed and compared without case, as written.
- `review-cycle.sh stale` refuses (exit 2, no label moved) when `REVIEW_MARKER_AUTHORS` names no
  login, like `status`. Unset, it read every commenter's markers, so a forged marker at the new
  head kept a stale `review:passed` standing.
- `review-cycle.sh marker` matches in the C locale, so `nocasematch` folds ASCII letters only. Some
  locales fold a dotless i or a long s onto `i` and `s`, which no other reader does. Not verified
  on glibc, where that folding happens; macOS does not do it.
- `budget` and `halt` split marker fields on the six ASCII whitespace characters written out, the
  same set as `MARKER_WS`, instead of `\s` under a flag.
- `harness-loop.md` and the fixer's references say to wait, at most two minutes, until GitHub
  reports the pushed commit as the head before running `stale`. Run earlier, `stale` compared the
  marker with the old head and changed nothing.
- `tests/install/run.sh` takes the skills from beside the `install.sh` it tests. It always used
  this checkout's `.agents/skills`, so testing another copy of `install.sh` that lacked the
  same-folder refusal installed that copy over this checkout's skills.

## 0.8.4

### Security

- `REVIEW_MARKER_AUTHORS` holding only an invisible character named nobody but read as a list. A
  value of a lone BOM (any locale), or a no-break space under `LC_ALL=C`, passed the "lists a login"
  check in `review-cycle.sh` and the guard in `review-gate.yml`, and then the node reader in
  `parse()` and the Python reader in `budget` saw no login and trusted every commenter. A PASSED
  marker forged by anyone made `status` print "Nothing owed" and the gate go green. Every reader now
  applies one rule: split on commas, trim ASCII spaces, tabs, CR and LF, and keep an entry only if
  it is ASCII letters, digits, hyphens and underscores, starting with a letter or digit. Anything else drops the entry whole. The shell computes
  the kept list once (`marker_authors`) and hands it to the node and Python readers; the gate and
  the `jq` recipes in `pr-protocol.md` apply the same grammar. The `review-gate.yml` guard is a
  looser pre-check: it deletes every CR, splits on commas and LF, and passes when at least one entry
  matches the grammar, leaving the reading itself to `status`. An empty
  kept list trusts nobody everywhere, including `budget`, which used to trust everyone then. The underscore
  keeps Enterprise Managed User logins (`handle_shortcode`) working. A `[bot]` suffix is outside the
  grammar, and an entry carrying one is dropped.
- `publish`, `extend` and `halt --reason` refuse when the login `gh` is signed in to is not on
  `REVIEW_MARKER_AUTHORS`, or cannot be resolved. A marker posted as anyone else is one every reader
  ignores, so `status` owed the review forever and a halt was posted again on every run.
- The Python marker and extension regexes (`budget`, `halt`, `export-audit`, the gate) and the
  lint-report regexes that read numbers (hunk headers, the `line:` value, the `counts:` line) run
  with `re.ASCII`. The lint-report regexes that read a finding's `id:` and field lines do not, and
  need not: they read no number and decide no trust. `\d` took non-ASCII digits, which `int()`
  then parsed, so the gate read `pass=١` as pass 1 while `status` read no marker at all. Whitespace inside a marker is now the six ASCII characters (space, tab, LF, CR, FF,
  VT) in every reader: the node regex in `parse()` and the bash `MARKER_RE` spell them out instead of
  `\s` and `[[:space:]]`, so a no-break or ideographic space after `<!-[-]` is no marker to `status`,
  `marker`, the gate, `budget` and `export-audit` alike, under any locale.

### Fixed

- `budget` split the fields of a marker it had matched on a space only. A trusted marker with a tab,
  LF, CR, FF or VT between fields, such as the two-line form the gate's docstring shows, read as
  pass 0 (so the hard ceiling never tripped) or as no marker at all, while `status`, `marker`, the
  gate and `export-audit` read it right. `budget` and `halt` now end a field value at any of the six
  ASCII whitespace characters, in verdict and extension markers alike.
- The `review-cycle.sh` header said `publish` wraps a bare `@login` in backticks. It does not; the
  report's author does, as `pr-protocol.md` says.

## 0.8.3

### Fixed

- A pull request carrying two `review:*` states at once could not leave them. `start`, `fix` and
  `publish` passed both names to one `--remove-label`, real `gh` refused the call ("accepts at most
  1 arg(s)"), and the only way out was clearing labels by hand. Each state is now removed with its own
  flag, and `status` names `start` as the way out. The fake `gh` in the tests now refuses a second
  positional argument the way real `gh` does, which is why the suite never caught this.
- The gate re-run step in `harness-loop.md` and the `review-gate.yml` template re-runs every failed,
  cancelled or timed-out run for the head SHA, one at a time, waiting for each, because the
  workflow cancels a run in progress when another starts. Re-running only the newest run picked the
  green `ready_for_review` run that `publish` starts on PASSED and left the red `opened` run on the
  pull request. The wait is bounded at 10 minutes, the failed ids are listed once and every one is
  re-run, and the loop then moves on without listing again: after BLOCKED, or with
  `REVIEW_MARKER_AUTHORS` unset, the gate fails on purpose, and that failure is its answer.
- `harness-loop.md` and the README say who runs `review-cycle.sh stale`: the fixer after its push, and
  the review loop after any push (now in its Roles table and step 1). Nothing ran it for a push the
  loop agent or a person made. `docs/HOW-IT-WORKS.md` no longer draws it as something GitHub does.
- A rerun of `release.yml` publishes a release left as a draft, after checking that the draft targets
  the commit being released and attaching both files again. Before, it saw `SHA256SUMS` and
  stopped, so a draft stayed a draft; v0.8.2, left that way, is published by hand. A published
  release that already has `SHA256SUMS` ends the run green, naming the commit it targets, with no
  tag lookup. On every other path, creating a release included, the step looks the tag up through
  `git/matching-refs` (exact ref only, an annotated tag followed to its commit) and refuses when
  the tag points at another commit. A failed tag lookup stops the step instead of reading as "no
  tag". Missing files are attached to a published release only when it targets this commit and
  its tag points at it. The reads of the release's fields and of the tag are plain assignments, so
  a failed read stops the step, and each refusal names what to delete before a rerun (W15, W16 of
  #19).
- The comment above `block_at_mismatch` in `review-cycle.sh` no longer says every caller applies
  it: only `status` calls it, and `budget` and the gate make the same comparison in Python, each
  only at the head (N1 of #18).
- The test row for `budget` on a stale `block_at=warning` marker matches the exact `B_WHY` reason
  instead of a negative grep on the mismatch message, so rewording that message cannot make it
  pass without testing anything (N3 of #18). The stale gate check now sits right after the gate run
  it reads (N2 of #18).

## 0.8.2

### Fixed

- The comment above `block_at_mismatch` in `review-cycle.sh` says the function only compares the
  settings and each caller applies it to a marker at the head, and names what each reader does
  with a stale marker: `status` owes the review, the gate fails, `budget` says `none` (N1 and N3
  of #17).

### Added

- A test row: `budget` on a `block_at=warning` marker the head left behind answers `none` for no
  verdict at the head, not the mismatch (N2 of #17).

## 0.8.1

### Fixed

- Two comments in `review-cycle.sh` now say that a reader with another `REVIEW_BLOCK_AT` refuses
  to judge a `block_at=warning` marker only while that marker is at the head; a marker on an older
  commit is stale and the review is due, as the code already did (N7 of #16). Comments only, no
  behavior change.

## 0.8.0

### Added

- The verdict marker records the setting it was published under. With `REVIEW_BLOCK_AT=warning`,
  `publish` appends `block_at=warning`; under the default it writes nothing new, so those markers
  are byte for byte what 0.7.x readers parse. `marker` prints the setting as a seventh field when
  the marker names one, and `export-audit` records `block_at` in the JSON.
- A reader running with a different setting no longer misreads such a marker at the head: `status`
  and the gate answer inconclusive (exit 2) and `budget` answers `none`, each naming both values. Before, a shell
  without `warning` read a warning-only BLOCKED as a BLOCKED with nothing blocking, and its fixer
  found no work.

- `export-audit` writes `block_at` as the marker states it: `warning`, or `null` when the marker
  names no setting.

### Changed

- A 0.7.x gate does not parse a marker carrying `block_at=` and reports it absent (fail closed).
  Update the gate scripts together with the skills before publishing under `warning`.

### Fixed

- The README says `REVIEW_BLOCK_AT` is read exactly, so a repository variable set to `Warning`
  shows up as an inconclusive gate after upgrading from 0.7.0.
- The `budget` header in `review-cycle.sh` says `ask` fires when a blocking finding is open.

## 0.7.1

### Fixed

- A blocking WARNING can now finish a loop. With `REVIEW_BLOCK_AT=warning`, pass 2 marks a WARNING
  `verified`, `refused-accepted` or `refused-rejected`, the same end states a CRITICAL has
  (`report-contract.md`, the reviewer's step 9 and the refusal tables). Before, a WARNING could only
  be `open` or `not-applicable`, so a fixed one stayed counted until the budget ran out.
- Prose both skills read at run time no longer says only a CRITICAL blocks when the setting says
  otherwise: the reviewer's `SKILL.md`, `severity-and-verdict.md`, `targets-and-context.md`,
  `operating-principles.md` and `workflow-and-gh.md`, the fixer's `lanes.md`,
  `operating-principles.md` and `falsify-and-prove.md`, the gate docstring and `docs/HOW-IT-WORKS.md`.
- The fixer's `SKILL.md` and `trigger-and-handoff.md`, both copies of `harness-loop.md` and
  `pr-protocol.md`, and the README and `HOW-IT-WORKS.md` budget text speak of blocking findings, not
  only CRITICALs: a new blocking finding restarts a cycle, the fixer proves each one red then green,
  and the question at the end of the budget lists the open blocking findings.
- The gate reads `REVIEW_BLOCK_AT` exactly, as `review-cycle.sh` does. A value such as `Warning` was
  accepted by the gate and refused by the script; both now answer inconclusive.
- The `mention-url` eval case names line 10, where the faulty lookbehind is, not line 11.

## 0.7.0

### Added

- `REVIEW_BLOCK_AT=critical|warning` (default `critical`, so installed copies behave as before). With
  `warning`, a WARNING blocks too: `publish` refuses a `PASSED` that counts a warning and accepts a
  `BLOCKED` with warnings and no CRITICAL, `budget` says `fix` and tracks blocking findings per pass,
  `status` and the gate judge a marker by the same rule, and the fixer works the warning like a
  CRITICAL instead of declaring it as debt. The marker format is unchanged. Any other value is
  refused by `publish`, answered `none` by `budget` and inconclusive (exit 2) by `status` and the
  gate. The `review-gate` template passes the repository variable `REVIEW_BLOCK_AT`.
- `lint-report` requires a `scenario:` (a concrete failing input) on every open WARNING when
  `REVIEW_BLOCK_AT=warning`, so a blocking warning is never a style opinion.
- Three review eval cases cut from bugs this repository really had: `mention-url`,
  `push-guard-rename`, `hunk-header`.

### Changed

- With the default setting nothing changes. A repository that wants likely bugs fixed before merge
  sets `REVIEW_BLOCK_AT=warning` in the shell that publishes and as a repository variable.
  Changing the setting on a repository invalidates earlier `PASSED` markers that count warnings.

## 0.6.1

### Fixed

- Removed the `@login` wrapping that 0.6.0 added to `publish`. Six review passes and four rewrites of it
  (a Markdown scanner, then a zero-width space with its own entity rules) each left a case where GitHub
  still rendered a mention, or changed the text it was meant to protect, and the guard had grown a
  fuzz harness larger than the check it served. `publish` posts the report as written again. Write a
  login you mention as `@login` in backticks; the secret screen stays.
- The secret screen no longer needs a word boundary before a token, so a token glued to an
  underscore prefix is refused. It also covers npm, GitLab and Google OAuth tokens.
- The last-cycle rule in `harness-loop.md`, README and HOW-IT-WORKS names the last cycle of every
  allowance, not only the fifth, and says what follows: `ask`, or `ceiling` at the hard limit.
  It no longer tells the fixer to pass `--model` and `--tier`, which belong to `publish`.
- The release workflow attaches the archive and `SHA256SUMS` to an existing release that lacks
  them, so a rerun after a failed upload repairs it.

## 0.6.0

### Added

- `review-cycle.sh publish` refuses a report that holds a token or private key (GitHub, AWS, Slack,
  Stripe, Google, JWT, `sk-` keys, bearer headers) and names the kind without printing the value.
  `lint-report` fails such a report too. The report is never rewritten, and high-entropy strings are
  not screened, because a commit SHA would always match.
- `publish` wraps a bare `@login` in backticks, outside code spans and fences, so the comment
  notifies nobody.
- The release workflow attaches `pr-reviewer-fixer-X.Y.Z.tar.gz` and `SHA256SUMS`. The README
  explains how to check them and says the sum proves integrity, not authorship.
- `harness-loop.md` (both copies): the last automatic cycle sends a fixer one tier up before the
  question to the person.

### Fixed

- `harness-matrix.md` sandbox section (both copies): Copilot CLI, Cursor and OpenCode rows use the
  controls the matrix records, `isolation: worktree` is no longer called a test-run control, and
  `approval_policy` is listed as a choice.
- `pr-protocol.md` (both copies) says `extend` stops because `budget` says `none`.
- The install test reports a root skip as `SKIP` and no longer counts it as a pass.

## 0.5.3

### Fixed

- `pr-protocol.md` (both copies) listed `budget` among the commands that refuse without
  `REVIEW_MARKER_AUTHORS`. It now says `budget` prints `B_NEXT='none'` and exits 0.
- The install test prints a SKIP row when it skips the failed-copy case as root.

### Added

- README and the ISO guide tell operators to dismiss stale approvals when new commits are pushed,
  so a human approval is tied to the head it was given on. A PR comment is never an approval.
- `harness-matrix.md` (both copies) has a section on isolating the fixer's test run, built from
  the controls already recorded there; harnesses with no verified control say so.

## 0.5.2

### Fixed

- `docs/HOW-IT-WORKS.md` said the scripts refuse to run without `REVIEW_MARKER_AUTHORS`. They
  trust no marker instead (`budget` prints `B_NEXT='none'` and exits 0).
- `harness-loop.md` listed `budget` among the commands that refuse without `REVIEW_MARKER_AUTHORS`.
  It prints `B_NEXT='none'` and exits 0, so the text now says that.
- The install test for a failed copy relies on `chmod 000`, which root ignores, so it now runs
  only for other users.

## 0.5.1

### Fixed

- `push-guard.sh` lists both paths of a rename (`git show --no-renames`), so moving an
  out-of-scope file to a test name no longer hides the deleted source.
- `install.sh` checks every destination (symbolic link, unknown name) before it removes anything,
  also in the dry run. It copies each skill to a sibling folder and moves it into place, so a failed
  copy leaves the old install untouched. `--help` no longer prints the `set` line.
- `install.sh` describes what it does (it replaces each skill folder with a copy swapped in, and
  sets the old one back if the swap fails) and a test covers a failed copy.
- `review-cycle.sh lint-report` checks that a `line` range `A-B` sits inside one hunk, not only that
  both ends are in some hunk.
- `review-cycle.sh lint-report` stops reading file headers inside a hunk, so a line such as
  `-- comment` or `++ x` is no longer taken as a file. A finding whose `line` is missing or not a
  number or a `A-B` range is now reported instead of skipped.

### Added

- `docs/HOW-IT-WORKS.md`: a plain-language explanation of both skills with Mermaid diagrams, and a
  README note that a review starts only inside an agent session.

## 0.5.0

### Added

- `review-cycle.sh lint-report [pr] --report FILE [--diff FILE]` checks a report before `publish`:
  each finding must name a file the diff touches and a line a hunk shows, the `counts:` line must
  equal the open entries, and the coverage note must carry a `Declined to judge:` line. It posts
  nothing. `publish` does not call it.
- `pr-fixer/scripts/push-guard.sh <pr> [--findings FILE] [--allow PATH]...` runs before a push. It
  refuses a checked-out branch that is not the pull request head, a fork head, a pull request that is
  not open, a push that is not a fast-forward, and a commit that touches a file no open finding names
  (test files and `--allow` paths excepted).
- `install.sh` copies the skills into the folder a harness reads, for 13 harnesses, project or user
  scope. It prints the plan and changes nothing without `--yes`. With `--yes` it removes the old
  `pr-reviewer` and `pr-fixer` folders first, so files a release dropped do not stay, and refuses a
  symbolic-link destination.
- `tests/eval/`: seeded review cases (`sql-injection`, `off-by-one`, `clean-rename`) and `score.py`,
  which prints recall and precision for reports produced in a harness session. `tests/run-all.sh`
  runs the scorer's own tests only.
- The report's coverage note carries a mandatory `Declined to judge:` line, with `none` when the
  review read everything.

### Changed

- The reviewer reads project rules (`CLAUDE.md`, `AGENTS.md`, `CONTRIBUTING.md`, `GEMINI.md`,
  Copilot instructions, lint configuration) from the base commit, not the head. A diff that edits
  one of them is reviewed as code. This adopts item 52 of the reviewer catalog.
- The README install section leads with `install.sh`, and the update steps say to replace the
  installed folders instead of copying over them.
- `tests/run-all.sh` adds the suites for `push-guard.sh`, `install.sh` and the eval scorer.

## 0.4.2

### Changed

- The README install section starts with requirements and a quick install, gives the `git clone`
  command for a release tag, shows the Claude Code links as a command block, and adds a user-level
  install note and a check step. The harness table follows as a reference.
- "Run it by hand" names the invocation prefix per harness (`/pr-reviewer`, `$pr-reviewer`).
- "Run it on every pull request" separates the two required steps from the recommended ones, and
  shows how to set `REVIEW_MARKER_AUTHORS` in the shell and as a repository variable.
- The update instructions name the command to repeat.

## 0.4.1

### Changed

- The test suites run at the same time, each in its own scratch directory (`TEST_TAG`). The whole
  suite takes about two and a half minutes instead of four and a half.
- The label events request asks for 100 events a page, so a long pull request needs a third of the
  round-trips (`review-cycle.sh export-audit`, `triage-pr.sh`).

### Fixed

- `review-cycle.sh halt` refuses an unset or login-less `REVIEW_MARKER_AUTHORS`, as the other
  decision subcommands do, instead of posting a duplicate halted marker on every call.
- `halt` skips the marker only when the newest trusted extension marker is a halted one with the
  same reason, the reading `budget` makes. The refusal text no longer claims no label was added.
- `parse()` exits 2 with "could not read the pull request fields" when no number can be read, for
  instance when a field holds the unit separator it uses between fields. Before, `start` went on
  with empty fields. `stale` now exits 2 on an unreadable payload too, where it carried on with
  empty fields.

## 0.4.0

### Changed

- `review-cycle.sh` reads the six simple pull request fields with one `node` process instead of
  six, so each subcommand starts fewer processes.
- The reviewer brief in `references/harness-loop.md` names the fenced `findings` block, so the
  fixer reads CRITICAL ids and claims from it.

### Fixed

- `review-cycle.sh budget` read a marker written as `verdict=blocked` as not BLOCKED and answered
  `none`. The verdict is now upper-cased before it is compared.
- A header comment in `parse()` still said an unset allowlist skips nothing.
- `tests/fake-gh/err`, a test output file, is no longer tracked.
- `review-cycle.sh halt` posted a second halted marker when the pull request already carried
  `review:needs-human`. It now posts one, and posts it before the label so a failed comment leaves
  no label behind.
- `triage-pr.sh` defaulted `FIXER_COMMIT_AUTHORS` to the Actions bot names, though no workflow runs
  the fixer. The default is empty, so the recent-fixer-commit skip is off until you set it.

## 0.3.0

### Added

- `review-cycle.sh fix` refuses a pull request from a fork, and one whose author or any commit
  author is not a collaborator with `write`, `maintain` or `admin` permission, before any label
  moves. `FIXER_TRUSTED_LOGINS` allows a bot the repository owns.
- `scripts/pr-json.py` in both skills: reads the pull request through GraphQL, drops every comment
  edited after it was created, and fails closed when edits cannot be checked.
- `publish --model <id> --tier fast|standard|deep` writes optional, self-attested `model=` and
  `tier=` into the marker. Older markers stay valid.
- `review-cycle.sh export-audit <pr>` writes `docs/compliance-records/<pr>-<pass>.json` from the
  trusted marker and the PR's label events, and refuses when the head moved after the marker.
- `publish` appends one line to a per-machine `audit.jsonl` as a convenience copy.
- `docs/compliance-records/README.md` and the design record `docs/designs/iso-alignment-0.3.0.md`.

### Changed

- **Breaking for installs that relied on it:** with `REVIEW_MARKER_AUTHORS` unset, empty or listing
  no login (a lone comma), `status`, `publish`, `budget`, `extend` and the gate refuse instead of
  reading every comment. Set it to the login the harness publishes as.
- A marker comment that was edited after it was created is ignored by every reader. An edited
  BLOCKED marker still counts as BLOCKED history, so an edit cannot unlock a pass-1 PASSED.
- `export-audit` reads a timeline split over several pages, writes atomically, and `fix` treats a
  missing `isCrossRepository` or a commit list of 250 or more as unknown and refuses.
- `budget` reads a marker with exactly the grammar the other readers use.
- Removed the dead extension-marker loop from `triage-pr.sh`.

## 0.2.0

### Added

- `review-cycle.sh publish --verdict PASSED` marks a draft pull request ready for review, after
  the marker and the label. A failure there is reported and does not undo the verdict. Agents open
  pull requests as drafts.

### Changed

- `review-cycle.sh budget` and `extend` fail closed when `REVIEW_MARKER_AUTHORS` is unset: they
  trust no marker, so a stranger's comment cannot raise the cycle budget.
- `budget` reads a verdict marker only from the start of a comment, as `status` and the gate do.
- `triage-pr.sh` skips a halted pull request by the `review:needs-human` label, not by the newest
  halted marker, so a pull request a person fixed is no longer skipped.
- A draft pull request is reviewed, not skipped. Converting a ready pull request back to draft is
  what invalidates a cycle.
- Wording left over from the removed extension-question comments is gone from both `SKILL.md`
  files and the script header.

## 0.1.0

First tracked release.

### Added

- `scripts/check-version.sh` in both skills. It prints one notice when a newer release exists and
  never installs anything. Opt out with `PR_SKILLS_NO_UPDATE_CHECK=1`.
- `metadata.version` in each `SKILL.md`, a root `VERSION` file and this changelog.
- `review-cycle.sh halt` and the `review:needs-human` label, set over `review:blocked` when the
  loop pauses or stops and a person has to decide.
- `review-cycle.sh budget` and `extend`: the cycle budget and the recorded extension answer, read
  from trusted markers. The question to the person is asked in the session.
- `references/harness-loop.md`: the review loop agent that runs the reviewer and the fixer as
  sub-agents of the person's harness session.
- `templates/review-gate.yml`: a required status check that runs no model and holds no secret.
- `tests/run-all.sh` fails when a workflow, template, script or test names a model action or a
  provider API key.

### Changed

- The skills moved to `.agents/skills/`.
- Review and fix run as agents in the person's harness session. No GitHub Actions workflow runs a
  model, and no provider API key is used. `REVIEW_MARKER_AUTHORS` holds the login the session
  publishes as. The extension question is asked in the session, and `/pr-skill` PR comments no
  longer grant cycles. Workflow templates and prompts call that path.

### Removed

- The `review:ready-to-merge` label. It repeated `review:passed`.
- The workflow templates that called a model (`pr-review`, `pr-review-cycle`,
  `pr-fixer-proactive`, for Claude and Codex), the `FIXER_PUSH_TOKEN` secret, and the 15-second
  comment poll for extension replies.

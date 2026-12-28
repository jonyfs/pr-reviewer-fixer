#!/usr/bin/env bash
#
# push-guard.sh: read-only check the fixer runs right before `git push`.
#
# Usage: push-guard.sh <pr-number> [--findings <report-file>] [--allow <path>]...
#
# It writes nothing: no label, no comment, no push, no commit. It answers one question: is the
# working tree about to push the right commits to the right branch of this pull request?
#
# CHECKS, all of which must hold:
#
#   1. the pull request is open, and its head is a branch of this repository (a fork is refused,
#      as `review-cycle.sh fix` refuses it);
#   2. the checked-out branch is the pull request's head branch, and that branch is not the base;
#   3. the local HEAD contains the pull request's head commit, so the push is a fast-forward and
#      no commit by someone else is overwritten;
#   4. every file touched by a commit made on top of that head is in scope: named by a `file:` entry
#      in an open entry of the report's `findings` block (--findings, read by `review-cycle.sh
#      findings-block`, the reader lint-report uses: the block that ends the report, from its one
#      line that is exactly ```findings; a report with no such block is INCONCLUSIVE), given with --allow (plain
#      relative paths, no globs), or a test file (under a test, tests, spec or __tests__ directory,
#      or named x_test.*, x.test.*, x.spec.* or test_x.*). A path matches a scope entry only when the
#      two are equal byte for byte, and a touched path holding a control character (a newline, a tab)
#      is refused outright. A merge commit is checked by its own changes: git recomputes the merge
#      of its two parents (`git merge-tree --write-tree`, git 2.38 or later), and every path where
#      the commit differs from that automatic result must be in scope. That is a file changed by hand
#      inside the merge (an "evil merge") and the resolution of every conflicted file, so pass the
#      conflicted files with --allow. What the merge brought in unchanged from either side is not
#      counted. A merge with more than two parents, a merge git cannot recompute, and any merge when
#      git is older than 2.38 are refused. A commit the base branch already holds is not checked,
#      since a merge of the base brings it in. When the base commit is not in the clone, the base's
#      own commits are checked like any other, so fetch the base first.
#   5. no commit touches a sensitive path, even one a finding names or --allow passes: the files
#      that run or judge the automation itself. Each belongs to a class:
#        workflows   .github/workflows/**, .github/scripts/** (what a workflow runs), and CI outside
#                    GitHub as path-floor.sh lists it: at the root .gitlab-ci.yml, .gitlab/ci/**,
#                    .circleci/**, .buildkite/**, buildkite/** and buildkite.{yml,yaml,json},
#                    .woodpecker(.yml|.yaml|/**), .tekton/**, .travis.yml, azure-pipelines.yml,
#                    bitbucket-pipelines.yml, .drone.yml, cloudbuild.yaml, buildspec.yml,
#                    appveyor.yml, codemagic.yaml (with their .yaml/.yml twins), .cirrus.yml,
#                    .cirrus.star, .semaphore/**, .drone.jsonnet, .drone.star, bitrise.yml,
#                    .azure-pipelines/**, codefresh.yml, .codefresh/**, and a Jenkinsfile (or
#                    Jenkinsfile.<x>) in any directory. A file a CI config loads from another
#                    path (GitLab `include: local:`, a Jenkinsfile `load`) is not refused by name;
#                    the reviewer's security unit reads what the config loads.
#        actions     .github/actions/**
#        codeowners  CODEOWNERS, .github/CODEOWNERS, docs/CODEOWNERS
#        skills      the skills/ folder of .agents, .roo, .cline, .kiro, .devin or .junie, at any
#                    depth: every project skill folder install.sh writes outside .claude, .github,
#                    .cursor, .gemini, .opencode and .windsurf (those keep their own class)
#        claude      .claude/** at any depth
#        mcp         .mcp.json
#        instructions  what an agent reads as instructions: AGENTS.md, AGENTS.override.md,
#                    CLAUDE.md, CLAUDE.local.md, GEMINI.md in any directory,
#                    .github/copilot-instructions.md, .github/{instructions,agents,skills,prompts}/**,
#                    opencode.json(c), .cursorrules, .windsurfrules, REVIEW.md at the root, and .codex/**, .opencode/**,
#                    .cursor/**, .gemini/**, .windsurf/** at any depth (the list path-floor.sh uses)
#      A hit refuses with reason `sensitive-path`, and the change goes to a person. A person who wants
#      the fixer to edit one class (this repository's own release pull requests edit
#      .agents/skills/**) sets PUSH_GUARD_ALLOW_SENSITIVE to a comma list of class names; a name it
#      does not know refuses, and so does any character other than a lower-case letter, a comma, a
#      space or a tab (a class after a newline is refused, not skipped). The fixer never sets it
#      itself. A class named there is still subject to check 4: the file must be in scope.
#      Names are compared after a Unicode fold broader than any filesystem's: NFKD, combining marks
#      and default-ignorable code points dropped, case folded. APFS ignores case and normalization
#      and NTFS ignores case, so `.CLAUDE/x`, `.agents/ſkills/x` (a long s) and an NFD spelling all
#      reach their class. Folding too much refuses more, never less.
#      Links are refused, not followed. Every symlink (mode 120000) and gitlink (mode 160000) that the
#      pull request head or the local HEAD holds, or that a pushed commit adds, refuses the whole push
#      with reason `sensitive-path`, naming the link, when it sits at a sensitive path or at a parent
#      of one (.github, .github/workflows, .github/scripts, .github/actions, docs, a CODEOWNERS path,
#      .mcp.json, an instructions directory, and at any depth an agent directory or anything inside
#      one, a skill parent such as .agents or .roo, or its skills/ folder), or when its target,
#      resolved lexically against the link's own directory, points at, into or above one
#      (`src/x -> ../.claude`, `src/x -> ..`). A target that holds a non-ASCII byte, that leaves the
#      repository (an absolute path, `..` above the root), or that steps back with `..` out of a
#      component that is itself a link (`x -> a/../skills` with `a -> .agents/q` really reaches
#      .agents/skills), cannot be judged lexically, so it involves every class. A link passes only
#      when every class it involves is named in PUSH_GUARD_ALLOW_SENSITIVE (.github involves
#      workflows, actions, codeowners and instructions). A link name
#      or target that holds a control character is printed quoted (`printf %q`), so text the pull
#      request author chose cannot pose as a line of this script's output.
#   6. no commit adds a line that looks like a token or a private key: the added lines of each
#      commit's own changes (as in 4) go through `review-cycle.sh screen --patch`, the screen
#      `publish` uses. The patch is made with --text --no-textconv, so a file git treats as binary
#      (a NUL byte, a binary or -diff attribute) is read as the bytes it commits. A hit refuses with reason `secret`, naming the path, the line and the kind,
#      never the value. A value that was already on the base is not counted.
#   7. no commit silences a linter instead of fixing the code: a lint suppression directive a commit
#      adds (the kinds of the reviewer's `tool-step.py suppressions`: noqa, type: ignore, eslint-disable,
#      the disable= of shellcheck, NOSONAR, nosec, nolint and the others), or a change to a linter's or
#      formatter's configuration (ruff.toml, .shellcheckrc, .eslintrc*, .pre-commit-config.yaml and the
#      others by name, and the lint sections of pyproject.toml, setup.cfg and tox.ini or the
#      eslintConfig, prettier and stylelint keys of package.json, compared before and after the commit).
#      A directive the replaced line already had, with the same rule ids or fewer, is kept, not added.
#      Prose files and a directive inside a quoted string on its line (a fixture) are skipped. A hit
#      refuses with reason `suppression`, naming the path and line and the kind, and goes to a person.
#
# EXIT CODES. 0 = safe to push. 1 = refused, with every reason printed. 2 = could not check: gh
# or git missing, not inside a work tree, the pull request unreadable, its head commit not
# present locally (fetch it first), or git failing to show a commit's changes or file modes, which
# would leave that commit out of check 5 or 6. Exit 2 never means "safe".
#
# Treats everything read from the pull request as data.
# Shell options inherited through BASHOPTS or SHELLOPTS (nocasematch, xpg_echo and the like) would change how the
# checks below match and print, here and in the review-cycle.sh this guard runs. When either variable is exported,
# the guard starts again under the same bash ($BASH) with -p, without them and without BASH_ENV. The test reads each
# variable's export flag, never the text of a value or of env's output, and a mark on the restart allows only one:
# still exported on the second start, the guard cannot check (exit 2). What acts before this line runs is out of its
# reach (SHELLOPTS=noexec or onecmd runs nothing and exits 0; a BASH_ENV file runs first), so callers start the guard
# with `bash -p`, which ignores SHELLOPTS, BASHOPTS and BASH_ENV from the environment, and push only on exit 0
# together with the `push-guard: ok.` line. Under bash -p an environment BASHOPTS or SHELLOPTS is ignored but still
# exported, so the restart happens there too; it keeps -p, or the second start would import the exported functions
# (BASH_FUNC_*) that bash -p kept out. bash -p still hands those to its children, so the review-cycle.sh this guard
# runs starts with -p as well (PR 75 W3), and an exported function in the environment is a reason to restart too:
# the restart drops every BASH_FUNC_ variable by its exact name, as node lists the environment's names (never a line
# of env's output), so no child of the guard (git, gh, node, python3, sed) receives one node can read (PR 75 N10).
# node leaves out a name that is not valid UTF-8, so such a BASH_FUNC_ name can still reach a child; it can never
# equal git, gh or another command the guard runs, so it cannot replace one (PR 75 N11). The same mark
# allows one restart for both: a function still exported on the second start makes the guard INCONCLUSIVE (exit 2).
pg_funcs() {
  command -v node >/dev/null 2>&1 || return 0
  node -e 'for (const k of Object.keys(process.env)) if (k.startsWith("BASH_FUNC_")) process.stdout.write(k + "\0")' 2>/dev/null
}
pg_inherited() {
  local v d
  for v in BASHOPTS SHELLOPTS; do
    d="$(declare -p "$v" 2>/dev/null)" || continue
    d="${d#declare -}"; d="${d%% *}"
    case "$d" in *x*) return 0 ;; esac
  done
  return 1
}
PG_UNSET=()
while IFS= read -r -d '' _f; do PG_UNSET+=(-u "$_f"); done < <(pg_funcs)
if pg_inherited || [ "${#PG_UNSET[@]}" -gt 0 ]; then
  [ -z "${PUSH_GUARD_RESTARTED:-}" ] || { printf '%s\n' "push-guard: BASHOPTS, SHELLOPTS or an exported function is still in the environment after the one restart, INCONCLUSIVE" >&2; exit 2; }
  exec env -u BASHOPTS -u SHELLOPTS -u BASH_ENV ${PG_UNSET[@]+"${PG_UNSET[@]}"} PUSH_GUARD_RESTARTED=1 "${BASH:-bash}" -p "$0" "$@"
fi
unset PG_UNSET _f
unset PUSH_GUARD_RESTARTED
set -uo pipefail
shopt -u nocasematch nocaseglob 2>/dev/null
# Quotes text from the pull request for one line of output. Under the C locale %q escapes every byte
# outside ASCII too, so a Unicode line or paragraph separator (U+2028, U+2029) cannot pass raw.
q() { (LC_ALL=C; printf '%q' "$1"); }
# A name from the pull request as it is printed in a list: quoted when it holds a control character or a
# Unicode line break (U+0085, U+2028, U+2029) a reader could split on, as it is otherwise, so other letters stay readable.
shown() {
  if (LC_ALL=C; case "$1" in *[$'\001'-$'\037'$'\177']*|*$'\302\205'*|*$'\342\200\250'*|*$'\342\200\251'*) exit 0 ;; *) exit 1 ;; esac)
  then q "$1"; else printf '%s' "$1"; fi
}

command -v gh >/dev/null 2>&1 || { echo "push-guard: gh is not installed, INCONCLUSIVE" >&2; exit 2; }
command -v git >/dev/null 2>&1 || { echo "push-guard: git is not installed, INCONCLUSIVE" >&2; exit 2; }
command -v node >/dev/null 2>&1 || { echo "push-guard: node is not installed, INCONCLUSIVE" >&2; exit 2; }
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "push-guard: not inside a git work tree, INCONCLUSIVE" >&2; exit 2; }

PR="" FINDINGS="" ALLOW=()
while [ $# -gt 0 ]; do
  case "$1" in
    --findings|--allow)
      # Given last with no value, `shift 2` fails and the loop would spin forever.
      [ $# -ge 2 ] || { echo "push-guard: $1 needs a value" >&2; exit 2; }
      if [ "$1" = --findings ]; then FINDINGS="$2"; else ALLOW+=("$2"); fi
      shift 2 ;;
    *) PR="$1"; shift ;;
  esac
done
case "$PR" in ''|*[!0-9]*) echo "push-guard: usage: push-guard.sh <pr-number> [--findings FILE] [--allow PATH]..." >&2; exit 2 ;; esac

JSON="$(gh pr view "$PR" --json state,headRefName,headRefOid,baseRefName,baseRefOid,isCrossRepository,url 2>/dev/null)" \
  && [ -n "$JSON" ] || { echo "push-guard: gh could not read PR #$PR, INCONCLUSIVE" >&2; exit 2; }
field() { printf '%s' "$JSON" | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{try{const v=JSON.parse(s)[process.argv[1]];process.stdout.write(String(v===undefined?"":v))}catch(e){}})' "$1"; }
STATE="$(field state)"; HEAD_REF="$(field headRefName)"; HEAD_OID="$(field headRefOid)"
BASE_REF="$(field baseRefName)"; BASE_OID="$(field baseRefOid)"; CROSS="$(field isCrossRepository)"
[ -n "$HEAD_REF" ] && [ -n "$HEAD_OID" ] || { echo "push-guard: the PR payload had no head, INCONCLUSIVE" >&2; exit 2; }
# The head branch name is the pull request's text: printed through shown() and printf, like every other name (PR 75 N6).
HEAD_SHOWN="$(shown "$HEAD_REF")"
git cat-file -e "$HEAD_OID^{commit}" 2>/dev/null \
  || { printf '%s\n' "push-guard: the PR head ${HEAD_OID:0:12} is not in this clone; fetch $HEAD_SHOWN first, INCONCLUSIVE" >&2; exit 2; }

REASONS=()
[ "$STATE" = OPEN ] || REASONS+=("the pull request is $(shown "$STATE"), not OPEN")
[ "$CROSS" != true ] || REASONS+=("the head is on a fork; the fixer does not push to forks")
CUR="$(git rev-parse --abbrev-ref HEAD 2>/dev/null)"
[ "$CUR" = "$HEAD_REF" ] || REASONS+=("the checked-out branch is '$(shown "$CUR")' but the pull request head is '$HEAD_SHOWN'")
[ "$HEAD_REF" != "$BASE_REF" ] || REASONS+=("the head branch '$HEAD_SHOWN' is the base branch")
git merge-base --is-ancestor "$HEAD_OID" HEAD 2>/dev/null \
  || REASONS+=("local HEAD does not contain the pull request head ${HEAD_OID:0:12}: a push would not be a fast-forward")

# Files the report names, plus --allow, plus test files. The findings block is read by
# `review-cycle.sh findings-block`, the reader lint-report uses, so the two can never take different
# blocks from one report. review-cycle.sh ships beside this script; the secret screen (6) needs it too.
SCOPE="$(mktemp)"; trap 'rm -f "$SCOPE"' EXIT
RCY="$(dirname "$0")/review-cycle.sh"
[ -f "$RCY" ] || { echo "push-guard: review-cycle.sh is not beside push-guard.sh, so the findings block cannot be read and the secret screen cannot run, INCONCLUSIVE" >&2; exit 2; }
if [ -n "$FINDINGS" ]; then
  [ -s "$FINDINGS" ] || { echo "push-guard: --findings file is missing or empty, INCONCLUSIVE" >&2; exit 2; }
  BLOCK="$("${BASH:-bash}" -p "$RCY" findings-block --report "$FINDINGS" 2>"$SCOPE")" \
    || { printf '%s\n' "push-guard: --findings has no valid findings block ($(sed 's/^review-cycle: //' "$SCOPE" | head -1)), INCONCLUSIVE" >&2; exit 2; }
  : >"$SCOPE"
  printf '%s' "$BLOCK" | node -e '
    let s = ""; process.stdin.on("data", (d) => (s += d)).on("end", () => {
      for (const f of JSON.parse(s).entries) {
        if (!f.file || !["open", "refused-rejected"].includes(f.status || "open")) continue;
        const p = f.file.replace(/^\.\//, "");
        if (p.startsWith("/") || p.split("/").includes("..") || /[*?\[\]\x00-\x1f\x7f]/.test(p)) continue;
        console.log(p);
      }
    });
  ' >>"$SCOPE" || { echo "push-guard: could not read the findings block JSON, INCONCLUSIVE" >&2; exit 2; }
fi
# Sensitive paths and links (check 5), in one node pass. Arguments: a file of touched paths and a file
# of `diff-tree --raw -z` records from the pushed commits, both NUL-delimited, two output files, then
# the trees to scan. It writes every touched path once as `path\0class\0` (class empty when none), and
# every symlink or gitlink in the trees or the records that involves a class as
# `path\0symlink|gitlink\0classes\0why\0`. Names are folded with Unicode before they are compared,
# broader than APFS or NTFS fold them (see the header), so over-folding refuses more and never less.
CHECK5_JS='
const fs = require("fs"), { execFileSync } = require("child_process");
const [touchedF, rawF, outP, outL, ...trees] = process.argv.slice(1);
const git = (a, input) => execFileSync("git", a, { maxBuffer: 1 << 30, input, stdio: ["pipe", "pipe", "ignore"] });
const ALL = ["workflows", "actions", "codeowners", "skills", "claude", "mcp", "instructions"];
const drop = /[\p{M}\p{Default_Ignorable_Code_Point}]/gu;
const nfkd = (s) => s.normalize("NFKD").replace(drop, "");
// Raw bytes (a latin1 string) to a folded name: UTF-8, NFKD, marks and ignorables dropped, case folded.
const fold = (b) => nfkd(nfkd(Buffer.from(b, "latin1").toString("utf8")).toLowerCase().toUpperCase().toLowerCase());
// The files an agent reads as instructions (references/harness-matrix.md), as path-floor.sh lists them.
// GitHub reads .github/ only at the root.
const INSTR_DIRS = [".github/instructions/", ".github/agents/", ".github/skills/", ".github/prompts/"];
const INSTR_FILES = [".github/copilot-instructions.md", "opencode.json", "opencode.jsonc", ".cursorrules", ".windsurfrules", "review.md"];
const INSTR_NAMES = ["agents.md", "agents.override.md", "claude.md", "claude.local.md", "gemini.md"];
// Agent directories at any depth, as path-floor.sh lists them: AGENT_DIRS count whole, SKILL_PARENTS
// through their skills/ folder (every project skill folder install.sh writes).
const AGENT_DIRS = { ".claude": "claude", ".codex": "instructions", ".opencode": "instructions",
  ".cursor": "instructions", ".gemini": "instructions", ".windsurf": "instructions",
  ".qwen": "claude", ".factory": "claude", ".trae": "claude", ".continue": "claude" };
const SKILL_PARENTS = [".agents", ".roo", ".cline", ".kiro", ".devin", ".junie"];
// The class of the first agent directory among these directory names, or "".
const agentClass = (dirs) => {
  for (let i = 0; i < dirs.length; i++) {
    if (Object.prototype.hasOwnProperty.call(AGENT_DIRS, dirs[i])) return AGENT_DIRS[dirs[i]];
    if (SKILL_PARENTS.includes(dirs[i]) && dirs[i + 1] === "skills") return "skills";
  }
  return "";
};
// CI outside GitHub Actions, at the root, as path-floor.sh lists it; a Jenkinsfile anywhere.
const OTHER_CI_DIRS = [".circleci/", ".buildkite/", "buildkite/", ".gitlab/ci/", ".woodpecker/", ".tekton/",
  ".semaphore/", ".azure-pipelines/", ".codefresh/"];
const OTHER_CI_FILES = [".gitlab-ci.yml", ".gitlab-ci.yaml", ".travis.yml", "azure-pipelines.yml",
  "azure-pipelines.yaml", "bitbucket-pipelines.yml", ".drone.yml", ".drone.yaml", ".woodpecker.yml",
  ".woodpecker.yaml", "buildkite.yml", "buildkite.yaml", "buildkite.json", "cloudbuild.yaml", "cloudbuild.yml",
  "buildspec.yml", "buildspec.yaml", "appveyor.yml", ".appveyor.yml", "appveyor.yaml", ".appveyor.yaml", "codemagic.yaml",
  ".cirrus.yml", ".cirrus.star", ".drone.jsonnet", ".drone.star", "bitrise.yml", "codefresh.yml"];
const otherCI = (f) => { const b = f.split("/").pop();
  return OTHER_CI_DIRS.some((d) => f.startsWith(d)) || OTHER_CI_FILES.includes(f) || b === "jenkinsfile" || b.startsWith("jenkinsfile."); };
const fileClass = (f) =>
  f.startsWith(".github/workflows/") || f.startsWith(".github/scripts/") || otherCI(f) ? "workflows"
  : f.startsWith(".github/actions/") ? "actions"
  : ["codeowners", ".github/codeowners", "docs/codeowners"].includes(f) ? "codeowners"
  : agentClass(f.split("/").slice(0, -1)) || (f === ".mcp.json" ? "mcp"
  : INSTR_DIRS.some((d) => f.startsWith(d)) || INSTR_FILES.includes(f) || INSTR_NAMES.includes(f.split("/").pop()) ? "instructions"
  : "");
// A sensitive directory or file, or a parent of one: the classes a link there moves away.
const PARENT = { ".github": "workflows actions codeowners instructions", ".github/workflows": "workflows",
  ".github/scripts": "workflows", ".github/actions": "actions", ".agents": "skills", ".agents/skills": "skills",
  ".claude": "claude", "docs": "codeowners", ".circleci": "workflows", ".buildkite": "workflows",
  "buildkite": "workflows", ".gitlab": "workflows", ".gitlab/ci": "workflows", ".woodpecker": "workflows", ".tekton": "workflows",
  ".semaphore": "workflows", ".azure-pipelines": "workflows", ".codefresh": "workflows", "codeowners": "codeowners", ".github/codeowners": "codeowners",
  "docs/codeowners": "codeowners", ".mcp.json": "mcp" };
for (const d of INSTR_DIRS) PARENT[d.slice(0, -1)] = "instructions";
// A directory at any depth that is, or is inside, an agent directory, or a skill parent (.roo, .agents).
const dirClass = (f) => { const s = f.split("/"); return agentClass(s) || (SKILL_PARENTS.includes(s[s.length - 1]) ? "skills" : ""); };
const classesAt = (b) => { const f = fold(b); return new Set([fileClass(f), dirClass(f), ...(PARENT[f] || "").split(" ")]); };
const order = (s) => ALL.filter((c) => s.has(c));
const nul = (a) => Buffer.from(a.map((x) => x + "\0").join(""), "latin1");

const touched = [], seen = new Set();
for (const f of fs.readFileSync(touchedF).toString("latin1").split("\0")) {
  if (!f || seen.has(f)) continue;
  seen.add(f); touched.push(f, fileClass(fold(f)));
}
fs.writeFileSync(outP, nul(touched));

const links = new Map();
const add = (mode, sha, p) => { if (mode === "120000" || mode === "160000") links.set(mode + " " + sha + " " + p, [mode, sha, p]); };
for (const t of trees)
  for (const rec of git(["ls-tree", "-r", "-z", "--full-tree", t]).toString("latin1").split("\0")) {
    const m = /^(120000|160000) (?:blob|commit) ([0-9a-f]+)\t([\s\S]+)$/.exec(rec);
    if (m) add(m[1], m[2], m[3]);
  }
const raw = fs.readFileSync(rawF).toString("latin1").split("\0");
for (let i = 0; i + 1 < raw.length; i += 2) { const m = raw[i].split(" "); add(m[1], m[3], raw[i + 1]); }
// Every symlink target in one cat-file call.
const shas = [...new Set([...links.values()].filter((l) => l[0] === "120000").map((l) => l[1]))];
const blobs = new Map();
if (shas.length) {
  const out = git(["cat-file", "--batch"], shas.join("\n") + "\n");
  for (let o = 0; o < out.length;) {
    const nl = out.indexOf(10, o), h = out.subarray(o, nl).toString().split(" ");
    if (h[1] !== "blob") throw new Error("symlink target " + h[0] + " is not a blob");
    const n = Number(h[2]); blobs.set(h[0], out.subarray(nl + 1, nl + 1 + n)); o = nl + 2 + n;
  }
}
// Every link path, to see a target that walks through another link: `..` after a link component
// leaves for the parent of that link target, which a lexical walk cannot know. Folded like every other
// name here, since APFS and NTFS resolve `A/..` through a link named `a`.
const linkPaths = new Set([...links.values()].map((l) => fold(l[2])));
const res = [];
for (const [mode, sha, p] of links.values()) {
  const cls = classesAt(p); let why = "";
  if (mode === "120000") {
    const tb = blobs.get(sha), t = tb.toString("latin1");
    let unknown = "";
    if (tb.some((b) => b >= 0x80)) unknown = "holds a non-ASCII byte";
    else if (/^[\/\\]/.test(t) || /^[A-Za-z]:/.test(t) || t.includes("\0")) unknown = "leaves the repository";
    else {
      // Lexically, against the link s own directory; a backslash counts as a separator too.
      const out = [];
      for (const c of p.split("/").slice(0, -1).concat(t.split(/[\/\\]/))) {
        if (c === "" || c === ".") continue;
        if (c !== "..") { out.push(c); continue; }
        if (!out.length) { unknown = "leaves the repository"; break; }
        if (linkPaths.has(fold(out.join("/")))) { unknown = "steps back out of another link"; break; }
        out.pop();
      }
      if (!unknown) {
        const r = out.join("/"), tc = r === "" ? new Set(ALL) : classesAt(r);
        if (order(tc).length) { tc.forEach((c) => cls.add(c)); why = r === "" ? "\x01the repository root" : "\x02" + r; }
      }
    }
    if (unknown) { ALL.forEach((c) => cls.add(c)); why = "\x01" + unknown; }
  }
  const c = order(cls);
  if (c.length) res.push(p, mode === "120000" ? "symlink" : "gitlink", c.join(" "), why);
}
fs.writeFileSync(outL, nul(res));
'
# 7. Lint suppressions and lint configuration. SUPPR_JS reads the pushed commits' own changes, each
# introduced by a `commit <sha>` line (unified diff, no context), and prints one line per problem:
# `<path>:<line> <kind>` for a suppression directive a commit adds, `<path> lint-config` for a commit that
# touches a linter's configuration. A finding is closed by fixing the code, never by silencing the tool that
# found it (posture rule 2). A directive the same change block already had on the line it replaces, with the
# same rule ids or fewer, is kept, not added: adding a reason to a `noqa`, or rule ids to a blanket one, passes;
# dropping its rule ids, or moving it to another line, does not. Every directive on a line is judged. Prose
# files are skipped, and so is a directive inside a quoted string on its line (a test fixture). The kinds and
# their patterns are those of the reviewer's `tool-step.py suppressions`; the suite checks that both agree.
SUPPR_JS='
const fs = require("fs"), { execFileSync, spawnSync } = require("child_process");
const [patchF, touchedF] = process.argv.slice(1);
const KINDS = [
  ["file-noqa", /#\s*(?:ruff|flake8)\s*:\s*noqa\b(?::\s*[A-Z]+[0-9]+(?:\s*,\s*[A-Z]+[0-9]+)*)?/i],
  ["ruff-disable", /#\s*ruff\s*:\s*disable\[[^\]]*\]/i],
  ["noqa", /#\s*noqa\b(?::\s*[A-Z]+[0-9]+(?:\s*,\s*[A-Z]+[0-9]+)*)?/i],
  ["type-ignore", /#\s*type:\s*ignore(?:\[[^\]]*\])?/],
  ["eslint-disable", /eslint-disable(?:-next-line|-line)?(?:\s+[@\w/-]+(?:\s*,\s*[@\w/-]+)*)?/],
  ["SuppressWarnings", /@SuppressWarnings\([^)]*\)/],
  ["pragma-warning", /#pragma\s+warning\s+disable(?:\s+[\w,\s]+)?/],
  ["shellcheck-disable", /#\s*shellcheck\s(?:[^\n]*?\s)?disable=[\w,-]+/],
  ["NOSONAR", /NOSONAR\b/],
  ["nosec", /#\s*nosec\b(?:\s+[A-Z][0-9]+(?:\s*,\s*[A-Z][0-9]+)*)?/],
  ["rubocop-disable", /rubocop:disable(?:\s+[\w/]+(?:\s*,\s*[\w/]+)*)?/],
  ["nolint", /\/\/\s*nolint(?::[\w,]+)?/],
];
const DOC = /\.(md|markdown|rst|txt|adoc)$/i;
const WORDS = new Set(["noqa", "ruff", "flake8", "disable", "type", "ignore", "eslint-disable", "eslint-disable-next-line",
  "eslint-disable-line", "suppresswarnings", "pragma", "warning", "nosonar", "nosec", "rubocop", "nolint",
  "all", "value"]);
// True when s[from..to) sits whole inside one quoted string that closes on this line. Read from the left, one
// quote open at a time. Every doubt answers false, so the directive counts: after a comment opener nothing is
// quoted, a quote that never closes is no string, and neither is a backtick template. esc: whether a backslash
// escapes inside single quotes (Python, JavaScript) or not (shell); the caller asks for both.
const inString = (s, from, to, esc) => {
  let q = "", open = 0;
  for (let i = 0; i < s.length; i++) {
    const c = s[i];
    if (q) {
      if (c === "\\" && (esc || q !== "\x27")) { i++; continue; }
      if (c !== q) continue;
      if (i >= to) return q !== "`" && open < from;
      q = "";
    } else {
      if (i >= from) return false;
      if (c === "\\") i++;
      else if (c === "\"" || c === "\x27" || c === "`") { q = c; open = i; }
      // `$#`, `${x#y}` and `${x//a/b}` in a shell line open no comment
      else if ((c === "#" || (c === "/" && /[\/*]/.test(s[i + 1] || ""))) && !/\$(\{[^}]*)?$/.test(s.slice(0, i))) return false;
    }
  }
  return false;
};
const quoted = (s, a, b) => inString(s, a, b, true) && inString(s, a, b, false);
// The rule ids of a directive, lower case; none means a blanket one.
const ruleIds = (kind, s, m) => {
  let text = m[0]; const rest = s.slice(m.index + text.length);
  if (kind === "shellcheck-disable") text = (text + rest).match(/disable=[\w,-]+/g).join(" ");
  // ids after a space or stuck together, which ruff, flake8 and bandit read as well
  else if (["noqa", "file-noqa", "nosec"].includes(kind) && /[a-z][0-9]+$/i.test(text)) text += (/^(?:[\s,]*[A-Z]+[0-9]+\b)+/i.exec(rest) || [""])[0];
  const ids = (t) => t.toLowerCase().replace(/^[\s#\/@]+/, "").split(/[\s,:=\[\](){}"\x27]+/).filter((x) => x && !WORDS.has(x) && !/^-+$/.test(x));
  let r = ids(text);
  // ids in a spelling the pattern does not take: `ignore [x]`, `nolint: x`, and `NOSONAR(x)`, the one kind that reads ( )
  if (!r.length) r = ids(((kind === "NOSONAR" ? /^\([^)]*\)/ : /^\s*(?::\s*[\w,\s-]+|\[[^\]]*\])/).exec(rest) || [""])[0]);
  return new Set(r);
};
// Every directive of a line, of every kind. form tells a one-line eslint-disable from the block one.
const found = (s) => {
  const out = [];
  for (const [kind, rx] of KINDS) {
    const g = new RegExp(rx.source, rx.flags + "g");
    for (let m; (m = g.exec(s));) {
      // The shellcheck pattern can run on to a later disable= on the line: the first one is where the directive ends.
      const sc = /^.*?disable=[\w,-]+/.exec(kind === "shellcheck-disable" ? m[0] : "");
      if (quoted(s, m.index, m.index + (sc || m)[0].length)) { g.lastIndex = m.index + 1; continue; }
      const f = /^eslint-disable(?:-next-line|-line)?/.exec(m[0]);
      out.push({ kind, form: f ? f[0] : kind, rules: ruleIds(kind, s, m) });
    }
  }
  return out;
};
// An added directive is kept when the line it replaces had the same form with these rule ids, more, or none
// (a blanket directive covers every id).
const kept = (a, olds) => olds.some((o) => o.form === a.form &&
  (o.rules.size === 0 || (a.rules.size > 0 && [...a.rules].every((r) => o.rules.has(r)))));
// Files that only configure a linter or formatter, by name at any depth. tsconfig.json is left out: it configures
// the build, and an ordinary fix changes it.
const CONFIG = new Set(["ruff.toml", ".ruff.toml", ".shellcheckrc", "shellcheckrc", ".flake8", ".pylintrc", "pylintrc", "mypy.ini",
  ".mypy.ini", "pyrightconfig.json", ".bandit", ".golangci.yml", ".golangci.yaml", ".golangci.toml", ".golangci.json",
  ".rubocop.yml", ".rubocop_todo.yml", "phpstan.neon", "phpstan.neon.dist", "phpstan.dist.neon", "detekt.yml", "sonar-project.properties",
  ".hadolint.yaml", ".hadolint.yml", ".tflint.hcl", ".checkov.yaml", ".checkov.yml", "actionlint.yaml", "actionlint.yml",
  ".semgrep.yml", ".semgrep.yaml", ".semgrepignore", ".squawk.toml", "buf.yaml", ".markdownlint.json",
  ".markdownlint.jsonc", ".markdownlint.yaml", ".markdownlint.yml", ".markdownlint-cli2.jsonc",
  ".markdownlint-cli2.yaml", ".markdownlintignore", ".vale.ini", ".yamllint", ".yamllint.yml", ".yamllint.yaml",
  ".eslintignore", ".stylelintignore", ".prettierignore", "biome.json", "biome.jsonc", ".pre-commit-config.yaml",
  ".clang-tidy", ".clang-format", "_clang-format", ".style.yapf", "clippy.toml", ".clippy.toml", ".oxlintrc.json",
  ".isort.cfg", ".swiftlint.yml", "checkstyle.xml", "rustfmt.toml", ".rustfmt.toml", ".scalafmt.conf"]);
const isConfig = (p) => { const b = p.split("/").pop();
  return CONFIG.has(b) || /^\.(eslint|prettier|stylelint)rc(\.(js|cjs|mjs|ts|cts|mts|json|json5|yml|yaml|toml))?$/.test(b) ||
    /^(eslint|prettier|stylelint)\.config\.(js|mjs|cjs|ts|mts|cts)$/.test(b) || /^(.*\/)?\.semgrep\//.test(p); };
// Files that hold a lint part among others. That part is taken out of the file before and after the commit and the
// two are compared, so an edit, a deletion and a rename all show and a change elsewhere in the file does not.
const shared = (p) => /(^|\/)(pyproject\.toml|setup\.cfg|tox\.ini|package\.json)$/.test(p);
const LINTER = "(?:ruff|flake8|pylint|mypy|pyright|basedpyright|bandit|black|yapf|isort|pycodestyle|pydocstyle)";
const TOML_LINT = new RegExp("^tool\\." + LINTER + "(?:\\.|$)"), INI_LINT = new RegExp("^\\s*(?:tool[.:])?" + LINTER + "(?![a-z0-9])", "i");
// TOML statement by statement, so a nested array or a multi-line string is never read as a header, and a dotted key
// or an inline table counts under its full name.
const tomlLint = (text) => {
  const out = [], name = (k) => k.replace(/["\x27]/g, "").replace(/\s*\.\s*/g, ".").trim();
  let header = "", start = 0, q = "", depth = 0, eq = -1;
  const end = (i) => {
    const st = text.slice(start, i).trim();
    if (st && st[0] !== "#") {
      if (st[0] === "[") { header = name(st.replace(/^\[\[?/, "").replace(/\].*$/s, "")); if (TOML_LINT.test(header)) out.push(st); }
      else {
        const full = [header, name(text.slice(start, eq < 0 ? i : eq))].filter(Boolean).join(".");
        if (TOML_LINT.test(full) || (full === "tool" && new RegExp(LINTER).test(st))) out.push(full + "\t" + st);
      }
    }
    start = i + 1; depth = 0; eq = -1;
  };
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (q) {
      if (c === "\\" && q[0] === "\"") { i++; continue; }
      if (text.startsWith(q, i)) { i += q.length - 1; q = ""; continue; }
      if (c !== "\n" || q.length === 3) continue;
      q = "";
    }
    if (c === "\"" || c === "\x27") { q = text.startsWith(c.repeat(3), i) ? c.repeat(3) : c; i += q.length - 1; }
    else if (c === "#") { const n = text.indexOf("\n", i); i = (n < 0 ? text.length : n) - 1; }
    else if (c === "[" || c === "{") depth++;
    else if (c === "]" || c === "}") depth--;
    else if (c === "=" && eq < 0) eq = i;
    else if (c === "\n" && depth <= 0) end(i);
  }
  end(text.length);
  return out.join("\n");
};
// INI: a header starts its line; an indented one is a value line, so it can open a lint section but never close one.
const iniLint = (text) => {
  const out = []; let on = false;
  for (const l of text.split(/\r?\n/)) {
    const h = /^(\s*)\[([^\]]+)\]/.exec(l);
    if (h && (!h[1] || INI_LINT.test(h[2]))) on = INI_LINT.test(h[2]);
    if (on && l.trim() && !/^\s*[#;]/.test(l)) out.push(l.trimEnd());
  }
  return out.join("\n");
};
const git = (...a) => execFileSync("git", a, { maxBuffer: 1 << 30, stdio: ["ignore", "pipe", "ignore"] }).toString("utf8");
// The lint part of path at a commit or tree: "" when there is none, null when the file cannot be parsed.
const lintAt = (rev, p) => {
  const m = /^\S+ blob ([0-9a-f]+)\t/.exec(git("ls-tree", "-z", "--full-tree", rev, "--", p));
  if (!m) return "";
  const text = git("cat-file", "blob", m[1]).replace(/^\uFEFF/, "");
  if (p.endsWith(".toml")) return tomlLint(text);
  if (!p.endsWith("package.json")) return iniLint(text);
  try { const j = JSON.parse(text); return ["eslintConfig", "prettier", "stylelint"].filter((k) => j[k] !== undefined).map((k) => k + JSON.stringify(j[k])).join("\n"); }
  catch (e) { return null; }
};
// Whether the commit leaves the lint part as it was. A merge may also hold what git merges on its own, or, where
// that text has conflicts, the part of the only side that changed it.
const lintKept = (sha, p) => {
  if (p.includes("\uFFFD")) return false;
  const now = lintAt(sha, p), par = git("rev-list", "--parents", "-n", "1", sha).trim().split(" ").slice(1);
  if (now === null) return false;
  if (par.length < 2) return now === lintAt(par[0], p);
  // Exit 1 is a merge with conflicts, its tree still on the first line. With no tree the ls-tree in lintAt fails, and
  // the check is INCONCLUSIVE. commit_paths already refused a merge git cannot recompute.
  const tree = spawnSync("git", ["merge-tree", "--write-tree", "--no-messages", ...par]).stdout.toString().split("\n")[0];
  if (now === lintAt(tree, p)) return true;
  const [a, b, o] = [...par, git("merge-base", ...par).trim()].map((r) => lintAt(r, p));
  return now === (a === b || b === o ? a : a === o ? b : null);
};
const out = new Set();
for (const t of fs.readFileSync(touchedF, "latin1").split("\0")) {
  const p = Buffer.from(t, "latin1").toString("utf8");
  if (p && isConfig(p)) out.add(p + " lint-config");
}
let sha = "", path = "", oldPath = "", inHunk = false, rem = [], add = [], newStart = 0;
const flush = () => {
  if (path && !DOC.test(path)) add.forEach((s, i) => {
    const olds = rem[i] === undefined ? [] : found(rem[i]);
    for (const a of found(s)) if (!kept(a, olds)) out.add(path + ":" + (newStart + i) + " " + a.kind);
  });
  rem = []; add = [];
};
// The name in a --- or +++ line: git ends one that holds a space with a tab, and quotes one that holds a quote.
const named = (l) => { let n = l.slice(4).replace(/\t$/, "");
  if (n[0] === "\"") n = n.slice(1, -1).replace(/\\(["\\])/g, "$1");
  return n === "/dev/null" ? "" : n.slice(2); };
for (const line of fs.readFileSync(patchF, "utf8").split("\n")) {
  if (line.startsWith("commit ")) { flush(); sha = line.slice(7); path = ""; continue; }
  if (line.startsWith("diff --git ")) { flush(); path = ""; oldPath = ""; inHunk = false; continue; }
  // Only before the first hunk: later, a line that starts with --- or +++ is content.
  if (!inHunk && line.startsWith("--- ")) { oldPath = named(line); continue; }
  if (!inHunk && line.startsWith("+++ ")) {
    path = named(line);
    const p = path || oldPath;
    if (shared(p) && !lintKept(sha, p)) out.add(p + " lint-config");
    continue;
  }
  const h = /^@@ -\d+(?:,\d+)? \+(\d+)(?:,\d+)? @@/.exec(line);
  if (h) { flush(); newStart = +h[1]; inHunk = true; continue; }
  if (line.startsWith("-")) rem.push(line.slice(1));
  else if (line.startsWith("+")) add.push(line.slice(1));
}
flush();
process.stdout.write([...out].sort().join("\n") + (out.size ? "\n" : ""));
'
SENS_OK=","
# Only class names, commas, spaces and tabs. `read` below takes the first line alone, so a class after a
# newline would otherwise never be looked at, and an unknown one never refused.
_allowed=$'a-z, \t'
if (LC_ALL=C; case "${PUSH_GUARD_ALLOW_SENSITIVE:-}" in *[!$_allowed]*) exit 0 ;; *) exit 1 ;; esac); then
  printf '%s\n' "push-guard: PUSH_GUARD_ALLOW_SENSITIVE is $(q "$PUSH_GUARD_ALLOW_SENSITIVE"); it may hold only class names (workflows, actions, codeowners, skills, claude, mcp, instructions), commas, spaces and tabs, REFUSED" >&2; exit 1
fi
IFS=',' read -r -a _sens <<<"${PUSH_GUARD_ALLOW_SENSITIVE:-}"
for _c in "${_sens[@]+"${_sens[@]}"}"; do
  _c="$(printf '%s' "$_c" | tr -d ' \t')"
  [ -n "$_c" ] || continue
  case "$_c" in
    workflows|actions|codeowners|skills|claude|mcp|instructions) SENS_OK="$SENS_OK$_c," ;;
    *) echo "push-guard: PUSH_GUARD_ALLOW_SENSITIVE names '$_c', which is not a class (workflows, actions, codeowners, skills, claude, mcp, instructions), REFUSED" >&2; exit 1 ;;
  esac
done
# A control character (newline, tab, ...) is refused in every name: in a scope entry, and below in a
# touched path. The C locale makes the byte range below mean bytes 1-31 and 127 and nothing else.
CTRL=$'\001'-$'\037'$'\177'
for a in "${ALLOW[@]+"${ALLOW[@]}"}"; do
  a="${a#./}"
  case "$a" in ''|/*|..|../*|*/..|*/../*|*[\*\?\[]*) printf '%s\n' "push-guard: --allow $(q "$a") must be a plain relative path, REFUSED" >&2; exit 1 ;; esac
  if (LC_ALL=C; case "$a" in *[$CTRL]*) exit 0 ;; *) exit 1 ;; esac); then
    printf '%s\n' "push-guard: --allow $(q "$a") holds a control character, REFUSED" >&2; exit 1
  fi
  printf '%s\n' "$a" >>"$SCOPE"
done
# The scope as a list of exact names, one per line of $SCOPE (no entry can hold a newline). A touched
# path is in scope only when it equals one entry byte for byte: no pattern, no prefix, no splitting.
SCOPE_LIST=()
while IFS= read -r s; do [ -n "$s" ] && SCOPE_LIST+=("$s"); done <"$SCOPE"
in_scope() {
  local s
  for s in "${SCOPE_LIST[@]+"${SCOPE_LIST[@]}"}"; do [ "$s" = "$1" ] && return 0; done
  return 1
}
# A test file lives under a test, tests, spec or __tests__ directory, or its own name says so
# (x_test.ext, x.test.ext, x.spec.ext, test_x.ext). The name is the last path segment only.
is_test() {
  local p="$1" base="${1##*/}" dir
  dir="/${p%/*}/"; [ "$p" = "$base" ] && dir="/"
  case "$dir" in */test/*|*/tests/*|*/spec/*|*/__tests__/*) return 0 ;; esac
  case "$base" in *_test.*|*.test.*|*.spec.*|test_*) return 0 ;; esac
  return 1
}

OUT=() BADNAME=() SENS=()
# Commits the base branch already holds came in through a merge of the base; they are not the fixer's.
EXCL=()
if [ -n "$BASE_OID" ] && git cat-file -e "$BASE_OID^{commit}" 2>/dev/null; then EXCL=("$BASE_OID"); fi
# GitHub refreshes baseRefOid only when the pull request is synchronized, so before the first push of
# a merge of a base that moved it still names the old base, and every newer base commit would count
# as this push's own. The live tip of the base branch is excluded too. It is read from GitHub, never
# from a local ref the pushing agent could move, and only when this clone holds that commit. GitHub is
# asked through GraphQL for this pull request's own base ref, in the repository and on the host its url
# names (the url comes from the gh pr view payload above, so gh's own {owner}/{repo} resolution, which
# gh 2.33 and older may do differently, plays no part), so the branch name never goes into a URL: it is
# only compared with the baseRefName GitHub answers, and the oid is used only when the two are equal and
# it is 40 lower-case hex digits. owner and name go with -f, as strings: -F would turn a number-like
# owner into an integer, read a value starting with @ as a file, and fill in {owner}. When the tip
# cannot be used, only baseRefOid is excluded, which refuses more, not less, and a line says why.
# The url's number and this pull request's are compared as digit strings with leading zeros stripped:
# a JavaScript Number loses precision above 2^53 and would make two numbers equal.
LIVE_BASE="" LIVE_WHY=""
PR_LOC="$(node -e '
  const m = /^https:\/\/([A-Za-z0-9.-]+)\/([A-Za-z0-9._-]+)\/([A-Za-z0-9._-]+)\/pull\/([0-9]+)$/.exec(process.argv[1]);
  const d = (s) => (/^[0-9]+$/.test(s) ? s.replace(/^0+/, "") : null);
  if (m && d(m[4]) !== null && d(m[4]) === d(process.argv[2])) process.stdout.write(m[1] + " " + m[2] + " " + m[3] + " " + m[4]);
' -- "$(field url)" "$PR" 2>/dev/null)"
if [ -z "$BASE_REF" ]; then LIVE_WHY="the pull request gave no base branch name"
elif [ -z "$PR_LOC" ]; then LIVE_WHY="the pull request's url does not name its repository"
else
  read -r PG_HOST PG_OWNER PG_NAME PG_NUM <<<"$PR_LOC"
  # The pull request's base branch name is trusted as much as baseRefOid: a retarget moves both, as before.
  # Not in the threat model: a gh that forges the payload's url, a GH_ENTERPRISE_TOKEN going to a host
  # other than github.com, or NODE_OPTIONS in the environment; the guard runs in the person's own session.
  GQL="$(gh api graphql --hostname "$PG_HOST" -f owner="$PG_OWNER" -f name="$PG_NAME" -F number="$PG_NUM" \
    -f query='query($owner:String!,$name:String!,$number:Int!){repository(owner:$owner,name:$name){pullRequest(number:$number){baseRefName baseRef{target{oid}}}}}' 2>/dev/null)" || GQL=""
  LIVE_BASE="$(printf '%s' "$GQL" | node -e '
    let s = ""; process.stdin.on("data", (d) => (s += d)).on("end", () => {
      try {
        const p = JSON.parse(s).data.repository.pullRequest, o = p.baseRef.target.oid;
        if (p.baseRefName === process.argv[1] && typeof o === "string" && /^[0-9a-f]{40}$/.test(o)) process.stdout.write(o);
      } catch (e) {}
    });
  ' -- "$BASE_REF" 2>/dev/null)"
  case "$LIVE_BASE" in *[!0123456789abcdef]*) LIVE_BASE="" ;; esac
  [ "${#LIVE_BASE}" -eq 40 ] || LIVE_BASE=""
  if [ -z "$GQL" ]; then LIVE_WHY="GitHub could not be asked for it"
  elif [ -z "$LIVE_BASE" ]; then LIVE_WHY="GitHub's answer did not give a commit id for the same base branch"
  elif ! git cat-file -e "$LIVE_BASE^{commit}" 2>/dev/null; then LIVE_WHY="this clone does not hold ${LIVE_BASE:0:12}; fetch the base first"; LIVE_BASE=""
  fi
fi
if [ -n "$LIVE_BASE" ]; then
  [ "$LIVE_BASE" = "$BASE_OID" ] || EXCL+=("$LIVE_BASE")
else
  # The name is the pull request's text: q quotes a control character or a Unicode line break that could
  # forge a line, and printf, unlike echo, never expands the backslashes q writes.
  if [ "${#EXCL[@]}" -gt 0 ]; then _skip="only baseRefOid is excluded, and base commits newer than it count as this push's own"
  elif [ -z "$BASE_OID" ]; then _skip="the pull request gave no baseRefOid either, so no base commit is excluded and every base commit counts as this push's own"
  else _skip="baseRefOid is not in this clone either, so no base commit is excluded and every base commit counts as this push's own"; fi
  printf '%s\n' "push-guard: the live tip of the base branch $(q "$BASE_REF") was not used ($LIVE_WHY); $_skip" >&2
fi
# One --not before all of them: a second --not would flip the rest back to included.
[ "${#EXCL[@]}" -eq 0 ] || EXCL=(--not "${EXCL[@]}")
# git merge-tree --write-tree (git 2.38 and later) is what recomputes a merge without touching the
# work tree. Without it a merge commit cannot be checked, so it is refused.
merge_tree_ok() {
  local v maj min
  v="$(git version 2>/dev/null)"; v="${v#git version }"
  maj="${v%%.*}"; min="${v#*.}"; min="${min%%.*}"
  case "$maj$min" in ''|*[!0-9]*) return 1 ;; esac
  [ "$maj" -gt 2 ] || { [ "$maj" -eq 2 ] && [ "$min" -ge 38 ]; }
}
# The paths a commit itself changes, NUL-delimited (or, with `patch` as $2, its own changes as a
# unified diff with no context, which the secret screen reads). An ordinary commit: against its parent. A merge
# commit: against the tree git produces when it merges the two parents on its own, so what the merge
# brought in from either side is not counted, and what was written into the merge by hand is (an
# "evil merge", and the resolution of every conflicted file). Exit 1 when the commit cannot be read
# this way, with the reason on stdout.
commit_paths() {
  local c="$1" parents n tree rc fmt=(--name-only -z)
  # `raw`: one `:oldmode newmode oldsha newsha status` record and its path, NUL-delimited, so a
  # symlink (mode 120000) can be told from a file.
  [ "${2:-}" = raw ] && fmt=(--raw -z)
  # --text --no-textconv: a file git treats as binary (a NUL byte, a binary or -diff attribute from
  # any .gitattributes or .git/info/attributes) would show no added line, and the screen would pass it.
  [ "${2:-}" = patch ] && fmt=(-p -U0 --text --no-textconv --no-color --no-ext-diff)
  parents="$(git rev-list --parents -n 1 "$c" 2>/dev/null)" || { echo "commit ${c:0:12} could not be read"; return 1; }
  set -- $parents; shift; n=$#
  if [ "$n" -le 1 ]; then
    git -c core.quotePath=false diff-tree -r --root --no-commit-id --no-renames "${fmt[@]}" "$c" 2>/dev/null \
      || { echo "commit ${c:0:12} could not be read by git diff-tree"; return 1; }
    return 0
  fi
  [ "$n" -eq 2 ] || { echo "merge commit ${c:0:12} has $n parents; an octopus merge is not checked"; return 1; }
  merge_tree_ok || { echo "merge commit ${c:0:12} cannot be checked: git merge-tree --write-tree needs git 2.38 or later"; return 1; }
  # Exit 0 is a clean merge and 1 a merge with conflicts (the tree, with conflict markers, is still
  # the first line); anything else is an error. Conflicted files therefore differ from the commit,
  # and must be in scope: pass them with --allow.
  tree="$(git merge-tree --write-tree --no-messages "$1" "$2" 2>/dev/null)"; rc=$?
  tree="${tree%%$'\n'*}"
  if [ "$rc" -gt 1 ] || ! git cat-file -e "$tree^{tree}" 2>/dev/null; then
    echo "merge commit ${c:0:12} could not be recomputed with git merge-tree, so its own changes are unknown"; return 1
  fi
  git -c core.quotePath=false diff-tree -r --no-renames "${fmt[@]}" "$tree" "$c^{tree}" 2>/dev/null \
    || { echo "merge commit ${c:0:12} could not be compared with its recomputed merge"; return 1; }
}
PATCH="$(mktemp)" TOUCHED="$(mktemp)" XRAW="$(mktemp)" C5P="$(mktemp)" C5L="$(mktemp)" SUPP="$(mktemp)"
trap 'rm -f "$SCOPE" "$PATCH" "$TOUCHED" "$XRAW" "$C5P" "$C5L" "$SUPP"' EXIT
if git merge-base --is-ancestor "$HEAD_OID" HEAD 2>/dev/null; then
  while IFS= read -r c; do
    [ -n "$c" ] || continue
    PATHS="$(mktemp)"
    if ! commit_paths "$c" >"$PATHS"; then REASONS+=("$(cat "$PATHS")"); rm -f "$PATHS"; continue; fi
    # A commit whose patch or link records cannot be read would drop out of the secret screen (6) or
    # the link check (5) unseen, so it makes the whole check INCONCLUSIVE instead. A commit that
    # touches a path always has a patch: at least its `diff --git` header.
    ONE="$(mktemp)"
    if ! commit_paths "$c" patch >"$ONE" || { [ -s "$PATHS" ] && [ ! -s "$ONE" ]; }; then
      rm -f "$PATHS" "$ONE"; echo "push-guard: the changes of commit ${c:0:12} could not be read for the secret screen, INCONCLUSIVE" >&2; exit 2
    fi
    cat "$ONE" >>"$PATCH"
    # check 7 reads each commit's changes after its own `commit <sha>` line, to judge a shared file as that commit left it
    printf 'commit %s\n' "$c" >>"$SUPP"; cat "$ONE" >>"$SUPP"
    # The symlinks and gitlinks this commit adds or changes, for check 5 (a link added and removed
    # again before the head is in no tree).
    if ! commit_paths "$c" raw >"$ONE"; then
      rm -f "$PATHS" "$ONE"; echo "push-guard: the file modes of commit ${c:0:12} could not be read for the link check, INCONCLUSIVE" >&2; exit 2
    fi
    cat "$ONE" >>"$XRAW"; cat "$PATHS" >>"$TOUCHED"; rm -f "$PATHS" "$ONE"
  done < <(git rev-list "$HEAD_OID..HEAD" ${EXCL[@]+"${EXCL[@]}"} 2>/dev/null)
  # 5. One node pass: the class of every touched path, and every link that involves a class.
  node -e "$CHECK5_JS" "$TOUCHED" "$XRAW" "$C5P" "$C5L" "$HEAD_OID" HEAD 2>/dev/null \
    || { echo "push-guard: could not read the links or classify the touched paths, INCONCLUSIVE" >&2; exit 2; }
  while IFS= read -r -d '' L && IFS= read -r -d '' kind && IFS= read -r -d '' cls && IFS= read -r -d '' why; do
    # The link's name and its target are the pull request author's text. One that holds a control
    # character (a newline could forge a line of this output) is printed quoted, as `printf %q`
    # quotes it; the guard's own words (\x01) are printed as they are.
    case "$why" in
      $'\001'*) why=", its target ${why#?}" ;;
      $'\002'*) why=", its target $(shown "${why#?}")" ;;
    esac
    L="$(shown "$L")"
    for k in $cls; do
      case "$SENS_OK" in *",$k,"*) ;; *) SENS+=("$L ($kind over $cls$why)"); break ;; esac
    done
  done <"$C5L"
  while IFS= read -r -d '' f && IFS= read -r -d '' cls; do
    if (LC_ALL=C; case "$f" in *[$CTRL]*) exit 0 ;; *) exit 1 ;; esac); then BADNAME+=("$(q "$f")"); continue; fi
    if [ -n "$cls" ]; then
      case "$SENS_OK" in *",$cls,"*) ;; *) SENS+=("$(shown "$f") ($cls)"); continue ;; esac
    fi
    in_scope "$f" && continue
    is_test "$f" && continue
    OUT+=("$(shown "$f")")
  done <"$C5P"
fi
# 6. The secret screen over what these commits add, the same one `publish` and the fixer's closure
# use. Only the commits' own changes are read, so a value already on the base does not refuse a
# merge of the base. The value is never printed: only the path, the line and the kind.
if [ -s "$PATCH" ]; then
  HITS="$("${BASH:-bash}" -p "$RCY" screen --patch "$PATCH" 2>/dev/null)"; src=$?
  case "$src" in
    0) ;;
    # Each hit is `path:line kind`; the path is the pull request's text, so it goes through shown() (PR 75 N5). The
    # split is at the last `:<digits> `, so a colon in the path stays in the path. Joined in bash: no sed or paste
    # meets a byte that is not valid UTF-8.
    1) _hl=""
       while IFS= read -r _h; do
         [ -n "$_h" ] || continue
         if [[ "$_h" =~ ^(.*)(:[0-9]+\ .*)$ ]]; then _h="$(shown "${BASH_REMATCH[1]}")${BASH_REMATCH[2]}"; else _h="$(shown "$_h")"; fi
         _hl="${_hl:+$_hl; }$_h"
       done <<<"$HITS"
       REASONS+=("secret: the commits add what looks like a credential (value not shown): $_hl") ;;
    *) echo "push-guard: the secret screen could not read the commits, INCONCLUSIVE" >&2; exit 2 ;;
  esac
fi
# 7. A lint suppression or a linter's configuration that the commits add or change (see SUPPR_JS).
if [ -s "$SUPP" ] || [ -s "$TOUCHED" ]; then
  SUPHITS="$(node -e "$SUPPR_JS" "$SUPP" "$TOUCHED" 2>/dev/null)" \
    || { echo "push-guard: the suppression check could not read the commits, INCONCLUSIVE" >&2; exit 2; }
  if [ -n "$SUPHITS" ]; then
    _sl=""
    while IFS= read -r _h; do
      [ -n "$_h" ] || continue
      if [[ "$_h" =~ ^(.*)(:[0-9]+\ [A-Za-z-]+)$ ]] || [[ "$_h" =~ ^(.*)(\ lint-config)$ ]]; then _h="$(shown "${BASH_REMATCH[1]}")${BASH_REMATCH[2]}"; else _h="$(shown "$_h")"; fi
      _sl="${_sl:+$_sl; }$_h"
    done <<<"$SUPHITS"
    REASONS+=("suppression: the commits silence a linter instead of fixing the code: $_sl. A finding is closed in the code; a suppression or a linter configuration change goes to a person")
  fi
fi
if [ "${#SENS[@]}" -gt 0 ]; then
  # The lists are sorted and joined under the C locale: a name that is not valid UTF-8 makes sort fail on macOS under a
  # UTF-8 locale, and the list would print no name (PR 75 N4).
  REASONS+=("sensitive-path: $(printf '%s\n' "${SENS[@]}" | LC_ALL=C sort -u | LC_ALL=C awk 'NR > 1 { printf ", " } { printf "%s", $0 }'). These files run or judge the automation, so the fixer does not push them even when a finding names them: escalate to a person (who may set PUSH_GUARD_ALLOW_SENSITIVE=<class>)")
fi
if [ "${#BADNAME[@]}" -gt 0 ]; then
  REASONS+=("touched paths with a control character in the name, never pushed: ${BADNAME[*]}")
fi
if [ "${#OUT[@]}" -gt 0 ]; then
  REASONS+=("files outside the findings' scope: $(printf '%s\n' "${OUT[@]}" | LC_ALL=C sort -u | LC_ALL=C paste -sd' ' -)")
fi

if [ "${#REASONS[@]}" -gt 0 ]; then
  echo "push-guard: REFUSED. Do not push #$PR:" >&2
  for r in "${REASONS[@]}"; do printf '  - %s\n' "$r" >&2; done
  exit 1
fi
printf '%s\n' "push-guard: ok. #$PR, branch $HEAD_SHOWN, fast-forward from ${HEAD_OID:0:12}, every touched file in scope."
exit 0

#!/usr/bin/env bash
# Runs every test against fake `gh` binaries. No network and no GitHub access needed.
# Needs: bash, python3, node, jq, git, curl, tar, sha256sum and GNU timeout.
set -u
# A dummy of its own, not the one the fakes ask for: a suite that does not set GH_TOKEN itself is refused by them here too.
export GH_TOKEN=run-all-dummy
# git's own variables that name a repository, or a configuration on top of its own. A git hook or a caller sets them, and
# git then works in that repository whatever the folder or -C says: a suite's `git init` and `git add` would replace its
# index (PR 205 N18), and with GIT_CONFIG a `git config` would write to the file it names (PR 206 N4). A pre-receive hook
# has GIT_QUARANTINE_PATH, and `git init` then fails (PR 207 N1). A safe.directory given through GIT_CONFIG_COUNT or
# GIT_CONFIG_PARAMETERS is dropped too: put it in the global git configuration, or in the file GIT_CONFIG_GLOBAL names.
GITVARS="GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_CONFIG GIT_CONFIG_PARAMETERS GIT_CONFIG_COUNT GIT_QUARANTINE_PATH GIT_REFERENCE_BACKEND"
unset $GITVARS
# A caller's REVIEW_BLOCK_AT or PUSH_GUARD_ALLOW_SENSITIVE would change what the scripts refuse, so
# every suite starts without them; a row that needs one sets it itself.
unset REVIEW_BLOCK_AT PUSH_GUARD_ALLOW_SENSITIVE
# A caller's TEST_TAG becomes a prefix of each suite's own tag, so two runs of this file with
# different tags never share a scratch directory.
P="${TEST_TAG:+$TEST_TAG-}"
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
# Every suite runs from the checkout's root, wherever the run was started: some rows resolve the repository from the
# working directory (the gate suite's export-audit rows), so a run started outside the checkout failed them (PR 85 N5,
# PR 88 W1).
cd "$ROOT" || { echo "run-all: cannot enter $ROOT" >&2; exit 2; }
fail=0
# No workflow, template, action, script or test may call a model or name a provider key. Review and
# fix run as agents in a person's own harness session, never in GitHub Actions.
# The scan reads the files git lists in .github (workflows, scripts, actions, CODEOWNERS), the root
# install.sh, both skills' templates and scripts, and tests/: the tracked ones and the untracked
# ones that .gitignore does not hide (`git ls-files -z --cached --others --exclude-standard`). It
# passes the list to grep as file operands, 100 at a time. It has no --exclude, no --exclude-dir
# and no skip by name or path, so a file is read whatever it is called, in whatever folder, and
# whatever the path of the checkout (a checkout under a folder called work-projects is read like
# any other). A new file is read before it is `git add`ed. Only what .gitignore hides is not read:
# the suites' scratch directories (state-*/, work-*/), whether a red run left them behind or not.
# git's pathspec variables (GIT_LITERAL_PATHSPECS and GIT_NOGLOB_PATHSPECS) are set to 0 for the
# listing, so a caller's value cannot turn the `*` in a pathspec into a literal and empty the list.
# It fails closed: when git cannot answer, when ROOT is not the top of its own repository (then
# `git ls-files` would list nothing or another repository's files), when the list is empty, and
# when grep exits with anything but 0 or 1 (a listed file it cannot read, for example). The pattern
# below is written in pieces, so this file does not match it.
# tests/scan/run.sh drives this function against planted trees.
model_key_scan() {
  local list top f i hits="" out rc bad=0 files=()
  if ! list="$(mktemp)"; then
    echo "== mktemp failed, so the model-key scan cannot list the files"; fail=1; return
  fi
  if ! top="$(git -C "$ROOT" rev-parse --show-toplevel 2>&1)" \
     || ! env GIT_LITERAL_PATHSPECS=0 GIT_NOGLOB_PATHSPECS=0 git -C "$ROOT" ls-files -z \
          --cached --others --exclude-standard -- .github install.sh \
          '.agents/skills/*/templates/*' '.agents/skills/*/scripts/*' tests \
          >"$list" 2>/dev/null; then
    echo "== git ls-files failed, so the model-key scan cannot list the files it must read"; bad=1
  elif [ "$(cd "$top" 2>/dev/null && pwd -P)" != "$(cd "$ROOT" && pwd -P)" ]; then
    echo "== $ROOT is not the top of its own git repository, so the model-key scan cannot tell"
    echo "   which files to read"; bad=1
  else
    while IFS= read -r -d '' f; do files+=("$ROOT/$f"); done <"$list"
    if [ "${#files[@]}" -eq 0 ]; then
      echo "== git lists no file in .github, install.sh, templates, scripts or tests"; bad=1
    fi
  fi
  rm -f "$list"
  if [ "$bad" -eq 0 ]; then
    local pat='claude-code-''action|codex-''action|anthropic''_api_key|openai''_api_key'
    pat="$pat"'|fixer_push''_token|anthropic''s/|openai/''codex'
    local err=0
    for ((i = 0; i < ${#files[@]}; i += 100)); do
      out="$(grep -liE -e "$pat" -- "${files[@]:i:100}" 2>/dev/null)"; rc=$?
      [ -z "$out" ] || hits="$hits$out"$'\n'
      [ "$rc" -le 1 ] || err=1
    done
    if [ -n "$hits" ]; then
      echo "== a model action or provider key appears in a file of .github, install.sh, a"
      echo "   template, a script or a test:"; printf '%s' "$hits" | sed 's/^/   /'; bad=1
    fi
    if [ "$err" -ne 0 ]; then
      echo "== the model-key scan could not read a listed file (grep exited with an error)"; bad=1
    fi
    [ "$bad" -ne 0 ] || echo "== no model action or provider key in ${#files[@]} files" \
      "of .github, install.sh, templates, scripts and tests"
  fi
  [ "$bad" -eq 0 ] || fail=1
}
# token_scan: every suite sets a dummy GH_TOKEN itself, whether or not it uses a fake gh, since a mutant or a person may run
# it without this file. When a fake goes away under a process that still runs, the next `gh` is the real one, and it must not
# write to github.com with the person's login (issues 191 to 199, 201 and 202). git lists the files, with paths below the
# root, so the folder of the checkout does not matter; no file at all is a failure. A suite is a run.sh, a *selftest.sh or a t.py: a file of
# another name is not read. One that git still lists but that is gone from the work tree is left out; a link that leads
# nowhere is not. The same check asks for the line that unsets GITVARS, for the same reason. Its limit: it proves that the
# line is in the file, not that it runs, or that it runs before the first git or gh call (PR 206 N7).
# A suite whose scratch folder is in the checkout also needs a ceiling: without one, git goes up into the checkout when
# a `git init` there fails, and the suite's `git reset --hard` then takes uncommitted work with it (PR 207 N1). git does not
# find the ceiling when the checkout is reached in another letter case or its path holds a colon, so each suite also stops at a
# `git init` that fails (PR 208 W1). The limit of this check: it knows a scratch folder only as `$T/work-`, `$T/state-` or the
# same through os.path.join(HERE, ...) (PR 208 N3).
# So a bash suite's line that makes a repository ends in `|| exit 1`, or `|| { ...; exit 1; }` (PR 208 N10). Each `init` of a line
# needs a stop its own failure reaches: no `;`, `|` or `&` between the two (PR 212 W4). Any word `init` counts, however the command
# is spelled, unless a backtick follows it, as in the comments of the suites. The limits: one line is read at a time; `init` in
# quotes of its own is not seen; an exit inside $( ) or ( ) leaves only that, and passes; `init || x || exit 1` passes, as x may be a
# second way to make the repository, and so does `|| { x || exit 1; }`; quotes are not parsed, so a stop written in a message
# counts, and a `;` in a quoted name hides the stop after it (PR 212 N7); another way to stop (`if ! git init; then exit 1; fi`,
# `|| return 1`, a stop on the next line) is refused, so write the short form; and a t.py is not read: its helper runs git with
# check=True.
INITCALL='[[:space:]]init([^[:alnum:]_.=`]|$)'
INITSTOP='^([^;|&#]|&&|[|][|]|>&|&>|; *[}])*[|][|] *([{][^}]*)?exit [1-9]'
# has_line <text> <file>: a line of the file is the text, alone or with a space or a tab after it (a comment, for example).
has_line() { awk -v t="$1" 'index($0 " ", t " ") == 1 || index($0, t "\t") == 1 { f = 1; exit } END { exit !f }' "$2" 2>/dev/null; }
token_scan() {
  local f n=0 tok git ceil at
  while IFS= read -r -d '' f; do
    case "$f" in
      */run.sh|*selftest.sh) tok='export GH_TOKEN=fake-gh'; git="unset $GITVARS"
        ceil='export GIT_CEILING_DIRECTORIES="$T"' ;;
      */t.py) tok='os.environ["GH_TOKEN"] = "fake-gh"'; git="for _v in \"$GITVARS\".split(): os.environ.pop(_v, None)"
        ceil='os.environ["GIT_CEILING_DIRECTORIES"] = HERE' ;;
      *) continue ;;
    esac
    [ -e "$ROOT/$f" ] || [ -L "$ROOT/$f" ] || continue
    n=$((n + 1))
    has_line "$tok" "$ROOT/$f" || { echo "== $f sets no dummy GH_TOKEN; add the line: $tok"; fail=1; }
    has_line "$git" "$ROOT/$f" || { echo "== $f keeps git's repository variables; add the line: $git"; fail=1; }
    ! grep -qE '(\$T/|HERE, ")(work|state)-' "$ROOT/$f" 2>/dev/null || has_line "$ceil" "$ROOT/$f" \
      || { echo "== $f lets git go up into the checkout; add the line: $ceil"; fail=1; }
    case "$f" in *.py) continue ;; esac
    while IFS= read -r at; do
      echo "== $f:$at makes a repository and goes on when that fails; end that line with: || exit 1"; fail=1
    done < <(LC_ALL=C awk -v c="$INITCALL" -v s="$INITSTOP" '!/^[[:space:]]*#/ { l = $0
      while (match(l, c)) { l = substr(l, RSTART + 5); if (l !~ s) { print NR; break } } }' "$ROOT/$f" 2>/dev/null)
  done < <(git -C "$ROOT" ls-files -z --cached --others --exclude-standard -- tests)
  if [ "$n" = 0 ]; then echo "== git lists no test suite, so the GH_TOKEN check read nothing"; fail=1
  else echo "== the GH_TOKEN check read $n suites"; fi
}
# `run-all.sh --token-scan-only` and `run-all.sh --scan-only` each run one scan alone, without the suites.
if [ "${1:-}" = "--token-scan-only" ]; then token_scan; exit $fail; fi
if [ "${1:-}" = "--scan-only" ]; then model_key_scan; exit $fail; fi
# The independent suites run at the same time, each with its own scratch directory (TEST_TAG), and
# print in a fixed order afterwards.
OUT="$(mktemp -d)"; trap 'rm -rf "$OUT"' EXIT
# A version-manager shim (pyenv, asdf) costs a few hundred ms per python3, and the suites start it
# thousands of times. A link to the interpreter the shim resolves to goes first on PATH; that halves
# the run on a machine with a shim and changes nothing on one without.
# Inside a virtual environment the link is not made: a link outside the venv's folder loses its
# pyvenv.cfg, and with it the venv's packages. The suites use only the standard library today.
mkdir -p "$OUT/python"
PYEXE="$(python3 -I -c 'import sys; print(sys.executable if sys.prefix == sys.base_prefix else "")' 2>/dev/null)" \
  && [ -n "$PYEXE" ] && [ -x "$PYEXE" ] && ln -sf "$PYEXE" "$OUT/python/python3"
export PATH="$OUT/python:$PATH"
names=(); pids=()
# Each suite records its own wall time in seconds, so a slow one is named in the log (the suites run together,
# so the total is the slowest one, not the sum).
# --only <words> runs just the suites whose name holds one of the comma-separated words, for iteration on one
# change. It is never a substitute for the full run: a PASSED verdict or a merge needs the full
# run with no filter. Unset, every suite runs.
# The filter comes from the command line only, never from the caller's environment, as the other settings here do.
unset RUN_ONLY
unset PRINT_KEY
FRESH=0
while [ $# -gt 0 ]; do
  case "$1" in
    --only) RUN_ONLY="${2:-}"; shift 2
      case "$RUN_ONLY" in ''|,*|*,|*,,*) echo "run-all: --only needs comma-separated words, none of them empty" >&2; exit 2 ;; esac ;;
    --fresh) FRESH=1; shift ;;
    --print-key) PRINT_KEY=1; shift ;;
    *) echo "run-all: unknown option $1" >&2; exit 2 ;;
  esac
done
# THE SUITE CACHE. A full run of an identical tree (the commit, its uncommitted changes, and the untracked files) that
# already passed is not run again: the key is written only after a green full run, and a filtered run never reads or
# writes it. --fresh runs everything; the run before a PASSED verdict or a merge is always --fresh. The cache lives in
# the user's cache folder and is only as good as this key: a change anywhere in the tree changes it.
# With neither XDG_CACHE_HOME nor HOME set there is no per-user folder: the cache is off, rather than a /.cache that
# every user of the machine would share.
if [ -n "${XDG_CACHE_HOME:-}" ]; then CACHE_DIR="$XDG_CACHE_HOME/pr-reviewer-fixer/run-all"
elif [ -n "${HOME:-}" ]; then CACHE_DIR="$HOME/.cache/pr-reviewer-fixer/run-all"
else CACHE_DIR=""; fi
# A planted key file would skip every suite, so the folder must be this user's alone: a real directory (not a link),
# owned by this user, and writable by nobody else. Anything else turns the cache off. It is created with mode 700. The
# folder above it (pr-reviewer-fixer, made with it) is held to the same rule, since whoever can write there can swap
# the folder for another between the check and the read. The cache root above them (XDG_CACHE_HOME or ~/.cache) is
# checked by cache_root_ok: any owner, and a link is followed, but a root that its group or others can write is
# refused unless it has the sticky bit (as /tmp has), since without it they could rename pr-reviewer-fixer away and
# put their own in its place. find printing the path means OK, so an unreadable root refuses too. The trust boundary
# is the root: its owner and the folders above it are trusted and not checked.
cache_dir_ok() {
  local d
  for d in "$CACHE_DIR" "${CACHE_DIR%/*}"; do
    [ -d "$d" ] && [ ! -L "$d" ] || return 1
    [ -n "$(find "$d" -maxdepth 0 -user "$(id -u)" ! -perm -g+w ! -perm -o+w 2>/dev/null)" ] || return 1
  done
}
CACHE_ROOT="${CACHE_DIR%/*/*}"
cache_root_ok() {
  [ -n "$(find -H "$CACHE_ROOT" -maxdepth 0 -type d \( -perm -1000 -o \( ! -perm -g+w ! -perm -o+w \) \) 2>/dev/null)" ]
}
# sha256sum where it exists (the header names it), shasum -a 256 otherwise: the same digest either way.
sha256() { if command -v sha256sum >/dev/null 2>&1; then sha256sum "$@"; else shasum -a 256 "$@"; fi; }
tree_key() {
  # Every input a suite can read: the commit, the tracked changes (git diff carries mode changes too), and each
  # untracked file by NAME, MODE and CONTENT. A symbolic link is keyed by its target, never followed (a link to a
  # device or a huge file would hang the key). Names are NUL-separated: spaces, tabs and non-ASCII names are kept.
  # The toolchain is part of the key: a different git, shell or python is a different run.
  {
    git -C "$ROOT" rev-parse HEAD 2>/dev/null
    git -C "$ROOT" -c core.quotePath=false diff --no-ext-diff --no-textconv --text HEAD -- 2>/dev/null
    git -C "$ROOT" ls-files -o --exclude-standard -z -- . ':!.claude' 2>/dev/null | while IFS= read -r -d '' f; do
      printf 'untracked %s\0' "$f"
      if [ -L "$ROOT/$f" ]; then printf 'link %s\0' "$(readlink "$ROOT/$f" 2>/dev/null)"
      elif [ -f "$ROOT/$f" ]; then
        if [ -x "$ROOT/$f" ]; then printf 'mode x\0'; else printf 'mode -\0'; fi
        git -C "$ROOT" hash-object --no-filters -- "$f" 2>/dev/null
      else printf 'other\0'; fi
    done
    printf 'toolchain %s | %s | %s | %s | %s | %s | %s\n' "$(git --version 2>/dev/null)" "$(bash --version 2>/dev/null | head -n 1)" \
      "$(python3 -V 2>&1)" "$(uname -sm 2>/dev/null)" "$(node -v 2>/dev/null)" "$(jq --version 2>/dev/null)" \
      "$(curl --version 2>/dev/null | head -n 1)"
    # the user's global git configuration changes what git diff and git hash-object produce: its digest is part of the key.
    # The system configuration (git config --system), the repository's own .git/config and .git/info/attributes are
    # not keyed: a change there (a clean filter, for example) needs --fresh.
    sha256 "${HOME:-/dev/null}/.gitconfig" "${XDG_CONFIG_HOME:-${HOME:-/dev/null}/.config}/git/config" \
      "${GIT_CONFIG_GLOBAL:-/dev/null}" 2>/dev/null
  } | sha256 2>/dev/null | cut -d' ' -f1
}
if [ "${PRINT_KEY:-0}" = 1 ]; then tree_key; exit 0; fi
KEY=""
if [ -z "${RUN_ONLY:-}" ] && [ -z "$CACHE_DIR" ]; then
  echo "== run-all: HOME and XDG_CACHE_HOME are unset, so there is no per-user cache folder; the suite cache is off."
elif [ -z "${RUN_ONLY:-}" ]; then
  KEY="$(tree_key)"   # computed on every full run: a --fresh run writes the key too
  if [ -e "$CACHE_DIR" ] && ! cache_root_ok; then
    echo "== run-all: the cache root $CACHE_ROOT is writable by its group or others and has no sticky bit; the suite cache is off. chmod go-w it, or chmod +t it, to turn it back on."
    KEY=""
  elif [ -e "$CACHE_DIR" ] && ! cache_dir_ok; then
    echo "== run-all: the cache folder $CACHE_DIR (or the folder above it) is not this user's alone (another owner, a link, or writable by its group or others); the suite cache is off. If it is yours, chmod 700 both folders, or remove them, to turn it back on."
    KEY=""
  fi
  if [ "$FRESH" = 0 ] && [ -n "$KEY" ] && [ -f "$CACHE_DIR/$KEY" ]; then
    echo "== run-all: this exact tree already passed a full run (key ${KEY:0:12}); nothing re-run. Pass --fresh to run every suite."
    exit 0
  fi
fi
# Before any suite starts, so a suite without one of the lines never runs (PR 208 N4).
token_scan
[ "$fail" = 0 ] || { echo "run-all: no suite was started" >&2; exit 1; }
started=0
start() {
  local n="$1" pat keep="" words
  shift
  if [ -n "${RUN_ONLY:-}" ]; then
    IFS=',' read -ra words <<<"$RUN_ONLY"
    for pat in "${words[@]}"; do case "$n" in *"$pat"*) keep=1 ;; esac; done
    [ -n "$keep" ] || return 0
  fi
  started=$((started + 1))
  # A nested call (the refusals suite calls this file) never starts a suite: it refuses here, so a broken
  # refusal above cannot make the run call itself without end (PR 60 pass 3, W3).
  if [ -n "${RUN_ALL_NESTED:-}" ]; then echo "run-all: a nested run starts no suite" >&2; exit 3; fi
  names+=("$n"); ( t0=$(date +%s); "$@" >"$OUT/${#names[@]}.log" 2>&1; echo $? >"$OUT/${#names[@]}.rc"; echo $(( $(date +%s) - t0 )) >"$OUT/${#names[@]}.secs" ) & pids+=($!); }
# sharded N NAME TAG CMD... starts CMD as N suites "NAME i/N", each with SHARD=i/N and its own TEST_TAG. N is written
# once, so the shards started and the shards each one counts on cannot disagree and leave rows unrun.
sharded() {
  local n="$1" name="$2" tag="$3" i; shift 3
  for ((i = 1; i <= n; i++)); do start "$name $i/$n" env SHARD="$i/$n" TEST_TAG="$tag$i" "$@"; done
}
run_t0=$(date +%s)
# The shared scripts run once, from the reviewer's copy: the cmp checks below fail when the fixer's
# copy differs by one byte, so a second run of the same bytes adds time and no coverage.
sharded 3 "review-cycle.sh and gate"             "${P}rev" bash "$HERE/fake-gh/run.sh" "$ROOT/.agents/skills/pr-reviewer/scripts"
start "review-cycle.sh carry"                    bash "$HERE/carry/run.sh" "$ROOT/.agents/skills/pr-reviewer/scripts"
start "triage-pr.sh"                             env TEST_TAG="${P}run" bash "$HERE/fake-gh/triage/run.sh" "$ROOT/.agents/skills/pr-fixer/scripts"
start "sweep-prs.sh"                             env TEST_TAG="${P}run" bash "$HERE/sweep/run.sh" "$ROOT/.agents/skills/pr-reviewer/scripts"
# The longest suite, so it runs in parts side by side; every part name holds "push-guard", which --only matches.
sharded 4 "push-guard.sh"                        "${P}run" bash "$HERE/push-guard/run.sh" "$ROOT/.agents/skills/pr-fixer/scripts"
start "proof-check.sh"                            env TEST_TAG="${P}run" bash "$HERE/proof-check/run.sh" "$ROOT/.agents/skills/pr-fixer/scripts"
start "tool-step.py"                             env TEST_TAG="${P}run" bash "$HERE/tool-step/run.sh" "$ROOT/.agents/skills/pr-reviewer/scripts"
start "advisories.py"                            env TEST_TAG="${P}run" python3 "$HERE/advisories/t.py" "$ROOT/.agents/skills/pr-reviewer/scripts"
start "fetch-feedback.py"                        env TEST_TAG="${P}run" python3 "$HERE/feedback/t.py" "$ROOT/.agents/skills/pr-fixer/scripts"
start "close-feedback.py"                       env TEST_TAG="${P}run" python3 "$HERE/close-feedback/t.py" "$ROOT/.agents/skills/pr-fixer/scripts"
start "behaviour-diff.sh"                        env TEST_TAG="${P}run" bash "$HERE/behaviour-diff/run.sh" "$ROOT/.agents/skills/pr-fixer/scripts"
start "review eval scorer"                       env TEST_TAG="${P}run" bash "$HERE/eval/selftest.sh"
start "lens eval cases well formed"              python3 -I "$HERE/eval/lens_check.py" "$HERE/eval/lens/cases"
start "lens eval scorer"                          bash "$HERE/eval/lens_selftest.sh"
start "fixer eval scorer"                        env TEST_TAG="${P}run" bash "$HERE/fixer-eval/selftest.sh"
start "golden set scorer"                        env TEST_TAG="${P}run" bash "$HERE/golden/selftest.sh"
start "install.sh"                                env TEST_TAG="${P}run" bash "$HERE/install/run.sh" "$ROOT/install.sh"
start "install-remote.sh"                         env TEST_TAG="${P}run" bash "$HERE/remote/run.sh"
start "remote-review.sh"                          env TEST_TAG="${P}run" bash "$HERE/remote-review/run.sh"
start "context-pack.py"                          env TEST_TAG="${P}run" bash "$HERE/context-pack/run.sh"
start "context-check.py"                         env TEST_TAG="${P}run" bash "$HERE/context-check/run.sh"
start "preflight (scratch repositories)"         env TEST_TAG="${P}run" bash "$HERE/preflight/run.sh"
start "run-all --only refusals"                env TEST_TAG="${P}run" bash "$HERE/run-only/run.sh"
start "merge conflict end to end (preflight)"    env TEST_TAG="${P}run" bash "$HERE/merge-integration/run.sh"
start "run-all cache key and refusals"             env TEST_TAG="${P}run" bash "$HERE/run-cache/run.sh"
start "mutation check (guards)"                 env TEST_TAG="${P}run" bash "$HERE/mutation/run.sh"
start "cycle budget and extend"                  env TEST_TAG="${P}rev" python3 "$HERE/budget/t.py" "$ROOT/.agents/skills/pr-reviewer/scripts"
start "fix-ledger.sh"                             env TEST_TAG="${P}run" bash "$HERE/fix-ledger/run.sh" "$ROOT/.agents/skills/pr-fixer/scripts"
start "review-metrics.sh"                        env TEST_TAG="${P}rev" bash "$HERE/review-metrics/run.sh" "$ROOT/.agents/skills/pr-reviewer/scripts"
start "repro-sandbox.sh"                         env TEST_TAG="${P}rev" bash "$HERE/repro-sandbox/run.sh" "$ROOT/.agents/skills/pr-reviewer/scripts"
start "review-cycle.sh export-sarif"            env TEST_TAG="${P}rev" python3 "$HERE/sarif/t.py" "$ROOT/.agents/skills/pr-reviewer/scripts"
start "scan-hidden.py"                           env TEST_TAG="${P}rev" python3 "$HERE/scan-hidden/t.py" "$ROOT/.agents/skills/pr-reviewer/scripts"
start "check-version.sh"                         env TEST_TAG="${P}rev" bash "$HERE/version/run.sh" "$ROOT/.agents/skills/pr-reviewer/scripts"
start "release.sh"                                env TEST_TAG="${P}run" bash "$HERE/release/run.sh"
start "update.sh"                                 env TEST_TAG="${P}rev" bash "$HERE/update/run.sh" "$ROOT/.agents/skills/pr-reviewer/scripts" "$ROOT/install.sh"
start "model-key scan"                            env TEST_TAG="${P}run" bash "$HERE/scan/run.sh"
wait ${pids[@]+"${pids[@]}"}
if [ -n "${RUN_ONLY:-}" ] && [ "$started" = 0 ]; then
  echo "run-all: --only $RUN_ONLY matches no suite; nothing ran" >&2; exit 1
fi
echo "== all suites: $(( $(date +%s) - run_t0 ))s wall${RUN_ONLY:+ (only: $RUN_ONLY: NOT the full run; a PASSED verdict or a merge needs the full run)}"
# A suite that fails prints every FAIL or failed line of its log, not only the last three lines, and its whole log is
# kept in a folder that outlives the run (the run's own folder is removed at exit), so a row that fails only under load
# can be named and told from a defect. The folder is made at the first failure and its path is printed.
# It lives in this user's cache folder, beside the suite cache: KEPT_BASE is <cache root>/pr-reviewer-fixer/run-all-failed
# (XDG_CACHE_HOME or ~/.cache), created with mode 700 and held, with the folder above it, to the cache folder's rule (a
# real directory, this user's, writable by nobody else; the root as cache_root_ok says), so no other user can plant a
# name in it. A cache root that is not an absolute path (the run works from the checkout's root) or no root at all
# keeps no log and removes nothing (PR 88 W4).
# Before the new folder is made, the older ones are pruned: this user's newest four are kept (with the new one, the
# last five failing runs), and older ones are removed, so a host that fails often does not pile up copies of every log
# (PR 88 N1). The names come from the glob, never from parsed ls output: an entry is counted only when its whole name is
# run-all-failed. and the six letters or digits mktemp puts there (so no newline and no slash), and it is a real
# directory (not a link) owned by this user. Anything else is skipped, never removed. python3 orders the counted names
# by mtime and prints the indexes of the older ones; rm gets only "$KEPT_BASE/<checked name>". When python3 fails,
# nothing is removed (PR 88 W4).
KEPT="" KEPT_TRIED=0 KEPT_BASE=""
case "$CACHE_DIR" in /*) KEPT_BASE="${CACHE_DIR%/*}/run-all-failed" ;; esac
own_dir() { [ -d "$1" ] && [ ! -L "$1" ] && [ -n "$(find "$1" -maxdepth 0 -user "$(id -u)" ! -perm -g+w ! -perm -o+w 2>/dev/null)" ]; }
kept_base_ok() { own_dir "$KEPT_BASE" && own_dir "${KEPT_BASE%/*}" && cache_root_ok; }
KEPT_RE='^run-all-failed\.[0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ]{6}$'
prune_kept() {
  local f i old names=()
  for f in "$KEPT_BASE"/run-all-failed.*; do
    f="${f#"$KEPT_BASE"/}"
    [[ "$f" =~ $KEPT_RE ]] && own_dir "$KEPT_BASE/$f" || continue
    names+=("$f")
  done
  [ "${#names[@]}" -gt 4 ] || return 0
  old="$(python3 -I -c 'import os, sys
b, n = sys.argv[1], sys.argv[2:]
order = sorted(range(len(n)), key=lambda i: os.lstat(os.path.join(b, n[i])).st_mtime_ns, reverse=True)
print(" ".join(str(i) for i in order[4:]))' "$KEPT_BASE" "${names[@]}" 2>/dev/null)" || return 0
  for i in $old; do
    [[ "$i" =~ ^[0-9]+$ ]] && [ "$i" -lt "${#names[@]}" ] || continue
    rm -rf -- "$KEPT_BASE/${names[$i]}"
  done
}
failed_rows() {
  local n="$1" name="$2" log="$OUT/$1.log" dest rows
  if [ "$KEPT_TRIED" = 0 ]; then
    KEPT_TRIED=1
    if [ -n "$KEPT_BASE" ] && (umask 077; mkdir -p "$KEPT_BASE") 2>/dev/null && kept_base_ok; then
      prune_kept; KEPT="$(mktemp -d "$KEPT_BASE/run-all-failed.XXXXXX" 2>/dev/null)" || KEPT=""
    fi
  fi
  dest=""
  if [ -n "$KEPT" ]; then
    dest="$KEPT/$n-$(printf %s "$name" | tr -c 'A-Za-z0-9._-' '_').log"
    cp "$log" "$dest" 2>/dev/null || dest=""
  fi
  echo "   -- ${name} FAILED; full log: ${dest:-not kept (no folder owned and writable by this user alone could be made under ${KEPT_BASE:-a cache folder: XDG_CACHE_HOME or HOME is unset or not an absolute path})}"
  # A FAIL line, and a failed line unless it counts 0 failed; never a passing row whose name holds the word.
  # A suite reports a failing row as `FAIL | <name>` (or a line holding FAIL or failed, as a test runner's summary does).
  # A log with no such line (a suite that stopped early, or reports in another form) prints its last 20 lines instead,
  # so nothing above the three lines every suite shows is hidden (PR 88 N3).
  rows="$(awk '!/^(PASS|ok)[ :|]/ && (/FAIL/ || (/[Ff]ailed/ && !/(^|[^0-9])0 failed/))' "$log" 2>/dev/null)"
  if [ -n "$rows" ]; then
    printf '%s\n' "$rows" | head -n 60 | sed 's/^/   | /'
    [ "$(printf '%s\n' "$rows" | wc -l)" -le 60 ] || echo "   | ... $(( $(printf '%s\n' "$rows" | wc -l) - 60 )) more in the full log"
  else
    echo "   | (no FAIL or failed line in the log: the suite stopped early, or reports in another form; its last 20 lines:)"
    tail -n 20 "$log" 2>/dev/null | sed 's/^/   | /'
  fi
}
for i in "${!names[@]}"; do
  n=$((i + 1)); echo "== ${names[$i]} ($(cat "$OUT/$n.secs" 2>/dev/null || echo ?)s)"; tail -n 3 "$OUT/$n.log"
  if [ "$(cat "$OUT/$n.rc" 2>/dev/null || echo 1)" -ne 0 ]; then fail=1; failed_rows "$n" "${names[$i]}"; fi
done
# No pinned phrase list (`for spec in \` ... `; do`) has a `; do` followed by a continuation, so none is cut short. A joined merge once left a `; do` in
# the middle of a list, which silently shortened the list to the lines above it (PR 152 N6).
if awk '/^[ \t]*for [A-Za-z_][A-Za-z_0-9]* in \\$/ {inl=1; next} inl { if ($0 ~ /;[ \t]*do[ \t]*\\$/) bad=1; if ($0 !~ /\\$/) inl=0 } END {exit bad}' "$ROOT/tests/run-all.sh"; then
  echo "== phrase lists end in a single '; do'"
else
  echo "== phrase lists MISSING a single '; do' terminator (a '; do' followed by a continuation)"; fail=1
fi
# Every skill states the summary shape, so the three reports read the same way to a person: the
# reviewer's template, the fixer's two closure rules and the shared protocol.
# The phrase is a presence check. Where the file holds a template, one structural line of that
# template must also be there (the `Next` row that ends the summary table), so a template
# that drops its summary fails even when the sentence describing it stays. The protocol holds no
# template.
for spec in \
  "pr-reviewer/references/report-contract.md|## Summary standard|^\| \*\*Next\*\* \| pr-fixer" \
  "pr-fixer/references/falsify-and-prove.md|Summary first, same shape|^\| \*\*Next\*\* \| reviewer pass" \
  "pr-fixer/references/conflicts.md|Same summary shape as the other comments|^\| \*\*Next\*\* \| reviewer pass" \
  "pr-reviewer/references/pr-protocol.md|Summary shape, the same in both skills|" \
  "pr-reviewer/references/pr-protocol.md|Links in a comment or in a pull request body are absolute|"; do
  rel="${spec%%|*}"; rest="${spec#*|}"; phrase="${rest%%|*}"; shape="${rest#*|}"
  f="$ROOT/.agents/skills/$rel"
  if grep -qF "$phrase" "$f" && { [ -z "$shape" ] || grep -qE "$shape" "$f"; }; then
    echo "== summary standard in $rel"
  else
    echo "== summary standard MISSING from $rel (sentence or template Next: line)"; fail=1
  fi
done
# Agent comments are GitHub Markdown in one fixed layout (pr-protocol.md). A comment template is a fenced block in a
# skill's Markdown whose first line is a protocol marker. Each template must keep the first line (the marker), a banner
# on the second line (`<emoji> **Written by ...`), and the alert count its kind needs (a verdict, a fixer closure and a
# merge closure have one; the status comment has none). The last fenced block is `findings` in a verdict and `proofs`
# in a fixer closure, and no other; a verdict may also hold one `mermaid` block, with no emoji in it. It may not hold a
# `details` or any HTML tag, an emoji shortcode, an emoji outside the legend (the set below, which pr-protocol.md must
# also name), or an emoji with a variation selector or a joiner. Every table has the same number of cells in every row.
# The lines the scripts read stay: `Review mode:` and `Declined to judge:` in the verdict, and a `<id> closed|refused|
# escalated|open:` line at the left edge in the fixer closure (fix-ledger.sh). A floor on the templates found, and on
# the proofs fences found, keeps a wrong path or a template that lost a part from passing with nothing read.
if ! rich_out="$(python3 -I - "$ROOT/.agents/skills" <<'PY'
import os, re, sys
LEGEND = set("🤖🔧🔀🔴🟡🔵✅⛔❌⏳🚫🔶⚪📖🎯🧭🔁📈🧾📁")
markers = ("<!-[-] adversarial-review:", "<!-[-] pr-fixer-closure:", "<!-[-] pr-merge-fixer-closure:",
           "<!-[-] pr-skill-status:", "<!-[-] pr-skill-extension:")
kind_of = {"<!-[-] adversarial-review:": "verdict", "<!-[-] pr-fixer-closure:": "fixer",
           "<!-[-] pr-merge-fixer-closure:": "merge", "<!-[-] pr-skill-status:": "status",
           "<!-[-] pr-skill-extension:": "extension"}
alerts_need = {"verdict": 1, "fixer": 1, "merge": 1, "status": 0, "extension": 1}
last_fence = {"verdict": "findings", "fixer": "proofs"}
EMOJI = re.compile("[\U0001F300-\U0001FAFF☀-➿⬀-⯿⏩-⏺←-⇿⌀-⏿■-◿]")
HTML = re.compile(r"</?(details|summary|div|span|p|br|img|a|script|style|table|thead|tbody|tr|td|th|input|font|sub|sup|kbd|b|i|u|s|center|hr|blockquote|iframe|svg|picture|video|abbr|ins|del|mark|dl|dt|dd|ul|ol|li|h[1-6])\b", re.I)
SHORTCODE = re.compile(r"(?<![\w/:.-]):[a-z][a-z0-9_+-]*:(?![\w/:])")
legend_doc = open(os.path.join(sys.argv[1], "pr-reviewer/references/pr-protocol.md"), encoding="utf-8").read()
bad = ["pr-protocol.md does not name the legend emoji %s" % c for c in sorted(LEGEND) if c not in legend_doc]
found, proofs_seen, seen_kinds = 0, 0, set()
for d, _, fs in os.walk(sys.argv[1]):
    for name in sorted(fs):
        if not name.endswith(".md"):
            continue
        path = os.path.join(d, name)
        lines = open(path, encoding="utf-8").read().split("\n")
        i = 0
        while i < len(lines):
            m = re.match(r"^(\s*)(`{3,})", lines[i])
            if not m:
                i += 1; continue
            n = len(m.group(2)); close = re.compile(r"^\s*`{%d,}\s*$" % n)
            i += 1; body = []
            while i < len(lines) and not close.match(lines[i]):
                body.append((i + 1, lines[i])); i += 1
            i += 1
            nonblank = [(ln, t) for ln, t in body if t.strip()]
            if not nonblank or not nonblank[0][1].strip().startswith(markers):
                continue
            first = nonblank[0][1].strip()
            if len(nonblank) < 4:
                continue  # a marker or banner shown on its own is a definition, not a whole comment
            kind = kind_of[next(k for k in markers if first.startswith(k))]
            found += 1; seen_kinds.add(kind)
            where = "%s:%d (%s)" % (path, nonblank[0][0], kind)
            if kind != "extension" and not re.match(r"^[^\s*]+ \*\*Written by pr-[a-z-]+\*\*", nonblank[1][1].strip()):
                bad.append("%s: the second line is not the banner `<emoji> **Written by pr-...**`" % where)
            fences, inner, alert_n, tables, fence_lang = [], None, 0, [], None
            tbl = None
            for ln, t in body:
                f = re.match(r"^\s*(`{3,})\s*(\S*)", t)
                if inner is not None:
                    if f and len(f.group(1)) >= len(inner) and not f.group(2):
                        inner = None
                    elif fence_lang == "mermaid" and EMOJI.search(t):
                        bad.append("%s:%d emoji inside the mermaid block" % (path, ln))
                    continue
                if f:
                    fence_lang = f.group(2); fences.append(fence_lang); inner = f.group(1)
                    if fence_lang == "proofs":
                        proofs_seen += 1
                    continue
                if re.match(r"^\s*>\s*\[!(NOTE|TIP|IMPORTANT|WARNING|CAUTION)\]", t):
                    alert_n += 1
                if HTML.search(t) and not t.lstrip().startswith("<!-"):
                    bad.append("%s:%d HTML tag in a comment template" % (path, ln))
                if SHORTCODE.search(t):
                    bad.append("%s:%d emoji shortcode" % (path, ln))
                for ch in t:
                    if ord(ch) in (0xFE0F, 0xFE0E, 0x200D, 0x200B):
                        bad.append("%s:%d variation selector or joiner (U+%04X)" % (path, ln, ord(ch)))
                    elif EMOJI.search(ch) and ch not in LEGEND:
                        bad.append("%s:%d emoji outside the legend: %s" % (path, ln, ch))
                if t.lstrip().startswith("|"):
                    cells = len(re.findall(r"(?<!\\)\|", t.strip())) - 1
                    if tbl is None:
                        tbl = [ln, cells, 0]
                    else:
                        tbl[2] += 1
                        if cells != tbl[1]:
                            bad.append("%s:%d table row has %d cells, its header has %d" % (path, ln, cells, tbl[1]))
                        if tbl[2] == 1 and not re.match(r"^\s*\|(\s*:?-{3,}:?\s*\|)+\s*$", t):
                            bad.append("%s:%d the row under a table header is not a divider row" % (path, ln))
                else:
                    tbl = None
            if kind in last_fence:
                if not fences or fences[-1] != last_fence[kind]:
                    bad.append("%s: the last fenced block must be %s, found %s" % (where, last_fence[kind], fences[-1:] or "none"))
                allowed = {last_fence[kind]} | ({"mermaid"} if kind == "verdict" else set())
            else:
                allowed = set()
            for fl in fences:
                if fl not in allowed:
                    bad.append("%s: fenced block %s not allowed here" % (where, fl or "(untagged)"))
            if alert_n != alerts_need[kind]:
                bad.append("%s: %d alert(s), expected %d" % (where, alert_n, alerts_need[kind]))
            text = "\n".join(t for _, t in body)
            if kind == "verdict":
                if not re.search(r"^Review mode: (separate agents|single session)\.\s*$", text, re.M):
                    bad.append("%s: no `Review mode:` line" % where)
                if "Declined to judge:" not in text:
                    bad.append("%s: no `Declined to judge:` line" % where)
            if kind in last_fence:
                tail = [t for _, t in body if t.strip()]
                if not re.match(r"^\s*`{3,}\s*$", tail[-1]):
                    bad.append("%s: the last non-blank line is not the closing fence of the %s block" % (where, last_fence[kind]))
            if kind == "fixer":
                for h in re.findall(r"^### (.*)$", text, re.M):
                    if re.search(r"\b[CWN]\d+\b", h) and not h.startswith("\U0001F9FE "):
                        bad.append("%s: a finding heading without the checkpoint icon: %s" % (where, h))
                ids = re.findall(r"^### \U0001F9FE ([CWN]\d+) ", text, re.M)
                if not ids:
                    bad.append("%s: no finding section (`### <icon> <id> · <outcome>`)" % where)
                for fid in ids:
                    if not re.search(r"^%s (closed|refused|escalated|open):" % fid, text, re.M):
                        bad.append("%s: %s has no `%s closed|refused|escalated|open:` line at the left edge" % (where, fid, fid))
print(found)
for k in ("verdict", "fixer", "merge", "status", "extension"):
    if k not in seen_kinds:
        bad.append("no %s template found" % k)
if proofs_seen < 1:
    bad.append("no pr-fixer-closure template shows its proofs fence (falsify-and-prove.md)")
for b in bad:
    print(b)
sys.exit(1 if bad or found < 4 else 0)
PY
)"; then
  echo "== a comment template breaks the Markdown rules (templates found, then each offending line):"
  printf '%s\n' "$rich_out" | sed "s|$ROOT/||"; fail=1
else
  echo "== agent comment templates follow the Markdown layout ($(printf '%s\n' "$rich_out" | head -n 1) templates)"
fi
# 0.20.1 wording rules: each must stay in its file, or the defect it closes returns.
for check in \
  "pr-reviewer/references/harness-loop.md|json mergeable,mergeStateStatus|read both fields (N1)" \
  "pr-fixer/references/conflicts.md|Stage the resolved files, then run|the staged screen runs before the commit (N9)" \
  "pr-fixer/references/conflicts.md|screen --file <file>|the closure is screened before posting (N10)" \
  "pr-fixer/references/conflicts.md|Never set \`PUSH_GUARD_ALLOW_SENSITIVE\` yourself|a conflict run never sets the allow variable (N11)" \
  "pr-fixer/references/conflicts.md|A merge push always owes a review, and the fixer never reviews its own merge|the merge is never reviewed in the context that wrote it (PR 83 N5)" \
  "pr-fixer/references/conflicts.md|takes the loop agent's role and runs|a direct run takes the loop agent's role" \
  "pr-fixer/references/conflicts.md|stopped after the push still owes the pass|a stop after the push still starts the loop (PR 83 W1)" \
  "pr-fixer/references/conflicts.md|A fresh-context sub-agent never takes the|a sub-agent never runs a second loop (PR 83 N1)" \
  "pr-fixer/references/conflicts.md|harness can start a fresh-context sub-agent; when it cannot, do not run \`start\`|the direct run checks for a sub-agent before start (PR 83 N8)" \
  "pr-reviewer/references/harness-loop.md|directly on a conflict and it pushed a merge, the session's agent takes the loop agent's role|the direct handover is keyed on the push (PR 83 W2)" \
  "pr-reviewer/references/harness-loop.md|once the merge run ends (after its closure comment, or after the step that stopped it)|a stop after the push still hands the loop over (PR 83 W2)" \
  "pr-reviewer/references/harness-loop.md|not an escalation: the merge was pushed, so go on to step 1|step 0 goes on after a stop past the push (PR 83 N9)" \
  "pr-reviewer/references/harness-loop.md|Wait for its closure comment or its stopped line, then compare the head|step 0 waits for the merge run's end, then reads the head (PR 83 N10)" \
  "pr-reviewer/references/harness-loop.md|A merge that escalates, or stops before|an escalation or a stop before the push stops the loop (PR 83 N10)" \
  "pr-reviewer/references/harness-loop.md|Note the pull request's head sha, then dispatch the fixer in conflict-only mode|step 0 notes the head before the merge dispatch (PR 83 N11, PR 85 N1)" \
  "pr-reviewer/references/harness-loop.md|with the one before the dispatch, and read that comment or line for pushed or escalated|step 0 reads the merge run's closure or stopped line, not only the head (PR 85 N3)" \
  "pr-reviewer/references/harness-loop.md|merge was pushed only when the head moved and the closure marker says|a pushed merge needs the moved head and the merge run's own line (PR 85 N3)" \
  "pr-reviewer/references/harness-loop.md|\`head=\` other than the first 12 characters of the noted head|the closure marker's 12-character head is compared with the noted head's first 12 characters (PR 85 N7)" \
  "pr-reviewer/references/harness-loop.md|(a later push may sit on top of it)|a person's push on top of the merge still reads as a pushed merge (PR 85 N3)" \
  "pr-reviewer/references/harness-loop.md|A moved head alone is not a|a concurrent push during an escalation is not a pushed merge (PR 85 N3)" \
  "pr-reviewer/references/harness-loop.md|the push, stops the loop even when the head moved|an escalation stops the loop even when the head moved (PR 85 N3)" \
  "pr-reviewer/references/harness-loop.md|go no further on this pull request until the person answers|step 0 waits for the person after a stop (PR 83 N11)" \
  "pr-fixer/references/pr-protocol.md|the last fenced block (\`findings\` in a verdict, \`proofs\` in a fixer closure)|the comment rules allow the proofs block (PR 82 N1)" \
  "pr-reviewer/scripts/review-cycle.sh|printf '<''!-- pr-skill-extension: state=halted|the halt marker is written with its opener split, so a change to the line raises no scanner hit (PR 120 N1)" \
  "pr-reviewer/scripts/review-cycle.sh|printf '<''!-- pr-skill-extension: state=granted|the grant marker is written with its opener split, so a change to the line raises no scanner hit (PR 120 N1)" \
  "pr-fixer/SKILL.md|Record each red, green, suite and mutation run|the Finding step names the runs recorded as proof (PR 82 N8)" \
  "pr-fixer/SKILL.md|Leave the behaviour-diff run out of the block|the behaviour-diff run is not a proof entry (PR 82 N8)" \
  "pr-reviewer/references/harness-loop.md|the \`pr-fixer\` skill finishes a merge push|a merge push triggers the loop" \
  "pr-reviewer/scripts/path-floor.sh|read ONLY from the|the project policy is read from the base only (Claude Ship idea 4)" \
  "pr-reviewer/scripts/path-floor.sh|The policy only ADDS rows|the policy never removes or lowers a built-in unit (Claude Ship idea 4)" \
  "pr-reviewer/references/agents-and-dispatch.md|which \`path-floor.sh\` reads only from the|the dispatch reference says the policy comes from the base (Claude Ship idea 4)" \
  "pr-reviewer/references/execution-profiles.md|The level never lowers the floor|a level never lowers a floor unit (Claude Ship idea 5)" \
  "pr-reviewer/references/execution-profiles.md|a docs path marked \`quick\` beside a code path is \`normal\`|a mixed change is never quick (Claude Ship idea 5)" \
  "pr-reviewer/scripts/path-floor.sh|A change that mixes a \`quick\` docs|the header states the mixed-change rule (Claude Ship idea 5)" \
  "pr-reviewer/references/harness-loop.md|7. **Watch (only when asked).**|the watch is a step of the loop and is opt-in (Claude Ship idea 2)" \
  "pr-reviewer/references/report-contract.md|Project context in a remote review|a remote report is held to the context pack (slice 2)" \
  "pr-reviewer/references/report-contract.md|a \`binding\` file (instruction files, the root \`REVIEW.md\`, the constitution, contributing guides) can justify|a blocking finding that cites a rule needs a binding file (slice 2)" \
  "pr-reviewer/references/harness-loop.md|path-floor.sh --level|the dispatch prompt carries the review level of the project policy (PR 152 N5)" \
  "pr-reviewer/references/harness-loop.md|it ships with \`pr-fixer\`; without that skill, skip this sub-step|the watch says what to do without fetch-feedback.py (PR 151 N2)" \
  "pr-reviewer/references/harness-loop.md|Run \`fetch-feedback.py <pr> --pending > pending.json\`|a person's invocation sends unanswered feedback to the fixer at a PASSED head" \
  "pr-reviewer/references/harness-loop.md|Exit 0 means no review is owed: go to step 5|a PASSED head invoked by a person still reaches its checks and comments (0.40.0)" \
  "pr-reviewer/references/harness-loop.md|issue, never a push.|a comment by an author without write access never causes a push (0.40.0)" \
  "pr-reviewer/references/harness-loop.md|by hand, and never before the verdict|a thread is resolved only after the PASSED verdict (0.40.0)" \
  "pr-fixer/references/comment-triage.md|A security claim that holds is not filed, since an issue is public|a security claim is never filed as a public issue (0.40.0)" \
  "pr-reviewer/references/harness-loop.md|A comment never starts the loop. Only the person's invocation does|a comment alone never starts the loop" \
  "pr-reviewer/references/harness-loop.md|When \`B_WHY\` is exactly \`verdict at the head is PASSED\`, run \"After a PASSED verdict\"|pending feedback runs only at a PASSED verdict, never past a deleted marker (PR 174 W1)" \
  "pr-reviewer/references/harness-loop.md|do not dispatch and do not ask the|a spent budget at a PASSED head stops instead of asking extend or halt (PR 174 W2)" \
  "pr-reviewer/references/harness-loop.md|without asking: the person who asked for the watch gave the go-ahead|the watch works a trusted comment without a question, inside the budget (0.40.0)" \
  "pr-reviewer/references/harness-loop.md|issue alone is not enough: it may come from another pull request|an open issue from elsewhere never hides a check this pull request broke (0.40.0)" \
  "pr-reviewer/references/harness-loop.md|First run \`review-cycle.sh fix <pr> --check\`|no code of a fork runs after a PASSED verdict (PR 200 W1)" \
  "pr-fixer/SKILL.md|scripts/review-cycle.sh fix <pr> --check|the fixer runs the guard before it reproduces anything (PR 200 W1)" \
  "pr-reviewer/references/harness-loop.md|go to step 3 with an empty list: the gates still run|unreadable feedback never skips the gates (PR 200 W2)" \
  "pr-fixer/SKILL.md|A security finding never becomes an issue, which is public|a security finding never becomes a public issue (PR 200 W5)" \
  "pr-fixer/references/ci-failures.md|**A check that reports a security problem gets no issue, which is public**|a failing security check never becomes a public issue (PR 200 W12)" \
  "pr-fixer/references/ci-failures.md|unless it reports a security problem. Do not widen|the class table carries the security exception (PR 200 W12)" \
  "pr-fixer/references/ci-failures.md|also file the issue below, unless the check reports a security problem|the escalate list carries the security exception (PR 200 W12)" \
  "pr-fixer/SKILL.md|in public only the check name, the run link and \`escalated to a person\`|the check bullet carries the security exception (PR 200 W12)" \
  "pr-fixer/references/progress-and-notifications.md|A check that reports a security problem gets no issue|the run table carries the security exception (PR 200 W12)" \
  "pr-reviewer/references/harness-loop.md|In a watch, \`verify\` items and what was already|a verify item alone never makes a watch dispatch (PR 200 N11)" \
  "pr-reviewer/references/harness-loop.md|In a watch a failing check can start a dispatch, and of the comments only|the closing rule fits a watch that starts from a check (PR 200 N11)" \
  "pr-reviewer/references/harness-loop.md|named again only when the gate's reason changes|a check a gate stopped is not reported at every wake-up (PR 200 N12)" \
  "pr-fixer/references/comment-triage.md|\`Escalated (issue mismatch): #<issue> is about something else\`|a reused issue about something else has its own reply (PR 200 N13)" \
  "pr-reviewer/references/harness-loop.md|below, only an item not named yet, or all of them when the reason changed|the gates step does not repeat itself in a watch (PR 203 N3)" \
  "pr-fixer/references/ci-failures.md|the class and the action are said in the session only|the public stopped line gives no detail of a security problem (PR 203 N2)" \
  "pr-fixer/references/ci-failures.md|In every public text (the closure comment, the status comment|the security limit covers every public text (PR 200 N15)" \
  "pr-reviewer/references/harness-loop.md|once for this sub-step and the next, so that its gates, the budget and \`unfix\`|a failing check in a watch goes through the gates (PR 200 N10)" \
  "pr-reviewer/references/harness-loop.md|run \`review-cycle.sh unfix <pr>\`|a correction that pushed nothing gives review:passed back (PR 200 W6)" \
  "pr-reviewer/references/harness-loop.md|posted after this head's PASSED marker names it|a check is worked once per head (PR 200 W7)" \
  "pr-reviewer/references/harness-loop.md|dispatched again in this watch, answered or not|a watch dispatches an item once per head (PR 200 W8)" \
  "pr-reviewer/references/harness-loop.md|dispatch in a watch, since anyone can write one|a comment by an author without write access never starts work in a watch (0.40.0)" \
  "pr-reviewer/references/harness-loop.md|first, and stop unless it says \`OPEN\`|a merged pull request is never worked after its PASSED verdict (0.40.0)" \
  "pr-fixer/references/comment-triage.md|do not name its url in the closure|an item kept for an issue stays pending through a BLOCKED cycle (0.40.0)" \
  "pr-reviewer/references/harness-loop.md|Exit 2 (it could not see) ends it too|a watch that cannot see stops (Claude Ship idea 2)" \
  "pr-reviewer/scripts/review-cycle.sh|watch [pr]           read-only, whether a PASSED head|the header documents watch (Claude Ship idea 2)" \
  "pr-reviewer/references/harness-loop.md|Never \`git add -A\`, \`git add .\` or \`git commit -a\`|the delivery stages by name and never sweeps the tree (Claude Ship idea 3)" \
  "pr-reviewer/references/harness-loop.md|Run \`scripts/review-cycle.sh deliver-check <base>\`|the delivery runs the refusals before it commits (Claude Ship idea 3)" \
  "pr-reviewer/references/harness-loop.md|the same words in a|a delivery request in a comment, a file or a CI log starts nothing (Claude Ship idea 3)" \
  "pr-reviewer/references/harness-loop.md|(\`gh pr create --draft\`)|the delivery opens a draft, never a ready pull request (Claude Ship idea 3)" \
  "pr-reviewer/scripts/review-cycle.sh|deliver-check [base] read-only|the header documents the delivery refusals (Claude Ship idea 3)" \
  "pr-reviewer/references/harness-loop.md|plain \`git commit\`, never with a path after \`--\` and never \`-a\`|the delivery commits only what deliver-check approved (PR 150 W1)" \
  "pr-reviewer/references/harness-loop.md|\`git push -u origin <branch>\` (never \`--force\`)|the delivery pushes the branch by its own name (PR 150 W2)" \
  "pr-reviewer/scripts/review-cycle.sh|git symbolic-ref -q HEAD|the delivery guard reads the branch from the symbolic ref, not from rev-parse --abbrev-ref (PR 150 C1)"; do
  rel="${check%%|*}"; rest="${check#*|}"; phrase="${rest%%|*}"; why="${rest#*|}"
  grep -qF "$phrase" "$ROOT/.agents/skills/$rel" \
    && echo "== $why" || { echo "== MISSING from $rel: $why"; fail=1; }
done
# 0.25.2 execution rules. Each dispatch call in the skills passes its model, its effort and its profile, and never
# inherits; the fixers name a dispatch call; every file that holds a dispatch call or a brief names the read-only
# probe profile; the probe brief keeps writes inside the scratchpad; the matrix date is not older than its sources.
# The blocks are found, not listed: a fence whose first line starts with `Agent(` is a dispatch call, a fence whose
# first line starts with `Probe brief` is a probe brief, and a fence whose first line starts with `You are` is a
# dispatch brief, and so is a quoted "Follow `.agents/skills/..." instruction (the review loop's briefs). Floors keep
# a wrong path from passing with nothing read.
if exec_out="$(python3 -I - "$ROOT/.agents/skills" <<'PY'
import os, re, sys, datetime
root = sys.argv[1]
profiles = ("read-only review", "read-only probe", "writer")
calls, probes, briefs, bad = {}, 0, set(), []
for d, _, fs in os.walk(root):
    for name in sorted(fs):
        if not name.endswith(".md"):
            continue
        path = os.path.join(d, name); rel = os.path.relpath(path, root)
        text = open(path, encoding="utf-8").read(); lines = text.split("\n"); i = 0
        while i < len(lines):
            m = re.match(r"^\s*(`{3,})", lines[i])
            if not m:
                i += 1; continue
            close = re.compile(r"^\s*`{%d,}\s*$" % len(m.group(1))); start = i + 1; i += 1; body = []
            while i < len(lines) and not close.match(lines[i]):
                body.append(lines[i]); i += 1
            i += 1
            first = next((t.strip() for t in body if t.strip()), ""); blk = "\n".join(body)
            if first.startswith("Agent("):
                calls[rel] = calls.get(rel, 0) + 1; briefs.add(rel)
                mm = re.search(r"\bmodel:\s*([^,\n]+)", blk); ee = re.search(r"\beffort:\s*([^,\n]+)", blk)
                pp = re.search(r"\bprofile:\s*([^,\n]+)", blk)
                if not mm or "inherit" in mm.group(1):
                    bad.append("%s:%d dispatch call without an explicit model" % (rel, start))
                if not ee or "inherit" in ee.group(1):
                    bad.append("%s:%d dispatch call without an explicit effort" % (rel, start))
                if not pp or not any(p in pp.group(1) for p in profiles):
                    bad.append("%s:%d dispatch call names no profile (%s)" % (rel, start, ", ".join(profiles)))
            elif first.startswith("Probe brief"):
                probes += 1; briefs.add(rel)
                for need in ("Profile: read-only probe", "Write only inside <scratchpad>",
                             "never in the repository"):
                    if need not in blk:
                        bad.append("%s:%d probe brief lacks %r" % (rel, start, need))
            elif first.startswith("You are"):
                briefs.add(rel)
        # The review loop writes its dispatch briefs as quoted instructions, not fences.
        if '"Follow `.agents/skills/' in text:
            briefs.add(rel)
for rel in sorted(briefs):
    if "read-only probe" not in open(os.path.join(root, rel), encoding="utf-8").read():
        bad.append("%s holds a dispatch call or brief but does not name the read-only probe profile" % rel)
for rel in ("pr-fixer/SKILL.md", "pr-reviewer/references/agents-and-dispatch.md"):
    if not calls.get(rel):
        bad.append("%s has no dispatch call (an Agent( fence with model, effort and profile)" % rel)
for s in ("pr-reviewer", "pr-fixer"):
    if s + "/references/harness-loop.md" not in briefs:
        bad.append("%s/references/harness-loop.md is not seen as a file that writes dispatch briefs" % s)
if probes < 2:
    bad.append("%d probe brief templates found, at least 2 expected (falsify-and-prove.md, agents-and-dispatch.md)" % probes)
# The matrix date: the header's `Checked:` date is the newest date of its Sources lines, each of which carries its own
# `(checked YYYY-MM-DD)`, and each execution-profiles.md repeats the header's date.
mx = open(os.path.join(root, "pr-reviewer/references/harness-matrix.md"), encoding="utf-8").read()
hd = re.search(r"^Checked: (\d{4}-\d{2}-\d{2})", mx, re.M)
src = mx.split("\n## Sources", 1)[-1] if "\n## Sources" in mx else ""
rows = [l for l in src.split("\n") if re.match(r"^\d+\. ", l)]
dates = []
for l in rows:
    m = re.search(r"\(checked (\d{4}-\d{2}-\d{2})\)\s*$", l)
    if not m:
        bad.append("harness-matrix.md source without its own (checked YYYY-MM-DD): %s" % l[:60])
    else:
        dates.append(datetime.date.fromisoformat(m.group(1)))
if len(rows) < 20:
    bad.append("harness-matrix.md lists %d sources, at least 20 expected" % len(rows))
if not hd:
    bad.append("harness-matrix.md has no 'Checked: YYYY-MM-DD' header line")
elif dates and datetime.date.fromisoformat(hd.group(1)) != max(dates):
    bad.append("harness-matrix.md header date %s is not its newest source date %s" % (hd.group(1), max(dates)))
for s in ("pr-reviewer", "pr-fixer"):
    ep = open(os.path.join(root, s, "references/execution-profiles.md"), encoding="utf-8").read()
    m = re.search(r"checked on\s+\*\*(\d{4}-\d{2}-\d{2})\*\*", ep)
    if not hd or not m or m.group(1) != hd.group(1):
        bad.append("%s/references/execution-profiles.md does not repeat the matrix date (%s)" % (s, m.group(1) if m else "none"))
print("%d dispatch calls, %d probe briefs, %d files with briefs, matrix %s" % (
    sum(calls.values()), probes, len(briefs), hd.group(1) if hd else "undated"))
for b in bad:
    print(b)
sys.exit(1 if bad else 0)
PY
)"; then
  echo "== dispatch calls pass model, effort and profile; probe profile named; matrix date current ($(printf '%s\n' "$exec_out" | head -n 1))"
else
  echo "== dispatch, probe profile or matrix date rule broken:"; printf '%s\n' "$exec_out" | sed 's/^/   /'; fail=1
fi
# 0.25.2 profile rows and wording: each must stay in its file.
for check in \
  "pr-reviewer/references/execution-profiles.md|| Fixer on security-sensitive files, conflicts included | none | deep |the reviewer's profile names the security-sensitive fixer row at deep" \
  "pr-fixer/references/execution-profiles.md|| Any lane on a security-sensitive file | deep, never lowered |the fixer runs security-sensitive files at deep" \
  "pr-fixer/references/execution-profiles.md|only when a person set \`PUSH_GUARD_ALLOW_SENSITIVE\`|the deep row does not loosen the conflict escalation" \
  "pr-fixer/SKILL.md|Pass \`model\` and \`effort\` on every dispatch call, never inherit|the fixer passes model and effort explicitly" \
  "pr-reviewer/references/harness-loop.md|Every dispatch of a skill passes \`model\`, \`effort\` and a profile on the call, never inherited|the review loop passes model, effort and profile when it dispatches a skill" \
  "pr-fixer/references/conflict-orchestration.md|| The file is security-sensitive (|the conflict's tier ladder scores a security-sensitive file deep" \
  "pr-reviewer/references/execution-profiles.md|## Read-only probe profile|the reviewer's profile defines the read-only probe profile" \
  "pr-fixer/references/execution-profiles.md|## Read-only probe profile|the fixer's profile defines the read-only probe profile" \
  "pr-reviewer/references/execution-profiles.md|## Orchestrator tier|the reviewer's profile states the orchestrator's floor" \
  "pr-reviewer/SKILL.md|If the session model is below the \`standard\` tier|the start line says when the session model is below standard" \
  "pr-reviewer/references/progress-and-notifications.md|Orchestrator below standard:|the start line template names the orchestrator substitution" \
  "pr-reviewer/references/pr-protocol.md|https://docs.github.com/en/get-started/writing-on-github/getting-started-with-writing-and-formatting-on-github/basic-writing-and-formatting-syntax|the alert and emoji rule cites GitHub's syntax page" \
  "pr-reviewer/references/pr-protocol.md|https://docs.github.com/en/communities/moderating-comments-and-conversations/managing-disruptive-comments|the hide rule cites GitHub's moderation page" \
  "pr-reviewer/references/pr-protocol.md|https://docs.github.com/en/rest/guides/using-the-rest-api-to-interact-with-checks|the check-run decision cites GitHub's checks guide" \
  "pr-reviewer/references/pr-protocol.md|https://docs.github.com/en/rest/using-the-rest-api/best-practices-for-using-the-rest-api|the serial-posting rule cites GitHub's REST practices" \
  "pr-reviewer/references/pr-protocol.md|https://docs.github.com/en/rest/using-the-rest-api/rate-limits-for-the-rest-api|the serial-posting rule cites GitHub's content limits"; do
  rel="${check%%|*}"; rest="${check#*|}"; phrase="${rest%|*}"; why="${rest##*|}"
  grep -qF -- "$phrase" "$ROOT/.agents/skills/$rel" \
    && echo "== $why" || { echo "== MISSING from $rel: $why"; fail=1; }
done
# The base-copy command conflicts.md gives for a tracked skill folder is run, not only read: in a repository
# whose head rewrites the scanner, it must still extract the base branch's copy (PR 170 N1).
if python3 -I - "$ROOT/.agents/skills/pr-fixer/references/conflicts.md" <<'PY'
import os, re, subprocess, sys, tempfile
m = re.search(r'`(d=\$\(mktemp -d\); git archive[^`]*)`', open(sys.argv[1], encoding="utf-8").read())
if not m:
    sys.exit(2)
cmd = " ".join(m[1].split()).replace("<base>", "main") + '; st=$?; cat "$d/.agents/skills/s"; rm -rf "$d"; exit $st'
env = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
env.update(GIT_AUTHOR_NAME="t", GIT_AUTHOR_EMAIL="t@t", GIT_COMMITTER_NAME="t",
           GIT_COMMITTER_EMAIL="t@t", GIT_CONFIG_GLOBAL="/dev/null", GIT_CONFIG_NOSYSTEM="1")
with tempfile.TemporaryDirectory() as repo:
    def git(*a):
        subprocess.run(("git", "-C", repo) + a, check=True, env=env, stdout=subprocess.DEVNULL)
    def commit(text):
        with open(os.path.join(repo, ".agents/skills/s"), "w") as f:
            f.write(text)
        git("add", ".")
        git("commit", "-qm", text)
    os.makedirs(os.path.join(repo, ".agents/skills"))
    git("init", "-q")
    commit("base")
    git("update-ref", "refs/remotes/origin/main", "HEAD")
    commit("head")
    r = subprocess.run(["bash", "-c", cmd], cwd=repo, env=env, capture_output=True, text=True)
sys.exit(0 if r.returncode == 0 and r.stdout == "base" else 1)
PY
then echo "== conflicts.md: the base-copy command extracts the base branch's scanner"
elif [ $? = 2 ]; then echo "== conflicts.md: the base-copy command (d=\$(mktemp -d); git archive ...) is MISSING"; fail=1
else echo "== conflicts.md: the base-copy command does NOT extract the base branch's copy"; fail=1
fi
# One version for both skills: VERSION, each SKILL.md metadata.version and the newest CHANGELOG entry.
v_root="$(tr -d '[:space:]' < "$ROOT/VERSION")"
v_rev="$("$ROOT/.agents/skills/pr-reviewer/scripts/check-version.sh" --installed)"
v_fix="$("$ROOT/.agents/skills/pr-fixer/scripts/check-version.sh" --installed)"
v_log="$(grep -m1 -E '^## \[?[0-9]+\.[0-9]+\.[0-9]+' "$ROOT/CHANGELOG.md" | grep -Eo '[0-9]+\.[0-9]+\.[0-9]+')"
if [ -n "$v_root" ] && [ "$v_root" = "$v_rev" ] && [ "$v_root" = "$v_fix" ] && [ "$v_root" = "$v_log" ]; then
  echo "== versions agree ($v_root)"
else
  echo "== versions DIFFER: VERSION=$v_root pr-reviewer=$v_rev pr-fixer=$v_fix CHANGELOG=$v_log"; fail=1
fi
# Every script that ships in both skills must be byte-identical: the suites above run them from the
# reviewer's copy only. The list is found, not written down, so a new shared script is covered too.
n_shared=0
for f in "$ROOT"/.agents/skills/pr-reviewer/scripts/*; do
  [ -f "$f" ] || continue; b="$(basename "$f")"; g="$ROOT/.agents/skills/pr-fixer/scripts/$b"
  [ -e "$g" ] || continue; n_shared=$((n_shared + 1))
  cmp -s "$f" "$g" || { echo "== scripts/$b DIFFERS between the skills"; fail=1; }
done
[ "$n_shared" -ge 6 ] && echo "== $n_shared shared scripts checked" || { echo "== only $n_shared shared scripts found; expected at least 6"; fail=1; }
# push-guard.sh check 7 refuses the suppression kinds the reviewer's tool-step.py lists: the two lists must hold the
# same kinds with the same patterns, in the same order (PR 186 N3, PR 189 N3). A JavaScript pattern writes / as \/.
k_rev="$(sed -n '/^SUPPRESSIONS = \[/,/^]/p' "$ROOT/.agents/skills/pr-reviewer/scripts/tool-step.py" \
  | sed -n -e 's/^ *("\([A-Za-z-]*\)", re\.compile(r"\(.*\)", re\.I)),$/\1 i \2/p' -e 's/^ *("\([A-Za-z-]*\)", re\.compile(r"\(.*\)")),$/\1 - \2/p')"
k_fix="$(sed -n '/^const KINDS = \[/,/^];/p' "$ROOT/.agents/skills/pr-fixer/scripts/push-guard.sh" \
  | sed -n -e 's/^ *\["\([A-Za-z-]*\)", \/\(.*\)\/i\],$/\1 i \2/p' -e 's/^ *\["\([A-Za-z-]*\)", \/\(.*\)\/\],$/\1 - \2/p' | sed 's,\\/,/,g')"
k_n="$(printf '%s\n' "$k_rev" | grep -c .)"
if [ "$k_n" -ge 12 ] && [ "$k_rev" = "$k_fix" ]; then echo "== suppression kinds and patterns agree ($k_n)"
else echo "== suppression kinds or patterns DIFFER (tool-step.py <, push-guard.sh >):"; diff <(printf '%s\n' "$k_rev") <(printf '%s\n' "$k_fix"); fail=1; fi
# advisories.py names a manifest GitHub gave no answer for, so it must know every file path-floor.sh calls a manifest.
mf() { sed -n -e '/^MANIFESTS = {/,/}$/p' -e '/fullmatch(r"requirements/p' -e '/endswith((".gemspec"/p' "$ROOT/.agents/skills/pr-reviewer/scripts/$1" | grep -oE '"[^"]+"'; }
if [ "$(mf path-floor.sh | grep -c .)" -ge 40 ] && [ "$(mf path-floor.sh)" = "$(mf advisories.py)" ]; then echo "== manifest names agree"
else echo "== manifest names DIFFER (path-floor.sh <, advisories.py >):"; diff <(mf path-floor.sh) <(mf advisories.py); fail=1; fi
# Shared reference files and the gate template ship in both skills and must stay identical.
for f in references/pr-protocol.md references/harness-matrix.md references/harness-loop.md templates/review-gate.yml; do
  cmp -s "$ROOT/.agents/skills/pr-reviewer/$f" "$ROOT/.agents/skills/pr-fixer/$f" \
    && echo "== $f identical" || { echo "== $f DIFFERS between the skills"; fail=1; }
done
# Each skill's improvements catalog (pr-fixer and pr-reviewer) has a Counts section that must agree
# with its tables: 100 rows, each Target one of
# SKILL, reference, shipped or backlog, the SKILL, shipped and backlog item lists equal to the rows
# with that Target, and the reference count equal to the rest.
# Every row is counted before the dict is built, so a repeated item number fails even when the copy
# has the same Target, and a shipped Target must name a path (`shipped: <path>`), not stand bare: a word on each side
# of a slash, naming a file or folder under that catalog's own skill folder (.agents/skills/<skill>/) or the
# repository's root (PR 86 N6). The path is the cell's first token: `scripts/review-cycle.sh export-sarif` names
# scripts/review-cycle.sh. The python takes the catalog, the root and the skill folder relative to the root.
# read, not $(cat <<...): bash 3.2 cannot parse a heredoc like this one inside $( ).
IFS= read -r -d '' cat_py <<'PY' || :
import collections, os, re, sys
skill_dir = sys.argv[3]
text = open(sys.argv[1], encoding="utf-8").read()
found = [(int(m.group(1)), m.group(2).strip())
         for m in re.finditer(r"^\| (\d+) \|.*\| ([^|]*?) \|\s*$", text, re.M)]
bad = ["item %d appears %d times" % (n, c)
       for n, c in sorted(collections.Counter(n for n, _ in found).items()) if c > 1]
rows, nopath = {}, set()
for n, t in found:
    p = re.match(r"shipped: `?([\w.-]*\w[\w.-]*/[\w./-]*\w[\w./-]*)", t)
    if t.startswith("shipped") and not p:
        bad.append("item %d Target %r: shipped needs 'shipped: <path>'" % (n, t)); nopath.add(n)
    elif p and ".." in p.group(1).split("/"):
        bad.append("item %d Target %r: %s has a '..' segment" % (n, t, p.group(1))); nopath.add(n)
    elif p and not any(os.path.exists(os.path.join(sys.argv[2], d, p.group(1))) for d in (skill_dir, "")):
        bad.append("item %d Target %r: %s is not under %s/ or the root" % (n, t, p.group(1), skill_dir)); nopath.add(n)
    rows[n] = "shipped" if t.startswith("shipped: ") and n not in nopath else t
got = {k: sorted(n for n, t in rows.items() if t == k) for k in ("SKILL", "reference", "shipped", "backlog")}
bad += ["%d rows, not items 1-100" % len(rows)] if sorted(rows) != list(range(1, 101)) else []
bad += ["item %d Target %r" % (n, t) for n, t in sorted(rows.items()) if t not in got and n not in nopath]
counts = text.split("## Counts", 1)[-1].split("\n## ", 1)[0]
for k, label in (("SKILL", "SKILL (lean body)"), ("shipped", "shipped (formerly backlog)"), ("backlog", "backlog")):
    m = re.search(r"^- %s: (none|items ([\d, ]+) \((\d+)\))\." % re.escape(label), counts, re.M)
    said = [] if m and m.group(1) == "none" else [int(x) for x in m.group(2).split(",")] if m else None
    if said is None or (m.group(3) and int(m.group(3)) != len(said)) or said != got[k]:
        bad.append("%s: counts line says %s, the tables have %s" % (k, m.group(1) if m else "nothing", got[k]))
m = re.search(r"^- reference: the remaining (\d+)\.", counts, re.M)
if not m or int(m.group(1)) != len(got["reference"]):
    bad.append("reference: counts line says %s, the tables have %d" % (m.group(1) if m else "nothing", len(got["reference"])))
print("; ".join(bad) or " ".join("%s %d" % (k, len(v)) for k, v in got.items()))
sys.exit(1 if bad else 0)
PY
for cat_skill in pr-fixer pr-reviewer; do
if cat_out="$(python3 -I -c "$cat_py" "$ROOT/.agents/skills/$cat_skill/references/improvements-catalog.md" "$ROOT" ".agents/skills/$cat_skill")"; then
  echo "== $cat_skill catalog counts match its Target column ($cat_out)"
else
  echo "== $cat_skill catalog counts DISAGREE with its Target column: $cat_out"; fail=1
fi
done
# Bad fixture (PR 95 N2): a shipped path with a '..' segment resolves outside the skill folder, so the
# check must name it even though os.path.exists would follow it.
dd_dir="$(mktemp -d)"
printf '| 1 | x | y | z | shipped: `references/../SKILL.md` |\n' > "$dd_dir/catalog.md"
if dd_out="$(python3 -I -c "$cat_py" "$dd_dir/catalog.md" "$ROOT" ".agents/skills/pr-reviewer" 2>&1)"; then
  echo "== catalog check ACCEPTS a shipped path with a '..' segment"; fail=1
elif printf '%s' "$dd_out" | grep -q "has a '..' segment"; then
  echo "== catalog check rejects a shipped path with a '..' segment"
else
  echo "== catalog check failed the '..' fixture for another reason: $dd_out"; fail=1
fi
rm -rf "$dd_dir"
# PR 93 N3: row 64 says no step uploads the SARIF file; a workflow that does must change the row first.
if grep -q 'no step uploads it' "$ROOT/.agents/skills/pr-reviewer/references/improvements-catalog.md" \
   && grep -lE 'upload-sarif' "$ROOT"/.github/workflows/*.yml >/dev/null 2>&1; then
  echo "== a workflow uploads SARIF but catalog row 64 still says no step does:"
  grep -lE 'upload-sarif' "$ROOT"/.github/workflows/*.yml; fail=1
else
  echo "== catalog row 64 agrees with the workflows on SARIF upload"
fi
# A conflict run executes the project's build, tests and lockfile regeneration on the pull request's code,
# so `review-cycle.sh fix` (the fork and collaborator guard) must run before its first write on every
# pull request, reviewed or not. Its text may not make that step conditional or skippable.
mrg_skill="$ROOT/.agents/skills/pr-fixer/SKILL.md"; mrg_conf="$ROOT/.agents/skills/pr-fixer/references/conflicts.md"
mrg_bad="$(grep -nE 'no cycle to take|Take the cycle when the review owes one|only when a verdict is owed|when a verdict is owed or present' "$mrg_skill" "$mrg_conf")"
if [ -z "$mrg_bad" ] \
   && grep -qE '^1\. \*\*Guard first\*\*: `scripts/review-cycle\.sh fix <pr>` before the merge' "$mrg_skill" \
   && grep -qE '^1\. `scripts/review-cycle\.sh fix <pr>` on every pull request' "$mrg_conf"; then
  echo "== pr-fixer runs review-cycle.sh fix before a conflict merge on every pull request"
else
  echo "== pr-fixer may skip review-cycle.sh fix before a conflict merge:"; printf '%s\n' "$mrg_bad"; fail=1
fi
# `review-cycle.sh fix` with no number reads the pull request of the checked-out branch (pr-json.py
# calls `gh pr view` with none), so the guard can pass for a PR other than the one being worked on.
# One mechanical rule over every Markdown file of both skills, descriptive mentions included:
# each occurrence carries the `<pr>` argument. Checked per occurrence, not per line, with a floor so
# a wrong path cannot pass with nothing found.
fix_all="$(cd "$ROOT" && grep -rnoE 'review-cycle\.sh fix.{0,5}' --include='*.md' .agents/skills || true)"
n_fix="$(printf '%s\n' "$fix_all" | grep -c 'review-cycle' || true)"
fix_bad="$(printf '%s\n' "$fix_all" | grep 'review-cycle' | grep -vE 'review-cycle\.sh fix <pr>' || true)"
if [ "$n_fix" -ge 10 ] && [ -z "$fix_bad" ]; then
  echo "== review-cycle.sh fix names the pull request in all $n_fix mentions in the skills"
else
  echo "== review-cycle.sh fix without a pull request number ($n_fix mentions found, at least 10 expected):"
  printf '%s\n' "$fix_bad"; fail=1
fi
# The loop setup reads the REVIEW_BLOCK_AT repository variable. gh prints a 404 body on stdout and
# exits 1, so the setup must take a value only on exit 0, read a 404 as unset (critical), and stop on
# any other failure. The setup lines are taken from harness-loop.md and run against a stub gh.
rba_src="$(awk '/^rba_err=/{on=1} on{print} on&&/^rm -f "\$rba_err"/{exit}' \
  "$ROOT/.agents/skills/pr-reviewer/references/harness-loop.md")"
mkdir -p "$OUT/rba-bin"
cat >"$OUT/rba-bin/gh" <<'STUB'
#!/usr/bin/env bash
case "$RBA_MODE" in
  set) echo warning ;;
  404) echo '{"message":"Not Found","status":"404"}'; echo 'gh: Not Found (HTTP 404)' >&2; exit 1 ;;
  403) echo '{"message":"Resource not accessible by integration","status":"403"}'
       echo 'gh: Resource not accessible by integration (HTTP 403)' >&2; exit 1 ;;
esac
STUB
chmod +x "$OUT/rba-bin/gh"
rba_run() { RBA_MODE="$1" PATH="$OUT/rba-bin:$PATH" bash -c "$rba_src"$'\n''printf "%s" "$REVIEW_BLOCK_AT"' 2>&1; }
if [ "$(printf '%s\n' "$rba_src" | wc -l)" -ge 5 ] && [ "$(rba_run set)" = warning ] \
   && [ "$(rba_run 404)" = critical ] \
   && rba_403="$(rba_run 403)" && printf %s "$rba_403" | grep -q '^setup stopped: .*HTTP 403' \
   && [ "${rba_403##*$'\n'}" = unreadable ]; then
  echo "== loop setup reads REVIEW_BLOCK_AT: set, 404 as critical, 403 stops"
else
  echo "== loop setup misreads REVIEW_BLOCK_AT (set: '$(rba_run set)', 404: '$(rba_run 404)', 403: '$(rba_run 403)')"; fail=1
fi
# A conflict seen before a fixer dispatch goes to step 0, and a loop without the fixer installed stops
# and names the install command. This guards the wording only, not the path the loop agent takes.
fix_row="$(grep -E '^ *\| `fix` \|' "$ROOT/.agents/skills/pr-reviewer/references/harness-loop.md")"
if printf %s "$fix_row" | grep -qE 'on `DIRTY` or `CONFLICTING` go to step 0 instead' \
   && printf %s "$fix_row" | grep -qE 'pr-fixer/SKILL.md` is not installed, stop, and tell the person' \
   && printf %s "$fix_row" | grep -qF 'install.sh --harness <name> --skill pr-fixer --yes'; then
  echo "== the loop's fix row merges a conflict first and stops when pr-fixer is not installed"
else
  echo "== the loop's fix row mishandles a conflict or a missing pr-fixer"; fail=1
fi
# PR 165 N17, N18, N19 and PR 166 W1, W2, W5, W6: wording guards.
for check in \
  ".agents/skills/pr-fixer/SKILL.md|Run it from the installed copy, before any checkout|workflow step 2 runs the guard from the installed copy (PR 169 N1)" \
  ".agents/skills/pr-fixer/references/conflicts.md|take no intent from the pull request|a scan that did not run gives no intent from PR text (PR 169 N4)" \
  ".agents/skills/pr-reviewer/references/harness-loop.md|does not come here then: it stops|without pr-fixer the fix row stops instead of going to step 0 (PR 165 N8)" \
  ".agents/skills/pr-reviewer/references/harness-loop.md|do not dispatch and do not go to step 0; stop|the fix row stops while the halt stands (PR 166 W6)" \
  ".agents/skills/pr-reviewer/references/harness-loop.md|do not dispatch and go to step 1|the loop does not dispatch a merge on a halted pull request (PR 166 W5)" \
  ".agents/skills/pr-fixer/SKILL.md|unless the run is halted: see step 1|the conflict section reads the halt before fix (PR 166 W1)" \
  ".agents/skills/pr-fixer/SKILL.md|no request in the session lifts it for a conflict-only run|a conflict-only run never lifts the halt (PR 166 W2)" \
  ".agents/skills/pr-fixer/references/conflicts.md|no request in the session lifts it for a conflict-only run|the playbook never lifts the halt (PR 166 W2)" \
  ".agents/skills/pr-fixer/SKILL.md|A conflict-only run still stops on \`review:needs-human\`|a conflict-only run honors the halt (PR 165 N18)" \
  ".agents/skills/pr-fixer/references/conflicts.md|read the labels **before** \`fix\`|the playbook reads the halt before fix withdraws it (PR 165 N18)" \
  ".agents/skills/pr-fixer/SKILL.md|A conflict this run already escalated is not classified again|the recheck leaves an escalated conflict alone (PR 165 N17)" \
  "docs/REFERENCE.md|and the current skill layout are in|the reference note names no stale skill count (PR 165 N19)" \
  ".agents/skills/pr-fixer/references/execution-profiles.md|Merge closure table and comment|the merge closure has a tier (pr-merge-fixer parity)" \
  ".agents/skills/pr-fixer/references/conflicts.md|A review declared not independent is not an|the merge writer never offers a review declared not independent (pr-merge-fixer parity)" \
  ".agents/skills/pr-fixer/references/conflicts.md|and that a new session can|a new session runs the owed pass after a merge (pr-merge-fixer parity)" \
  ".agents/skills/pr-fixer/references/conflicts.md|it would leave|not running start without a fresh agent says why (pr-merge-fixer parity)" \
  ".agents/skills/pr-fixer/references/conflicts.md|a stopped line that names each escalated file|an escalation's stopped line names files and classes (pr-merge-fixer parity)" \
  ".agents/skills/pr-fixer/references/conflicts.md|escalated <e> of <k> conflicted files (<path> <class>|the Announce table has the escalated line (pr-merge-fixer parity)" \
  ".agents/skills/pr-fixer/references/conflicts.md|first visible line of the merge closure comment|the merge finish line opens the merge closure (pr-merge-fixer parity)" \
  ".agents/skills/pr-fixer/references/conflicts.md|so there is nothing to abort|a fix refusal leaves nothing to abort (pr-merge-fixer parity)" \
  ".agents/skills/pr-fixer/references/conflicts.md|with \`[REDACTED]\` and screen again|the merge closure redacts and screens again (pr-merge-fixer parity)" \
  ".agents/skills/pr-fixer/SKILL.md|the next reviewer pass is stated as owed, never as done, and the review loop|key check: the pass after a merge is owed and the loop restarts (pr-merge-fixer parity)" \
  ".agents/skills/pr-fixer/SKILL.md|loop when a person invoked the skill directly, also when the run stopped after the push|key check: who restarts the loop after a merge (pr-merge-fixer parity)" \
  ".agents/skills/pr-fixer/SKILL.md|never another unit's reasoning: a unit that carries another unit's reasoning merges the wrong thing|a unit brief carries no other unit's reasoning (pr-merge-fixer parity)" \
  ".agents/skills/pr-fixer/references/conflict-orchestration.md|units of the merge one after another in one agent, deepest first|without per-subagent control, a merge's units run deepest first (pr-merge-fixer parity)" \
  ".agents/skills/pr-fixer/references/execution-profiles.md|in the workflow's order (a conflict first)|without per-subagent control, lanes keep the workflow order (PR 179 W1)" \
  ".agents/skills/pr-fixer/references/execution-profiles.md|within one merge, run its units deepest first|without per-subagent control, a merge's units run deepest first (pr-merge-fixer parity)" \
  ".agents/skills/pr-fixer/references/harness-loop.md|After a merge this context wrote, only a new|the loop never offers a non-independent review of its own merge (PR 179 N2)" \
  ".agents/skills/pr-fixer/references/harness-loop.md|## Sweep: every open pull request|a bare invocation sweeps every open pull request (sweep)" \
  ".agents/skills/pr-fixer/references/harness-loop.md|or asks to review or fix|the sweep is a trigger of the loop (sweep)" \
  ".agents/skills/pr-fixer/references/harness-loop.md|maintainer edits or not, and a halted pull request|every fork is skipped by the sweep (PR 180 W2)" \
  ".agents/skills/pr-fixer/references/harness-loop.md|so one bare invocation is bounded by that cap times the budget|the sweep as a whole is bounded (PR 180 N5)" \
  ".agents/skills/pr-fixer/references/harness-loop.md|A conflict goes to step 0 as soon as it is seen|a conflict is resolved as soon as the sweep sees it (sweep)" \
  ".agents/skills/pr-fixer/references/harness-loop.md|Every script call names the number|no sweep call falls back to the checked-out branch (sweep)" \
  ".agents/skills/pr-fixer/references/harness-loop.md|that skip does not apply in a sweep|a draft listed by the sweep is worked (sweep)" \
  ".agents/skills/pr-fixer/references/harness-loop.md|A harness with no fresh sub-agent runs no sweep|the sweep never reviews its own merge (sweep)" \
  ".agents/skills/pr-fixer/references/harness-loop.md|An escalation or a stop ends the loop of that pull request only; the sweep goes on to the next|an escalation stops one pull request, not the sweep (sweep)" \
  ".agents/skills/pr-fixer/references/harness-loop.md|never works a pull request it|a skipped pull request is never worked (sweep)" \
  ".agents/skills/pr-fixer/SKILL.md|Invoked with no pull request number (a bare|a bare /pr-fixer is the sweep (sweep)" \
  ".agents/skills/pr-fixer/SKILL.md|Bare invocation: the sweep covered every open pull request|key check for the sweep (sweep)" \
  ".agents/skills/pr-reviewer/SKILL.md|Invoked with no target at all (a bare|a bare /pr-reviewer is the sweep (sweep)" \
  ".agents/skills/pr-reviewer/SKILL.md|at all is the sweep of every open pull request (\"When to Use\"), never the checked-out branch alone|step 0 resolves no target to the sweep (sweep)" \
  ".agents/skills/pr-fixer/references/conflicts.md|Never merge the base|a bare run never merges into the checked-out branch (sweep)" \
  ".agents/skills/pr-fixer/references/trigger-and-handoff.md|A person invokes it with no pull request number|fixer trigger for the sweep (sweep)" \
  ".agents/skills/pr-reviewer/references/trigger-and-handoff.md|A person invokes either skill with no pull request number|reviewer trigger for the sweep (sweep)"; do
  rel="${check%%|*}"; rest="${check#*|}"; phrase="${rest%%|*}"; why="${rest#*|}"
  grep -qF "$phrase" "$ROOT/$rel" && echo "== $why" || { echo "== MISSING from $rel: $why"; fail=1; }
done
# A conflict merged inside a fix cycle gets the commit-message scan too, and an escalation there stops the loop.
if printf %s "$fix_row" | grep -qF -- '--commits origin/<base> <head sha>' \
   && printf %s "$fix_row" | grep -qF 'do not go to step 2' \
   && printf %s "$fix_row" | grep -qF 'merge closure says `escalated=` above 0' \
   && grep -qF 'or the brief carries no commit-message scan' <(tr '\n' ' ' <"$ROOT/.agents/skills/pr-fixer/references/conflicts.md" | tr -s ' ') \
   && grep -qF 'When `.agents/skills/pr-fixer/SKILL.md` is not installed, say so once' "$ROOT/.agents/skills/pr-reviewer/references/harness-loop.md"; then
  echo "== the fix row scans commit messages and stops on an escalated conflict"
else
  echo "== the fix row MISSING the commit-message scan or the stop on an escalated conflict"; fail=1
fi
# A conflict run reads the PR text and commit messages for intent, so step 0 scans them for hidden
# text and passes the hits in its brief, and the run never takes flagged text as evidence.
step0="$(awk '/^0\. \*\*Conflicts first/{on=1} on&&/^1\. \*\*Read the state/{exit} on{print}' \
  "$ROOT/.agents/skills/pr-reviewer/references/harness-loop.md")"
if printf %s "$step0" | grep -q 'scan-hidden.py --pr <pr>' \
   && printf %s "$step0" | grep -q 'Hidden-content hits: <hidden.json' \
   && grep -q 'never evidence of intent' "$ROOT/.agents/skills/pr-fixer/references/conflicts.md"; then
  echo "== step 0 passes hidden-content hits to the conflict run, which never takes flagged text as intent"
else
  echo "== step 0 or the conflict run does not handle hidden-content hits"; fail=1
fi
cmp -s "$ROOT/.agents/skills/pr-reviewer/templates/review-gate.yml" "$ROOT/.github/workflows/review-gate.yml" \
  && echo "== review-gate.yml matches its template" || { echo "== review-gate.yml DIFFERS from its template"; fail=1; }
# suite-check.yml runs the pull request's own code (PR 87 N4). That is safe only while its one trigger is pull_request
# (never pull_request_target or workflow_run), its token is contents: read and nothing more (one permissions block,
# none per job), and every checkout drops the token (persist-credentials: false). push-guard keeps a fixer out of
# workflows; this keeps a later edit by anyone from loosening them unseen. Comment lines are not read, and a form this
# check does not parse (an inline `on:` list, for example) fails it. The parser below (PR 87 W1) accepts only lines of
# the form `indent [- ]plain-key: value`, so a quoted key, a space before the colon, a flow mapping, an anchor or a
# block scalar fails it; it reads each `- ` step by indent, and a step whose uses names actions/checkout (quoted or
# not, any case) must hold exactly one persist-credentials: false directly under its own with:.
# A parser of the raw text can be outrun by YAML itself (PR 87 W2: an escape in a double-quoted value, a single-quoted
# value left open over later lines), so the first line of defence is a pin: the workflow must match the sha256 below
# byte for byte. Any edit to it, a whitespace-only one included, fails here until the pin is updated in the same pull
# request, which a reviewer then sees in the diff. That a harmless edit fails is intended. The parser stays as the
# second line of defence and, since W2, also fails on any backslash in a value and on any quoted value that does not
# close on its own line (one quoted token, with no inner quote of its kind, then at most a comment).
sc_pin=d72298283d66d2ab0905727c900fe7407eec78d1364575711bccb683f5bdbec0
sc_sum="$(sha256 "$ROOT/.github/workflows/suite-check.yml" 2>/dev/null | cut -d' ' -f1)"
if [ -n "$sc_sum" ] && [ "$sc_sum" = "$sc_pin" ]; then
  echo "== suite-check.yml matches the sha256 pinned in tests/run-all.sh"
else
  echo "== suite-check.yml DIFFERS from the sha256 pinned in tests/run-all.sh (now '${sc_sum}'): review the edit, then update the pin in the same pull request"; fail=1
fi
sc="$(grep -v '^[[:space:]]*#' "$ROOT/.github/workflows/suite-check.yml" 2>/dev/null)"
sc_on="$(printf '%s\n' "$sc" | awk '/^on:/{on=1;next} on&&/^[^[:space:]]/{exit} on&&/^  [^[:space:]]/{print}')"
sc_perm="$(printf '%s\n' "$sc" | awk '/^permissions:/{on=1;next} on&&/^[^[:space:]]/{exit} on&&/[^[:space:]]/{print}')"
sc_co="$(printf '%s\n' "$sc" | grep -cE 'uses:[[:space:]]*actions/checkout@')"
sc_pc="$(printf '%s\n' "$sc" | grep -cE '^[[:space:]]*persist-credentials:[[:space:]]*false[[:space:]]*$')"
sc_py=1
python3 -I - "$ROOT/.github/workflows/suite-check.yml" >/dev/null 2>&1 <<'PY' && sc_py=0
import re, sys
try:
    lines = open(sys.argv[1], encoding="utf-8").read().split("\n")
except Exception:
    sys.exit(1)
shape = re.compile(r"( *)(- )?([A-Za-z0-9_-]+):(?: (.*))?$")
rows = []  # (indent, dash, key column, key, value, line lowercased)
for raw in lines:
    if not raw.strip() or raw.lstrip(" ").startswith("#"):
        continue
    m = shape.match(raw)
    if not m:
        sys.exit(1)
    ind, dash, key, val = len(m.group(1)), m.group(2) is not None, m.group(3), (m.group(4) or "").strip()
    if val[:1] in ("{", "&", "*", "|", ">", "!") or (val[:1] == "[" and key != "types"):
        sys.exit(1)
    if "\\" in val:  # PR 87 W2: YAML decodes escapes in a double-quoted value; the raw text is not the value
        sys.exit(1)
    if val[:1] in ("'", '"'):  # PR 87 W2: a quote left open swallows the lines below it
        close = val.find(val[0], 1)
        if close < 0 or not re.fullmatch(r"(\s+#.*)?", val[close + 1:]):
            sys.exit(1)
    rows.append((ind, dash, ind + 2 if dash else ind, key, val, raw.lower()))
top = [r[3] for r in rows if r[2] == 0]
perms = [r for r in rows if r[3] == "permissions"]
if len(top) != len(set(top)) or len(perms) != 1 or perms[0][2] != 0 or perms[0][4] != "":
    sys.exit(1)
def end(i):  # the row after the step that starts at row i
    j = i + 1
    while j < len(rows) and rows[j][0] > rows[i][0]:
        j += 1
    return j
checkouts = set()
for n, r in enumerate(rows):
    if "actions/checkout" not in r[5]:
        continue
    starts = [i for i in range(n + 1) if rows[i][1] and n < end(i)]
    if not starts:
        sys.exit(1)
    s = starts[-1]
    if r[3] != "uses" or r[2] != rows[s][2] or (r[1] and n != s):
        sys.exit(1)
    if not re.sub(r"\s+#.*$", "", r[4]).strip("\"'").lower().startswith("actions/checkout@"):
        sys.exit(1)
    checkouts.add(s)
for s in checkouts:
    k, e = rows[s][2], end(s)
    withs = [i for i in range(s, e) if rows[i][2] == k and rows[i][3] == "with" and not rows[i][1]]
    if [rows[i][3] for i in range(s + 1, e) if rows[i][2] == k].count("with") != 1 or len(withs) != 1 or rows[withs[0]][4]:
        sys.exit(1)
    w = withs[0]
    kids = []
    for i in range(w + 1, e):
        if rows[i][0] <= k:
            break
        kids.append(rows[i])
    pc = [x for x in kids if x[3] == "persist-credentials"]
    allpc = [i for i in range(s, e) if rows[i][3] == "persist-credentials"]
    if not kids or len(pc) != 1 or len(allpc) != 1 or pc[0][4] != "false" or pc[0][0] != kids[0][0]:
        sys.exit(1)
sys.exit(0 if checkouts else 1)
PY
if [ -n "$sc" ] && [ "$sc_on" = "  pull_request:" ] && [ "$sc_perm" = "  contents: read" ] \
   && [ "$(printf '%s\n' "$sc" | grep -cE "(^|[[:space:]{,])[\"']?permissions[\"']?[[:space:]]*:")" = 1 ] \
   && ! printf '%s\n' "$sc" | grep -qE 'pull_request_target|workflow_run|persist-credentials:[[:space:]]*[^f[:space:]]' \
   && [ "$sc_co" -ge 1 ] && [ "$sc_pc" = "$sc_co" ] && [ "$sc_py" = 0 ]; then
  echo "== suite-check.yml: pull_request only, contents: read only, persist-credentials: false on every checkout"
else
  echo "== suite-check.yml is not pull_request only, contents: read only, with persist-credentials: false on every checkout"; fail=1
fi
# The model-key scan runs here, last: see model_key_scan, defined near the top.
model_key_scan
# Only a green full run is written to the cache (see the cache note above), and only when the tree is still the one
# the key was taken from: a file changed during the run would otherwise be recorded as passed without being run.
# Such a run says so, so a suite that leaves a file behind does not turn the cache off without a word.
if [ "$fail" = 0 ] && [ -z "${RUN_ONLY:-}" ] && [ -n "${KEY:-}" ] && [ -n "$CACHE_DIR" ]; then
  if [ "$(tree_key)" = "$KEY" ]; then
    if ! { (umask 077; mkdir -p "$CACHE_DIR") 2>/dev/null && cache_root_ok && cache_dir_ok && : >"$CACHE_DIR/$KEY" 2>/dev/null; }; then
      echo "== run-all: the cache folder $CACHE_DIR could not be made or written, or it is not this user's alone, or its cache root is writable by its group or others and has no sticky bit, so this green run is not recorded in the suite cache."
    fi
  else
    echo "== run-all: the tree changed during the run (a suite or an edit touched a file), so this green run is not recorded in the suite cache."
  fi
fi
exit $fail

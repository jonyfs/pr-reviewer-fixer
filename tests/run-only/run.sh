#!/usr/bin/env bash
# The --only filter of tests/run-all.sh (PR 60, W2): a filter that matches no suite exits 1, an empty word exits 2.
# Both refusals come before any suite starts. The rows after them (PR 87 N3, N4) run a copy of the tree whose only
# suite --only starts is a stub, so --only never starts a real suite here, itself included (no recursion). The last rows
# start real suites by hand, in copies, with a `git init` that fails, so each stops at its first repository (PR 207 N1).
set -u
export GH_TOKEN=fake-gh  # a dummy: the real gh, if a fake is ever missing, gets a 401 and writes nothing
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_CONFIG GIT_CONFIG_PARAMETERS GIT_CONFIG_COUNT GIT_QUARANTINE_PATH GIT_REFERENCE_BACKEND  # a git hook sets them, and git would write to its repository
# A nested call from this suite: run-all refuses to start any suite when RUN_ALL_NESTED is set, so even a
# broken refusal cannot start this suite again.
export RUN_ALL_NESTED=1
T="$(cd "$(dirname "$0")" && pwd)"; ROOT="$(cd "$T/../.." && pwd)"
PASS=0; FAIL=0
check() { local name="$1"; shift; if "$@"; then PASS=$((PASS+1)); echo "PASS | $name"; else FAIL=$((FAIL+1)); echo "FAIL | $name"; fi; }
bash "$ROOT/tests/run-all.sh" --only zzz-no-such-suite >/dev/null 2>&1; r=$?
check "a filter that matches no suite exits 1 and runs nothing" [ "$r" = 1 ]
bash "$ROOT/tests/run-all.sh" --only ",x" >/dev/null 2>&1; r=$?
check "an empty word in the filter is refused (exit 2)" [ "$r" = 2 ]

# PR 87 N3: .github/workflows/suite-check.yml runs `run-all.sh --only push-guard` and relies on the checks run-all
# makes after its suites (the shared-script cmp, the model-key scan) running under --only too. The rows run the work
# tree's run-all.sh in a copy of the work tree (git's file list, ignored files left out) whose push-guard suite is a
# stub. The copy lives outside tests/, which the model-key scan reads. RUN_ALL_NESTED is lifted for that one call
# only: the stub is the one suite that --only push-guard starts there.
X="$(mktemp -d "${TMPDIR:-/tmp}/run-only-test.XXXXXX")" || { echo "run-only suite: mktemp failed" >&2; exit 1; }
trap 'rm -rf "$X"' EXIT
export GIT_CEILING_DIRECTORIES="$X"  # TMPDIR may be inside a checkout
mkdir -p "$X/t"
( cd "$ROOT" && git ls-files -z --cached --others --exclude-standard | while IFS= read -r -d '' f; do
    [ -f "$f" ] || continue; mkdir -p "$X/t/$(dirname "$f")" && cp -p "$f" "$X/t/$f"; done )
git -C "$X/t" init -q || exit 1
# The stub says, on one line, which GH_TOKEN and which of git's variables it was given, before it sets its own. The list is
# run-all.sh's own, so a name added there has to be added to HOOK below too (PR 207 N6).
GV="$(sed -n 's/^GITVARS="\(.*\)"$/\1/p' "$ROOT/tests/run-all.sh")"
printf '#!/usr/bin/env bash\ng=""; for v in %s; do [ -z "${!v+x}" ] || g="$g $v"; done\necho "push-guard stub: given GH_TOKEN=${GH_TOKEN-none}; git variables:${g:- none}"\nexport GH_TOKEN=fake-gh\nunset %s\necho "push-guard stub: TOTAL: 1 passed, 0 failed"\n' "$GV" "$GV" >"$X/t/tests/push-guard/run.sh"
# The run is started with no GH_TOKEN, as a person's is, and with every git variable of the list
# (a pre-commit hook here was given GIT_INDEX_FILE and no GIT_DIR, PR 206 N1). They name a repository of its own.
git init -q "$X/hook" || exit 1; HG="$X/hook/.git"
HOOK=(GIT_DIR="$HG" GIT_WORK_TREE="$X/hook" GIT_INDEX_FILE="$HG/index" GIT_COMMON_DIR="$HG" GIT_OBJECT_DIRECTORY="$HG/objects"
      GIT_ALTERNATE_OBJECT_DIRECTORIES="$HG/objects" GIT_CONFIG="$HG/config" GIT_CONFIG_PARAMETERS="'a.b=c'" GIT_CONFIG_COUNT=0
      GIT_QUARANTINE_PATH="$HG/objects" GIT_REFERENCE_BACKEND="files://$HG")
only() { r=0; env -u RUN_ALL_NESTED -u GH_TOKEN "${HOOK[@]}" TEST_TAG="${TEST_TAG:-main}-onlycopy" bash "$X/t/tests/run-all.sh" --only push-guard \
  </dev/null >"$X/out" 2>&1 || r=$?; }
has() { grep -qE -- "$1" "$X/out"; }
# PR 167 W1: a shard value that would run no row is refused, never a pass with nothing run. The exit status is 2.
for bad in 5/4 0/3 -1/3 /3 1/ 2 abc 1/0 2/3/x; do
  for t in push-guard fake-gh; do
    SHARD="$bad" TEST_TAG="${TEST_TAG:-main}-badshard" bash "$ROOT/tests/$t/run.sh" >"$X/out" 2>&1; r=$?
    check "$t: SHARD='$bad' -> exit 2, SHARD named" eval '[ $r = 2 ] && grep -q "SHARD must be i/n" "$X/out"'
  done
done

# The stock bash of macOS is 3.2, which misreads a heredoc inside $( ) and cannot then parse the file at all.
check "/bin/bash parses run-all.sh" /bin/bash -n "$ROOT/tests/run-all.sh"

only
check "--only push-guard, on a clean copy: exit 0, and only the stub suite ran" \
  eval '[ $r = 0 ] && has "^push-guard stub: TOTAL" && [ "$(grep -c "^== push-guard.sh [1-4]/4 .*[0-9]s)$" "$X/out")" = 4 ] && [ "$(grep -c "^== .*[0-9]s)$" "$X/out")" = 4 ]'
check "--only push-guard still runs the shared-script cmp checks (PR 87 N3)" \
  eval 'has "^== [0-9]+ shared scripts checked$" && has "^== references/pr-protocol.md identical$"'
check "--only push-guard still runs the model-key scan (PR 87 N3)" has "^== no model action or provider key in [0-9]+ files"
check "--only push-guard still runs the GH_TOKEN check (PR 205 W4)" has "^== the GH_TOKEN check read [0-9]+ suites$"
check "a suite is given run-all's own dummy, not the one the fakes ask for (PR 205 W4)" \
  eval 'has "^push-guard stub: given GH_TOKEN=run-all-dummy;" && ! has "^push-guard stub: given GH_TOKEN=fake-gh;"'
check "a suite is given none of git's variables, though the run was given all (PR 205 N18, PR 206 N1)" \
  eval 'has "^push-guard stub: given .*; git variables: none$" && ! has "git variables: GIT_"'
check "the run above was given every variable of the list" eval '[ "$(printf "%s\n" "${HOOK[@]%%=*}" | tr "\n" " ")" = "$GV " ]'
check "--only push-guard runs the suite-check.yml check, and the real workflow passes it (PR 87 N4)" \
  has "^== suite-check.yml: pull_request only"
check "the real workflow matches the sha256 pinned in run-all.sh (PR 87 W2)" \
  has "^== suite-check.yml matches the sha256 pinned in tests/run-all.sh$"
G="$X/t/.agents/skills/pr-fixer/scripts/review-cycle.sh"; cp -p "$G" "$X/rc.bak"; printf '#\n' >>"$G"; only
check "--only push-guard, one byte added to the fixer's review-cycle.sh -> exit 1, DIFFERS named (PR 87 N3)" \
  eval '[ $r = 1 ] && has "^== scripts/review-cycle.sh DIFFERS between the skills$"'
cp -p "$X/rc.bak" "$G"
S="$X/t/tests/sweep/run.sh"; cp -p "$S" "$X/sweep.bak"; grep -v '^export GH_TOKEN=' "$X/sweep.bak" >"$S"; only
check "--only push-guard, the token line dropped from another suite -> exit 1, named (PR 205 W4)" \
  eval '[ $r = 1 ] && has "^== tests/sweep/run.sh sets no dummy GH_TOKEN; add the line: export GH_TOKEN=fake-gh$" && ! has "push-guard stub"'
cp -p "$X/sweep.bak" "$S"

# PR 87 N4: suite-check.yml runs the pull request's own code, so run-all holds its trigger, its token scope and the
# checkout's credential setting. Each mutant is written over the copy's workflow, run, then the original put back.
WF="$X/t/.github/workflows/suite-check.yml"; cp -p "$WF" "$X/wf.bak"
mutant() {
  local name="$1"; shift; "$@" <"$X/wf.bak" >"$WF"; only
  check "suite-check.yml mutant, $name -> exit 1 (${mt:-PR 87 N4})" \
    eval '[ $r = 1 ] && has "^== suite-check.yml is not pull_request only" && ! cmp -s "$WF" "$X/wf.bak" \
      && { [ -z "${ml:-}" ] || grep -qF -- "$ml" "$WF"; }'
  cp -p "$X/wf.bak" "$WF"
}
mutant "pull_request_target added as a second trigger" awk '{print} /^  pull_request:$/{print "  pull_request_target:"}'
mutant "workflow_run added as a second trigger" awk '{print} /^  pull_request:$/{print "  workflow_run:"}'
mutant "contents: write" sed 's/^  contents: read$/  contents: write/'
mutant "a second permission (pull-requests: write)" awk '{print} /^  contents: read$/{print "  pull-requests: write"}'
mutant "a job-level permissions block" awk '{print} /^    runs-on:/{print "    permissions: write-all"}'
mutant "persist-credentials: true" sed 's/persist-credentials: false/persist-credentials: true/'
mutant "persist-credentials removed (the default keeps the token)" grep -v 'persist-credentials'
mutant "a second checkout without persist-credentials" awk '{print} /^    steps:$/{print "      - uses: actions/checkout@11d5960a326750d5838078e36cf38b85af677262"}'
# PR 87 W1: forms the line counts of the N4 check let through: a quoted or spaced job-level permissions key, the
# checkout's persist-credentials line moved under another step or under the checkout's env, and a second checkout
# written quoted, in another case, with a quoted key or as a flow mapping.
mt="PR 87 W1"
mutant "a job-level \"permissions\": write-all (quoted key)" \
  awk '{print} /^    runs-on:/{print "    \"permissions\": write-all"}'
mutant "a job-level 'permissions': {contents: write} (quoted key)" \
  awk '{print} /^    runs-on:/{print "    \047permissions\047: {contents: write}"}'
mutant "a job-level permissions : write-all (space before the colon)" \
  awk '{print} /^    runs-on:/{print "    permissions : write-all"}'
mutant "persist-credentials: false moved under a later step that is not a checkout" \
  awk '/^        with:$/||/persist-credentials/{next} {print} END{print "      - uses: some/other@0000000000000000000000000000000000000000"; print "        with:"; print "          persist-credentials: false"}'
mutant "persist-credentials: false under the checkout's env, not its with" sed 's/^        with:$/        env:/'
mutant "a second checkout, uses quoted, without persist-credentials" \
  awk '{print} /^    steps:$/{print "      - uses: \"actions/checkout@11d5960a326750d5838078e36cf38b85af677262\""}'
mutant "a second checkout written Actions/Checkout, without persist-credentials" \
  awk '{print} /^    steps:$/{print "      - uses: Actions/Checkout@11d5960a326750d5838078e36cf38b85af677262"}'
mutant "a second checkout with a quoted uses key, without persist-credentials" \
  awk '{print} /^    steps:$/{print "      - \"uses\": actions/checkout@11d5960a326750d5838078e36cf38b85af677262"}'
mutant "a second checkout as a flow mapping, without persist-credentials" \
  awk '{print} /^    steps:$/{print "      - {uses: actions/checkout@11d5960a326750d5838078e36cf38b85af677262}"}'
# PR 87 W2: YAML decodes escapes in a double-quoted value, so the raw text the parser reads can differ from the
# value a loader sees; and a single-quoted value left open runs on over the lines below it. Each form adds a checkout
# that keeps its token. The escaped lines are appended with printf, never through awk or echo, which would decode the
# backslash themselves; each row also checks that the literal escape reached the mutant file ($ml).
mt="PR 87 W2"
append() { cat; printf '%s\n' "$1"; }
CO_SHA=11d5960a326750d5838078e36cf38b85af677262
ml='\x65' mutant "a second checkout written \"actions/ch\\x65ckout@...\", without persist-credentials" \
  append '      - uses: "actions/ch\x65ckout@'"$CO_SHA"'"'
ml='\u0065' mutant "a second checkout written \"actions/ch\\u0065ckout@...\", without persist-credentials" \
  append '      - uses: "actions/ch\u0065ckout@'"$CO_SHA"'"'
ml='\U00000065' mutant "a second checkout written \"actions/ch\\U00000065ckout@...\", without persist-credentials" \
  append '      - uses: "actions/ch\U00000065ckout@'"$CO_SHA"'"'
ml='\x2f' mutant "a second checkout written \"actions\\x2fcheckout@...\", without persist-credentials" \
  append '      - uses: "actions\x2fcheckout@'"$CO_SHA"'"'
ml="name: 'x" mutant "a single-quoted name opened after the checkout's uses and closed after persist-credentials" \
  awk '{print} /^      - uses: actions\/checkout@/{print "        name: \047x"} /persist-credentials/{print "        y: z\047"}'
mt=""
# The workflow is pinned by its sha256 in run-all.sh (PR 87 W2), so any edit to it fails the suite until the pin is
# updated in the same pull request. The rows below are edits the parser accepts: each must exit 1 on the pin alone,
# with the parser's success line still printed. That a harmless edit fails is intended.
pinned() {
  check "$1 -> exit 1 on the pin alone, the parser still accepts it (PR 87 W2, intended)" \
    eval '[ $r = 1 ] && has "^== suite-check.yml DIFFERS from the sha256 pinned in tests/run-all.sh" \
      && has "^== suite-check.yml: pull_request only" && ! cmp -s "$WF" "$X/wf.bak"'
  cp -p "$X/wf.bak" "$WF"
}
# A checkout step written name, then uses, then with is the same step: the parser accepts it.
awk '/^      - uses: actions\/checkout@/{print "      - name: checkout"; sub(/- uses:/, "  uses:")} {print}' <"$X/wf.bak" >"$WF"; only
pinned "a checkout step written name, uses, with: persist-credentials: false (PR 87 W1)"
awk 'NR==1{print "# pull_request_target, workflow_run and persist-credentials: true are never used here"} {print}' \
  <"$X/wf.bak" >"$WF"; only
pinned "a comment naming pull_request_target, which the parser does not read (PR 87 N4)"
awk '{print} /^name: suite-check$/{print ""}' <"$X/wf.bak" >"$WF"; only
pinned "a whitespace-only edit (an empty line after name:)"
# PR 207 N1: when `git init` fails, a suite whose scratch folder is in the checkout must not work in the checkout. This git
# writes down each `init` and fails the one INITN names (the first, by default).
mkdir -p "$X/noinit"; RG="$(command -v git)"
printf '#!/bin/sh\nfor a in "$@"; do [ "$a" != "init" ] || { echo x >>"%s"; [ "$(wc -l <"%s")" -lt "${INITN:-1}" ] || exit 1; }; done\nexec "%s" "$@"\n' \
  "$X/inits" "$X/inits" "$RG" >"$X/noinit/git"; chmod +x "$X/noinit/git"
# The second copy has a colon in its path, where git finds no ceiling: there the suite itself has to stop (PR 208 W1).
tg() { git -C "$C" -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false "$@"; }
state() { tg rev-parse HEAD; tg symbolic-ref HEAD; tg for-each-ref; tg status --porcelain; tg diff HEAD; cat "$C/.git/config"; }
# stops <suite file> <inits>: started in $C with that git, the suite ends at the init that fails, which is number <inits>, and
# leaves $C as it was. Its TMPDIR is a folder of $C, so what it does there is seen too, and it is left empty (PR 208 N9).
stops() {
  local f="$1" n="$2" run=bash a=(); case "$f" in *.py) run=python3; a=("$C/.agents/skills/pr-reviewer/scripts") ;; esac
  case "$f" in */tool-step/*|*/repro-sandbox/*) a=("$C/.agents/skills/pr-reviewer/scripts") ;; esac
  : >"$X/inits"; mkdir -p "$C/tmp"; S0="$(state)"
  ( cd "$C" && TMPDIR="$C/tmp" PATH="$X/noinit:$PATH" "$run" "$f" ${a[@]+"${a[@]}"} ) >"$X/out" 2>&1; r=$?
  S1="$(state)"; N="$(wc -l <"$X/inits" | tr -d ' ')"
  check "$f, started in ${C##*/} with git-init number $n failing: it stops there, exit 1, the checkout and TMPDIR as they were" \
    eval '[ $r = 1 ] && [ "$N" = "$n" ] && [ "$S0" = "$S1" ] && [ "$(tg status --porcelain | wc -l | tr -d " ")" = 2 ] && [ -z "$(ls -A "$C/tmp")" ] && ! has "TOTAL"'
}
RUNS=(preflight/run.sh merge-integration/run.sh release/run.sh run-cache/run.sh tool-step/run.sh behaviour-diff/run.sh remote-review/run.sh
      context-pack/run.sh context-check/run.sh scan/run.sh fixer-eval/selftest.sh fix-ledger/run.sh scan-hidden/t.py advisories/t.py repro-sandbox/run.sh carry/run.sh)
# Not started here: push-guard is the stub, run-only is this suite, and the first repository of the others comes half a minute or more in.
# run-all.sh reads their lines (the stop check), as it does those of every suite in bash.
NOTRUN=(push-guard/run.sh run-only/run.sh fake-gh/run.sh golden/selftest.sh review-metrics/run.sh)
C="$X/t"; tg add -A; tg commit -qm base; cp -Rp "$X/t" "$X/a:b"
for C in "$X/t" "$X/a:b"; do
  echo "work not committed" >>"$C/README.md"; echo new >"$C/staged.txt"; tg add staged.txt
  for s in "${RUNS[@]}"; do stops "tests/$s" 1; done
  stops tests/proof-check/run.sh 2  # it tries a second form of the command before it stops
  INITN=2 stops tests/fix-ledger/run.sh 2  # its second repository (PR 208 N8)
done
IC="$(sed -n "s/^INITCALL='\(.*\)'\$/\1/p" "$ROOT/tests/run-all.sh")"
( cd "$ROOT" && git ls-files --cached --others --exclude-standard -- tests | grep -E '/(run\.sh|[^/]*selftest\.sh|t\.py)$' \
    | xargs grep -lE -- "$IC|\"init\"" | sed 's,^tests/,,' | sort ) >"$X/have"
printf '%s\n' "${RUNS[@]}" "${NOTRUN[@]}" proof-check/run.sh | sort >"$X/named"
check "every suite that makes a repository is started above, or named as not started (PR 208 N10)" \
  eval '[ -n "$IC" ] && [ -z "$(comm -23 "$X/have" "$X/named")" ]'
echo "TOTAL: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]

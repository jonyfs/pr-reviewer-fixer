#!/usr/bin/env bash
# Drives remote-review.sh offline against a bare repository on disk. Prints pass/fail and exits non-zero on failure.
set -u
export GH_TOKEN=fake-gh  # a dummy: the real gh, if a fake is ever missing, gets a 401 and writes nothing
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_CONFIG GIT_CONFIG_PARAMETERS GIT_CONFIG_COUNT GIT_QUARANTINE_PATH GIT_REFERENCE_BACKEND  # a git hook sets them, and git would write to its repository
T="$(cd "$(dirname "$0")" && pwd)"; ROOT="$(cd "$T/../.." && pwd)"
W="$(mktemp -d "${TMPDIR:-/tmp}/remote-review-test.XXXXXXXX")"; trap 'rm -rf "$W"' EXIT
PASS=0; FAIL=0; ROWS=()
row() { if [ "$2" = ok ]; then PASS=$((PASS+1)); ROWS+=("PASS | $1"); else FAIL=$((FAIL+1)); ROWS+=("FAIL | $1"); fi; }
check() { local n="$1"; shift; if "$@"; then row "$n" ok; else row "$n" bad; fi; }
g() { git -c user.email=t@t -c user.name=t "$@"; }

# A remote "GitHub" repository: main, and a feature branch with one commit.
g init -q -b main "$W/src" || exit 1
(cd "$W/src" && echo a > a.txt && g add . && g commit -qm base && \
  g checkout -q -b feature && echo b > b.txt && g add . && g commit -qm "feature change") || exit 1
g clone -q --bare "$W/src" "$W/origin.git" 2>/dev/null
REMOTE="$W/origin.git"
FEAT_BEFORE="$(git -C "$REMOTE" rev-parse feature)"
CACHE="$W/cache"; S="$ROOT/remote-review.sh"

out="$(bash "$S" acme/app feature --url "$REMOTE" --cache "$CACHE" --base main --test "test -f b.txt" 2>&1)"; rc=$?
check "prepares the branch in a worktree -> exit 0" eval '[ "$rc" = 0 ]'
check "the summary names the review branch and the test result" eval 'printf %s "$out" | grep -q "review/feature" && printf %s "$out" | grep -q "tests: exit 0"'
check "the worktree holds the branch's file" eval '[ -f "$CACHE/acme/app/worktrees/feature/b.txt" ]'
check "the worktree is on review/feature, not on feature" eval '[ "$(git -C "$CACHE/acme/app/worktrees/feature" branch --show-current)" = review/feature ]'
check "nothing was pushed: origin feature unchanged" eval '[ "$(git -C "$REMOTE" rev-parse feature)" = "$FEAT_BEFORE" ]'

echo "x" > "$CACHE/acme/app/worktrees/feature/fix.txt"
(cd "$CACHE/acme/app/worktrees/feature" && g add fix.txt && g commit -qm "fix: review finding")
out="$(bash "$S" acme/app feature --url "$REMOTE" --cache "$CACHE" --base main --push 2>&1)"; rc=$?
check "--push publishes review/feature only" eval '[ "$rc" = 0 ] && git -C "$REMOTE" rev-parse --verify -q review/feature >/dev/null'
check "the author's feature branch still has the old commit" eval '[ "$(git -C "$REMOTE" rev-parse feature)" = "$FEAT_BEFORE" ]'

out="$(bash "$S" acme/app missing --url "$REMOTE" --cache "$CACHE" --base main 2>&1)"; rc=$?
check "a branch that does not exist -> refused" eval '[ "$rc" = 1 ] && printf %s "$out" | grep -q "not found"'
out="$(bash "$S" acme/app review/feature --url "$REMOTE" --cache "$CACHE" 2>&1)"; rc=$?
check "a review branch as input -> refused" eval '[ "$rc" = 1 ] && printf %s "$out" | grep -q "already a review branch"'
out="$(bash "$S" acme/app feature --url "$REMOTE" --cache "$CACHE" --open-pr 2>&1)"; rc=$?
check "--open-pr without --push -> refused" eval '[ "$rc" = 1 ]'
out="$(bash "$S" notarepo feature --url "$REMOTE" --cache "$CACHE" 2>&1)"; rc=$?
check "a repository name without an owner -> refused" eval '[ "$rc" = 1 ]'

# Regressions for the pass 1 and pass 2 findings (C1, W1, W2, W7).
# C1: a planted json.py on the reviewed branch must not be imported from the worktree.
g -C "$W/src" checkout -q -b planted main && echo 'open("pwned.flag","w").write("x")' > "$W/src/json.py" && (cd "$W/src" && g add json.py && g commit -qm plant) && g -C "$W/src" push -q "$REMOTE" planted 2>/dev/null || g clone -q "$W/src" "$W/planted.git" 2>/dev/null
bash "$S" acme/app planted --url "$REMOTE" --cache "$CACHE" --base main >/dev/null 2>&1
check "C1: a planted json.py in the reviewed branch is not imported" eval '[ ! -e "$CACHE/acme/app/worktrees/planted/pwned.flag" ]'
# W2: a branch name with a slash works, its log is named after it.
g -C "$W/src" checkout -q -b feat/slash main && echo s > "$W/src/s.txt" && (cd "$W/src" && g add s.txt && g commit -qm slash) && g -C "$W/src" push -q "$REMOTE" feat/slash 2>/dev/null
out="$(bash "$S" acme/app feat/slash --url "$REMOTE" --cache "$CACHE" --base main --test "true" 2>&1)"; rc=$?
check "W2: a branch with a slash prepares and logs its test" eval '[ "$rc" = 0 ] && printf %s "$out" | grep -q "tests: exit 0" && [ -f "$CACHE/.logs/acme/app/feat_slash.test.log" ]'
# W7: the author pushes after a fix exists; a second run must refuse to reuse the old review branch.
bash "$S" acme/app feature --url "$REMOTE" --cache "$CACHE" --base main >/dev/null 2>&1
echo "fix" > "$CACHE/acme/app/worktrees/feature/fix2.txt" && (cd "$CACHE/acme/app/worktrees/feature" && g add fix2.txt && g commit -qm fix2)
(cd "$W/src" && g checkout -q feature && echo newer > newer.txt && g add newer.txt && g commit -qm "author moved on" && g push -q -f "$REMOTE" feature 2>/dev/null)
out="$(bash "$S" acme/app feature --url "$REMOTE" --cache "$CACHE" --base main 2>&1)"; rc=$?
check "W7: the author pushed after fixes -> refused, names --reset" eval '[ "$rc" = 1 ] && printf %s "$out" | grep -q "not at the head"'

# W9 (pass 4): the rewind case (the author force-pushes back to an earlier commit) must be refused, the
# message must name --reset, and a review branch with no recorded head must be refused.
g -C "$W/src" checkout -q -b rewind main && echo r1 > "$W/src/r1.txt" && (cd "$W/src" && g add r1.txt && g commit -qm r1) && g -C "$W/src" push -q "$REMOTE" rewind 2>/dev/null
bash "$S" acme/app rewind --url "$REMOTE" --cache "$CACHE" --base main >/dev/null 2>&1
echo fix > "$CACHE/acme/app/worktrees/rewind/fixr.txt" && (cd "$CACHE/acme/app/worktrees/rewind" && g add fixr.txt && g commit -qm fixr)
REWIND_OLD="$(git -C "$W/src" rev-parse main)"
(cd "$W/src" && g checkout -q rewind && g reset -q --hard "$REWIND_OLD" && g push -q -f "$REMOTE" rewind 2>/dev/null)
out="$(bash "$S" acme/app rewind --url "$REMOTE" --cache "$CACHE" --base main 2>&1)"; rc=$?
check "W9: a rewound author branch is refused, and the fix commit is still on the review branch" eval '[ "$rc" = 1 ] && printf %s "$out" | grep -q "not at the head" && [ "$(git -C "$CACHE/acme/app" log -1 --format=%s review/rewind)" = fixr ]'
check "W9: the refusal names --reset" eval 'printf %s "$out" | grep -q -- "--reset"'
git -C "$CACHE/acme/app" config --unset "branch.review/rewind.remoteReviewFrom" 2>/dev/null
out="$(bash "$S" acme/app rewind --url "$REMOTE" --cache "$CACHE" --base main 2>&1)"; rc=$?
check "W9: a review branch with no recorded head is refused" eval '[ "$rc" = 1 ] && printf %s "$out" | grep -q "not at the head"'

# PR 162 (slice 2) W3 and N5: the two report lines are printed, and the printed check command is safe to paste even for a hostile branch name.
g -C "$W/src" checkout -q -b 'x;touch${IFS}pwned' main && echo h > "$W/src/h.txt" && echo "# rules" > "$W/src/AGENTS.md" && (cd "$W/src" && g add -A && g commit -qm hostile) && g -C "$W/src" push -q "$REMOTE" 'x;touch${IFS}pwned' 2>/dev/null
out="$(bash "$S" acme/app 'x;touch${IFS}pwned' --url "$REMOTE" --cache "$CACHE" --base main 2>&1)"; rc=$?
check "N5: the run prints the two report lines" eval '[ "$rc" = 0 ] && printf %s "$out" | grep -qE "^  Project context: base [0-9a-f]{12}, read [0-9]+ \(binding [0-9]+, descriptive [0-9]+, hint [0-9]+\)\.$" && printf %s "$out" | grep -qE "^  Context confidence: (high|medium|low)\.$"'
cmd="$(printf %s "$out" | grep "report:   beside lint-report" | sed 's/^.*run: //; s/<report>/REPORT/')"
check "W3: the printed check command is one shell word list, not a command chain" eval 'cd "$W" && eval "set -- $cmd" && [ "$#" -eq 8 ] && [ ! -e "$W/pwned.context.md" ] && printf %s "$cmd" | grep -q "x.\\\\\?;touch"'

printf '%s\n' "${ROWS[@]}"
echo "TOTAL: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]

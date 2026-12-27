#!/usr/bin/env bash
# Drives sweep-prs.sh against a fake gh. Prints a pass/fail table.
# Usage: run.sh <scripts-dir>
set -u
export GH_TOKEN=fake-gh  # a dummy: the real gh, if a fake is ever missing, gets a 401 and writes nothing
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_CONFIG GIT_CONFIG_PARAMETERS GIT_CONFIG_COUNT GIT_QUARANTINE_PATH GIT_REFERENCE_BACKEND  # a git hook sets them, and git would write to its repository
T="$(cd "$(dirname "$0")" && pwd)"
export GIT_CEILING_DIRECTORIES="$T"  # a failed `git init` must not send git up into this checkout
SRC="${1:-$T/../../.agents/skills/pr-fixer/scripts}"
SW="$SRC/sweep-prs.sh"
export PATH="$T/bin:$PATH" FAKE_DIR="$T/state-${TEST_TAG:-main}"
unset SWEEP_MAX_PRS
PASS=0; FAIL=0; ROWS=()
row() { if [ "$2" = ok ]; then PASS=$((PASS+1)); ROWS+=("PASS | $1"); else FAIL=$((FAIL+1)); ROWS+=("FAIL | $1 ($3)"); fi; }
reset() { rm -rf "$FAKE_DIR"; mkdir -p "$FAKE_DIR"; : >"$FAKE_DIR/calls.log"; }
# list <python list of override dicts>: writes list.json, each entry a clean same-repo PR plus overrides.
list() { python3 -I - "$FAKE_DIR/list.json" "$1" <<'PY'
import json, sys, ast
out = []
for o in ast.literal_eval(sys.argv[2]):
    b = {"number": 1, "headRefName": "feat/x", "headRefOid": "a" * 40, "isDraft": False,
         "isCrossRepository": False, "maintainerCanModify": False, "mergeable": "MERGEABLE",
         "mergeStateStatus": "CLEAN", "labels": [], "statusCheckRollup": []}
    b.update(o); out.append(b)
json.dump(out, open(sys.argv[1], "w"))
PY
}
# expect <name> <jq expression over the slurped output array> [expected exit code]
expect() {
  local name="$1" q="$2" want_rc="${3:-0}" out rc
  out=$("$SW" 2>"$FAKE_DIR/err"); rc=$?
  if [ "$rc" != "$want_rc" ]; then row "$name" bad "exit $rc, want $want_rc: $(head -c 200 "$FAKE_DIR/err")"; return; fi
  if [ "$want_rc" != 0 ]; then row "$name" ok; return; fi
  if printf '%s' "$out" | jq -s -e "$q" >/dev/null 2>&1; then row "$name" ok; else row "$name" bad "got $out"; fi
}
FAILCHK='{"__typename": "CheckRun", "name": "lint", "conclusion": "FAILURE"}'
GATE='{"__typename": "CheckRun", "name": "review-gate", "conclusion": "FAILURE"}'
L() { printf '[{"name": "%s"}]' "$1"; }

reset; list '[]'
expect "no open pull request: empty list, exit 0" 'length == 0'

reset; list "[{\"number\": 9, \"labels\": $(L review:passed)},
  {\"number\": 8},
  {\"number\": 7, \"labels\": $(L review:blocked), \"isDraft\": True},
  {\"number\": 6, \"statusCheckRollup\": [$FAILCHK]},
  {\"number\": 5, \"mergeable\": \"CONFLICTING\", \"labels\": $(L review:passed)},
  {\"number\": 4, \"isCrossRepository\": True, \"mergeable\": \"CONFLICTING\"},
  {\"number\": 3, \"labels\": $(L review:needs-human)},
  {\"number\": 2, \"labels\": $(L review:fixing)}]"
expect "mixed list: conflict, fix, check, review, verify, then skips" \
  '[.[].number] == [5, 7, 6, 8, 9, 4, 2, 3] and [.[].first] == ["conflict", "fix", "check", "review", "verify", "conflict", "review", "review"]'
expect "a draft with review:blocked is listed, not skipped" '(.[] | select(.number == 7)) | .draft == true and .skip_reason == null and .first == "fix"'
expect "fork without maintainer edit: skip fork" '(.[] | select(.number == 4)) | .skip_reason == "fork"'
expect "review:needs-human: skip extension-halted" '(.[] | select(.number == 3)) | .skip_reason == "extension-halted"'
expect "review:fixing: skip live-label" '(.[] | select(.number == 2)) | .skip_reason == "live-label" and .review_label == "review:fixing"'

reset; list '[{"number": 1, "labels": [{"name": "review:blocked"}, {"name": "review:off"}], "mergeable": "CONFLICTING"}, {"number": 2, "labels": [{"name": "review:offline"}]},
  {"number": 3, "labels": [{"name": "review:needs-human"}, {"name": "review:off"}]}]'
expect "review:off: skip opted-out, listed last, its state label kept" '[.[].number] == [2, 1, 3] and .[1].skip_reason == "opted-out" and .[1].review_label == "review:blocked"'
expect "review:off on a halted pull request: opted-out is the reason named" '.[2].skip_reason == "opted-out"'
expect "a label that only starts like review:off skips nothing" '.[0].skip_reason == null'

reset; list "[{\"number\": 1, \"mergeStateStatus\": \"DIRTY\"}, {\"number\": 2, \"isCrossRepository\": True, \"maintainerCanModify\": True}]"
expect "DIRTY alone is a conflict; a fork is skipped even with maintainer edits, since fix refuses every fork (PR 180 W2)" '.[0].number == 1 and .[0].conflicts == true and .[1].skip_reason == "fork"'

reset; list "[{\"number\": 1, \"labels\": $(L review:running)}]"
expect "review:running: skip live-label (PR 180 N1)" '.[0].skip_reason == "live-label" and .[0].review_label == "review:running"'

reset; list "[{\"number\": 1, \"statusCheckRollup\": [{\"__typename\": \"CheckRun\", \"name\": \"a\", \"conclusion\": \"TIMED_OUT\"}, {\"__typename\": \"CheckRun\", \"name\": \"b\", \"conclusion\": \"STARTUP_FAILURE\"}, {\"__typename\": \"CheckRun\", \"name\": \"c\", \"conclusion\": \"SUCCESS\"}]}]"
expect "TIMED_OUT and STARTUP_FAILURE count as failing, SUCCESS does not (PR 180 N1)" '.[0].failing_checks == ["a", "b"] and .[0].first == "check"'

reset; list "[{\"number\": 1, \"statusCheckRollup\": [$GATE]}, {\"number\": 2, \"statusCheckRollup\": [{\"__typename\": \"StatusContext\", \"context\": \"ci/legacy\", \"state\": \"ERROR\"}]}]"
expect "review-gate never counts as failing; a status context does" '.[0].number == 2 and .[0].failing_checks == ["ci/legacy"] and .[1].failing_checks == [] and .[1].first == "review"'

reset; list '[{"number": 3}, {"number": 1}, {"number": 2}]'
SWEEP_MAX_PRS=2 expect "cap: first SWEEP_MAX_PRS by number" '[.[].number] == [1, 2]'
# PR 180 W1: gh lists newest first, so a cap must ask for the oldest, never keep the lowest of the newest.
reset; list '[{"number": 1, "mergeable": "CONFLICTING"}, {"number": 2}, {"number": 3}, {"number": 4}]'
SWEEP_MAX_PRS=2 expect "cap: the oldest open pull requests are kept, a conflicted #1 among them (PR 180 W1)" '[.[].number] == [1, 2] and .[0].first == "conflict"'
# PR 180 W3: under the cap a conflict outranks an older pull request with less to do.
reset; list '[{"number": 1}, {"number": 2}, {"number": 3}, {"number": 4, "mergeable": "CONFLICTING"}]'
SWEEP_MAX_PRS=2 expect "cap: a newer conflict is kept before an older pull request with less to do (PR 180 W3)" '[.[].number] == [4, 1]'
SWEEP_MAX_PRS=2 "$SW" >/dev/null 2>"$FAKE_DIR/err2"
grep -q 'left out' "$FAKE_DIR/err2" && row "cap: says on stderr that it left some out" ok || row "cap: says on stderr that it left some out" bad "$(cat "$FAKE_DIR/err2")"
grep -q -- '--limit 1000' "$FAKE_DIR/calls.log" && row "asks gh for the whole open list, not only the cap (PR 180 W3)" ok || row "asks gh for the whole open list, not only the cap (PR 180 W3)" bad "$(cat "$FAKE_DIR/calls.log")"
# PR 180 N8: a search gives at most 1000 results, so a list of 1000 may be cut, and it says so. One of 999 is whole.
for n in 999 1001; do
  reset; python3 -I - "$FAKE_DIR/list.json" "$n" <<'PY'
import json, sys
json.dump([{"number": n, "headRefName": "f", "headRefOid": "a" * 40, "mergeable": "MERGEABLE", "labels": []}
           for n in range(1, int(sys.argv[2]) + 1)], open(sys.argv[1], "w"))
PY
  "$SW" >/dev/null 2>"$FAKE_DIR/errn"; rc=$?; said=no; grep -q 'at most 1000 results' "$FAKE_DIR/errn" && said=yes
  case "$n $rc $said" in "999 0 no"|"1001 0 yes") row "$n open pull requests: says on stderr when the list may be cut (PR 180 N8)" ok ;;
    *) row "$n open pull requests: says on stderr when the list may be cut (PR 180 N8)" bad "exit $rc, said $said" ;; esac
done

# PR 180 W3: skipped pull requests never take a slot under the cap. Ten old forks and a conflict at #31:
# the default cap still reaches the conflict, and the forks are listed as skipped.
reset; python3 -I - "$FAKE_DIR/list.json" <<'PY'
import json, sys
b = lambda n, **o: dict({"number": n, "headRefName": "f", "headRefOid": "a" * 40, "isDraft": False, "isCrossRepository": False,
                          "mergeable": "MERGEABLE", "mergeStateStatus": "CLEAN", "labels": [], "statusCheckRollup": []}, **o)
d = [b(n, isCrossRepository=True) for n in range(1, 11)] + [b(n) for n in range(11, 31)] + [b(31, mergeable="CONFLICTING")]
json.dump(d, open(sys.argv[1], "w"))
PY
expect "cap counts workable pull requests only: ten old forks do not hide a conflict at #31 (PR 180 W3)" \
  '[.[] | select(.skip_reason == null)] | length == 10 and .[0].number == 31 and .[0].first == "conflict"'
expect "the skipped forks are still listed, after the workable ones (PR 180 W3)" \
  '[.[] | select(.skip_reason == "fork")] | length == 10'
SWEEP_MAX_PRS=3 "$SW" >/dev/null 2>"$FAKE_DIR/err3"
grep -q 'left out' "$FAKE_DIR/err3" && row "cap: stderr says how many workable pull requests it left out (PR 180 W3)" ok || row "cap: stderr says how many workable pull requests it left out (PR 180 W3)" bad "$(cat "$FAKE_DIR/err3")"

reset; list '[]'; touch "$FAKE_DIR/offline"
expect "gh cannot list: exit 2, never an empty list" '' 2

reset; printf '{"not": "a list"}' > "$FAKE_DIR/list.json"
expect "a payload that is not a list: exit 2" '' 2

reset; list '[]'
out=$("$SW" 12 2>/dev/null); rc=$?
[ "$rc" = 2 ] && row "an argument is refused (exit 2)" ok || row "an argument is refused (exit 2)" bad "exit $rc"

reset; list '[{"number": 1}]'
"$SW" >/dev/null 2>&1
if grep -qv '^gh pr list ' "$FAKE_DIR/calls.log"; then row "read-only: only gh pr list is called" bad "$(cat "$FAKE_DIR/calls.log")"; else row "read-only: only gh pr list is called" ok; fi

rm -rf "$FAKE_DIR"
printf '%s\n' "${ROWS[@]}"
echo "$PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]

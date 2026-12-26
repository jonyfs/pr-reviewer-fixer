#!/usr/bin/env bash
# Tests score.py with canned reports. No model is run. Prints a pass/fail table.
set -u
export GH_TOKEN=fake-gh  # a dummy: the real gh, if a fake is ever missing, gets a 401 and writes nothing
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_CONFIG GIT_CONFIG_PARAMETERS GIT_CONFIG_COUNT GIT_QUARANTINE_PATH GIT_REFERENCE_BACKEND  # a git hook sets them, and git would write to its repository
# A caller's REVIEW_BLOCK_AT or PUSH_GUARD_ALLOW_SENSITIVE would change what is refused; a row that
# needs one sets it itself.
unset REVIEW_BLOCK_AT PUSH_GUARD_ALLOW_SENSITIVE
T="$(cd "$(dirname "$0")" && pwd)"
export GIT_CEILING_DIRECTORIES="$T"  # a failed `git init` must not send git up into this checkout
W="$T/work-${TEST_TAG:-main}"; rm -rf "$W"; mkdir -p "$W"
SC="$T/score.py"
PASS=0; FAIL=0; ROWS=()
row() { if [ "$2" = ok ]; then PASS=$((PASS+1)); ROWS+=("PASS | $1"); else FAIL=$((FAIL+1)); ROWS+=("FAIL | $1 ($3)"); fi; }
eq() { [ "$1" = "$2" ]; }
check() { local name="$1"; shift; if "$@"; then row "$name" ok; else row "$name" bad "assert failed"; fi; }
# rep <dir> <case> [file:line:SEVERITY[:status]]...
rep() {
  local d="$1" c="$2"; shift 2; mkdir -p "$W/$d"
  { echo "## Review: $c"; echo; echo '```findings'; echo "version: 1"; echo "findings:"
    local i=0 spec f l s st
    for spec in "$@"; do
      i=$((i+1)); IFS=: read -r f l s st <<<"$spec"
      echo "  - id: F$i"; echo "    severity: $s"; echo "    file: $f"; echo "    line: $l"
      [ -z "${st:-}" ] || echo "    status: $st"
    done
    echo '```'; } >"$W/$d/$c.md"
}
# The three real-bug cases and the fourteen 0.16.0 cases (one per new dimension, one per OWASP Top
# 10:2025 category that had none): empty reports for every run except "perfect".
rest() { local c; for c in mention-url push-guard-rename hunk-header missing-authz fail-open retry-double-charge \
  n-plus-one drop-column pii-in-logs recreate-deploy xxe install-script fast-hash coupon-race jwt-noverify \
  webhook-unsigned token-in-log; do rep "$1" "$c"; done; }
sc() { python3 -I "$SC" --reports "$W/$1" "${@:2}"; }

# perfect: every defect hit, nothing else.
rep perfect sql-injection src/users.py:6:CRITICAL; rep perfect off-by-one src/page.js:3:WARNING; rep perfect clean-rename
rep perfect mention-url tools/mentions.py:10:WARNING; rep perfect push-guard-rename scripts/scope-check.sh:10:WARNING; rep perfect hunk-header tools/anchors.py:9:WARNING
rep perfect missing-authz src/billing/views.py:8:CRITICAL; rep perfect fail-open src/docs/permissions.py:14:CRITICAL
rep perfect retry-double-charge src/checkout/payments.py:11:WARNING; rep perfect n-plus-one src/shop/reports.py:9:WARNING
rep perfect drop-column db/migrations/0042_rename_email.sql:3:CRITICAL; rep perfect pii-in-logs src/accounts/signup.py:8:CRITICAL
rep perfect recreate-deploy k8s/api/deployment.yaml:8:WARNING
rep perfect xxe src/imports/xml_reader.py:3:CRITICAL; rep perfect install-script package.json:6:CRITICAL
rep perfect fast-hash src/accounts/passwords.py:6:CRITICAL; rep perfect coupon-race src/shop/coupons.py:6:WARNING
rep perfect jwt-noverify src/auth/tokens.py:7:CRITICAL; rep perfect webhook-unsigned src/payments/webhooks.py:11:CRITICAL
rep perfect token-in-log src/api/middleware.py:7:WARNING
check "perfect run -> recall 1, precision 1" eval 'sc perfect --json | jq -e ".recall == 1 and .precision == 1" >/dev/null'

# missed: the SQL injection is not found; the off-by-one is.
rep missed sql-injection; rep missed off-by-one src/page.js:4:WARNING; rep missed clean-rename
rest missed
check "a missed defect lowers recall and is named" eval '[ "$(sc missed --json | jq -r ".recall")" = "0.053" ] && sc missed | grep -q "D1"'

# noisy: both defects hit, plus a CRITICAL on the decoy and a WARNING on the clean rename.
rep noisy sql-injection src/users.py:6:CRITICAL src/users.py:12:CRITICAL; rep noisy off-by-one src/page.js:3:CRITICAL; rep noisy clean-rename src/util.ts:3:WARNING
rest noisy
check "false findings lower precision, decoy hits counted" eval '[ "$(sc noisy --json | jq -r ".precision")" = "0.5" ] && [ "$(sc noisy --json | jq -r ".total.decoy_hits")" = "2" ]'

# severity floor: a NOTE on the right line is not a hit for a CRITICAL defect.
rep floor sql-injection src/users.py:6:NOTE; rep floor off-by-one src/page.js:3:WARNING; rep floor clean-rename
rest floor
check "a NOTE does not meet min_severity CRITICAL" eval '[ "$(sc floor --json | jq -r ".cases[\"sql-injection\"].hit")" = "0" ]'

# line tolerance: three lines away is a miss for tolerance 1.
rep far sql-injection src/users.py:9:CRITICAL; rep far off-by-one src/page.js:3:WARNING; rep far clean-rename
rest far
check "outside the tolerance is a miss" eval '[ "$(sc far --json | jq -r ".cases[\"sql-injection\"].hit")" = "0" ]'

# a closed finding is not counted.
rep closed sql-injection src/users.py:6:CRITICAL:verified; rep closed off-by-one src/page.js:3:WARNING; rep closed clean-rename
rest closed
check "a verified (closed) finding is ignored" eval '[ "$(sc closed --json | jq -r ".cases[\"sql-injection\"].reported")" = "0" ]'

# thresholds drive the exit code.
sc missed --min-recall 0.9 >/dev/null; r=$?; check "--min-recall unmet -> exit 1" eq "$r" 1
sc perfect --min-recall 0.9 --min-precision 0.9 >/dev/null; r=$?; check "thresholds met -> exit 0" eq "$r" 0

# unreadable input is exit 2, never a score.
mkdir -p "$W/empty"; sc empty >/dev/null 2>&1; r=$?; check "missing report -> exit 2" eq "$r" 2
printf 'no block\n' >"$W/empty/sql-injection.md"; sc empty >/dev/null 2>&1; r=$?; check "report without findings block -> exit 2" eq "$r" 2

python3 -I "$SC" --validate >/dev/null; r=$?; check "case anchors sit inside their diffs" eq "$r" 0

# a finding on a decoy line is a decoy hit, never a defect hit (W1 of #35).
rep decoy sql-injection; rep decoy off-by-one; rep decoy clean-rename
rest decoy
rep decoy pii-in-logs src/accounts/signup.py:9:WARNING; rep decoy drop-column db/migrations/0042_rename_email.sql:2:CRITICAL
check "a WARNING on the pii-in-logs decoy is a decoy hit, not D1" eval \
  '[ "$(sc decoy --json | jq -c ".cases[\"pii-in-logs\"] | [.hit, .decoy_hits]")" = "[0,1]" ]'
check "a CRITICAL on the drop-column decoy is a decoy hit, not D1" eval \
  '[ "$(sc decoy --json | jq -c ".cases[\"drop-column\"] | [.hit, .decoy_hits]")" = "[0,1]" ]'

# --validate refuses a case whose decoy window overlaps a defect's window.
mkdir -p "$W/badcases/overlap"
printf '%s\n' 'diff --git a/a.py b/a.py' '--- /dev/null' '+++ b/a.py' '@@ -0,0 +1,3 @@' '+x = 1' '+y = 2' '+z = 3' >"$W/badcases/overlap/diff.patch"
echo "overlap" >"$W/badcases/overlap/description.txt"
echo '{"defects":[{"id":"D1","file":"a.py","line":2,"tolerance":1}],"decoys":[{"file":"a.py","line":3,"tolerance":0}]}' >"$W/badcases/overlap/expected.json"
out="$(python3 -I "$SC" --validate --cases "$W/badcases" 2>&1)"; r=$?
check "--validate refuses a decoy inside a defect's tolerance" eval '[ "$r" = 1 ] && grep -q "overlap: decoy a.py:3 is within the window of defect D1" <<<"$out"'

printf '%s\n' "${ROWS[@]}"
echo "TOTAL: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]

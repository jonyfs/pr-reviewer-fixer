#!/usr/bin/env bash
# Drives `review-cycle.sh carry` (keep a PASSED verdict when the change is the same) over a real scratch repository
# and the fake gh. Prints pass/fail and exits non-zero on failure.
set -u
export GH_TOKEN=fake-gh  # a dummy: the real gh, if a fake is ever missing, gets a 401 and writes nothing
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_CONFIG GIT_CONFIG_PARAMETERS GIT_CONFIG_COUNT GIT_QUARANTINE_PATH GIT_REFERENCE_BACKEND  # a git hook sets them, and git would write to its repository
unset REVIEW_BLOCK_AT
T="$(cd "$(dirname "$0")" && pwd)"
SRC="$(cd "${1:-$T/../../.agents/skills/pr-reviewer/scripts}" && pwd)"; RC="$SRC/review-cycle.sh"
W="$(mktemp -d "${TMPDIR:-/tmp}/carry-test.XXXXXXXX")" || exit 1; trap 'rm -rf "$W"' EXIT
export GIT_CEILING_DIRECTORIES="$W" FAKE_DIR="$W/state" REVIEW_MARKER_AUTHORS=github-actions XDG_STATE_HOME="$W/xdg" PATH="$T/bin:$PATH"
PASS=0; FAIL=0; ROWS=()
check() { if eval "$2"; then PASS=$((PASS+1)); ROWS+=("PASS | $1"); else FAIL=$((FAIL+1)); ROWS+=("FAIL | $1 (rc=$r: $(head -c 200 "$W/out"))"); fi; }
R="$W/repo"
g() { git -C "$R" -c user.name=t -c user.email=t@example.com -c core.hooksPath=/dev/null "$@"; }
wr() { mkdir -p "$(dirname "$R/$1")"; printf "$2" >"$R/$1"; g add -A; }
git init -q -b main "$R" || exit 1
wr src/a.py 'def f():\n    return 1\n'; wr src/b.py 'x = 1\n'; wr gone.txt 'g\n'; g commit -qm base; B0=$(g rev-parse HEAD)
g checkout -q -b feat; wr src/a.py 'def f():\n    if x:\n        y()\n    return 2\n'; wr new.py 'n = 1\n'; g rm -q gone.txt; g commit -qm change; OLD=$(g rev-parse HEAD)
# The base moves in a file the change does not touch; the branch merges it, or is rebased on it.
g checkout -q main; wr src/b.py 'x = 2\n'; g commit -qm other; B1=$(g rev-parse HEAD)
g checkout -q -b merged "$OLD"; g merge -q --no-ff main -m sync; MERGED=$(g rev-parse HEAD)
g checkout -q -b rebased "$B1"; g cherry-pick "$OLD" >/dev/null; REBASED=$(g rev-parse HEAD)
from() { g checkout -q --detach "$1"; }   # then wr ... and head
head_() { g commit -qm "${1:-x}"; g rev-parse HEAD; }
from "$MERGED"; wr new.py 'n = 2\n'; EVIL=$(head_)
from "$MERGED"; wr src/a.py 'def f():\n    if x:\n        y()\n        return 2\n'; INDENT=$(head_)
from "$MERGED"; chmod +x "$R/new.py"; g add -A; g update-index --chmod=+x new.py; MODE=$(head_)
from "$MERGED"; wr extra.txt 'e\n'; EXTRA=$(head_)
from "$OLD"; g commit -q --allow-empty -m "reword"; REWORD=$(g rev-parse HEAD)
from "$OLD"; g commit -q --allow-empty -m "$(printf 'see\xe2\x80\x8b this')"; HIDDEN=$(g rev-parse HEAD)
# The base changes: a file of the change, a mandatory-floor path, a rule file the floor does not list.
basemove() { from "$B1"; wr "$1" "$2"; g commit -qm "base $1"; TIP=$(g rev-parse HEAD); g checkout -q --detach "$OLD"; g merge -q --no-ff "$TIP" -m sync -X ours; NEW=$(g rev-parse HEAD); }
basemove src/a.py 'def f():\n    return 3\n'; T_SAME=$TIP; N_SAME=$NEW
basemove .github/workflows/ci.yml 'on: push\n'; T_CI=$TIP; N_CI=$NEW
basemove CONTRIBUTING.md '# rules\n'; T_RULE=$TIP; N_RULE=$NEW
# Two merge bases: main and the branch each merged the other.
from "$B1"; g merge -q --no-ff "$OLD^" -m m1 2>/dev/null; from "$B0"; wr p1 1; P1=$(head_ p1); from "$B0"; wr p2 2; P2=$(head_ p2)
from "$P1"; g merge -q --no-ff "$P2" -m c1; X1=$(g rev-parse HEAD); from "$P2"; g merge -q --no-ff "$P1" -m c2; wr new.py 'n = 1\n'; X2=$(head_ x2)

FB="$(printf '```findings\nversion: 1\npr: 7\nhead: %s\npass: 2\nverdict: PASSED\ncounts: {critical: 0, warning: 1, note: 0}\nmandatory_units: []\nfindings:\n  - id: W1\n    severity: WARNING\n    file: new.py\n    line: 1\n    claim: "one"\n    status: open\n```' "$OLD")"
# set_ <head> <tip> [label] [marker tail] [an event of the timeline] [author]: the pull request as GitHub would give it.
MARK="verdict=PASSED pass=2 critical=0 warning=1 note=0 model=m-1 tier=deep"
set_() {
  rm -rf "$FAKE_DIR"; mkdir -p "$FAKE_DIR"; : >"$FAKE_DIR/calls.log"; echo "$2" >"$FAKE_DIR/base-tip"; printf '%s\n' PULL_REQUEST_COMMIT ISSUE_COMMENT LABELED_EVENT ${5:-} >"$FAKE_DIR/events"
  jq -n --arg h "$1" --arg l "${3:-review:pending}" --arg who "${6:-github-actions}" --arg b "<!-- adversarial-review: sha=$OLD ${4:-$MARK} -->

report

${BLOCK-$FB}" '{number:7,headRefOid:$h,headRefName:"feat",labels:($l|split(" ")|map({name:.})),state:"OPEN",isDraft:false,author:{login:"jony"},isCrossRepository:false,
    comments:[{body:$b,author:{login:$who},createdAt:"2026-12-01T00:00:00Z"}]}' >"$FAKE_DIR/pr.json"; }
run() { (cd "$R" && "$RC" carry 7) >"$W/out" 2>&1; r=$?; }
n() { jq '.comments | length' "$FAKE_DIR/pr.json"; }
last() { jq -r '.comments[-1].body' "$FAKE_DIR/pr.json"; }
lab() { jq -r '[.labels[].name] | join(" ")' "$FAKE_DIR/pr.json"; }
kept() { [ "$r" = 0 ] && [ "$(n)" = 2 ] && [ "$(lab)" = review:passed ]; }
owed() { [ "$r" = "${2:-1}" ] && [ "$(n)" = 1 ] && [ "$(lab)" != review:passed ] && grep -qF -- "$1" "$W/out"; }

set_ "$MERGED" "$B1"; run
check "a merge of the base that touches nothing of the change keeps the verdict" kept
check "the marker names the new head with the same pass, counts, model and tier" 'last | head -n 1 | grep -qxF "<!-- adversarial-review: sha=$MERGED verdict=PASSED pass=2 critical=0 warning=1 note=0 model=m-1 tier=deep -->"'
check "the comment says that no review ran and names the reviewed head" 'last | grep -qF "no review ran at this head" && last | grep -qF "${OLD:0:12}" && last | grep -qF "Nobody checked whether what the base changed"'
last >"$W/rep"; "$RC" findings-block --report "$W/rep" >"$W/fb.json" 2>/dev/null
check "the findings block goes with it, at the new head" 'jq -e --arg h "$MERGED" ".header.head == \$h and .entries[0].id == \"W1\"" "$W/fb.json" >/dev/null'
"$RC" status 7 >"$W/out" 2>&1; r=$?; python3 -I "$SRC/gate-pr-review-state.py" 7 >/dev/null 2>&1; r="$r$?"
check "status and the gate accept the kept verdict" '[ "$r" = 00 ]'
"$RC" budget 7 >"$W/out" 2>&1; r=$?
check "no correction cycle is spent: the next pass is still 3" 'grep -q "^B_NEXT_PASS=3$" "$W/out"'
jq -c '.comments[1].createdAt = "2026-12-06T00:00:00Z"' "$FAKE_DIR/pr.json" >"$W/x" && mv "$W/x" "$FAKE_DIR/pr.json"; WATCH_NOW=2026-12-09T00:00:00Z "$RC" watch 7 >"$W/out" 2>&1; r=$?
check "a watch counts its days from the review, not from the kept copy" 'grep -q "W_AGE_HOURS=192" "$W/out" && grep -q stop-age "$W/out"'
run; check "run again at a kept head it writes nothing" '[ "$r" = 0 ] && [ "$(n)" = 2 ]'
set_ "$REBASED" "$B1"; run; check "a rebase of the same change keeps the verdict" kept
set_ "$REWORD" "$B1"; run; check "new commits with the same files and the same base keep it, and say so" 'kept && last | grep -qF "Only the commits changed"'
export REVIEW_BLOCK_AT=warning; set_ "$MERGED" "$B1" review:pending "verdict=PASSED pass=1 critical=0 warning=0 note=3 block_at=warning"; run
check "the setting goes into the kept marker" 'kept && last | head -n 1 | grep -qF "note=3 block_at=warning -->"'
set_ "$MERGED" "$B1"; run; check "a verdict under another REVIEW_BLOCK_AT is not kept" 'owed "published under REVIEW_BLOCK_AT=critical"'; unset REVIEW_BLOCK_AT

for x in "$EVIL|another content" "$INDENT|a change of indentation alone" "$MODE|a change of file mode" "$EXTRA|one more file"; do
  set_ "${x%%|*}" "$B1"; run; check "${x#*|} in the merge -> a review is owed" 'owed "is not the one that was reviewed"'; done
set_ "$N_SAME" "$T_SAME"; run; check "the base touched a file of the change -> a review is owed" 'owed "is not the one that was reviewed"'
set_ "$N_CI" "$T_CI"; run; check "the base changed a mandatory-floor path -> a review is owed" 'owed "mandatory floor"'
set_ "$N_RULE" "$T_RULE"; run; check "the base changed a rule file outside the floor -> a review is owed" 'owed "project rules (CONTRIBUTING.md)"'
set_ "$HIDDEN" "$B1"; run; check "hidden text in a new commit message -> a review is owed" 'owed "hidden text"'
for e in BASE_REF_CHANGED_EVENT AUTOMATIC_BASE_CHANGE_SUCCEEDED_EVENT BASE_REF_FORCE_PUSHED_EVENT BASE_REF_DELETED_EVENT; do
  set_ "$MERGED" "$B1" review:pending "$MARK" "$e"; run; check "$e in the timeline -> a review is owed" 'owed "base was changed"'; done
set_ "$X2" "$X1"; run; check "more than one merge base -> a review is owed" 'owed "no single merge base"'
set_ "$OLD" "$B1" review:passed; run; check "a head at the verdict -> nothing to do" '[ "$r" = 0 ] && [ "$(n)" = 1 ] && ! grep -q "pr edit" "$FAKE_DIR/calls.log"'
set_ "$OLD" "$B1"; run; check "a head at the verdict with the label behind -> only the label moves" '[ "$r" = 0 ] && [ "$(n)" = 1 ] && [ "$(lab)" = review:passed ]'
set_ "$B0" "$B1"; run; check "a head without the change -> a review is owed" 'owed "is a review owed" || owed "a review is owed"'

set_ "$MERGED" "$B1" review:pending "verdict=BLOCKED pass=2 critical=1 warning=0 note=0"; run; check "a BLOCKED verdict is never kept" 'owed "not PASSED"'
set_ "$MERGED" "$B1" review:pending "verdict=PASSED pass=2"; run; check "a verdict with no counts is not kept" 'owed "no counts"'
set_ "$MERGED" "$B1" review:pending "$MARK" "" stranger; run; check "a verdict by a login that is not listed is not read" 'owed "newest verdict is none"'
for l in review:fixing review:running review:blocked; do set_ "$MERGED" "$B1" "$l"; run; check "under $l nothing is kept" 'owed "the label is $l"'; done
set_ "$MERGED" "$B1" "review:pending review:needs-human"; run; check "a pull request that waits for a person is not kept" 'owed "waits for a person"'
set_ "$MERGED" "$B1"; jq -c '.state="MERGED"' "$FAKE_DIR/pr.json" >"$W/x" && mv "$W/x" "$FAKE_DIR/pr.json"; run; check "a closed pull request is left alone" 'owed "it is MERGED"'
set_ "$MERGED" "$B1"; jq -c '.comments += [{body:"<!-- adversarial-review: sha='"$OLD"' verdict=PASSED pass=1 critical=0 warning=0 note=0 -->",author:{login:"github-actions"}}]' "$FAKE_DIR/pr.json" >"$W/x" && mv "$W/x" "$FAKE_DIR/pr.json"; run
check "a newest verdict that is not the highest pass is not kept" '[ "$r" = 1 ] && [ "$(n)" = 2 ] && grep -q "highest pass is 2" "$W/out"'
BLOCK=""; set_ "$MERGED" "$B1"; run; check "a verdict with no findings block is not kept" 'owed "no findings block"'
BLOCK="$FB
$FB"; set_ "$MERGED" "$B1"; run; check "a verdict with two findings blocks is not kept" 'owed "no findings block"'; unset BLOCK
set_ "$OLD" "$B1" "review:passed review:pending"; run; check "a head at the verdict with a second state label -> that label goes" '[ "$r" = 0 ] && [ "$(n)" = 1 ] && [ "$(lab)" = review:passed ]'
# Kept twice: the second copy still names the commit the review read.
set_ "$MERGED" "$B1"; run; from "$MERGED"; g commit -q --allow-empty -m again; TWICE=$(g rev-parse HEAD)
jq -c --arg h "$TWICE" '.headRefOid=$h | .labels=[{name:"review:pending"}]' "$FAKE_DIR/pr.json" >"$W/x" && mv "$W/x" "$FAKE_DIR/pr.json"; run
check "a verdict kept twice names the reviewed commit, in the comment and in the audit line" '[ "$r" = 0 ] && [ "$(n)" = 3 ] && last | grep -qF "kept from \`${OLD:0:12}\`" && last | grep -qF "reviewed at \`$OLD\`" && last | grep -qF "last at \`${MERGED:0:12}\`" && [ "$(tail -n 1 "$XDG_STATE_HOME/pr-reviewer-fixer/audit.jsonl" | jq -r .kept_from)" = "$OLD" ]'
# Which comment the kept copy is made from, and which commit it says was reviewed. `add` puts one comment before or after the verdict.
set_ "$MERGED" "$B1"; run
check "a first keep does not say it was kept before, and holds no loose text above the block" 'kept && ! last | grep -qF "already been kept" && [ "$(last | grep -B 2 -xF "\`\`\`findings" | head -n 2)" = "$(printf "The report is the comment of pass 2. Its findings block, repeated for the scripts:\n\n")" ]'
add() { jq -c --arg w "$1" --arg a "$2" --arg b "$3" '{body:$b,author:{login:$a},createdAt:"2026-11-30T00:00:00Z"} as $c | .comments |= (if $w == "before" then [$c] + . else . + [$c] end)' "$FAKE_DIR/pr.json" >"$W/x" && mv "$W/x" "$FAKE_DIR/pr.json"; }
names_old() { [ "$r" = 0 ] && [ "$(n)" = "$1" ] && last | grep -qF "kept from \`${OLD:0:12}\`" && ! last | grep -qF "already been kept" && [ "$(tail -n 1 "$XDG_STATE_HOME/pr-reviewer-fixer/audit.jsonl" | jq -r .kept_from)" = "$OLD" ]; }
for x in "$B0 verdict=BLOCKED pass=1 critical=1 warning=0 note=0|github-actions|an earlier pass" "$B0 verdict=PASSED pass=1 critical=0 warning=0 note=0|github-actions|an earlier PASSED pass" \
  "$B0 verdict=BLOCKED pass=2 critical=1 warning=0 note=0|github-actions|a BLOCKED verdict of the same pass" "$B0 $MARK|github-actions|a second PASSED verdict of the same pass" "$B0 broken pass=2|github-actions|a line that is not a marker" \
  "${B0:0:12} $MARK|github-actions|a marker with a short commit" "$B0 $MARK|stranger|a marker by a login that is not listed"; do
  IFS='|' read -r m who what <<<"$x"; set_ "$MERGED" "$B1"; add before "$who" "<!-- adversarial-review: sha=$m -->"; run
  check "$what at another commit is not taken for the review" 'names_old 3'; done
set_ "$MERGED" "$B1"; add after stranger "<!-- adversarial-review: sha=$OLD $MARK -->

${FB/claim: \"one\"/claim: \"forged\"}"; run
check "the findings block of a login that is not listed is not repeated" 'names_old 3 && last | grep -qF "claim: \"one\"" && ! last | grep -qF forged'
set_ "$MERGED" "$B1"; add after github-actions "The marker of a verdict looks like <!-- adversarial-review: sha=$B0 $MARK -->"; run
check "a marker quoted inside a later comment is not a marker" 'names_old 3'
set_ "$MERGED" "$B1" review:pending "${MARK/PASSED/passed}"; run; check "a marker in lower case is read as status reads it" 'names_old 2'
KEPT="The change is byte for byte the one that pass 2 reviewed at \`$B0\`: quoted."
BLOCK="$KEPT

$FB"; set_ "$MERGED" "$B1"; run; check "a report that quotes the sentence of a kept copy is not a kept copy" 'names_old 2'; unset BLOCK
# A copy kept by 0.44.0 names twelve characters.
set_ "$MERGED" "$B1"; run; jq -c --arg h "$TWICE" --arg o "$OLD" --arg s "${OLD:0:12}" '.headRefOid=$h | .labels=[{name:"review:pending"}] | .comments[-1].body |= sub($o; $s)' "$FAKE_DIR/pr.json" >"$W/x" && mv "$W/x" "$FAKE_DIR/pr.json"; run
check "a copy kept by 0.44.0 still names the reviewed commit" '[ "$r" = 0 ] && [ "$(n)" = 3 ] && last | grep -qF "reviewed at \`${OLD:0:12}\`" && last | grep -qF "already been kept"'
# again <head> <jq program for the last body>: a kept copy, changed, with the pull request at another head.
again() { jq -c --arg h "$1" '.headRefOid=$h | .labels=[{name:"review:pending"}] | .comments[-1].body |= ('"$2"')' "$FAKE_DIR/pr.json" >"$W/x" && mv "$W/x" "$FAKE_DIR/pr.json"; }
unread() { [ "$r" = 1 ] && [ "$(n)" = 2 ] && [ "$(lab)" = review:pending ] && grep -qF "the verdict at ${MERGED:0:12} is a kept copy" "$W/out"; }
set_ "$MERGED" "$B1"; run; again "$TWICE" 'gsub("\n"; "\r\n")'; run
check "a kept copy with CRLF line ends still names the reviewed commit" '[ "$r" = 0 ] && [ "$(n)" = 3 ] && last | grep -qF "reviewed at \`$OLD\`"'
set_ "$MERGED" "$B1"; run; again "$TWICE" '"\n" + .'; run; check "a kept copy with a line before its marker -> a review is owed" unread
set_ "$MERGED" "$B1"; run; again "$TWICE" 'sub("reviewed at"; "read at")'; run; check "a kept copy whose reviewed commit cannot be read -> a review is owed" unread
set_ "$MERGED" "$B1"; run; again "$TWICE" 'sub("-->\n\n"; "-->\n")'; run; check "a kept copy with one line end after its marker -> a review is owed" unread
# The comments 0.44.0 and 0.44.1 wrote after a push that left the base alone, word for word. A change of the wording must still read them.
for x in "${OLD:0:12}|0.44.0" "$OLD|0.44.1"; do
  set_ "$REWORD" "$B1"; run; COPY="<!-- adversarial-review: sha=$REWORD $MARK -->

🤖 **Written by pr-reviewer** · pass 2, kept · head \`${REWORD:0:12}\`

> [!NOTE]
> ✅ **PASSED, kept from \`${OLD:0:12}\`**: no review ran at this head

The change is byte for byte the one that pass 2 reviewed at \`${x%%|*}\`: the same files, modes and contents before and after. Only the commits changed.

The report is the comment of pass 2. Its findings block, repeated for the scripts:

${FB/head: $OLD/head: $REWORD}"
  jq -c --arg c "$COPY" '.comments[-1].body = $c' "$FAKE_DIR/pr.json" >"$W/x" && mv "$W/x" "$FAKE_DIR/pr.json"; again "$TWICE" .; run
  check "the words ${x#*|} wrote still name the reviewed commit" '[ "$r" = 0 ] && [ "$(n)" = 3 ] && last | grep -qF "reviewed at \`${x%%|*}\`" && last | grep -qF "last at \`${REWORD:0:12}\`"'
done
# A review is told from a kept copy by its own first line, whatever comes after it.
set_ "$MERGED" "$B1"; run; COPY="$(last | sed "s/$OLD/$B0/g")"; OPENING="$(tail -n +4 <<<"$COPY" | sed '/^The report is/,$d')"
opens() { set_ "$MERGED" "$B1"; jq -c --arg s "$1" '.comments[0].body |= sub("\n\nreport\n"; "\n\n" + $s + "\n")' "$FAKE_DIR/pr.json" >"$W/x" && mv "$W/x" "$FAKE_DIR/pr.json"; run; }
opens "🤖 **Written by pr-reviewer** · pass 2 · head \`${OLD:0:12}\`
$OPENING"; check "a review that opens with the sentence of a kept copy is not a kept copy" 'grep -qF "reviewed at \`$B0\`" <<<"$OPENING" && names_old 2'
opens "🤖 **Written by pr-reviewer** · pass 2 · head \`${OLD:0:12}\`

$(sed '/^The report is/,$d' <<<"$COPY")"; check "a review that quotes a whole kept copy is not a kept copy" 'names_old 2'
# Back at the reviewed commit, from a copy with the full id and from one of 0.44.0 with twelve characters.
for x in "$OLD|the full id" "${OLD:0:12}|twelve characters"; do
  set_ "$REWORD" "$B1"; run; again "$OLD" "sub(\"reviewed at .$OLD\"; \"reviewed at \\u0060${x%%|*}\")"; run
  check "a force-push back to the reviewed commit says so, from ${x#*|}" '[ "$r" = 0 ] && [ "$(n)" = 3 ] && last | grep -qF "this head is the commit pass 2 reviewed" && last | grep -qF "The branch is back at the reviewed commit." && last | grep -qF "last at \`${REWORD:0:12}\`" && ! last | grep -qE "no review ran|Only the commits" && ! grep -q "no review ran" "$W/out"'
  again "$REWORD" .; run; check "a later keep from that comment does not say it was kept before, from ${x#*|}" '[ "$r" = 0 ] && [ "$(n)" = 4 ] && last | grep -qF "reviewed at \`${x%%|*}\`" && ! last | grep -qF "already been kept"'
done
set_ "$MERGED" "$B1"; echo "$EVIL" >"$FAKE_DIR/late-head"; run; check "a push while it compared -> nothing is written" 'owed "head moved while"'
set_ "$MERGED" "$B1"; rm "$FAKE_DIR/base-tip"; run; check "the base cannot be read -> 2, nothing written" 'owed "could not read the base" 2'
set_ "$MERGED" ffffffffffffffffffffffffffffffffffffffff; run; check "a commit that is not in the clone -> 2, with the fetch to run" 'owed "git fetch origin main" 2'
# One row per refusal that a mutant run found unwatched.
set_ "$MERGED" "$B1"; REVIEW_BLOCK_AT=bogus run; check "a REVIEW_BLOCK_AT that is neither value -> refused" 'owed "REFUSED"'
set_ "$MERGED" "$B1"; jq -c '.comments += [{id:"e1",body:"x",author:{login:"github-actions"}}]' "$FAKE_DIR/pr.json" >"$W/x" && mv "$W/x" "$FAKE_DIR/pr.json"; echo e1 >"$FAKE_DIR/edited-ids"; echo "e1 stranger" >"$FAKE_DIR/edited-by"; run
check "a trusted comment edited by another login -> nothing is kept" '[ "$r" = 1 ] && [ "$(n)" = 2 ] && grep -q "stranger" "$W/out" && grep -q "review is owed" "$W/out"'
FULL="$OLD"; OLD="${FULL:0:12}"; set_ "$MERGED" "$B1"; run; check "a verdict that names a short commit is not kept" 'owed "short commit"'
OLD="$REBASED"; set_ "$FULL" "$B1"; run; check "a head that starts from an older commit of the base -> a review is owed" 'owed "older commit of main"'
from "$B1"; g commit -q --allow-empty -m e1; OLD=$(g rev-parse HEAD); g commit -q --allow-empty -m e2; E2=$(g rev-parse HEAD)
set_ "$E2" "$B1"; run; check "a reviewed change that is empty is not kept" 'owed "reviewed change is empty"'; OLD="$FULL"
g replace "$EVIL" "$MERGED"; set_ "$EVIL" "$B1"; run; check "a replacement ref of the clone does not stand in for the head" 'owed "is not the one that was reviewed"'; g replace -d "$EVIL" >/dev/null
mkdir -p "$R/.git/info"; echo "$B1" >"$R/.git/info/grafts"; set_ "$MERGED" "$B1"; run; check "a clone with grafts -> 2, nothing written" 'owed "grafts" 2'; rm "$R/.git/info/grafts"
echo "$B0" >"$R/.git/shallow"; set_ "$MERGED" "$B1"; run; check "a shallow clone -> 2, nothing written" 'owed "shallow" 2'; rm "$R/.git/shallow"
set_ "$MERGED" "$B1" review:pending "$MARK" "" other; REVIEW_MARKER_AUTHORS=other run; check "gh signed in as a login that is not listed -> refused" 'owed "not on REVIEW_MARKER_AUTHORS"'
BLOCK="${FB%\`\`\`}$(head -c 60000 /dev/zero | tr '\0' '#')
\`\`\`"; set_ "$MERGED" "$B1"; run; check "a findings block over the size of a comment is not kept" 'owed "too long to repeat"'; unset BLOCK
set_ "$MERGED" "$B1"; REVIEW_MARKER_AUTHORS=, run; check "no listed login -> refused" 'owed "REFUSED"'
set_ "$MERGED" "$B1"; (cd "$R" && "$RC" carry) >"$W/out" 2>&1; r=$?; check "no number -> usage, 2" 'owed "usage" 2'

# Every binding rule file of context-pack.py, changed on the base, owes a review: by the path floor or by the pattern in `carry`.
RULES=(.specify/memory/constitution.md AGENTS.md CLAUDE.md GEMINI.md CONVENTIONS.md REVIEW.md .cursorrules .windsurfrules .clinerules
  .claude/CLAUDE.md .claude/rules/x.md web/.claude/rules/x.md .github/copilot-instructions.md .github/instructions/x.md .cursor/rules/x.mdc CONTRIBUTING.md .github/CONTRIBUTING.md docs/CONTRIBUTING.md)
for f in "${RULES[@]}" .clinerules/a.md "$(printf 'CONVENTIONS-\303\251.md')"; do basemove "$f" 'rule\n'; set_ "$NEW" "$TIP"; run
  check "the base changed $f -> a review is owed" 'owed "main changed a"'; done
python3 -I - "$T/../../.agents/skills/pr-reviewer/scripts/context-pack.py" "${RULES[@]}" >"$W/out" 2>&1 <<'PY'
import ast, re, sys
tree = ast.parse(open(sys.argv[1], encoding="utf-8").read())
fixed = next(ast.literal_eval(n.value) for n in tree.body if isinstance(n, ast.Assign) and n.targets[0].id == "FIXED")
binding = [rx for rx, tier, _ in fixed if tier == "binding"]
alts = [a for rx in binding for a in rx.split("|")]
bad = [a for a in alts if not any(re.fullmatch(a, f) for f in sys.argv[2:])]
print(bad); sys.exit(bool(bad) or len(alts) < 10)
PY
r=$?; check "the rows above cover each binding file context-pack.py names" '[ "$r" = 0 ]'
# A submodule moved under `ignore = all`, which the pull request itself can write.
FULL="$OLD"; from "$B1"; wr .gitmodules '[submodule "lib"]\n\tpath = auth/lib\n\turl = ./lib\n\tignore = all\n'
g update-index --add --cacheinfo "160000,$B0,auth/lib"; g commit -qm sub; OLD=$(g rev-parse HEAD)
g update-index --cacheinfo "160000,$B1,auth/lib"; g commit -qm "move lib"; SUB=$(g rev-parse HEAD)
set_ "$SUB" "$B1"; run; check "a moved submodule that .gitmodules says to ignore -> a review is owed" '[ "$SUB" != "$OLD" ] && owed "is not the one that was reviewed"'
(cd "$R" && g checkout -q -f --detach "$SUB" && bash "$SRC/path-floor.sh" "$OLD" "$SUB") >"$W/out" 2>&1; r=$?; check "path-floor.sh sees that submodule too" '[ "$r" = 0 ] && grep -q "^security max auth/lib" "$W/out"'; OLD="$FULL"
# The base moves a submodule named as a rule file, and the work tree says to ignore it.
from "$B1"; g update-index --add --cacheinfo "160000,$B0,conventions"; g commit -qm "base submodule"; TIP=$(g rev-parse HEAD); g checkout -q -f --detach "$OLD"; g merge -q --no-ff "$TIP" -m sync; NEW=$(g rev-parse HEAD)
printf '[submodule "c"]\n\tpath = conventions\n\turl = ./c\n\tignore = all\n' >"$R/.gitmodules"; set_ "$NEW" "$TIP"; run; rm "$R/.gitmodules"
check "a submodule the base moved and .gitmodules says to ignore -> a review is owed" 'owed "project rules (conventions)"'
# From a folder, with a git setting that hides what is outside it.
g checkout -q -f --detach "$N_CI"; g config diff.relative true; set_ "$N_CI" "$T_CI"; (cd "$R/src" && "$RC" carry 7) >"$W/out" 2>&1; r=$?; g config --unset diff.relative
check "from a folder with diff.relative set, a floor path of the base is still seen" 'owed "mandatory floor"'
# What cannot be read or written: nothing is kept in silence.
g checkout -q -f --detach "$MERGED"; cp -R "$SRC" "$W/src2"; REAL="$RC"; REALGIT="$(command -v git)"; mkdir "$W/shim"; RC="$W/src2/review-cycle.sh"
set_ "$MERGED" "$B1"; echo 'exit 1' >"$W/src2/path-floor.sh"; run; check "the path floor fails -> 2, nothing written" 'owed "could not read what main changed" 2'; cp "$SRC/path-floor.sh" "$W/src2/"
set_ "$MERGED" "$B1"; echo 'raise SystemExit(2)' >"$W/src2/scan-hidden.py"; run; check "the scan of the commit messages fails -> 2, nothing written" 'owed "could not scan" 2'; RC="$REAL"
for x in "--raw|could not compare" "--name-only|could not list"; do
  printf '#!/usr/bin/env bash\ncase " $* " in " diff-tree "*" %s "*) exit 128 ;; esac\nexec "%s" "$@"\n' "${x%%|*}" "$REALGIT" >"$W/shim/git"; chmod +x "$W/shim/git"
  set_ "$MERGED" "$B1"; PATH="$W/shim:$PATH" run; check "git diff-tree ${x%%|*} fails -> 2, nothing written" 'owed "${x#*|}" 2'; done
set_ "$MERGED" "$B1"; rm "$FAKE_DIR/pr.json"; run; check "the pull request cannot be read -> 2" '[ "$r" = 2 ] && grep -qF "could not read #7" "$W/out" && ! grep -qE "pr (comment|edit)" "$FAKE_DIR/calls.log"'
set_ "$MERGED" "$B1"; : >"$FAKE_DIR/fail-comment"; run; check "the comment cannot be posted -> an error, and the label stays" '[ "$r" != 0 ] && [ "$(n)" = 1 ] && [ "$(lab)" = review:pending ] && grep -qF "could not post the marker" "$W/out"'
set_ "$MERGED" "$B1"; : >"$FAKE_DIR/fail-edit"; run; check "the label cannot be moved -> an error that says so" '[ "$r" != 0 ] && [ "$(n)" = 2 ] && grep -qF "the label did not move" "$W/out"'
rm "$FAKE_DIR/fail-edit"; run; check "run again after that, it moves the label and posts nothing" kept
A="$XDG_STATE_HOME/pr-reviewer-fixer/audit.jsonl"; set_ "$MERGED" "$B1"; rm -f "$A"; run
check "the local audit line says from which commit the verdict was kept" 'jq -e --arg o "$OLD" ".kept_from == \$o" "$A" >/dev/null'

printf '%s\n' "${ROWS[@]}"; echo "TOTAL: $PASS passed, $FAIL failed"; [ "$FAIL" = 0 ] && [ "$PASS" -gt 0 ]

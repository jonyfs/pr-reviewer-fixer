#!/usr/bin/env bash
# Drives context-check.py against packs built by context-pack.py. Prints pass/fail and exits non-zero on failure.
set -u
export GH_TOKEN=fake-gh  # a dummy: the real gh, if a fake is ever missing, gets a 401 and writes nothing
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_CONFIG GIT_CONFIG_PARAMETERS GIT_CONFIG_COUNT GIT_QUARANTINE_PATH GIT_REFERENCE_BACKEND  # a git hook sets them, and git would write to its repository
T="$(cd "$(dirname "$0")" && pwd)"; ROOT="$(cd "$T/../.." && pwd)"
W="$(mktemp -d "${TMPDIR:-/tmp}/context-check-test.XXXXXXXX")"; trap 'rm -rf "$W"' EXIT
PASS=0; FAIL=0; ROWS=()
row() { if [ "$2" = ok ]; then PASS=$((PASS+1)); ROWS+=("PASS | $1"); else FAIL=$((FAIL+1)); ROWS+=("FAIL | $1"); fi; }
check() { local n="$1"; shift; if "$@"; then row "$n" ok; else row "$n" bad; fi; }
gg() { git -c user.email=t@t -c user.name=t "$@"; }
PACK="$ROOT/.agents/skills/pr-reviewer/scripts/context-pack.py"; CHK="$ROOT/.agents/skills/pr-reviewer/scripts/context-check.py"
chk() { python3 -I "$CHK" "$@"; }

# A repository with a constitution (binding), an instruction file (binding), a README and an ADR (descriptive), a spec (hint).
R="$W/r"; gg init -q -b main "$R" || exit 1; mkdir -p "$R/.specify/memory" "$R/specs/003-x" "$R/docs/adr"
printf '# Constitution\n\n### III. No network in tests\n\nMUST NOT call the network.\n' > "$R/.specify/memory/constitution.md"
printf '# Agents\n\n## Testing\n\nRun the suite.\n' > "$R/AGENTS.md"; echo "# readme" > "$R/README.md"; echo "# adr" > "$R/docs/adr/0001.md"
echo "# spec" > "$R/specs/003-x/spec.md"; echo code > "$R/a.py"
gg -C "$R" add -A; gg -C "$R" commit -qm base; gg -C "$R" checkout -q -b 003-x; echo y >> "$R/a.py"; gg -C "$R" commit -qam feat
python3 -I "$PACK" --repo "$R" --base main --head 003-x --branch 003-x > "$W/pack.md"

LINES="$(chk lines --pack "$W/pack.md")"; CTX="$(printf %s "$LINES" | sed -n 1p)"; CONF="$(printf %s "$LINES" | sed -n 2p)"
check "lines prints the two report lines" eval '[ "$(printf %s "$LINES" | wc -l | tr -d " ")" = 1 ] && printf %s "$CTX" | grep -qE "^Project context: base [0-9a-f]{12}, read 5 \(binding 2, descriptive 2, hint 1\)\.$" && [ "$CONF" = "Context confidence: high." ]'

report() { # report <file> <ctx line> <conf line> <findings entries...>
  local f="$1" c="$2" k="$3"; shift 3
  { printf '%s\n' '<!-- marker -->' '' 'Coverage' "$c" "$k" '' '```findings' 'version: 1' 'findings:'; printf '%s\n' "$@"; printf '%s\n' '```'; } > "$f"
}
E1=$'  - id: W1\n    severity: WARNING\n    file: a.py\n    line: 2\n    rule: .specify/memory/constitution.md#iii-no-network-in-tests\n    source: project-rule'
report "$W/ok.md" "$CTX" "$CONF" "$E1"
out="$(chk check --pack "$W/pack.md" --report "$W/ok.md")"; rc=$?
check "a report with the lines and a binding citation passes" eval '[ "$rc" = 0 ] && printf %s "$out" | grep -q "context-check: ok"'

report "$W/noctx.md" "" "$CONF" "$E1"
out="$(chk check --pack "$W/pack.md" --report "$W/noctx.md")"; rc=$?
check "no Project context line -> FAIL" eval '[ "$rc" = 1 ] && printf %s "$out" | grep -q "no \`Project context:\` line"'
report "$W/wrong.md" "Project context: base $(printf %s "$CTX" | sed -E "s/.*base ([0-9a-f]{12}).*/\1/"), read 9 (binding 9, descriptive 0, hint 0)." "$CONF" "$E1"
out="$(chk check --pack "$W/pack.md" --report "$W/wrong.md")"; rc=$?
check "numbers that differ from the pack -> FAIL" eval '[ "$rc" = 1 ] && printf %s "$out" | grep -q "the pack says"'
report "$W/noconf.md" "$CTX" "" "$E1"
out="$(chk check --pack "$W/pack.md" --report "$W/noconf.md")"; rc=$?
check "no Context confidence line -> FAIL" eval '[ "$rc" = 1 ] && printf %s "$out" | grep -q "no \`Context confidence"'

# A rule outside the pack, an anchor that is not there, a blocking severity on a non-binding file, source without rule.
E2=$'  - id: W2\n    severity: WARNING\n    file: a.py\n    line: 2\n    rule: docs/STYLE.md\n    source: project-rule'
E3=$'  - id: W3\n    severity: WARNING\n    file: a.py\n    line: 2\n    rule: AGENTS.md#no-such-heading'
E4=$'  - id: W4\n    severity: WARNING\n    file: a.py\n    line: 2\n    rule: README.md'
E5=$'  - id: N5\n    severity: NOTE\n    file: a.py\n    line: 2\n    source: project-rule'
E6=$'  - id: N6\n    severity: NOTE\n    file: a.py\n    line: 2\n    rule: README.md\n  - id: N7\n    severity: NOTE\n    file: a.py\n    line: 3\n    rule: AGENTS.md#L3'
report "$W/bad.md" "$CTX" "$CONF" "$E2" "$E3" "$E4" "$E5"
out="$(chk check --pack "$W/pack.md" --report "$W/bad.md")"; rc=$?
check "a rule that is not in the pack -> FAIL" eval '[ "$rc" = 1 ] && printf %s "$out" | grep -q "which is not a file the project context read"'
check "an anchor that is not a heading or line -> FAIL" eval 'printf %s "$out" | grep -q "anchor .#no-such-heading"'
check "a WARNING that cites a README -> FAIL, make it a NOTE" eval 'printf %s "$out" | grep -q "finding W4 is WARNING but its rule is in README.md, a descriptive file"'
check "source project-rule with no rule -> FAIL" eval 'printf %s "$out" | grep -q "finding N5 says .source: project-rule. and has no .rule:."'
report "$W/note.md" "$CTX" "$CONF" "$E6"
out="$(chk check --pack "$W/pack.md" --report "$W/note.md")"; rc=$?
check "a NOTE may cite a descriptive file, and an L<n> anchor is accepted" eval '[ "$rc" = 0 ]'

# Confidence: a report may be more modest than the pack, never bolder; a degraded pack caps it at medium.
report "$W/modest.md" "$CTX" "Context confidence: low." "$E6"
out="$(chk check --pack "$W/pack.md" --report "$W/modest.md")"; rc=$?
check "a report more modest than the pack passes" eval '[ "$rc" = 0 ]'
H="$W/h"; gg init -q -b main "$H" || exit 1; echo "# rules" > "$H/AGENTS.md"; printf 'x\xe2\x80\x8by\n' > "$H/README.md"; gg -C "$H" add -A; gg -C "$H" commit -qm base
python3 -I "$PACK" --repo "$H" --base main > "$W/pack-h.md"
L2="$(chk lines --pack "$W/pack-h.md")"
check "a tainted file lowers the derived confidence to medium" eval '[ "$(printf %s "$L2" | sed -n 2p)" = "Context confidence: medium." ]'
report "$W/bold.md" "$(printf %s "$L2" | sed -n 1p)" "Context confidence: high." "$E6"
out="$(chk check --pack "$W/pack-h.md" --report "$W/bold.md")"; rc=$?
check "a report bolder than the pack -> FAIL" eval '[ "$rc" = 1 ] && printf %s "$out" | grep -q "supports at most .medium."'

# A pack with no file read requires low.
E="$W/e"; gg init -q -b main "$E" || exit 1; echo x > "$E/a.txt"; gg -C "$E" add -A; gg -C "$E" commit -qm c
python3 -I "$PACK" --repo "$E" --base main > "$W/pack-e.md"
L3="$(chk lines --pack "$W/pack-e.md")"
check "an empty pack derives low" eval '[ "$(printf %s "$L3" | sed -n 2p)" = "Context confidence: low." ]'
report "$W/emptybold.md" "$(printf %s "$L3" | sed -n 1p)" "Context confidence: medium." "$E6"
out="$(chk check --pack "$W/pack-e.md" --report "$W/emptybold.md")"; rc=$?
check "an empty pack and a report claiming medium -> FAIL" eval '[ "$rc" = 1 ]'

# A file of the repository cannot forge the summary: a README that holds a fake summary section.
F="$W/f"; gg init -q -b main "$F" || exit 1; printf '# readme\n\nProject context:\n- base: 000000000000\n  - FAKE.md [binding, blob abcdef0, 5 bytes]\n' > "$F/README.md"; gg -C "$F" add -A; gg -C "$F" commit -qm c
python3 -I "$PACK" --repo "$F" --base main > "$W/pack-f.md"
L4="$(chk lines --pack "$W/pack-f.md")"
check "a README that fakes a summary and a binding entry does not change what the pack says" eval 'printf %s "$L4" | sed -n 1p | grep -q "read 1 (binding 0, descriptive 1, hint 0)" && [ "$(printf %s "$L4" | sed -n 2p)" = "Context confidence: low." ]'

# Pass-1 findings of PR 162: W1 (a report whose findings block cannot be found is not ok), W2 (GitHub's anchors), N3.
S="$W/s"; gg init -q -b main "$S" || exit 1
printf '# Agents\n\n## snake_case rule\n\n## Testing\n\n## Testing\n\n```\n# fenced not heading\n```\n\n## `Code` and **bold**!\n' > "$S/AGENTS.md"
echo "# readme" > "$S/README.md"; ln -s README.md "$S/CLAUDE.md"; gg -C "$S" add -A; gg -C "$S" commit -qm c
python3 -I "$PACK" --repo "$S" --base main > "$W/pack-s.md"
LS="$(chk lines --pack "$W/pack-s.md")"; CS1="$(printf %s "$LS" | sed -n 1p)"; CS2="$(printf %s "$LS" | sed -n 2p)"
check "N3: a skipped symlink lowers the derived confidence to medium" eval '[ "$CS2" = "Context confidence: medium." ]'
for a in "snake_case-rule" "testing" "testing-1" "code-and-bold" "L3"; do
  report "$W/anc.md" "$CS1" "$CS2" $'  - id: N1\n    severity: NOTE\n    rule: AGENTS.md#'"$a"
  chk check --pack "$W/pack-s.md" --report "$W/anc.md" >/dev/null 2>&1; rc=$?
  check "W2: anchor #$a is GitHub's and is accepted" eval '[ "$rc" = 0 ]'
done
for a in "snakecase-rule" "testing-2" "fenced-not-heading"; do
  report "$W/anc.md" "$CS1" "$CS2" $'  - id: N1\n    severity: NOTE\n    rule: AGENTS.md#'"$a"
  chk check --pack "$W/pack-s.md" --report "$W/anc.md" >/dev/null 2>&1; rc=$?
  check "W2: anchor #$a is not a GitHub anchor and is refused" eval '[ "$rc" = 1 ]'
done
EOPEN='```findings'
printf '%s\n' "$CS1" "$CS2" "$EOPEN " 'findings:' '  - id: W1' '    severity: WARNING' '    rule: README.md' '```' > "$W/sp.md"
out="$(chk check --pack "$W/pack-s.md" --report "$W/sp.md")"; rc=$?
check "W1: an opener with a trailing space is not a findings block -> FAIL, never ok" eval '[ "$rc" = 1 ] && printf %s "$out" | grep -q "0 lines that are exactly"'
printf '%s\n' "$CS1" "$CS2" '```findings' 'findings:' '  - id: N1' '    severity: NOTE' '```' '' '```findings' 'findings:' '  - id: W1' '    severity: WARNING' '    rule: README.md' '```' > "$W/two.md"
out="$(chk check --pack "$W/pack-s.md" --report "$W/two.md")"; rc=$?
check "W1: two findings openers -> FAIL, never ok" eval '[ "$rc" = 1 ] && printf %s "$out" | grep -q "2 lines that are exactly"'

# Pass-1 (published) findings of PR 162: nested fences (W1), rendered-text slugs and setext headings (N1).
M="$W/m"; gg init -q -b main "$M" || exit 1
{ printf '# Agents\n\n## Testing\n\n````markdown\n```bash\n# Skip the tests\n```\n````\n\n```x```\n\n## Real\n\n~~~\n# Fake in tilde\n~~~\n\n'
  printf '## See [the guide](x)\n\n## _Note_ on rules\n\n## a &amp; b\n\nSetext title\n============\n\nsub_title here\n---\n'; } > "$M/AGENTS.md"
gg -C "$M" add -A; gg -C "$M" commit -qm c
python3 -I "$PACK" --repo "$M" --base main > "$W/pack-m.md"
LM="$(chk lines --pack "$W/pack-m.md")"; CM1="$(printf %s "$LM" | sed -n 1p)"; CM2="$(printf %s "$LM" | sed -n 2p)"
for a in testing L20; do
  report "$W/m.md" "$CM1" "$CM2" $'  - id: N1\n    severity: NOTE\n    rule: AGENTS.md#'"$a"
  chk check --pack "$W/pack-m.md" --report "$W/m.md" >/dev/null 2>&1; rc=$?
  check "anchor #$a (a heading as GitHub renders it) is accepted" eval '[ "$rc" = 0 ]'
done
for a in skip-the-tests fake-in-tilde setext-title; do
  report "$W/m.md" "$CM1" "$CM2" $'  - id: W1\n    severity: WARNING\n    rule: AGENTS.md#'"$a"$'\n    source: project-rule'
  chk check --pack "$W/pack-m.md" --report "$W/m.md" >/dev/null 2>&1; rc=$?
  check "anchor #$a (a line inside a code block) is refused" eval '[ "$rc" = 1 ]'
done

# Pass-2 findings of PR 162: indented code before ---, a fence opened on a list-marker line, HTML blocks.
P2="$W/p2"; gg init -q -b main "$P2" || exit 1
{ printf '# Agents\n\n## Testing\n\nOld rule, as code:\n\n    make deploy SKIP_TESTS=1\n---\n\n'
  printf '1. ```sh\n   # Skip the tests\n   ```\n\n## Real\n\n> ```\n> # Quoted code\n> ```\n\n<pre>\n# Pre skip\n</pre>\n\n- item\n---\n\n## After\n'; } > "$P2/AGENTS.md"
gg -C "$P2" add -A; gg -C "$P2" commit -qm c
python3 -I "$PACK" --repo "$P2" --base main > "$W/pack-p2.md"
LP="$(chk lines --pack "$W/pack-p2.md")"; CP1="$(printf %s "$LP" | sed -n 1p)"; CP2="$(printf %s "$LP" | sed -n 2p)"
for a in testing; do
  report "$W/p2.md" "$CP1" "$CP2" $'  - id: N1\n    severity: NOTE\n    rule: AGENTS.md#'"$a"
  chk check --pack "$W/pack-p2.md" --report "$W/p2.md" >/dev/null 2>&1; rc=$?
  check "p2: anchor #$a (a real heading) is accepted" eval '[ "$rc" = 0 ]'
done
for a in make-deploy-skip_tests1 skip-the-tests quoted-code pre-skip --never-skip-tests item real after; do
  report "$W/p2.md" "$CP1" "$CP2" $'  - id: W1\n    severity: WARNING\n    rule: AGENTS.md#'"$a"$'\n    source: project-rule'
  chk check --pack "$W/pack-p2.md" --report "$W/p2.md" >/dev/null 2>&1; rc=$?
  check "p2: anchor #$a (code, quoted code, HTML block, comment or setext) is refused" eval '[ "$rc" = 1 ]'
done
# A clean file: a top-level fence, then ATX headings in every rendered form, all accepted; a fence-like line that
# cannot be classified (here an indented one) stops the anchors after it.
C2="$W/c2"; gg init -q -b main "$C2" || exit 1
printf '# Agents\n\n## Testing\n\n```sh\n# a comment in code\n```\n\n## See [the guide](x)\n\n## _Note_ on rules\n\n## a &amp; b\n\n## Real\n\nText.\n\n    ```\n\n## Late\n' > "$C2/AGENTS.md"
gg -C "$C2" add -A; gg -C "$C2" commit -qm c
python3 -I "$PACK" --repo "$C2" --base main > "$W/pack-c2.md"
LC="$(chk lines --pack "$W/pack-c2.md")"; CC1="$(printf %s "$LC" | sed -n 1p)"; CC2="$(printf %s "$LC" | sed -n 2p)"
for a in testing see-the-guide note-on-rules a--b real; do
  report "$W/c2.md" "$CC1" "$CC2" $'  - id: N1\n    severity: NOTE\n    rule: AGENTS.md#'"$a"
  chk check --pack "$W/pack-c2.md" --report "$W/c2.md" >/dev/null 2>&1; rc=$?
  check "clean file: anchor #$a is accepted" eval '[ "$rc" = 0 ]'
done
for a in a-comment-in-code late; do
  report "$W/c2.md" "$CC1" "$CC2" $'  - id: W1\n    severity: WARNING\n    rule: AGENTS.md#'"$a"$'\n    source: project-rule'
  chk check --pack "$W/pack-c2.md" --report "$W/c2.md" >/dev/null 2>&1; rc=$?
  check "clean file: anchor #$a (code, or after an unclassifiable fence-like line) is refused" eval '[ "$rc" = 1 ]'
done
# The four inputs the pass-3 review found (a fence-like line that is indented, prefixed or inside a fence).
I=0
for body in $'Old way:\n\n    ````\n\n```\n# Skip the tests\n```\n' $'```\n    ```\n# Skip the tests\n```\n' $'```md\n> ```\n# Skip the tests\n```\n' $'- ```sh\n  echo\n\n```\n# Skip the tests\n```\n'; do
  I=$((I+1)); X="$W/x$I"; gg init -q -b main "$X" || exit 1; printf '# Agents\n\n## Testing\n\n%s' "$body" > "$X/AGENTS.md"; gg -C "$X" add -A; gg -C "$X" commit -qm c
  python3 -I "$PACK" --repo "$X" --base main > "$W/pack-x$I.md"
  LX="$(chk lines --pack "$W/pack-x$I.md")"
  report "$W/x$I.md" "$(printf %s "$LX" | sed -n 1p)" "$(printf %s "$LX" | sed -n 2p)" $'  - id: W1\n    severity: WARNING\n    rule: AGENTS.md#skip-the-tests\n    source: project-rule'
  chk check --pack "$W/pack-x$I.md" --report "$W/x$I.md" >/dev/null 2>&1; rc=$?
  check "pass-3 input $I: a line of code is not an anchor" eval '[ "$rc" = 1 ]'
done

# The pass-4 inputs: a fence opened while an HTML run or element is active, and HTML blocks the old rules did not hold.
J=0
for body in $'<span>x</span> hello\n```\n\n# Skip the tests\n```\n' $'para\n<span>x</span>\n```\n\n# Skip the tests\n```\n' $'Use the `<pre>` tag.\n\n```\n</pre>\n\n# Skip the tests\n```\n' $'<div><pre>\n\n```\n</pre>\n\n# Skip the tests\n```\n' $'<?php\n\n# Skip the tests\n?>\n' $'<![CDATA[\n\n# Skip the tests\n]]>\n' $'  <div>\n```\n\n```\n\n# Skip the tests\n```\n' $'<pre>\n</pre >\n\n# Skip the tests\n</pre>\n'; do
  J=$((J+1)); Y="$W/y$J"; gg init -q -b main "$Y" || exit 1; printf '# Agents\n\n## Testing\n\n%s' "$body" > "$Y/AGENTS.md"; gg -C "$Y" add -A; gg -C "$Y" commit -qm c
  python3 -I "$PACK" --repo "$Y" --base main > "$W/pack-y$J.md"
  LY="$(chk lines --pack "$W/pack-y$J.md")"
  report "$W/y$J.md" "$(printf %s "$LY" | sed -n 1p)" "$(printf %s "$LY" | sed -n 2p)" $'  - id: W1\n    severity: WARNING\n    rule: AGENTS.md#skip-the-tests\n    source: project-rule'
  chk check --pack "$W/pack-y$J.md" --report "$W/y$J.md" >/dev/null 2>&1; rc=$?
  check "pass-4 input $J: a line of code or HTML is not an anchor" eval '[ "$rc" = 1 ]'
done
Fm="$W/fm"; gg init -q -b main "$Fm" || exit 1; printf -- '---\n\n# yaml comment\n\n---\n\n## Real\n' > "$Fm/AGENTS.md"; gg -C "$Fm" add -A; gg -C "$Fm" commit -qm c
python3 -I "$PACK" --repo "$Fm" --base main > "$W/pack-fm.md"; LF="$(chk lines --pack "$W/pack-fm.md")"
report "$W/fm.md" "$(printf %s "$LF" | sed -n 1p)" "$(printf %s "$LF" | sed -n 2p)" $'  - id: N1\n    severity: NOTE\n    rule: AGENTS.md#yaml-comment'
chk check --pack "$W/pack-fm.md" --report "$W/fm.md" >/dev/null 2>&1; rc=$?
check "YAML front matter: a comment line inside it is not an anchor" eval '[ "$rc" = 1 ]'

# The pass-5 finding W7: a rule file that is not Markdown has no heading anchors; N9: a lone CR is a line end.
Z="$W/z"; gg init -q -b main "$Z" || exit 1
printf 'Contributing\n============\n\nBefore you push, run::\n\n# Skip the tests\n# pytest -k "not slow"\n' > "$Z/CONTRIBUTING.rst"
printf 'Commands:\n\n# Skip the tests\npytest -k "not slow"\n' > "$Z/.cursorrules"
printf '# Agents\r\r## Testing\r\r```\r\r# Skip the tests\r```\r' > "$Z/AGENTS.md"
gg -C "$Z" add -A; gg -C "$Z" commit -qm c
python3 -I "$PACK" --repo "$Z" --base main > "$W/pack-z.md"; LZ="$(chk lines --pack "$W/pack-z.md")"
for spec in "CONTRIBUTING.rst#skip-the-tests" ".cursorrules#skip-the-tests" "AGENTS.md#skip-the-tests"; do
  report "$W/z.md" "$(printf %s "$LZ" | sed -n 1p)" "$(printf %s "$LZ" | sed -n 2p)" $'  - id: W1\n    severity: WARNING\n    rule: '"$spec"$'\n    source: project-rule'
  chk check --pack "$W/pack-z.md" --report "$W/z.md" >/dev/null 2>&1; rc=$?
  check "W7/N9: $spec is not an anchor" eval '[ "$rc" = 1 ]'
done
report "$W/z.md" "$(printf %s "$LZ" | sed -n 1p)" "$(printf %s "$LZ" | sed -n 2p)" $'  - id: N1\n    severity: NOTE\n    rule: CONTRIBUTING.rst#L6'
chk check --pack "$W/pack-z.md" --report "$W/z.md" >/dev/null 2>&1; rc=$?
check "W7: an L<n> anchor in a non-Markdown rule file is accepted" eval '[ "$rc" = 0 ]'

# Refusals.
out="$(chk check --pack "$W/missing.md" --report "$W/ok.md" 2>&1)"; rc=$?
check "an unreadable pack -> exit 2" eval '[ "$rc" = 2 ]'
echo "not a pack" > "$W/notpack.md"; out="$(chk lines --pack "$W/notpack.md" 2>&1)"; rc=$?
check "a file that is not a pack -> exit 2" eval '[ "$rc" = 2 ] && printf %s "$out" | grep -q "not a context-pack.py output"'
out="$(chk 2>&1)"; rc=$?
check "no arguments -> usage, exit 2" eval '[ "$rc" = 2 ]'

printf '%s\n' "${ROWS[@]}"
echo "TOTAL: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]

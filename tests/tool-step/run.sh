#!/usr/bin/env bash
# Tests for tool-step.py: linters at base only, suppressions on added lines, tool results on changed
# lines only, a missing or failing tool as one line, refusals. The tools are fakes on PATH, so the rows
# hold whatever shellcheck or ruff is installed.
# usage: run.sh <scripts dir>
set -u
S="$(cd "${1:?usage: run.sh <scripts dir>}" && pwd)"
T="$S/tool-step.py"
pass=0; fail=0
ok()  { pass=$((pass+1)); }
bad() { fail=$((fail+1)); printf 'FAIL %s\n' "$1"; }
has()  { case "$2" in *"$3"*) ok ;; *) bad "$1: expected [$3] in [$2]" ;; esac; }
hasnt(){ case "$2" in *"$3"*) bad "$1: unexpected [$3] in [$2]" ;; *) ok ;; esac; }

W="$(mktemp -d "${TMPDIR:-/tmp}/tool-step-test.XXXXXX")"
trap 'rm -rf "$W"' EXIT
R="$W/repo"; mkdir -p "$R" "$W/bin" "$W/nobin"
g() { git -C "$R" -c user.email=t@t -c user.name=t -c commit.gpgsign=false "$@"; }
g init -q

# ---- base commit
mkdir -p "$R/.github/workflows" "$R/sub"
printf 'line-length = 100\n' > "$R/ruff.toml"
printf 'jobs:\n  l:\n    steps:\n      - run: shellcheck scripts/*.sh\n' > "$R/.github/workflows/ci.yml"
printf '[tool.black]\n' > "$R/sub/pyproject.toml"
printf 'old\nold2\nold3\n' > "$R/keep.sh"
printf 'x = 1\n' > "$R/gone.py"
g add -A; g commit -qm base; BASE=$(g rev-parse HEAD)

# ---- head commit
printf '{}' > "$R/.eslintrc.json"
printf 'old\nnew line\nold3\n' > "$R/keep.sh"
g rm -q gone.py
printf 'import os  # noqa: F401\nimport re  # noqa: F401 used by the plugin loader\ny = 2  # type: ignore[assignment]\n' > "$R/a.py"
printf 'x = 1 // NOSONAR false positive on this generated id\n' > "$R/b.js"
printf 'see # noqa: E501 in the style guide\n' > "$R/doc.md"
printf '#!/bin/sh\n# shellcheck disable=SC2086\necho $1\n' > "$R/with space.sh"
printf 'bin\0ary # noqa\n' > "$R/blob.sh"
g add -A; g commit -qm head; HEAD=$(g rev-parse HEAD)

cd "$R" || exit 1

# ---- linters: read at base, never at head
out=$(python3 "$T" linters "$BASE"); rc=$?
[ $rc -eq 0 ] && ok || bad "linters exit $rc"
has   "linters ruff config"            "$out" "linter ruff config ruff.toml ci no"
has   "linters shellcheck from ci"     "$out" "linter shellcheck config - ci yes"
hasnt "linters eslint added at head"   "$out" "eslint"
out=$(python3 "$T" linters "$HEAD")
has   "linters eslint at its own base" "$out" "linter eslint config .eslintrc.json ci no"

# pyproject.toml with [tool.ruff] counts; [tool.black] does not
printf '[tool.ruff]\nselect = ["E"]\n' > "$R/sub/pyproject.toml"; rm -f "$R/ruff.toml"
g add -A; g commit -qm pyproject; PP=$(g rev-parse HEAD)
out=$(python3 "$T" linters "$PP")
has   "linters pyproject tool.ruff"    "$out" "linter ruff config sub/pyproject.toml ci no"

# ---- suppressions
out=$(python3 "$T" suppressions "$BASE" "$HEAD"); rc=$?
[ $rc -eq 0 ] && ok || bad "suppressions exit $rc"
has   "noqa without reason"            "$out" "a.py:1 suppression noqa reason no"
has   "noqa with reason"               "$out" "a.py:2 suppression noqa reason yes"
has   "type ignore with code only"     "$out" "a.py:3 suppression type-ignore reason no"
has   "NOSONAR with reason"            "$out" "b.js:1 suppression NOSONAR reason yes"
has   "shellcheck disable, path with a space" "$out" "with space.sh:2 suppression shellcheck-disable reason no"
hasnt "prose file skipped"             "$out" "doc.md"
hasnt "unchanged line not reported"    "$out" "keep.sh"

# ---- run, with fake tools
cat > "$W/bin/shellcheck" <<'EOF'
#!/bin/sh
[ "$1" = "--version" ] && { echo "version: fake"; exit 0; }
case " $* " in *" --norc "*) ;; *) echo "no --norc" >&2; exit 3 ;; esac
f=""; for a in "$@"; do f="$a"; done
echo "$f:1:1: warning: old line [SC2086]"
echo "$f:2:6: warning: Double quote to prevent globbing. [SC2086]"
echo "$f:3:1: note: note on a changed line of another file [SC2015]"
exit 1
EOF
cat > "$W/bin/ruff" <<'EOF'
#!/bin/sh
[ "$1" = "--version" ] && { echo "ruff fake"; exit 0; }
case " $* " in *" --isolated "*) ;; *) exit 2 ;; esac
f=""; for a in "$@"; do f="$a"; done
echo "$f:1:1: F401 [*] old format on a changed line"
echo "$f:3:1: error[B006] new format on a changed line"
echo "$f:9:1: E722 not a changed line"
exit 1
EOF
chmod +x "$W/bin/shellcheck" "$W/bin/ruff"
out=$(PATH="$W/bin:$PATH" python3 "$T" run "$BASE" "$HEAD"); rc=$?
[ $rc -eq 0 ] && ok || bad "run exit $rc"
has   "shellcheck on a changed line"   "$out" "keep.sh:2 shellcheck SC2086 Double quote to prevent globbing."
hasnt "shellcheck on an unchanged line" "$out" "keep.sh:1 "
hasnt "keep.sh line 3 unchanged"       "$out" "keep.sh:3 "
has   "shellcheck by shebang, path with a space" "$out" "with space.sh:3 shellcheck SC2015"
has   "ruff old format"                "$out" "a.py:1 ruff F401 old format on a changed line"
has   "ruff new format"                "$out" "a.py:3 ruff B006 new format on a changed line"
hasnt "ruff unchanged line"            "$out" "not a changed line"
hasnt "deleted file skipped"           "$out" "gone.py"
hasnt "binary file skipped"            "$out" "blob.sh"
hasnt "no missing line"                "$out" "tool-missing"

# a tool that is not installed: one line, exit 0, nothing else from it
printf '#!/bin/sh\nexit 127\n' > "$W/nobin/ruff"; chmod +x "$W/nobin/ruff"
out=$(PATH="$W/nobin:/usr/bin:/bin" python3 "$T" run "$BASE" "$HEAD"); rc=$?
[ $rc -eq 0 ] && ok || bad "run with missing tools exit $rc"
has   "ruff missing (shim that fails)"  "$out" "tool-missing ruff"
hasnt "no ruff results when missing"    "$out" " ruff "
if ! command -v shellcheck >/dev/null 2>&1 || [ "$(command -v shellcheck)" != /usr/bin/shellcheck ]; then
  has "shellcheck missing"              "$out" "tool-missing shellcheck"
fi

# a tool that errors: one tool-error line per file, no results
cat > "$W/bin/ruff" <<'EOF'
#!/bin/sh
[ "$1" = "--version" ] && exit 0
echo "error: unknown rule selector" >&2
exit 2
EOF
out=$(PATH="$W/bin:$PATH" python3 "$T" run "$BASE" "$HEAD")
has   "ruff error reported"             "$out" "tool-error ruff a.py"
hasnt "no ruff result on error"         "$out" "a.py:1 ruff"

# no changed shell or Python: nothing at all
out=$(PATH="$W/nobin:/usr/bin:/bin" python3 "$T" run "$HEAD" "$HEAD")
[ -z "$out" ] && ok || bad "empty change prints nothing: [$out]"

# ---- refusals
python3 "$T" >/dev/null 2>&1; [ $? -eq 2 ] && ok || bad "no arguments: exit 2"
python3 "$T" linters >/dev/null 2>&1; [ $? -eq 2 ] && ok || bad "linters without base: exit 2"
python3 "$T" run "$BASE" >/dev/null 2>&1; [ $? -eq 2 ] && ok || bad "run without head: exit 2"
python3 "$T" run "$BASE" nosuchref >/dev/null 2>&1; [ $? -eq 2 ] && ok || bad "unknown ref: exit 2"
python3 "$T" suppressions --output=x "$HEAD" >/dev/null 2>&1; [ $? -eq 2 ] && ok || bad "option-looking ref: exit 2"

printf '%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]

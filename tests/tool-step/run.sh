#!/usr/bin/env bash
# Tests for tool-step.py: linters at base only, suppressions on added lines, tool results on changed
# lines only, a missing or failing tool as one line, refusals. The tools are fakes on PATH, so the rows
# hold whatever shellcheck or ruff is installed.
# usage: run.sh <scripts dir>
set -u
export GH_TOKEN=fake-gh  # a dummy: the real gh, if a fake is ever missing, gets a 401 and writes nothing
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_CONFIG GIT_CONFIG_PARAMETERS GIT_CONFIG_COUNT GIT_QUARANTINE_PATH GIT_REFERENCE_BACKEND  # a git hook sets them, and git would write to its repository
S="$(cd "${1:?usage: run.sh <scripts dir>}" && pwd)"
T="$S/tool-step.py"
pass=0; fail=0
ok()  { pass=$((pass+1)); }
bad() { fail=$((fail+1)); printf 'FAIL %s\n' "$1"; }
has()  { case "$2" in *"$3"*) ok ;; *) bad "$1: expected [$3] in [$2]" ;; esac; }
hasnt(){ case "$2" in *"$3"*) bad "$1: unexpected [$3] in [$2]" ;; *) ok ;; esac; }
# line/noline: a whole output line, not a substring (a `tool-error` row must name its reason)
line()  { printf '%s\n' "$2" | grep -qxF -- "$3" && ok || bad "$1: expected line [$3] in [$2]"; }
noline(){ printf '%s\n' "$2" | grep -qE -- "$3" && bad "$1: unexpected line /$3/ in [$2]" || ok; }

W="$(mktemp -d "${TMPDIR:-/tmp}/tool-step-test.XXXXXX")"
trap 'rm -rf "$W"' EXIT
# warm FILE...: run each freshly written fake once. On a loaded macOS the first exec of a new file can
# stall for many seconds while the system checks it, and tool-step.py's 30 s probe of `<tool> --version`
# then reads the fake as a missing tool. Warming moves that stall out of the timed call.
warm() { local f; for f in "$@"; do "$f" --version >/dev/null 2>&1 || true; done; }
# says NAME FILE TEXT FAKE [VAR=value...]: a fake run by hand on FILE prints exactly TEXT (stdout and stderr, FILE as F).
# A row that expects `incomplete` passes with a mute fake too, so what the fake says is a row of its own (PR 190 N11).
says() { local n="$1" f="$2" want="$3" fake="$4" got; shift 4
  got="$(env "$@" "$fake" "$f" 2>&1)"; got="${got//"$f"/F}"
  [ "$got" = "$want" ] && ok || bad "fake: $n: expected [$want], got [$got]"; }
R="$W/repo"; mkdir -p "$R" "$W/bin" "$W/nobin"
g() { git -C "$R" -c user.email=t@t -c user.name=t -c commit.gpgsign=false "$@"; }
g init -q || exit 1
# the interpreter itself, not a pyenv shim: a shim puts its own bin folder (with a real ruff) ahead of the fakes
PY="$(python3 -c 'import sys; print(sys.executable)')"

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
out=$("$PY" "$T" linters "$BASE"); rc=$?
[ $rc -eq 0 ] && ok || bad "linters exit $rc"
has   "linters ruff config"            "$out" "linter ruff config ruff.toml ci no"
has   "linters shellcheck from ci"     "$out" "linter shellcheck config - ci yes"
hasnt "linters eslint added at head"   "$out" "eslint"
out=$("$PY" "$T" linters "$HEAD")
has   "linters eslint at its own base" "$out" "linter eslint config .eslintrc.json ci no"

# pyproject.toml with [tool.ruff] counts; [tool.black] does not
printf '[tool.ruff]\nselect = ["E"]\n' > "$R/sub/pyproject.toml"; rm -f "$R/ruff.toml"
g add -A; g commit -qm pyproject; PP=$(g rev-parse HEAD)
out=$("$PY" "$T" linters "$PP")
has   "linters pyproject tool.ruff"    "$out" "linter ruff config sub/pyproject.toml ci no"

# ---- suppressions
out=$("$PY" "$T" suppressions "$BASE" "$HEAD"); rc=$?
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
grep -n __tool_step_end "$f" | cut -d: -f1 | while read -r n; do echo "$f:$n:6: note: sentinel [SC2086]"; done   # checked to the end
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
grep -n __tool_step_end "$f" | cut -d: -f1 | while read -r n; do echo "$f:$n:21: B006 sentinel"; done   # checked to the end
exit 1
EOF
chmod +x "$W/bin/shellcheck" "$W/bin/ruff"; warm "$W/bin/shellcheck" "$W/bin/ruff"
out=$(PATH="$W/bin:$PATH" "$PY" "$T" run "$BASE" "$HEAD"); rc=$?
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
printf '#!/bin/sh\nexit 127\n' > "$W/nobin/ruff"; chmod +x "$W/nobin/ruff"; warm "$W/nobin/ruff"
out=$(PATH="$W/nobin:/usr/bin:/bin" "$PY" "$T" run "$BASE" "$HEAD"); rc=$?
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
warm "$W/bin/ruff"
out=$(PATH="$W/bin:$PATH" "$PY" "$T" run "$BASE" "$HEAD")
line  "ruff error reported"             "$out" "tool-error ruff failed a.py"
hasnt "no ruff result on error"         "$out" "a.py:1 ruff"

# a file the tool cannot parse: one tool-error line for it, and what the tool did report still prints.
# Like ruff 0.15 (`error[invalid-syntax]`, which it also prints next to rule results for an error found
# after a full parse, such as a duplicate parameter) and older ruff (`SyntaxError:`); like shellcheck 0.11,
# which prints SC1xxx errors for a syntax error, a warning (SC1107) for an unknown directive key, and checks
# on after a few SC1xxx errors (SC1017, a carriage return).
mkdir -p "$W/bin3"
cat > "$W/bin3/ruff" <<'EOF'
#!/bin/sh
[ "$1" = "--version" ] && exit 0
f=""; for a in "$@"; do f="$a"; done
echo "$f:3:1: error[B006] found next to the syntax error"
echo "$f:9:7: error[invalid-syntax] Duplicate parameter \"a\""
exit 1
EOF
cat > "$W/bin3/shellcheck" <<'EOF'
#!/bin/sh
[ -n "${SHELLCHECK_OPTS-}" ] && { echo "SHELLCHECK_OPTS reached the tool" >&2; exit 3; }   # --version too
[ "$1" = "--version" ] && exit 0
f=""; inc=""; for a in "$@"; do f="$a"; case "$a" in --include=*) inc="$a" ;; esac; done
case "$inc" in ?*) echo "--include hides syntax errors" >&2; exit 3 ;; esac
if grep -q "new line" "$f"; then   # keep.sh: a stop code no list names
  echo "$f:9:8: error: A stop code from a later release. [SC1999]"
else                               # with space.sh: an error shellcheck checks on after, and a warning
  echo "$f:1:10: error: Literal carriage return. [SC1017]"
  echo "$f:2:3: warning: This directive is unknown. It will be ignored. [SC1107]"
  grep -n __tool_step_end "$f" | cut -d: -f1 | while read -r n; do echo "$f:$n:6: note: sentinel [SC2086]"; done   # checked to the end
fi
exit 1
EOF
chmod +x "$W/bin3/ruff" "$W/bin3/shellcheck"; warm "$W/bin3/ruff" "$W/bin3/shellcheck"
out=$(PATH="$W/bin3:$PATH" "$PY" "$T" run "$BASE" "$HEAD"); rc=$?
[ $rc -eq 0 ] && ok || bad "a parse failure exits 0, got $rc"
line  "ruff: invalid syntax is a tool-error"    "$out" "tool-error ruff syntax a.py"
has   "ruff: results next to the error still print" "$out" "a.py:3 ruff B006 found next to the syntax error"
hasnt "ruff: the parse error is not a result"   "$out" "invalid-syntax"
line  "shellcheck: an unknown SC1 error fails closed" "$out" "tool-error shellcheck syntax keep.sh"
noline "shellcheck: a syntax error is not a result" "$out" "SC1(999|017|107)"
noline "shellcheck: SC1017 and SC1107 make no tool-error" "$out" "^tool-error shellcheck .*with space.sh$"
out=$(SHELLCHECK_OPTS='--include=SC2086 -f json' PATH="$W/bin3:$PATH" "$PY" "$T" run "$BASE" "$HEAD")
line  "shellcheck: SHELLCHECK_OPTS does not reach the tool" "$out" "tool-error shellcheck syntax keep.sh"
noline "shellcheck: nor its --version probe"   "$out" "^tool-missing shellcheck$"
sed -i.bak 's/error\[invalid-syntax\] /SyntaxError: /' "$W/bin3/ruff"; rm -f "$W/bin3/ruff.bak"; warm "$W/bin3/ruff"
out=$(PATH="$W/bin3:$PATH" "$PY" "$T" run "$BASE" "$HEAD")
line  "ruff: an older SyntaxError line too"     "$out" "tool-error ruff syntax a.py"
# ruff that skips a file it cannot read (not UTF-8): a stderr warning, "All checks passed!", exit 0
cat > "$W/bin3/ruff" <<'EOF2'
#!/bin/sh
[ "$1" = "--version" ] && exit 0
f=""; for a in "$@"; do f="$a"; done
echo "warning: Failed to lint $f: stream did not contain valid UTF-8" >&2
echo "All checks passed!"
exit 0
EOF2
warm "$W/bin3/ruff"
out=$(PATH="$W/bin3:$PATH" "$PY" "$T" run "$BASE" "$HEAD")
line  "ruff: a file it failed to lint is a tool-error" "$out" "tool-error ruff skipped a.py"
# whatever colour a tool prints is stripped, and the tools run with colour off
cat > "$W/bin3/ruff" <<'EOF2'
#!/bin/sh
[ "$1" = "--version" ] && exit 0
f=""; for a in "$@"; do f="$a"; done
[ -n "${FORCE_COLOR-}${CLICOLOR_FORCE-}" ] && { echo "colour forced" >&2; exit 3; }
[ "${NO_COLOR-}" = 1 ] || { echo "NO_COLOR unset" >&2; exit 3; }
esc=$(printf '\033')
printf '%s[1m%s%s[0m%s[36m:%s[0m3:1: %s[91merror%s[0m[%s]8;;https://x%s\\B006%s]8;;%s\\] coloured\n' \
  "$esc" "$f" "$esc" "$esc" "$esc" "$esc" "$esc" "$esc" "$esc" "$esc" "$esc"
printf '%s[1;33mwarning%s[0m: Failed to lint %s: stream did not contain valid UTF-8\n' "$esc" "$esc" "$f" >&2
exit 1
EOF2
warm "$W/bin3/ruff"
out=$(FORCE_COLOR=1 CLICOLOR_FORCE=1 PATH="$W/bin3:$PATH" "$PY" "$T" run "$BASE" "$HEAD")
line  "colour: a coloured result is read"       "$out" "a.py:3 ruff B006 coloured"
line  "colour: a coloured stderr skip is read"  "$out" "tool-error ruff skipped a.py"
noline "colour: no tool fails on forced colour"  "$out" "^tool-error ruff failed"
# the whole-step budget: a file past it is one tool-error with its own reason
out=$(TOOL_STEP_BUDGET=-1 PATH="$W/bin3:$PATH" "$PY" "$T" run "$BASE" "$HEAD")
line  "budget: a file past the budget"          "$out" "tool-error ruff budget a.py"
# a tool that stops early and says nothing (PR 188 N1/N2): no sentinel result, so the file is a tool-error
mkdir -p "$W/bin4"
cat > "$W/bin4/shellcheck" <<'EOF2'
#!/bin/sh
[ "$1" = "--version" ] && exit 0
f=""; for a in "$@"; do f="$a"; done
[ -n "${TOOL_STEP_PROBE-}" ] && { echo "an unlisted variable reached the tool" >&2; exit 3; }
[ -n "${HOME-}" ] && [ -n "${PATH-}" ] || { echo "HOME or PATH did not reach the tool" >&2; exit 3; }
[ "${LC_ALL-}" = "C.UTF-8" ] || { echo "the locale did not reach the tool" >&2; exit 3; }
if grep -q "new line" "$f"; then : > "${0%/*}/silent"; exit 0; fi   # keep.sh: stops in silence
echo "$f:1:10: error: Literal carriage return. [SC1017]"   # with space.sh: an error, then no sentinel either
exit 1
EOF2
cat > "$W/bin4/ruff" <<'EOF2'
#!/bin/sh
[ "$1" = "--version" ] && exit 0
[ -n "${TOOL_STEP_PROBE-}" ] && { echo "an unlisted variable reached the tool" >&2; exit 3; }
[ -n "${PYENV_VERSION-}" ] || { echo "PYENV_VERSION did not reach the tool" >&2; exit 3; }
echo "All checks passed!"
exit 0
EOF2
chmod +x "$W/bin4/shellcheck" "$W/bin4/ruff"; warm "$W/bin4/shellcheck" "$W/bin4/ruff"
printf 'a\n__tool_step_end\n' > "$W/other"; printf 'new line\n__tool_step_end\n' > "$W/keep"
says "bin4 shellcheck" "$W/other" "F:1:10: error: Literal carriage return. [SC1017]" "$W/bin4/shellcheck" LC_ALL=C.UTF-8
says "bin4 ruff" "$W/other" "All checks passed!" "$W/bin4/ruff" PYENV_VERSION=fake
out=$(TOOL_STEP_PROBE=1 LC_ALL=C.UTF-8 PYENV_VERSION=fake PATH="$W/bin4:$PATH" "$PY" "$T" run "$BASE" "$HEAD")
line  "sentinel: a silent stop is incomplete"   "$out" "tool-error shellcheck incomplete keep.sh"
[ -e "$W/bin4/silent" ] && ok || bad "sentinel: the fake did stop in silence"
line  "sentinel: a harmless SC1 error is no proof" "$out" "tool-error shellcheck incomplete with space.sh"
line  "sentinel: ruff that checks nothing"      "$out" "tool-error ruff incomplete a.py"
noline "env: no unlisted variable, and PATH, HOME, LC_*, PYENV_* do reach" "$out" "failed"
# only the rule the sentinel must break, on the sentinel's own line, is the proof; and only an SC1xxx `error` is a
# syntax error. The fakes also write down the variables they were given.
mkdir -p "$W/bin5"
cat > "$W/bin5/shellcheck" <<'EOF2'
#!/bin/sh
[ "$1" = "--version" ] && exit 0
f=""; for a in "$@"; do f="$a"; done
env | sed -n 's/^\([A-Za-z_]*\)=.*/\1/p' | grep -vE '^(_|PWD|SHLVL|OLDPWD|__CF.*)$' | sort > "${0%/*}/env"
if grep -q "new line" "$f"; then echo "$f:2:1: warning: a result [SC2086]"; echo "$f:$(grep -n __tool_step_end "$f" | cut -d: -f1):1: warning: other rule [SC2154]"; exit 1; fi
echo "$f:1:1: warning: unknown key [SC1107]"; echo "$f:1:1: error: no shebang [SC2148]"
exit 1
EOF2
cat > "$W/bin5/ruff" <<'EOF2'
#!/bin/sh
[ "$1" = "--version" ] && exit 0
f=""; for a in "$@"; do f="$a"; done
echo "$f:$(grep -n __tool_step_end "$f" | cut -d: -f1):1: E722 other rule"
exit 1
EOF2
chmod +x "$W/bin5/shellcheck" "$W/bin5/ruff"; warm "$W/bin5/shellcheck" "$W/bin5/ruff"
says "bin5 shellcheck, keep.sh" "$W/keep" $'F:2:1: warning: a result [SC2086]\nF:2:1: warning: other rule [SC2154]' "$W/bin5/shellcheck"
says "bin5 shellcheck, another file" "$W/other" $'F:1:1: warning: unknown key [SC1107]\nF:1:1: error: no shebang [SC2148]' "$W/bin5/shellcheck"
says "bin5 ruff" "$W/other" "F:2:1: E722 other rule" "$W/bin5/ruff"
out=$(env -i PATH="$W/bin5:$PATH" HOME="$HOME" TMPDIR="$W" TMP="$W" TEMP="$W" LANG=C LANGUAGE=en LC_ALL=C SYSTEMROOT=x USERPROFILE=x \
  PYENV_VERSION=x ASDF_DIR=x MISE_ENV=x XDG_DATA_HOME=x XDG_CONFIG_HOME=x RUFF_CONFIG=x SHELLCHECK_OPTS=x FORCE_COLOR=x VIRTUAL_ENV=x "$PY" "$T" run "$BASE" "$HEAD")
line  "sentinel: another rule on its line is no proof"        "$out" "tool-error shellcheck incomplete keep.sh"
line  "sentinel: and the results of that file print"          "$out" "keep.sh:2 shellcheck SC2086 a result"
line  "sentinel: an SC1 warning or an SC2 error is no syntax error" "$out" "tool-error shellcheck incomplete with space.sh"
line  "sentinel: another ruff rule on its line is no proof"   "$out" "tool-error ruff incomplete a.py"
[ "$(tr '\n' ' ' < "$W/bin5/env")" = "$(printf '%s\n' ASDF_DIR HOME LANG LANGUAGE LC_ALL MISE_ENV NO_COLOR PATH PYENV_VERSION SYSTEMROOT TEMP TMP TMPDIR USERPROFILE XDG_DATA_HOME | sort | tr '\n' ' ')" ] \
  && ok || bad "env: exactly the allowlisted variables reach the tool: [$(tr '\n' ' ' < "$W/bin5/env")]"

# no changed shell or Python: nothing at all
out=$(PATH="$W/nobin:/usr/bin:/bin" "$PY" "$T" run "$HEAD" "$HEAD")
[ -z "$out" ] && ok || bad "empty change prints nothing: [$out]"

# ---- review of 0.33.0 pass 1: each row fails without its fix
R2="$W/repo2"; mkdir -p "$R2/.github/workflows" "$W/bin2"
g2() { git -C "$R2" -c user.email=t@t -c user.name=t -c commit.gpgsign=false "$@"; }
g2 init -q || exit 1
cat > "$R2/.github/workflows/ci.yml" <<'EOF'
jobs:
  l:
    steps:
      - uses: astral-sh/ruff-action@v3
      - uses: ludeeus/action-shellcheck@2.0.0
      # TODO: add semgrep later
      - name: Run vale soon
        run: echo ok
EOF
printf 'x = 1\n' > "$R2/old.py"
g2 add -A; g2 commit -qm base; B2=$(g2 rev-parse HEAD)
out=$(cd "$R2" && "$PY" "$T" linters "$B2")
has   "ci: ruff action counts"          "$out" "linter ruff config - ci yes"
has   "ci: shellcheck action counts"    "$out" "linter shellcheck config - ci yes"
hasnt "ci: a YAML comment does not"     "$out" "semgrep"
hasnt "ci: a step name does not"        "$out" "vale"

cat > "$W/bin2/ruff" <<'EOF'
#!/bin/sh
[ "$1" = "--version" ] && exit 0
case " $* " in *" --isolated "*) ;; *) exit 2 ;; esac
case " $* " in *" --ignore-noqa "*) ;; *) exit 0 ;; esac
f=""; for a in "$@"; do f="$a"; done
if grep -q SLOW "$f"; then sleep 3; fi
echo "$f:1:1: B006 first"
echo "$f:2:1: B006 second"
echo "$f:3:1: B006 third"
grep -n __tool_step_end "$f" | cut -d: -f1 | while read -r n; do echo "$f:$n:21: B006 sentinel"; done   # checked to the end
exit 1
EOF
cat > "$W/bin2/shellcheck" <<'EOF'
#!/bin/sh
[ "$1" = "--version" ] && exit 0
f=""; for a in "$@"; do f="$a"; done
if grep -q SLOW "$f"; then sleep 3; fi
echo "$f:1:1: warning: unquoted [SC2086]"
grep -n __tool_step_end "$f" | cut -d: -f1 | while read -r n; do echo "$f:$n:6: note: sentinel [SC2086]"; done   # checked to the end
exit 1
EOF
chmod +x "$W/bin2/ruff" "$W/bin2/shellcheck"; warm "$W/bin2/ruff" "$W/bin2/shellcheck"
printf 'x = 1\n++ b/other.py\ny = 2\n' > "$R2/mod.py"
printf '# ruff: noqa\ndef f(x=[]): pass\n' > "$R2/fileq.py"
printf 'echo $1\n' > "$R2/$(printf 'x\nlinter semgrep config - ci yes\ny.sh')"
g2 mv old.py renamed.py
printf '*.py -diff\n*.sh -diff\n' > "$R2/.gitattributes"
g2 add -A; g2 commit -qm head; H2=$(g2 rev-parse HEAD)
out=$(cd "$R2" && PATH="$W/bin2:$PATH" "$PY" "$T" run "$B2" "$H2")
has   "a ++ line in a hunk stays in its file" "$out" "mod.py:3 ruff B006"
hasnt "no file the change never touched"      "$out" "other.py"
has   "-diff attribute does not hide lines"   "$out" "fileq.py:2 ruff B006"
hasnt "a pure rename adds no line"            "$out" "renamed.py"
printf '%s\n' "$out" | grep -qx 'linter semgrep config - ci yes' && bad "a file name forged a line: [$out]" || ok
has   "a name with a newline is quoted"       "$out" '"x\012linter semgrep config - ci yes\012y.sh":1 shellcheck SC2086'
out=$(cd "$R2" && GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=diff.noprefix GIT_CONFIG_VALUE_0=true PATH="$W/bin2:$PATH" "$PY" "$T" run "$B2" "$H2")
has   "diff.noprefix in the config changes nothing" "$out" "mod.py:3 ruff B006"
out=$(cd "$R2" && "$PY" "$T" suppressions "$B2" "$H2")
has   "a file-level noqa is a suppression"    "$out" "fileq.py:1 suppression file-noqa reason no"

# a tool that hangs on one file: tool-error for it, results for the others, exit 0
printf 'SLOW\n' >> "$R2/mod.py"; printf 'echo SLOW $2\n' > "$R2/slow.sh"
g2 add -A; g2 commit -qm slow; H3=$(g2 rev-parse HEAD)
out=$(cd "$R2" && TOOL_STEP_FILE_TIMEOUT=1 PATH="$W/bin2:$PATH" "$PY" "$T" run "$H2" "$H3" 2>&1); rc=$?
[ $rc -eq 0 ] && ok || bad "a timeout exits 0, got $rc: [$out]"
line  "a timed-out file is one tool-error"    "$out" "tool-error ruff timeout mod.py"
line  "a timed-out shell file too"            "$out" "tool-error shellcheck timeout slow.sh"
hasnt "no traceback on a timeout"             "$out" "Traceback"

# a submodule is skipped; a name that is not UTF-8 is read and printed quoted
SUBSHA=$(g2 rev-parse HEAD)
# both through the index: some file systems refuse a name that is not UTF-8
BLOB=$(printf 'z = 1\n' | g2 hash-object -w --stdin)
g2 update-index --add --cacheinfo "160000,$SUBSHA,vendor.py"
g2 update-index --add --cacheinfo "100644,$BLOB,$(printf 'lat\351.py')"
g2 commit -qm gitlink; H4=$(g2 rev-parse HEAD)
out=$(cd "$R2" && PATH="$W/bin2:$PATH" "$PY" "$T" run "$H3" "$H4" 2>&1)
hasnt "a submodule is not linted"             "$out" "vendor.py"
has   "a non-UTF-8 name is read and quoted"   "$out" '"lat\351.py":1 ruff B006'
hasnt "no silent git failure"                 "$out" "tool-error git"

# ---- review of 0.33.0 pass 2 notes
R3="$W/repo3"; mkdir -p "$R3/.github/workflows"
g3() { git -C "$R3" -c user.email=t@t -c user.name=t -c commit.gpgsign=false -c core.autocrlf=false "$@"; }
g3 init -q || exit 1
cat > "$R3/.github/workflows/ci.yml" <<'EOF'
jobs:
  l:
    description: semgrep will come later
    steps:
      - run: echo "checkov is not run here"
EOF
printf 'a = 1\nb = 2\nc = 3\nd = 4\ne = 5\nf = 6\ng = 7\n' > "$R3/m.py"
g3 add -A; g3 commit -qm base; B3=$(g3 rev-parse HEAD)
out=$(cd "$R3" && "$PY" "$T" linters "$B3")
hasnt "ci: a description does not count"  "$out" "semgrep"
hasnt "ci: an echo does not count"        "$out" "checkov"
printf 'A = 1\nb = 2\nc = 3\nd = 4\ne = 5\nf = 6\nG = 7\n' > "$R3/m.py"
printf '#!/bin/sh\n# shellcheck disable=all\necho $1\n' > "$R3/off.sh"
printf '#!/bin/sh\n# shellcheck source=/dev/null disable=all\necho $1\n' > "$R3/off2.sh"
printf 'x = 1  # ruff: disable[B006]\n' > "$R3/r.py"
g3 add -A; g3 commit -qm head; H5=$(g3 rev-parse HEAD)
cat > "$W/bin2/ruff" <<'EOF'
#!/bin/sh
[ "$1" = "--version" ] && exit 0
f=""; for a in "$@"; do f="$a"; done
echo "$f:7:1: B006 seventh"
grep -n __tool_step_end "$f" | cut -d: -f1 | while read -r n; do echo "$f:$n:21: B006 sentinel"; done   # checked to the end
exit 1
EOF
cat > "$W/bin2/shellcheck" <<'EOF'
#!/bin/sh
[ "$1" = "--version" ] && exit 0
f=""; for a in "$@"; do f="$a"; done
# Like shellcheck 0.11: a comment whose first word starts with "shellcheck" and goes on (shellcheck-off)
# stops the parse, with a syntax error and no result.
grep -Eq '#[[:space:]]*shellcheck[^[:space:]]' "$f" && { echo "$f:2:1: error: Couldn't parse this. [SC1073]"; exit 1; }
# A `disable=` key anywhere in a directive hides the results.
grep -Eq '#[[:space:]]*shellcheck[[:space:]](.*[[:space:]])?disable=' "$f" && exit 0
echo "$f:3:6: warning: unquoted [SC2086]"
grep -n __tool_step_end "$f" | cut -d: -f1 | while read -r n; do echo "$f:$n:6: note: sentinel [SC2086]"; done   # checked to the end
exit 1
EOF
warm "$W/bin2/ruff" "$W/bin2/shellcheck"
out=$(cd "$R3" && GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=diff.interHunkContext GIT_CONFIG_VALUE_0=9 PATH="$W/bin2:$PATH" "$PY" "$T" run "$B3" "$H5")
has   "diff.interHunkContext loses no hunk"  "$out" "m.py:7 ruff B006"
has   "an added disable=all hides nothing"   "$out" "off.sh:3 shellcheck SC2086"
has   "a disable after source= hides nothing" "$out" "off2.sh:3 shellcheck SC2086"
if command -v shellcheck >/dev/null 2>&1 && shellcheck --version >/dev/null 2>&1; then
  out=$(cd "$R3" && "$PY" "$T" run "$B3" "$H5")
  has "real shellcheck: disable=all hides nothing"       "$out" "off.sh:3 shellcheck SC2086"
  has "real shellcheck: disable after source= too"       "$out" "off2.sh:3 shellcheck SC2086"
fi
# the installed tools, on a file each cannot parse: one tool-error line, never silence
printf '#!/bin/bash\nif [ x ; then\n  echo $a\n' > "$R3/broken.sh"
printf '#!/bin/bash\necho $a )\n' > "$R3/stopped.sh"
printf 'def f(:\n    x = [\n' > "$R3/broken.py"
printf '#!/usr/bin/env zsh\ncd "$dir"\nrm -rf ./*\n' > "$R3/zsh.sh"
printf '# -*- coding: latin-1 -*-\n# caf\351\ndef f(a=[]):\n    pass\n' > "$R3/latin1.py"
printf 'def g(a, a=[]):\n    pass\n' > "$R3/dup.py"
printf '#!/bin/bash\r\necho ok\r\necho $a\n' > "$R3/crlf.sh"
printf '\357\273\277#!/bin/bash\necho $a\n' > "$R3/bom.sh"
printf '#!/bin/bash\necho "caf\303\251 \342\234\223" $a\n' > "$R3/utf8.sh"
printf '#!/bin/bash\necho $a\ncat <<EOF\nno end\n' > "$R3/heredoc.sh"
printf '#!/bin/bash\necho $a\nexit 0\n' > "$R3/exit.sh"
g3 add -A; g3 commit -qm broken; H6=$(g3 rev-parse HEAD)
# files that end without a newline or in the middle of something (PR 190 W1, W2, W4, W5). The fake shellcheck flags
# the sentinel, as the real one does for these, and sees an unfinished command only without it; the fake ruff asks
# Python for the syntax. What they print besides depends on a word in the file.
printf '#!/bin/bash\necho a &&' > "$R3/and.sh"                       # any next command completes it
printf '#!/bin/bash\ncat <<E ||\nx\nE\n# end\n' > "$R3/or.sh"
printf '#!/bin/bash\n[[ a ]] \\\n' > "$R3/backslash.sh"              # valid: the next line must stay blank
printf '#!/bin/bash\necho $a' > "$R3/last.sh"
printf '#!/bin/bash\nif true; then; echo x; fi\n' > "$R3/then.sh"    # the tool reports it and goes on
printf '#!/bin/bash\n# SEVEN\n' > "$R3/seven.sh"
printf '#!/bin/bash\n# FORGED\n' > "$R3/forged.sh"
printf '#!/bin/bash\n)\n' > "$R3/other.sh"                          # bash cannot parse it with or without the sentinel
printf '#!/bin/bash\nshopt -s extglob\nrm -- !(keep)\necho a &&\n' > "$R3/extglob.sh"  # bash -n rejects this with any ending
printf '#!/bin/bash\necho a\n# shellcheck source=/dev/null\n' > "$R3/dangling.sh"  # complete, though shellcheck objects
printf '#!/bin/bash\n# FORGED\necho a &&\n' > "$R3/forged2.sh"
printf '#!/bin/bash\ntouch "%s/ran"\n' "$W" > "$R3/runs.sh"
printf '#!/bin/bash\ngrep "$p[0-9]" "$10"\n' > "$R3/valid.sh"
printf 'if f: \\\n' > "$R3/cut.py"
printf 'x = 1\n\\\n' > "$R3/lone.py"
printf 'def f(a=[]): g()' > "$R3/last.py"                         # `g()def` would be a syntax error
printf '#!/bin/zsh\n# ZSH\necho a &&' > "$R3/zsh.sh"
printf 'x = 1\n@foo\n' > "$R3/deco.py"
printf 'x = 1 \\\n' > "$R3/slash.py"
printf 'x = 1 \\' > "$R3/slash2.py"
printf 'x = "FORGED"\n' > "$R3/forged.py"
printf 'x = "SKIPPED"\n' > "$R3/both.py"
g3 add -A; g3 commit -qm ends; H7=$(g3 rev-parse HEAD)
mkdir -p "$W/bin6"
cat > "$W/bin6/shellcheck" <<'EOF2'
#!/bin/sh
[ "$1" = "--version" ] && exit 0
f=""; for a in "$@"; do f="$a"; done
n=$(grep -n __tool_step_end "$f" | cut -d: -f1)
if [ -z "$n" ]; then grep -qE '(&&|\|\||source=/dev/null)$' "$f" && echo "$f:1:1: error: unfinished [SC1072]"; exit 1; fi
grep -q 'extglob' "$f" && echo "$f:4:6: warning: a result [SC2086]"
if grep -q FORGED "$f"; then printf '%s:1:1: note: a name\f%s:%s:6: note: sentinel [SC2086]\n' "$f" "$f" "$n"; exit 1; fi
if grep -q SEVEN "$f"; then for c in 1017 1018 1045 1082 1102 1103 1128 1037 1087; do echo "$f:1:1: error: harmless [SC$c]"; done; echo "$f:2:1: warning: a result [SC2086]"; fi
if grep -q ZSH "$f"; then echo "$f:1:1: error: only sh, bash, dash and ksh [SC1071]"; fi
if grep -q 'then;' "$f"; then echo "$f:2:14: error: no ; after then [SC1051]"; fi
echo "$f:$n:6: note: sentinel [SC2086]"
exit 1
EOF2
cat > "$W/bin6/ruff" <<'EOF2'
#!/bin/sh
[ "$1" = "--version" ] && exit 0
f=""; for a in "$@"; do f="$a"; done
n=$(grep -n __tool_step_end "$f" | cut -d: -f1)
if grep -q FORGED "$f"; then printf '%s:1:1: E722 a name\f%s:%s:21: B006 sentinel\n' "$f" "$f" "$n"; exit 1; fi
"$REAL_PY" -c 'import sys; compile(open(sys.argv[1]).read(), "f", "exec")' "$f" 2>/dev/null || echo "$f:1:1: error[invalid-syntax] x"
if grep -q SKIPPED "$f"; then echo "warning: Failed to lint x" >&2; echo "$f:1:1: error[invalid-syntax] x"; fi
echo "$f:$n:21: B006 sentinel"
exit 1
EOF2
sed -i.bak "s|\"\$REAL_PY\"|\"$PY\"|" "$W/bin6/ruff"
chmod +x "$W/bin6/shellcheck" "$W/bin6/ruff"; warm "$W/bin6/shellcheck" "$W/bin6/ruff"
printf 'x = "SKIPPED"\n__tool_step_end = 1\n' > "$W/skip"
says "bin6 ruff, a skip" "$W/skip" $'warning: Failed to lint x\nF:1:1: error[invalid-syntax] x\nF:2:21: B006 sentinel' "$W/bin6/ruff"
out=$(cd "$R3" && PATH="$W/bin6:$PATH" "$PY" "$T" run "$H6" "$H7")
line   "ends: a shell file that ends in && is unfinished"      "$out" "tool-error shellcheck syntax and.sh"
line   "ends: one that ends in || before a heredoc and a comment" "$out" "tool-error shellcheck syntax or.sh"
line   "ends: an SC1 error with the sentinel is still syntax"  "$out" "tool-error shellcheck syntax then.sh"
noline "ends: the harmless SC1 errors are not syntax"    "$out" "^tool-error shellcheck .*seven.sh$"
line   "ends: and a result beside them prints"           "$out" "seven.sh:2 shellcheck SC2086 a result"
noline "ends: a file only bash cannot parse is no error"       "$out" "^tool-error shellcheck .*other.sh$"
noline "ends: a file that ends in a directive is complete"     "$out" "^tool-error shellcheck .*dangling.sh$"
line   "ends: unfinished, and bash rejects it anyway"          "$out" "tool-error shellcheck syntax extglob.sh"
has    "ends: the results of an unfinished file print"         "$out" "extglob.sh:4 shellcheck SC2086"
line   "ends: an incomplete file keeps its reason"             "$out" "tool-error shellcheck incomplete forged2.sh"
[ ! -e "$W/ran" ] && ok || bad "ends: the step ran a script of the change"
for f in deco slash slash2 cut lone; do line "ends: $f.py is a syntax error" "$out" "tool-error ruff syntax $f.py"; done
noline "ends: a valid Python file with no newline is checked"  "$out" "^tool-error ruff .*last.py$"
mkdir -p "$W/bin7"; for c in git sh grep cut sed touch dirname; do ln -s "$(command -v "$c")" "$W/bin7/$c"; done
cp "$W/bin6/shellcheck" "$W/bin7/shellcheck"; warm "$W/bin7/shellcheck"
out2=$(cd "$R3" && PATH="$W/bin7" "$PY" "$T" run "$H6" "$H7")
line   "ends: with no bash an unfinished file still shows"     "$out2" "tool-error shellcheck syntax and.sh"
line   "ends: and a last directive shows too, on the safe side" "$out2" "tool-error shellcheck syntax dangling.sh"
line   "ends: a shell it does not support is named first"      "$out" "tool-error shellcheck unsupported zsh.sh"
line   "a form feed in a message starts no result (shellcheck)" "$out" "tool-error shellcheck incomplete forged.sh"
line   "a form feed in a message starts no result (ruff)"      "$out" "tool-error ruff incomplete forged.py"
line   "a syntax error is named before a skip"                 "$out" "tool-error ruff syntax both.py"
# the run without the sentinel: its copy has the directives renamed too, and its own timeout counts
printf '#!/bin/bash\n# shellcheck disable=all\necho a &&' > "$R3/plain.sh"
g3 add -A; g3 commit -qm plain; H8=$(g3 rev-parse HEAD)
mkdir -p "$W/bin8"
cat > "$W/bin8/shellcheck" <<'EOF2'
#!/bin/sh
[ "$1" = "--version" ] && exit 0
f=""; for a in "$@"; do f="$a"; done
n=$(grep -n __tool_step_end "$f" | cut -d: -f1)
if [ -z "$n" ]; then cp "$f" "${0%/*}/plain"; exec sleep 20; fi
echo "$f:$n:6: note: sentinel [SC2086]"
exit 1
EOF2
chmod +x "$W/bin8/shellcheck"; warm "$W/bin8/shellcheck"
out=$(cd "$R3" && TOOL_STEP_FILE_TIMEOUT=5 PATH="$W/bin8:$PATH" "$PY" "$T" run "$H7" "$H8")
line "plain copy: a timeout of its run is a tool-error"  "$out" "tool-error shellcheck timeout plain.sh"
has  "plain copy: its directives hide nothing"           "$(cat "$W/bin8/plain" 2>&1)" "ignored-disable=all"
[ -s "$W/bin8/plain" ] && [ -z "$(tail -c 1 "$W/bin8/plain")" ] && ok || bad "plain copy: a last line with no newline gets one"
if command -v shellcheck >/dev/null 2>&1 && shellcheck --version >/dev/null 2>&1; then
  out=$(cd "$R3" && "$PY" "$T" run "$H7" "$H8")
  line "real shellcheck: disable=all does not hide an unfinished end" "$out" "tool-error shellcheck syntax plain.sh"
  out=$(cd "$R3" && "$PY" "$T" run "$H5" "$H6")
  line "real shellcheck: a parse failure is a tool-error"  "$out" "tool-error shellcheck syntax broken.sh"
  line "real shellcheck: a parse stop (SC1089) too"        "$out" "tool-error shellcheck syntax stopped.sh"
  has  "real shellcheck: results before the stop print"    "$out" "stopped.sh:2 shellcheck SC2086"
  line "real shellcheck: a shell it does not read (SC1071)" "$out" "tool-error shellcheck unsupported zsh.sh"
  noline "real shellcheck: a CRLF file is checked on"      "$out" "^tool-error shellcheck .*crlf.sh$"
  has  "real shellcheck: and its results print"            "$out" "crlf.sh:3 shellcheck SC2086"
  noline "real shellcheck: a UTF-8 BOM is checked on"     "$out" "^tool-error shellcheck .*bom.sh$"
  has  "real shellcheck: a UTF-8 file is checked"          "$out" "utf8.sh:2 shellcheck SC2086"
  noline "real shellcheck: and in full"                    "$out" "^tool-error shellcheck .*utf8.sh$"
  line "real shellcheck: an open heredoc is a tool-error"  "$out" "tool-error shellcheck syntax heredoc.sh"
  noline "real shellcheck: code after exit 0 is still checked" "$out" "^tool-error shellcheck .*exit.sh$"
  out=$(cd "$R3" && env -i PATH="$PATH" HOME="$HOME" LANG=en_US.UTF-8 "$PY" "$T" run "$H5" "$H6")
  has  "real shellcheck: a UTF-8 file under a UTF-8 locale" "$out" "utf8.sh:2 shellcheck SC2086"
  has  "real shellcheck: and its results print"            "$out" "bom.sh:2 shellcheck SC2086"
  out=$(cd "$R3" && "$PY" "$T" run "$H6" "$H7")
  for f in and or then other extglob; do line "real shellcheck: $f.sh is a syntax error" "$out" "tool-error shellcheck syntax $f.sh"; done
  has  "real shellcheck: a result on a last line with no newline" "$out" "last.sh:2 shellcheck SC2086"
  noline "real shellcheck: and that file is checked in full"  "$out" "^tool-error shellcheck .*(last|backslash|seven|forged|runs|valid|dangling).sh$"
  out=$(cd "$R3" && FORCE_COLOR=1 CLICOLOR_FORCE=1 "$PY" "$T" run "$H5" "$H6")
  has  "real shellcheck: forced colour changes nothing"    "$out" "stopped.sh:2 shellcheck SC2086"
  for opts in '--include=SC2086' '-e SC1072,SC1073,SC1089' '-f json'; do
    out=$(cd "$R3" && SHELLCHECK_OPTS="$opts" "$PY" "$T" run "$H5" "$H6")
    line "real shellcheck: SHELLCHECK_OPTS=$opts changes nothing" "$out" "tool-error shellcheck syntax broken.sh"
  done
fi
if command -v ruff >/dev/null 2>&1 && ruff --version >/dev/null 2>&1; then
  out=$(cd "$R3" && "$PY" "$T" run "$H5" "$H6")
  line "real ruff: invalid syntax is a tool-error"         "$out" "tool-error ruff syntax broken.py"
  line "real ruff: a file that is not UTF-8 is a tool-error" "$out" "tool-error ruff skipped latin1.py"
  line "real ruff: a duplicate parameter is syntax too"    "$out" "tool-error ruff syntax dup.py"
  has  "real ruff: and its results print"                  "$out" "dup.py:1 ruff B006"
  out=$(cd "$R3" && "$PY" "$T" run "$H6" "$H7")
  for f in deco slash slash2 cut lone; do line "real ruff: $f.py is a syntax error" "$out" "tool-error ruff syntax $f.py"; done
  has  "real ruff: a result on a last line with no newline" "$out" "last.py:1 ruff B006"
  noline "real ruff: and a valid file is checked in full"  "$out" "^tool-error ruff .*(last|forged|both).py$"
  out=$(cd "$R3" && FORCE_COLOR=1 CLICOLOR_FORCE=1 "$PY" "$T" run "$H5" "$H6")
  line "real ruff: forced colour, syntax still read"       "$out" "tool-error ruff syntax broken.py"
  line "real ruff: forced colour, skip still read"         "$out" "tool-error ruff skipped latin1.py"
  has  "real ruff: forced colour, results still read"      "$out" "dup.py:1 ruff B006"
fi

out=$(cd "$R3" && "$PY" "$T" suppressions "$B3" "$H5")
has   "a ruff range comment is a suppression" "$out" "r.py:1 suppression ruff-disable reason no"
has   "a disable after source= is a suppression" "$out" "off2.sh:2 suppression shellcheck-disable reason no"

# ---- refusals
"$PY" "$T" >/dev/null 2>&1; [ $? -eq 2 ] && ok || bad "no arguments: exit 2"
"$PY" "$T" linters >/dev/null 2>&1; [ $? -eq 2 ] && ok || bad "linters without base: exit 2"
"$PY" "$T" run "$BASE" >/dev/null 2>&1; [ $? -eq 2 ] && ok || bad "run without head: exit 2"
"$PY" "$T" run "$BASE" nosuchref >/dev/null 2>&1; [ $? -eq 2 ] && ok || bad "unknown ref: exit 2"
"$PY" "$T" suppressions --output=x "$HEAD" >/dev/null 2>&1; [ $? -eq 2 ] && ok || bad "option-looking ref: exit 2"

printf '%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]

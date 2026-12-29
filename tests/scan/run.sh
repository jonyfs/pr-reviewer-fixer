#!/usr/bin/env bash
# Drives the model-key scan of tests/run-all.sh (`run-all.sh --scan-only`) and its GH_TOKEN check (`--token-scan-only`)
# against planted trees, and the refusal of the five fakes of gh.
# Every planted file lives in a scratch copy under tests/scan/work-*/ (gitignored), never in the
# work tree, and the scratch copy is its own git repository because the scan asks git which files
# to read (the tracked ones and the untracked ones .gitignore does not hide). The keys are built
# from pieces at run time, so this file does not match the scan.
# Usage: run.sh   (no arguments; TEST_TAG names the scratch directory)
set -u
export GH_TOKEN=fake-gh  # a dummy: the real gh, if a fake is ever missing, gets a 401 and writes nothing
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_CONFIG GIT_CONFIG_PARAMETERS GIT_CONFIG_COUNT GIT_QUARANTINE_PATH GIT_REFERENCE_BACKEND  # a git hook sets them, and git would write to its repository
unset REVIEW_BLOCK_AT PUSH_GUARD_ALLOW_SENSITIVE
T="$(cd "$(dirname "$0")" && pwd)"
export GIT_CEILING_DIRECTORIES="$T"  # a failed `git init` must not send git up into this checkout
ROOT="$(cd "$T/../.." && pwd)"
W="$T/work-${TEST_TAG:-main}"; rm -rf "$W"; mkdir -p "$W"
PASS=0; FAIL=0; ROWS=()
row() { if [ "$2" = ok ]; then PASS=$((PASS + 1)); ROWS+=("ok   | $1"); else FAIL=$((FAIL + 1)); ROWS+=("FAIL | $1 :: $(tail -c 400 "$W/out" | tr '\n' ' ')"); fi; }
check() { local name="$1"; shift; if "$@"; then row "$name" ok; else row "$name" bad; fi; }

KEY="uses: anthropic""s/claude-code-""action@v1"
trees=(.github/workflows .github/scripts .github/actions/foo .agents/skills/pr-reviewer/templates
       .agents/skills/pr-fixer/templates .agents/skills/pr-reviewer/scripts .agents/skills/pr-fixer/scripts
       tests/foo)

# mkfix <dir>: a clean copy of the layout the scan reads, as its own git repository, with the real
# tests/run-all.sh. The real script is copied from the work tree, so the rows test what is edited.
mkfix() {
  local d="$1" t; mkdir -p "$d"
  for t in "${trees[@]}"; do mkdir -p "$d/$t"; echo "echo clean" >"$d/$t/ok.sh"; done
  echo "echo clean" >"$d/install.sh"; echo "* @owner" >"$d/.github/CODEOWNERS"
  printf 'state-*/\nwork-*/\n' >"$d/.gitignore"
  cp "$ROOT/tests/run-all.sh" "$d/tests/run-all.sh"
  ( cd "$d" && git init -q && git add -A ) >/dev/null 2>&1 || { echo "cannot make the scratch repository"; exit 1; }
}
# scan <dir> [env...]: run the scan alone in a fixture; sets r and writes $W/out.
scan() { local d="$1"; shift; r=0; env "$@" bash "$d/tests/run-all.sh" --scan-only >"$W/out" 2>&1 || r=$?; }
has() { grep -qF -- "$1" "$W/out"; }
has_whole() { grep -qxF -- "$1" "$W/out"; }

# The real work tree's status, before and after, over the paths this suite plants (the scanned trees, install.sh,
# .github, .gitignore and tests/run-all.sh) and the instruction and skill paths no run may change (AGENTS.md, CLAUDE.md
# and the whole .agents folder), so a planted file that lands in the real tree is caught. Only those paths: the other
# suites, and the person or agent who started the run, may change other files of the tree while this suite runs (a
# note at the root, for example), and a whole-tree compare failed on that (PR 85 N5, PR 86 N1, PR 87 N5; PR 88 W2).
PLANTED_PATHS=("${trees[@]}" install.sh .github .gitignore tests/run-all.sh AGENTS.md CLAUDE.md .agents)
real_status() { git -C "$ROOT" status --porcelain --untracked-files=all -- "${PLANTED_PATHS[@]}" 2>&1; }
S0="$(real_status)"
F="$W/fix"; mkfix "$F"
scan "$F"
check "a clean tree: exit 0 and the pass line" eval '[ $r = 0 ] && has "no model action or provider key"'
check "the real work tree is clean too" eval 'bash "$ROOT/tests/run-all.sh" --scan-only >"$W/out" 2>&1'

# plant <path> [content]: write a file in the fixture and add it to the index, the way a change
# reaches the scan. unplant <path>: take it out of the index and the work tree again.
plant() { mkdir -p "$(dirname "$F/$1")"; printf '%s\n' "${2:-$KEY}" >"$F/$1"; git -C "$F" add -f -- "$1" >/dev/null 2>&1; }
unplant() { git -C "$F" rm -qf --cached -- "$1" >/dev/null 2>&1; rm -f "$F/$1"; }
found() { [ $r = 1 ] && has "a model action or provider key appears"; }

# A tracked key in each scanned tree is found whatever the file or the folder is called: an ordinary
# name, run-all.sh (the scan once skipped it), a name with a space, a newline or a leading dash, and
# folders called state-x and work-x (the scan once skipped those under tests/).
for t in "${trees[@]}"; do
  for n in x.yml run-all.sh "a b.yml" $'a\nb.yml' -r.yml state-x/x.yml work-x/x.yml work-x/run-all.sh; do
    plant "$t/$n"; scan "$F"
    check "tracked key in $t/$(printf %q "$n"): exit 1 and named" found
    unplant "$t/$n"; rmdir "$F/$t/state-x" "$F/$t/work-x" 2>/dev/null
  done
done
plant install.sh "$KEY"; scan "$F"
check "the key in the root install.sh: exit 1" found
plant install.sh "echo clean"
plant .github/CODEOWNERS "$KEY"; scan "$F"
check "the key in .github/CODEOWNERS: exit 1" found
plant .github/CODEOWNERS "* @owner"
# tests/run-all.sh is scanned like any other file: its pattern is written in pieces.
cp "$F/tests/run-all.sh" "$W/run-all.bak"; printf '# %s\n' "$KEY" >>"$F/tests/run-all.sh"; scan "$F"
check "the key in tests/run-all.sh itself: exit 1" found
cp "$W/run-all.bak" "$F/tests/run-all.sh"
# A tracked file whose content was changed after it was added is read from the work tree.
plant tests/foo/late.sh "echo clean"; printf '%s\n' "$KEY" >"$F/tests/foo/late.sh"; scan "$F"
check "a tracked file edited after git add: the work tree copy is read, exit 1" found
unplant tests/foo/late.sh

# The other patterns, in a file with an ordinary name.
for k in "codex-""action@v1" "ANTHROPIC""_API_KEY" "OPENAI""_API_KEY" "FIXER_PUSH""_TOKEN" "openai/""codex"; do
  plant .github/workflows/y.yml "x: $k"; scan "$F"
  check "$k in a workflow: exit 1" found
  unplant .github/workflows/y.yml
done
scan "$F"
check "after the planted files are removed the tree is clean again" eval '[ $r = 0 ]'

# What .gitignore hides is not read (scratch in work-*/ and state-*/); a new file that is not
# ignored is read before it is `git add`ed.
mkdir -p "$F/tests/foo/work-1" "$F/.agents/skills/pr-fixer/scripts/state-1"
printf '%s\n' "$KEY" >"$F/tests/foo/work-1/f"
printf '%s\n' "$KEY" >"$F/.agents/skills/pr-fixer/scripts/state-1/f"
scan "$F"
check "an ignored key (scratch in work-* and state-*): not read, exit 0" eval '[ $r = 0 ]'
check "it still prints the pass line" has "no model action or provider key"
printf '%s\n' "$KEY" >"$F/tests/foo/untracked.yml"; scan "$F"
check "an untracked key in an ordinary place, not yet git added: exit 1 and named" found
rm -f "$F/tests/foo/untracked.yml"
mkdir -p "$F/.github/workflows/new dir"; printf '%s\n' "$KEY" >"$F/.github/workflows/new dir/n.yml"
scan "$F"
check "an untracked key in a new folder under .github: exit 1 and named" found
rm -rf "$F/tests/foo/work-1" "$F/.agents/skills/pr-fixer/scripts/state-1" \
  "$F/.github/workflows/new dir"
# A tracked clean file in a folder with such a name is simply read (no refusal).
plant tests/foo/work-1/f "echo clean"; plant .github/state-notes/n.md "notes"; scan "$F"
check "a tracked clean file in work-*/ and state-*/ folders: exit 0" eval '[ $r = 0 ]'
unplant tests/foo/work-1/f; unplant .github/state-notes/n.md; rmdir "$F/tests/foo/work-1" "$F/.github/state-notes" 2>/dev/null

# The checkout's own path does not matter: a copy under work-projects/ and one under state-x/.
for d in "$W/work-projects/repo" "$W/state-x/repo" "$W/plain/repo"; do
  mkfix "$d"; scan "$d"
  check "a clean copy at ${d#"$W"/}: exit 0" eval '[ $r = 0 ]'
  for t in tests/foo .github/workflows; do
    printf '%s\n' "$KEY" >"$d/$t/k.yml"; git -C "$d" add -f "$t/k.yml" >/dev/null 2>&1; scan "$d"
    check "a tracked key in ${d#"$W"/}/$t: exit 1 and named" found
  done
done

# git's pathspec variables must not change what is listed (a literal `*` would list nothing).
plant .agents/skills/pr-reviewer/templates/p.yml; scan "$F" GIT_LITERAL_PATHSPECS=1
check "GIT_LITERAL_PATHSPECS=1 exported: the glob pathspecs still list the templates, exit 1" found
scan "$F" GIT_NOGLOB_PATHSPECS=1
check "GIT_NOGLOB_PATHSPECS=1 exported: the same, exit 1" found
unplant .agents/skills/pr-reviewer/templates/p.yml
scan "$F" GIT_LITERAL_PATHSPECS=1
check "GIT_LITERAL_PATHSPECS=1 on a clean tree: exit 0 and the pass line" \
  eval '[ $r = 0 ] && has "no model action or provider key"'

# The scan hands grep 100 files at a time. A tree of more than 100 files, with a key in the 100th
# file, the 101st (the first of the second batch) and the last, so a batch that is skipped, cut
# short or stepped over would miss one. The positions come from the same listing the scan uses.
B="$W/big"; mkfix "$B"; mkdir -p "$B/tests/foo/many"
for ((n = 1; n <= 130; n++)); do
  echo "echo clean $n" >"$B/tests/foo/many/f$(printf %03d $n).sh"
done
git -C "$B" add -A >/dev/null 2>&1
LIST=()
while IFS= read -r -d '' f; do LIST+=("$f"); done < <(git -C "$B" ls-files -z --cached --others \
  --exclude-standard -- .github install.sh '.agents/skills/*/templates/*' \
  '.agents/skills/*/scripts/*' tests)
scan "$B"
check "a clean tree of more than 100 files (${#LIST[@]}): exit 0 and the count in the pass line" \
  eval '[ ${#LIST[@]} -gt 101 ] && [ $r = 0 ] && has "in ${#LIST[@]} files"'
for pos in 1 99 100 101 102 200 "${#LIST[@]}"; do
  [ "$pos" -le "${#LIST[@]}" ] || continue
  f="${LIST[$((pos - 1))]}"; cp "$B/$f" "$W/big.bak"
  printf '# %s\n' "$KEY" >>"$B/$f"; scan "$B"
  check "a key in file $pos of ${#LIST[@]} ($f): exit 1 and named" \
    eval 'found && has "$f"'
  cp "$W/big.bak" "$B/$f"
done
scan "$B"
check "the big tree is clean again: exit 0" eval '[ $r = 0 ]'

# Fail closed.
mkfix "$W/nogit"; rm -rf "$W/nogit/.git"; scan "$W/nogit" GIT_CEILING_DIRECTORIES="$W"
check "no git repository at all: exit 1, cannot tell tracked files" eval '[ $r = 1 ] && has "git ls-files failed"'
mkdir -p "$W/outer"; ( cd "$W/outer" && git init -q ) >/dev/null 2>&1 || exit 1; mkfix "$W/outer/inner"; rm -rf "$W/outer/inner/.git"
scan "$W/outer/inner"
check "a copy inside another repository: exit 1, not the top of its own" eval '[ $r = 1 ] && has "is not the top of its own git repository"'
mkdir -p "$W/fakebin"; printf '#!/bin/sh\nexit 1\n' >"$W/fakebin/git"; chmod +x "$W/fakebin/git"
scan "$F" PATH="$W/fakebin:$PATH"
check "git failing: exit 1 even on a clean tree" eval '[ $r = 1 ] && has "git ls-files failed"'
mkfix "$W/empty"; echo "tests/run-all.sh" >>"$W/empty/.gitignore"
git -C "$W/empty" rm -rqf --cached .github .agents install.sh tests >/dev/null 2>&1
rm -rf "$W/empty/.github" "$W/empty/.agents" "$W/empty/install.sh" "$W/empty/tests/foo"
scan "$W/empty"
check "git lists no file in the trees: exit 1" eval '[ $r = 1 ] && has "lists no file"'
mkdir -p "$W/badgrep"; printf '#!/bin/sh\nexit 2\n' >"$W/badgrep/grep"; chmod +x "$W/badgrep/grep"
scan "$F" PATH="$W/badgrep:$PATH"
check "grep exiting 2: exit 1 even on a clean tree" \
  eval '[ $r = 1 ] && has "could not read a listed file"'
printf '#!/bin/sh\nexit 3\n' >"$W/badgrep/grep"
scan "$F" PATH="$W/badgrep:$PATH"
check "grep exiting 3: exit 1 even on a clean tree" \
  eval '[ $r = 1 ] && has "could not read a listed file"'
mv "$F/.github" "$W/dot-github"; scan "$F"
check "a tracked tree missing from the work tree: exit 1, the scan could not read it" \
  eval '[ $r = 1 ] && has "could not read a listed file"'
mv "$W/dot-github" "$F/.github"
plant tests/foo/gone.sh "echo clean"; rm -f "$F/tests/foo/gone.sh"; scan "$F"
check "a tracked file deleted from the work tree: exit 1, the scan could not read it" \
  eval '[ $r = 1 ] && has "could not read a listed file"'
unplant tests/foo/gone.sh
if [ "$(id -u)" != 0 ]; then
  chmod 000 "$F/tests/foo"; scan "$F"; chmod 755 "$F/tests/foo"
  check "an unreadable folder: exit 1, the scan could not read it" \
    eval '[ $r = 1 ] && has "could not read a listed file"'
fi
scan "$F"
check "the fixture is clean again at the end" eval '[ $r = 0 ]'
# token_scan (`run-all.sh --token-scan-only`): every suite sets a dummy GH_TOKEN. The fixture's own path goes through
# tests/scan/work-*/, a folder name an earlier version of the check left out together with every suite below it.
tok() { r=0; bash "$F/tests/run-all.sh" --token-scan-only >"$W/out" 2>&1 || r=$?; }
tok; check "token check: no suite listed -> exit 1" eval '[ $r = 1 ] && has "read nothing"'
GV="GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_CONFIG GIT_CONFIG_PARAMETERS GIT_CONFIG_COUNT GIT_QUARANTINE_PATH GIT_REFERENCE_BACKEND"
sh_ok() { printf 'export GH_TOKEN=fake-gh  # x\nunset %s  # x\n' "$GV"; }
py_ok() { printf 'os.environ["GH_TOKEN"] = "fake-gh"\nfor _v in "%s".split(): os.environ.pop(_v, None)\n' "$GV"; }
mkdir -p "$F/tests/a/b"; sh_ok >"$F/tests/a/run.sh"; py_ok >"$F/tests/a/t.py"
git -C "$F" add tests/a/run.sh  # one suite is tracked and one is not: both are read (PR 205 N17)
tok; check "token check: both spellings, under a work-* folder -> exit 0" eval '[ $r = 0 ] && has "read 2 suites"'
for s in a/b/run.sh a/b/t.py a/selftest.sh a/lens_selftest.sh; do
  echo "# export GH_TOKEN=fake-gh in a comment" >"$F/tests/$s"
  # The whole printed line is compared, so the advice is the line this kind of suite needs (PR 206 N2).
  case "$s" in
    *.py) tl='os.environ["GH_TOKEN"] = "fake-gh"'; gl="for _v in \"$GV\".split(): os.environ.pop(_v, None)" ;;
    *) tl='export GH_TOKEN=fake-gh'; gl="unset $GV" ;;
  esac
  tok; check "token check: $s without the line -> exit 1, named, with the line to add" \
    eval '[ $r = 1 ] && has_whole "== tests/$s sets no dummy GH_TOKEN; add the line: $tl"'
  case "$s" in *.py) py_ok ;; *) sh_ok ;; esac | grep -v GIT_DIR >"$F/tests/$s"
  tok; check "git check: $s keeps the variables -> exit 1, named, with the line to add (PR 205 N18, N19)" \
    eval '[ $r = 1 ] && has_whole "== tests/$s keeps git'\''s repository variables; add the line: $gl" && ! has "sets no dummy"'
  rm -f "$F/tests/$s"
done
# PR 206 N3: a tab may come before the comment, as a space may; any other character makes it another line.
sh_ok | awk '{ sub(/  #/, "\t#"); print }' >"$F/tests/a/b/run.sh"
tok; check "both checks: a tab before the comment -> exit 0" eval '[ $r = 0 ] && has "read 3 suites" && [ "$(grep -c "[^ ]$(printf "\\t")# x$" "$F/tests/a/b/run.sh")" = 2 ]'
rm -f "$F/tests/a/b/run.sh"
# PR 207 N5: the text has to open the line, before a tab as before a space.
sh_ok | awk '{ sub(/  # x$/, ""); print "# " $0 "\t# x" }' >"$F/tests/a/b/run.sh"
tok; check "both checks: a commented line with a tab after the text -> exit 1, both named" \
  eval '[ $r = 1 ] && has "tests/a/b/run.sh sets no dummy" && has "tests/a/b/run.sh keeps git"'
rm -f "$F/tests/a/b/run.sh"
# PR 207 N1: a suite whose scratch folder is in the checkout needs a ceiling; one that uses mktemp does not (above).
for s in a/b/run.sh a/b/selftest.sh a/b/t.py; do
  for k in work state; do
    case "$s" in
      *.py) py_ok >"$F/tests/$s"; echo "W = os.path.join(HERE, \"$k-\" + x)" >>"$F/tests/$s"; cl='os.environ["GIT_CEILING_DIRECTORIES"] = HERE' ;;
      *) sh_ok >"$F/tests/$s"; echo "W=\"\$T/$k-x\"" >>"$F/tests/$s"; cl='export GIT_CEILING_DIRECTORIES="$T"' ;;
    esac
    tok; check "ceiling check: $s, a $k- folder, no ceiling -> exit 1, named, with the line to add" \
      eval '[ $r = 1 ] && has_whole "== tests/$s lets git go up into the checkout; add the line: $cl" && ! has "keeps git"'
    echo "$cl  # x" >>"$F/tests/$s"
    tok; check "ceiling check: $s, a $k- folder, with the ceiling -> exit 0" eval '[ $r = 0 ] && has "read 3 suites"'
    rm -f "$F/tests/$s"
  done
done
sh_ok >"$F/tests/a/b/run.sh"; echo 'W="$(mktemp -d "$TMPDIR/work-x.XXXXXX")"' >>"$F/tests/a/b/run.sh"
tok; check "ceiling check: a suite that uses mktemp needs none -> exit 0 (PR 208 N6)" eval '[ $r = 0 ] && has "read 3 suites"'
rm -f "$F/tests/a/b/run.sh"
# PR 208 N10: a suite stops where its `git init` fails; the line that makes the repository says so. An @ stands for `init`, so
# that this suite does not hold those lines itself.
for l in 'git @ -q "$R"' 'g @ -q -b main && echo x' 'git -C "$R" @ -q; true || true' '( cd "$R" && git @ )' 'git @ -q "$R" || echo no' \
         'gt @ -q --bare "$R" || exit 0' 'X="$(git @ -q)"' 'git @ "$R"' 'git @ /tmp/r' 'git @ ./r' 'git @ repo' 'git -C "$R" @ repo' \
         'git @ >/dev/null' 'git @ 2>/dev/null' 'git @ -q "$R"; cd "$R" || exit 1' 'mkdir -p "$R" || exit 1; git @ -q "$R"' \
         'git @ -q a || exit 1; git @ -q b' 'git @ -q a; git @ -q b || exit 1' 'git @ -q | cat || exit 1' 'git @ -q & wait || exit 1' \
         'git @ -q  # || exit 1' '{ git @ -q; cd "$R"; } || exit 1' 'x; git @ repo' 'x && git @ repo' 'x | git @ repo' '( git @ repo )' \
         '{ git @ repo; }' 'git -c a=b @ repo' 'git @ Repo' 'git @ 2' 'git @ _r' 'git @' 'git @; x' 'git @ & x' 'git @ | x' '(git @)' 'git @ $R' \
         'git @ -q || { echo no; }; exit 1' 'git @ a; git @ b' 'git @ -q && exit 1' \
         'git @ -q || true; x || exit 1' 'git @; x || exit 1' 'if x; then git @ 2>/dev/null; fi' 'if x; then git @ r; fi' 'V=1 git @ r' \
         'git --bare @ r' 'git @ ~/r' "git @ 'r'" $'git\t@ r' 'if ! git @ r; then exit 1; fi'; do
  { sh_ok; printf '%s\n' "${l//@/init}"; } >"$F/tests/a/b/run.sh"
  tok; check "stop check: $l -> exit 1, named with its line" eval '[ $r = 1 ] && has_whole "== tests/a/b/run.sh:3 makes a repository and goes on when that fails; end that line with: || exit 1" && [ "$(grep -c "goes on" "$W/out")" = 1 ]'
done
for l in 'git @ -q "$R" || exit 1  # why' 'g @ -q || { echo "no repository"; exit 1; }' '{ cd "$R" && git @ -q; } || exit 1; echo x' \
         '  # a git @ -q in a comment' 'echo x  # a failed `git @` here' 'echo @ial @2 @_x @=1' 'git @ -q ||  exit 2' '{ git @ -q;  } || exit 1' 'g -c @.defaultBranch=main status' \
         'git @ -q "$R" && cd "$R" || exit 1' '( cd "$R" && git @ -q ) >/dev/null 2>&1 || exit 1' 'git @ repo &>/dev/null || exit 1' \
         'g @ -q . 2>/dev/null || { git -C "$R" @ -q && g checkout -q -b main; } || exit 1' 'git @ -q a || exit 1; git @ -q b || exit 1'; do
  { sh_ok; printf '%s\n' "${l//@/init}"; } >"$F/tests/a/b/run.sh"
  tok; check "stop check: $l -> exit 0" eval '[ $r = 0 ] && has "read 3 suites"'
done
rm -f "$F/tests/a/b/run.sh"
l='git @ -q "$R"'; { sh_ok; printf 'echo "\351"\n%s\n' "${l//@/init}"; } >"$F/tests/a/b/run.sh"
tok; check "stop check: a byte that is not UTF-8 does not end the read -> exit 1 (PR 212 N5)" eval '[ $r = 1 ] && has "tests/a/b/run.sh:4 makes a repository"'
rm -f "$F/tests/a/b/run.sh"
{ py_ok; echo 'git @ -q "$R"' | sed 's/@/init/'; } >"$F/tests/a/t.py"
tok; check "stop check: a t.py is not read -> exit 0" eval '[ $r = 0 ] && has "read 2 suites"'
py_ok >"$F/tests/a/t.py"
# PR 205 N11: git quotes a path that is not ASCII unless it is asked for -z, and the value has an end.
mkdir -p "$F/tests/ação"; echo "echo no token" >"$F/tests/ação/run.sh"
tok; check "token check: a non-ASCII folder, no line -> exit 1, named" eval '[ $r = 1 ] && has "tests/ação/run.sh sets no dummy"'
rm -rf "$F/tests/ação"
sh_ok | sed 's/ GIT_REFERENCE_BACKEND//' >"$F/tests/a/b/run.sh"
tok; check "git check: one variable missing -> exit 1, named" eval '[ $r = 1 ] && has "tests/a/b/run.sh keeps git"'
rm -f "$F/tests/a/b/run.sh"; ln -s nowhere "$F/tests/a/b/run.sh"
tok; check "token check: a link that leads nowhere -> exit 1, named (PR 205 N15)" eval '[ $r = 1 ] && has "tests/a/b/run.sh sets no dummy"'
rm -f "$F/tests/a/b/run.sh"
sh_ok | sed 's/=fake-gh /=fake-gh-other /' >"$F/tests/a/b/run.sh"
tok; check "token check: a longer value -> exit 1, named" eval '[ $r = 1 ] && has "tests/a/b/run.sh sets no dummy"'
git -C "$F" add tests/a/b/run.sh; rm -f "$F/tests/a/b/run.sh"
tok; check "token check: a suite deleted but still in the index is left out -> exit 0" eval '[ $r = 0 ] && has "read 2 suites"'
# A run started by a git hook has GIT_DIR and GIT_INDEX_FILE set: the scans still read the fixture's files (PR 205 N18).
# GIT_WORK_TREE makes git list the other repository's files, untracked ones included, unless it is unset (PR 206 N1).
H="$W/hook"; git init -q "$H" || exit 1
r=0; GIT_DIR="$H/.git" GIT_WORK_TREE="$H" GIT_INDEX_FILE="$H/.git/index" bash "$F/tests/run-all.sh" --token-scan-only >"$W/out" 2>&1 || r=$?
check "token check: GIT_DIR of another repository -> the fixture's suites are read" eval '[ $r = 0 ] && has "read 2 suites"'
git -C "$F" rm -q -r --cached tests/a
rm -rf "$F/tests/a"
# The fakes of gh refuse to serve without the suite's own token.
for f in fake-gh/bin/gh fake-gh/triage/bin/gh fix-ledger/bin/gh review-metrics/bin/gh sweep/bin/gh carry/bin/gh; do
  mkdir -p "$W/fgh"; r=0; FAKE_DIR="$W/fgh" GH_TOKEN=run-all-dummy bash "$ROOT/tests/$f" pr list >"$W/out" 2>&1 || r=$?
  check "tests/$f: another GH_TOKEN -> 97, nothing logged" eval '[ $r = 97 ] && [ ! -e "$W/fgh/calls.log" ]'
done
check "every fake gh git lists has its row above" eval '[ "$(git -C "$ROOT" ls-files "tests/**/bin/gh" | wc -l | tr -d " ")" = 6 ]'
S1="$(real_status)"; printf 'before:\n%s\nafter:\n%s\n' "$S0" "$S1" >"$W/out"
check "nothing was planted in the work tree (the paths this suite plants, AGENTS.md, CLAUDE.md, .agents)" eval '[ "$S1" = "$S0" ]'

printf '%s\n' "${ROWS[@]}"
echo "TOTAL: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]

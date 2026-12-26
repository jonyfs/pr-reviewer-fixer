#!/usr/bin/env bash
# preflight (review-cycle.sh) against scratch repositories: a clean commit passes, a commit with a hidden
# comment is refused, and a base that is not fetched is refused. No network and no GitHub access.
set -u
export GH_TOKEN=fake-gh  # a dummy: the real gh, if a fake is ever missing, gets a 401 and writes nothing
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_CONFIG GIT_CONFIG_PARAMETERS GIT_CONFIG_COUNT GIT_QUARANTINE_PATH GIT_REFERENCE_BACKEND  # a git hook sets them, and git would write to its repository
T="$(cd "$(dirname "$0")" && pwd)"; ROOT="$(cd "$T/../.." && pwd)"
export GIT_CEILING_DIRECTORIES="$T"  # a failed `git init` must not send git up into this checkout
RC="$ROOT/.agents/skills/pr-reviewer/scripts/review-cycle.sh"
W="$T/work-${TEST_TAG:-main}"; rm -rf "$W"; mkdir -p "$W"
PASS=0; FAIL=0
check() { local name="$1"; shift; if "$@"; then PASS=$((PASS+1)); echo "PASS | $name"; else FAIL=$((FAIL+1)); echo "FAIL | $name"; fi; }
R="$W/repo"; mkdir -p "$R"
g() { git -C "$R" -c user.name=t -c user.email=t@example.com "$@"; }
g init -q -b main || exit 1
printf 'plain text\n' > "$R/a.md"; g add -A; g commit -q -m base
g update-ref refs/remotes/origin/main HEAD
g checkout -q -b feat
printf 'more plain text\n' >> "$R/a.md"; g commit -qam "clean change"
( cd "$R" && "$RC" preflight main >"$W/clean.out" 2>&1 ); r=$?
check "a clean commit passes preflight (exit 0)" [ "$r" = 0 ]
printf 'x <%s-- hidden --> y\n' '!' > "$R/b.md"; g add -A; g commit -qm "hidden comment"
( cd "$R" && "$RC" preflight main >"$W/hidden.out" 2>&1 ); r=$?
check "a commit with a hidden comment is refused (exit 1)" [ "$r" = 1 ]
check "the refusal names the hidden-text scan" grep -q "hidden-text scan" "$W/hidden.out"
( cd "$R" && "$RC" preflight no-such-base >"$W/nobase.out" 2>&1 ); r=$?
check "a base that is not fetched is refused (exit 1)" [ "$r" = 1 ]
# A secret-screen refusal: a fake token in the shape the screen knows (not a real credential). It starts from a
# clean commit, so the only thing preflight can refuse it for is the token.
g reset -q --hard HEAD~1
printf 'token ghp_%s\n' "$(printf 'A%.0s' $(seq 1 36))" > "$R/c.md"; g add -A; g commit -qm "fake token"
( cd "$R" && "$RC" preflight main >"$W/token.out" 2>&1 ); r=$?
check "a commit with a token-shaped secret is refused (exit 1)" [ "$r" = 1 ]
check "the refusal names the secret screen" grep -q "secret screen" "$W/token.out"
# With the scanner missing, preflight cannot report clean. It runs from a copy of the scripts in this run's own
# folder, so the tracked scan-hidden.py is never moved (another suite reads it at the same time).
g reset -q --hard HEAD~1
printf 'plain again\n' > "$R/d.md"; g add -A; g commit -qm "plain"
mkdir -p "$W/scripts"; cp "$ROOT/.agents/skills/pr-reviewer/scripts/review-cycle.sh" "$W/scripts/"
cp "$ROOT/.agents/skills/pr-reviewer/scripts/gate-pr-review-state.py" "$W/scripts/" 2>/dev/null
( cd "$R" && "$W/scripts/review-cycle.sh" preflight main >"$W/noscan.out" 2>&1 ); r=$?
check "with scan-hidden.py missing, preflight does not report clean (exit 1)" [ "$r" = 1 ]
# A merge that stopped on a conflict: the change adds conflict markers, and preflight refuses it (item 2 of the plan)
g reset -q --hard HEAD~1 2>/dev/null
printf 'before\n<%s<<<<<< HEAD\nours\n=======\ntheirs\n>%s>>>>>>> origin/main\n' '<' '>' > "$R/merge.md"; g add -A; g commit -qm "a conflicted merge"
( cd "$R" && "$RC" preflight main >"$W/conflict.out" 2>&1 ); r=$?
check "a change that adds conflict markers is refused (exit 1)" [ "$r" = 1 ]
check "the refusal names the conflict markers" grep -q "conflict markers" "$W/conflict.out"
# A large change whose conflict marker is the first line: a pipe into grep -q under pipefail once reported it clean (PR 64 W1)
g reset -q --hard HEAD~1 2>/dev/null
printf '%s HEAD\n' '<<<<<<<' > "$R/big.md"; seq 1 40000 | sed 's/^/line /' >> "$R/big.md"; g add -A; g commit -qm "a large conflicted merge"
( cd "$R" && "$RC" preflight main >"$W/big.out" 2>&1 ); r=$?
check "a large change with a conflict marker on its first line is refused (exit 1)" [ "$r" = 1 ]

# deliver-check (the refusals of the delivery trigger): a scratch repository and a fake gh that answers `repo view`, `api user`
# and `pr list` from the environment, so no network and no GitHub access.
D="$W/dc"; mkdir -p "$D/bin"
cat >"$D/bin/gh" <<'GH'
#!/usr/bin/env bash
[ -n "${FAKE_OFFLINE:-}" ] && exit 1
case "$1 $2" in
  "repo view") printf '%s\n' "${FAKE_DEFAULT:-main}" ;;
  "api user") printf '%s\n' "${FAKE_LOGIN:-me}" ;;
  "pr list") printf '%s' "${FAKE_PRS:-}" ;;
  *) exit 1 ;;
esac
GH
chmod +x "$D/bin/gh"
DR="$D/repo"; mkdir -p "$DR"
dg() { git -C "$DR" -c user.name=t -c user.email=t@example.com "$@"; }
dg init -q -b main || exit 1; printf 'base\n' >"$DR/a.md"; dg add -A; dg commit -q -m base
dg update-ref refs/remotes/origin/main HEAD
dg checkout -q -b feat/delivery
dcheck() { ( cd "$DR" && PATH="$D/bin:$PATH" "$@" "$RC" deliver-check main >"$D/out" 2>"$D/err" ); echo $?; }
printf 'work\n' >"$DR/work.md"; dg add work.md
d0="$(dcheck env)"
check "deliver-check: a feature branch, one clean staged path and no pull request passes, and prints the path" \
  eval '[ "$d0" = 0 ] && grep -q "^work.md$" "$D/out"'
d1="$(dcheck env FAKE_DEFAULT=feat/delivery)"
check "deliver-check: the default branch (read from gh, not named main) is refused" eval '[ "$d1" = 1 ] && grep -q "default or base branch" "$D/err"'
d2="$(dcheck env FAKE_PRS=$'12 mallory\n')"
check "deliver-check: an open pull request on the branch by another login is refused" eval '[ "$d2" = 1 ] && grep -q "#12 on feat/delivery is by mallory" "$D/err"'
d3="$(dcheck env FAKE_PRS=$'12 me\n')"
check "deliver-check: an open pull request on the branch by the same login passes" eval '[ "$d3" = 0 ]'
d4="$(dcheck env FAKE_OFFLINE=1)"
check "deliver-check: a gh that cannot answer is a refusal (fails closed)" eval '[ "$d4" = 1 ]'
printf 'harmless\n' >"$DR/.env"; dg add -f .env
d5="$(dcheck env)"
check "deliver-check: a staged .env is refused whatever it holds" eval '[ "$d5" = 1 ] && grep -q "named like a secret" "$D/err"'
dg reset -q .env; rm -f "$DR/.env"
mkdir -p "$DR/certs"; printf 'x\n' >"$DR/certs/Server.PEM"; dg add certs/Server.PEM
d6="$(dcheck env)"
check "deliver-check: a staged secret-named path is refused in a folder and in any letter case" eval '[ "$d6" = 1 ]'
dg reset -q certs/Server.PEM; rm -rf "$DR/certs"
printf 'KEY=\n' >"$DR/.env.example"; dg add -f .env.example
d7="$(dcheck env)"
check "deliver-check: .env.example is not a secret" eval '[ "$d7" = 0 ]'
dg reset -q .env.example; dg reset -q work.md
d8="$(dcheck env)"
check "deliver-check: nothing staged is refused" eval '[ "$d8" = 1 ] && grep -q "nothing is staged" "$D/err"'
printf 'token ghp_%s\n' "$(printf 'A%.0s' $(seq 1 36))" >"$DR/t.md"; dg add t.md
d9="$(dcheck env)"
check "deliver-check: a staged token-shaped secret is refused by the screen" eval '[ "$d9" = 1 ] && grep -q "secret screen" "$D/err"'
dg reset -q t.md; rm -f "$DR/t.md"

# Pass 1 findings of PR 150, each in the form the review gave it.
# C1: a tag with the branch's name makes `rev-parse --abbrev-ref HEAD` say heads/<name>.
printf 'work\n' >"$DR/work.md"; dg add work.md
dg tag feat/delivery
c1a="$(dcheck env FAKE_DEFAULT=feat/delivery)"
check "deliver-check C1: a tag named like the default branch does not hide it (refused)" eval '[ "$c1a" = 1 ] && grep -q "default or base branch" "$D/err"'
c1b="$(dcheck env FAKE_PRS=$'7 mallory\n')"
check "deliver-check C1: a tag named like the branch does not hide another login's pull request (refused)" eval '[ "$c1b" = 1 ] && grep -q "#7 on feat/delivery is by mallory" "$D/err"'
dg tag -d feat/delivery >/dev/null
# C2: a secret-named file committed earlier on the branch, with a clean path staged now.
printf 'DB_PASSWORD=hunter2\n' >"$DR/.env"; dg add -f .env; dg commit -q -m "earlier"
dg reset -q; printf 'more\n' >"$DR/more.md"; dg add more.md
c2="$(dcheck env)"
check "deliver-check C2: a secret-named file already committed on the branch is refused" eval '[ "$c2" = 1 ] && grep -q "already committed" "$D/err"'
( cd "$DR" && PATH="$D/bin:$PATH" "$RC" preflight main >"$D/pf.out" 2>&1 ); c2p=$?
check "preflight C2/W1: a committed secret-named path is refused, whatever its content" eval '[ "$c2p" = 1 ] && grep -q "named like a secret" "$D/pf.out"'
dg reset -q --hard HEAD~1; printf 'more\n' >"$DR/more.md"; dg add more.md
# W2: the push goes to a branch other than the local name.
dg config remote.origin.url "$DR"; dg config remote.origin.fetch "+refs/heads/*:refs/remotes/origin/*"; dg config branch.feat/delivery.remote origin; dg config branch.feat/delivery.merge refs/heads/main
dg config push.default upstream
w2="$(dcheck env)"
check "deliver-check W2: a push target other than the local branch name is refused" eval '[ "$w2" = 1 ] && grep -q "push target" "$D/err"'
dg config --unset push.default; dg config --unset branch.feat/delivery.merge; dg config --unset branch.feat/delivery.remote
# W3: run as `bash review-cycle.sh` from a folder that is not on PATH.
mkdir -p "$DR/sub"; cp "$RC" "$DR/sub/review-cycle.sh"
w3="$( cd "$DR/sub" && PATH="$D/bin:$PATH" bash review-cycle.sh deliver-check main >"$D/w3.out" 2>"$D/w3.err"; echo $? )"
check "deliver-check W3: a bare script name still finds its own screen (exit 0, no false secret alarm)" eval '[ "$w3" = 0 ]'
rm -rf "$DR/sub"
# N1: the extra names.
for nm in .git-credentials credentials key.p8 vault.kdbx terraform.tfstate service-account-prod.json putty.ppk; do
  dg reset -q; mkdir -p "$DR/x"; printf 'x\n' >"$DR/x/$nm"; dg add -f "x/$nm"
  n1="$(dcheck env)"
  check "deliver-check N1: $nm is named like a secret" eval '[ "$n1" = 1 ] && grep -q "named like a secret" "$D/err"'
  dg reset -q "x/$nm"; rm -rf "$DR/x"
done
echo "TOTAL: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]

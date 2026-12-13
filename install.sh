#!/usr/bin/env bash
#
# install.sh: copy pr-reviewer and pr-fixer into the folder a harness reads skills from.
#
# Usage: install.sh --harness <name> [--scope project|user] [--skill <list>]
#                   [--target <dir>] [--source <dir>] [--yes]
#
# --skill    all (default: both skills), both (the same), or a comma-separated list of pr-reviewer and
#            pr-fixer. pr-merge-fixer is retired since 0.31.0 (pr-fixer resolves conflicts). The name is
#            still accepted, since an older update.sh passes it: it installs pr-fixer, and an existing
#            pr-merge-fixer folder in the destination is replaced by a stub that points to pr-fixer,
#            also when only pr-fixer was selected. A folder is never created for it.
#
# Without --yes it only prints what it would do and changes nothing. With --yes it replaces each
# installed skill folder: the new copy is made next to the old one and swapped in, so a failed copy
# leaves that skill's old install in place and a file the new release dropped does not stay behind.
# With several skills the swap is per skill. Only the folders named pr-reviewer, pr-fixer and pr-merge-fixer (the
# retired stub) are ever replaced, and only inside the skills directory it resolved.
#
# --harness  claude-code | codex | copilot | gemini | cursor | opencode | amp | roo | cline |
#            kiro | windsurf | zed | junie. The table below mirrors the install table in docs/SKILLS-REFERENCE.md.
# --scope    project (default) installs under the current directory; user installs under $HOME.
# --target   a skills directory to use instead of the harness table (needs no --harness).
# --source   the folder that holds the skill folders (default: .agents/skills next to
#            this script).
#
# After a project install into a folder other than .agents/skills it rewrites the script prefix in
# the installed copy of templates/review-gate.yml, so the gate calls the scripts where they now
# live. The template in the source tree is not touched.
#
# Every path check resolves physical paths (links and `..` resolved the way the kernel resolves them),
# and the copy then writes to those resolved paths. Overlap is decided by folder identity (device and
# inode, `test -ef`) as well as by spelling, so one folder reached under two names, in another letter
# case on a case-insensitive file system or through a mount, still counts as one. Before any change,
# in the dry run too, it refuses when a source skill folder and the destination skill folder of the
# same name are one folder or one lies inside the other (the repository cloned as
# ~/.claude/skills/pr-reviewer, say), when the folder this script runs from lies inside a destination
# skill folder, and when the destination lies inside the source.
#
# Whatever the path checks miss, it only ever removes a folder that looks like a copy it made. One
# rule decides that, for the source and the destination alike: a real folder, nothing named .git in
# any letter case at any depth, no file system mounted inside it (by device, and on Linux by the mount
# table, which also sees a bind mount from the same file system), and exactly one SKILL.md in any
# letter case, whose frontmatter (the first `---` block) has the line `name: <skill>`, a trailing CR
# allowed. A source skill folder that fails it is refused before any
# change, so an install never writes a copy it would refuse to replace on the next run; an existing
# destination skill folder that fails it is refused before the plan is printed. The copy's folders
# are made writable by their owner, so the next run can remove it. With --yes it also refuses a
# leftover folder with the name of this run's stage or set-aside copy, which it never removes.
#
# Limits: the rule cannot tell a person's edited install from a fresh one, so local edits inside an
# installed skill folder are replaced, and a .git above the skill folder (a dotfiles repository at
# ~/.claude, say) is not looked for. Outside Linux, a mount is found only by its device, so an empty
# file system, or a folder mounted from the same device (a nullfs mount, say), is not seen; removing
# the old copy then empties that folder or fails at the mount point, and the run exits 1 naming it.
# The rule runs once on every folder before the plan and again on the old copy right before it is
# removed; a repository or mount added in the moment between that second check and the removal is
# not seen.
#
# EXIT CODES. 0 = done, or a dry run. 1 = refused (bad arguments, unknown harness, a source folder
# that is not a skill, holds a symbolic link or would not pass the rule, a path it cannot resolve, a
# source and destination that overlap, a destination that is not safe to replace), or a step that
# failed with --yes: the destination folder could not be created, a copy could not be made or made
# writable, a folder could not be moved, or an old copy could not be removed in full after the new
# one was put in place. A failed step names what it left and where. With several skills, an earlier
# one may already be replaced when a later step fails. It installs nothing it cannot check.
set -uo pipefail

die() { echo "install: $*" >&2; exit 1; }

HARNESS="" SCOPE=project SKILL=all TARGET="" SOURCE="" YES=0
while [ $# -gt 0 ]; do
  case "$1" in
    --harness|--scope|--skill|--target|--source)
      # Given last with no value, `shift 2` fails and the loop would spin forever.
      [ $# -ge 2 ] || die "$1 needs a value"
      case "$1" in
        --harness) HARNESS="$2" ;; --scope) SCOPE="$2" ;; --skill) SKILL="$2" ;;
        --target) TARGET="$2" ;; --source) SOURCE="$2" ;;
      esac
      shift 2 ;;
    --yes)     YES=1; shift ;;
    # The header is every comment line from line 2 down to the first line that is not one.
    -h|--help) awk 'NR == 1 { next } /^#/ { print; next } { exit }' "$0"; exit 0 ;;
    *) die "unknown argument '$1' (try --help)" ;;
  esac
done

case "$SCOPE" in project|user) ;; *) die "--scope must be project or user" ;; esac
# Expands --skill into the list of skill folders, one name per entry. Each name is checked.
expand_skills() {
  local v="$1" tok out=()
  # Only lower-case letters, hyphens and commas are a list. Anything else (an empty value, a newline,
  # a space) would expand to fewer skills than given, and exit 0 having installed nothing or less.
  case "$v" in ""|*[!a-z,-]*) die "--skill needs a value: all, both, or a list of pr-reviewer and pr-fixer" ;; esac
  case "$v" in all|both) v="pr-reviewer,pr-fixer" ;; esac
  IFS=, read -r -a parts <<<"$v"
  for tok in "${parts[@]}"; do
    case "$tok" in
      pr-reviewer|pr-fixer|pr-merge-fixer) ;;
      "") die "--skill has an empty name in its list" ;;
      *) die "--skill must be all, both, or a list of pr-reviewer and pr-fixer (got '$tok')" ;;
    esac
    case " ${out[*]:-} " in *" $tok "*) die "--skill names '$tok' twice" ;; esac
    out+=("$tok")
  done
  SKILLS=("${out[@]}")
}
SKILLS=(); expand_skills "$SKILL"

# project path | user path, per harness. Dated 2026-10-14 in docs/REFERENCE.md; confirm against vendor docs.
paths_for() {
  case "$1" in
    claude-code) echo ".claude/skills|.claude/skills" ;;
    codex)       echo ".agents/skills|.agents/skills" ;;
    copilot)     echo ".github/skills|.copilot/skills" ;;
    gemini)      echo ".gemini/skills|.gemini/skills" ;;
    cursor)      echo ".cursor/skills|.claude/skills" ;;
    opencode)    echo ".opencode/skills|.config/opencode/skills" ;;
    amp)         echo ".agents/skills|.config/agents/skills" ;;
    roo)         echo ".roo/skills|.roo/skills" ;;
    cline)       echo ".cline/skills|.cline/skills" ;;
    kiro)        echo ".kiro/skills|.kiro/skills" ;;
    windsurf)    echo ".windsurf/skills|.codeium/windsurf/skills" ;;
    zed)         echo ".agents/skills|.agents/skills" ;;
    junie)       echo ".junie/skills|.junie/skills" ;;
    goose)       echo ".agents/skills|.agents/skills" ;;
    qwen)        echo ".qwen/skills|.qwen/skills" ;;
    crush)       echo "|.config/crush/skills" ;;
    continue)    echo ".continue|.continue" ;;
    trae)        echo ".trae/skills|.trae/skills" ;;
    factory)     echo ".factory/skills|.factory/skills" ;;
    aider)       return 2 ;;
    *)           return 1 ;;
  esac
}

# Markers that show a harness is in use, for --harness auto. Project markers are looked for in the
# current folder, user markers under $HOME. A marker is a file or folder; it says the person runs the
# harness, not that the harness reads this skill folder. Empty means no marker in that scope.
markers_for() {
  case "$1" in
    claude-code) echo ".claude|.claude" ;;
    codex)       echo ".codex|.codex" ;;
    copilot)     echo ".github/copilot-instructions.md|.copilot" ;;
    gemini)      echo ".gemini|.gemini" ;;
    cursor)      echo ".cursor|.cursor" ;;
    opencode)    echo ".opencode|.config/opencode" ;;
    amp)         echo ".amp|.config/amp" ;;
    roo)         echo ".roo|.roo" ;;
    cline)       echo ".clinerules|.cline" ;;
    kiro)        echo ".kiro|.kiro" ;;
    windsurf)    echo ".windsurf|.codeium/windsurf" ;;
    junie)       echo ".junie|.junie" ;;
    goose)       echo ".goose|.config/goose" ;;
    qwen)        echo ".qwen|.qwen" ;;
    crush)       echo "|.config/crush" ;;
    continue)    echo ".continue|.continue" ;;
    trae)        echo ".trae|.trae" ;;
    factory)     echo ".factory|.factory" ;;
    *)           return 1 ;;
  esac
}
ALL_HARNESSES="claude-code codex copilot gemini cursor opencode amp roo cline kiro windsurf junie goose qwen crush continue trae factory"
# Prints the harnesses whose marker is present for the scope, space separated.
detect_harnesses() {
  local h m proj home out=""
  for h in $ALL_HARNESSES; do
    m="$(markers_for "$h")" || continue
    proj="${m%%|*}"; home="${m##*|}"
    if [ "$1" = project ]; then
      [ -n "$proj" ] && [ -e "$PWD/$proj" ] && out="$out $h"
    else
      [ -n "$home" ] && [ -e "$HOME/$home" ] && out="$out $h"
    fi
  done
  echo "${out# }"
}

# --harness auto, or a comma list: run this script once per harness, with the same options. Each run
# is a full install of its own, with its own dry run or --yes, so the logic is not repeated here.
if [ -z "$TARGET" ] && { [ "$HARNESS" = auto ] || [ "${HARNESS#*,}" != "$HARNESS" ]; }; then
  if [ "$HARNESS" = auto ]; then
    LIST="$(detect_harnesses "$SCOPE")"
    [ -n "$LIST" ] || die "no harness found in ${SCOPE_FOLDER:-the current folder or your home} (looked for its folder). Name one with --harness <name>, or see --help"
    echo "install: detected $LIST (scope $SCOPE)"
  else
    LIST="${HARNESS//,/ }"
  fi
  # An empty name in the list (",", "a,,b") is refused, not skipped: the run must not succeed having installed less.
  case "$HARNESS" in ,*|*,|*,,*) die "the harness list has an empty name: '$HARNESS'; nothing installed" ;; esac
  [ -n "${LIST// /}" ] || die "no harness named; nothing installed"
  # Every name is checked before anything is written, so a bad name in the list stops the whole run.
  for h in $LIST; do
    e="$(paths_for "$h")" || die "unknown harness '$h'; nothing installed"
    if [ "$SCOPE" = project ] && [ -z "${e%%|*}" ]; then die "$h reads skills only from its user folder; use --scope user; nothing installed"; fi
  done
  rc_all=0
  for h in $LIST; do
    echo "install: --- $h ---"
    args=(--harness "$h" --scope "$SCOPE" --skill "$SKILL")
    [ -n "$SOURCE" ] && args+=(--source "$SOURCE")
    [ "$YES" -eq 1 ] && args+=(--yes)
    bash "$0" "${args[@]}" || rc_all=1
  done
  exit "$rc_all"
fi

REL=""
if [ -n "$TARGET" ]; then
  DEST_ROOT="$TARGET"
else
  [ -n "$HARNESS" ] || die "give --harness <name> or --target <dir>"
  entry="$(paths_for "$HARNESS")"; rc=$?
  [ "$rc" -ne 2 ] || die "aider has no skills feature; load SKILL.md with --read instead"
  [ "$rc" -eq 0 ] || die "unknown harness '$HARNESS'"
  if [ "$SCOPE" = project ]; then
    REL="${entry%%|*}"
    [ -n "$REL" ] || die "$HARNESS reads skills only from its user folder; use --scope user"
    DEST_ROOT="$PWD/$REL"
  else DEST_ROOT="$HOME/${entry##*|}"; fi
fi
[ -n "$DEST_ROOT" ] && [ "$DEST_ROOT" != "/" ] || die "refusing an empty or root destination"

# Physical path of a folder that may not exist yet: the nearest existing parent, resolved with
# `cd -P`, plus the missing rest as written. The path is made absolute first, so `cd` never consults
# CDPATH; clearing it as well is belt and braces, in case that first line ever changes. It fails
# closed: a `.` or `..` in the missing rest, a missing part that exists as a file or a dangling
# link, or a parent `cd -P` cannot enter makes it print nothing and return 1.
physical() {
  local p="$1" rest="" base r
  case "$p" in /*) ;; *) p="$PWD/$p" ;; esac
  while [ ! -d "$p" ]; do
    { [ -e "$p" ] || [ -L "$p" ]; } && return 1
    base="$(basename -- "$p")"
    case "$base" in .|..|"") return 1 ;; esac
    rest="/$base$rest"; p="$(dirname -- "$p")"
  done
  r="$(CDPATH='' cd -P -- "$p" 2>/dev/null && pwd -P)" || return 1
  case "$r" in /*) ;; *) return 1 ;; esac
  case "$r" in *$'\n'*) return 1 ;; esac
  r="${r%/}$rest"
  [ -n "$r" ] || return 1
  printf '%s\n' "$r"
}
# True when $1 is $2 or lies inside it. The trailing `/` keeps `/a/skills2` out of `/a/skills`.
within() { case "$1/" in "$2/"*) return 0 ;; esac; return 1; }
# True when the existing folder $2 is $1 or one of $1's parents by identity (`-ef`: same device and
# inode), whatever the spelling: on a case-insensitive file system `skills/Pr-Reviewer` and
# `skills/pr-reviewer` are one folder. $1 need not exist; the walk starts at its nearest existing parent.
same_or_inside() {
  local a="$1" b="$2"
  # dirname of a relative path settles on `.`, so the walk below would never end.
  case "$a" in /*) ;; *) return 1 ;; esac
  [ -d "$b" ] || return 1
  while :; do
    if [ -e "$a" ] && [ "$a" -ef "$b" ]; then return 0; fi
    case "$a" in /|"") return 1 ;; esac
    a="$(dirname -- "$a")"
  done
}
# $1 is $2 or lies inside it, by spelling or by identity.
overlaps() { within "$1" "$2" || same_or_inside "$1" "$2"; }
# The one rule for "folder $1 looks like an install of skill $2". It is applied to each source skill
# folder before any change and to an existing destination skill folder before it is replaced, so a
# copy the install made always passes it on the next run. The folder is a real folder, not a link;
# nothing in it is named .git in any letter case, at any depth; it holds a SKILL.md, not a link, whose
# first line is `---` and whose frontmatter, up to the next `---`, has the line `name: $2`. A trailing
# CR is ignored on every line, so a checkout with CRLF line endings passes. A second SKILL.md in
# another letter case is refused: copied to a case-insensitive file system, one would overwrite the
# other. So is a file system mounted inside the folder, since removing the folder would empty it. A
# mount is found two ways: as an entry that `find -xdev` does not reach (another device), and on
# Linux as a mount point under the folder in /proc/self/mountinfo, which also finds a bind mount from
# the same file system, whose device `-xdev` cannot tell apart. awk decodes the octal escapes
# mountinfo writes for a space, a tab, a newline and a backslash (\040 and so on), and takes the
# folder's path from the environment, which, unlike -v, leaves backslashes alone. awk runs in
# the C locale, so a byte that is not UTF-8 in the frontmatter is read as a byte and not refused as an
# error. On failure it returns 1 with the reason in WHY, and HINT holds the step to take when the
# stock advice (move the folder away) is not it.
WHY="" HINT=""
looks_like_install() {
  local d="$1" s="$2" gitp all one mnt
  WHY="" HINT=""
  if [ -L "$d" ]; then WHY="is a symbolic link"; return 1; fi
  [ -d "$d" ] || { WHY="is not a folder"; return 1; }
  gitp="$(find "$d" -iname .git -print -quit 2>/dev/null)" || { WHY="cannot be read in full"; return 1; }
  [ -z "$gitp" ] || { WHY="is or holds a repository ($gitp, a .git), which an install never is"; return 1; }
  all="$(find "$d" 2>/dev/null | wc -l)"; one="$(find "$d" -xdev 2>/dev/null | wc -l)"
  [ "$all" = "$one" ] || { WHY="holds a mounted file system, which an install never does"; HINT="unmount it first"; return 1; }
  if [ -r /proc/self/mountinfo ]; then
    mnt="$(MI_DIR="$d" LC_ALL=C awk '
      function dec(s,  o, i, c) {
        o = ""
        for (i = 1; i <= length(s); i++) {
          c = substr(s, i, 1)
          if (c == "\\" && substr(s, i + 1, 3) ~ /^[0-7][0-7][0-7]$/) {
            o = o sprintf("%c", substr(s, i + 1, 1) * 64 + substr(s, i + 2, 1) * 8 + substr(s, i + 3, 1)); i += 3
          } else o = o c
        }
        return o
      }
      { m = dec($5) } index(m, ENVIRON["MI_DIR"] "/") == 1 { print m; exit }' /proc/self/mountinfo 2>/dev/null)" \
      || { WHY="cannot be checked for mounts (/proc/self/mountinfo unreadable)"; return 1; }
    [ -z "$mnt" ] || { WHY="holds a mounted file system ($mnt), which an install never does"; HINT="unmount it first"; return 1; }
  fi
  if [ -L "$d/SKILL.md" ] || [ ! -f "$d/SKILL.md" ]; then WHY="does not look like an install of $s (no SKILL.md)"; return 1; fi
  [ "$(find "$d" -mindepth 1 -maxdepth 1 -iname SKILL.md | wc -l)" -eq 1 ] \
    || { WHY="holds more than one SKILL.md in different letter case, which one copy cannot keep apart"; return 1; }
  LC_ALL=C awk -v want="name: $s" '
    { sub(/\r$/, "") }
    NR == 1 { if ($0 != "---") exit; next }
    $0 == "---" { closed = 1; exit }
    $0 == want { found = 1 }
    END { exit !(closed && found) }' "$d/SKILL.md" 2>/dev/null \
    || { WHY="does not look like an install of $s (no SKILL.md whose frontmatter has 'name: $s')"; return 1; }
}

SELF_P="$(physical "$(dirname -- "$0")")" || die "cannot resolve the folder install.sh runs from"
if [ -z "$SOURCE" ]; then SOURCE="$SELF_P/.agents/skills"; fi
SRC_P="$(physical "$SOURCE")" || die "cannot resolve the source $SOURCE to a physical path"
[ -d "$SRC_P" ] || die "$SOURCE is not a folder; --source must hold the skill folders"
SOURCE="$SRC_P"
DEST_P="$(physical "$DEST_ROOT")" || die "cannot resolve the destination $DEST_ROOT to a physical path (a '..' after a folder that does not exist, a file in the way, or a folder it cannot enter)"
[ "$DEST_P" != "/" ] || die "refusing an empty or root destination"

# pr-merge-fixer was merged into pr-fixer (0.31.0). An install that still holds its folder gets a stub
# there, so the old skill stops acting and the 0.30.0 update.sh, which checks that folder's version,
# ends clean. Without a folder there is nothing to retire.
STUB_SRC=""
trap '[ -z "$STUB_SRC" ] || rm -rf -- "$STUB_SRC"' EXIT
src_of() { if [ "$1" = pr-merge-fixer ]; then echo "$STUB_SRC/$1"; else echo "$SRC_P/$1"; fi; }
named=0 fixer=0 kept=()
for s in "${SKILLS[@]}"; do
  case "$s" in pr-merge-fixer) named=1; continue ;; pr-fixer) fixer=1 ;; esac
  kept+=("$s")
done
added=0
if [ "$named" = 1 ] && [ "$fixer" = 0 ]; then kept+=(pr-fixer); fixer=1 added=1; fi
# The notice follows what the folder holds: only an install that gains pr-fixer, by the retired name or over
# its folder, hears it.
[ -e "$DEST_P/pr-merge-fixer" ] && [ "$fixer" = 1 ] && added=1
[ ! -e "$DEST_P/pr-fixer" ] || added=0
SKILLS=("${kept[@]}")
if [ "$fixer" = 1 ] && { [ -e "$DEST_P/pr-merge-fixer" ] || [ -L "$DEST_P/pr-merge-fixer" ]; }; then
  v="$(bash "$SRC_P/pr-fixer/scripts/check-version.sh" --installed 2>/dev/null)"
  [ -n "$v" ] || die "cannot read the version of $SOURCE/pr-fixer; nothing installed"
  STUB_SRC="$(mktemp -d "${TMPDIR:-/tmp}/pr-skills-retired.XXXXXX")" || die "cannot make a scratch directory; nothing installed"
  STUB_SRC="$(physical "$STUB_SRC")" || die "cannot resolve the scratch directory; nothing installed"
  mkdir -p "$STUB_SRC/pr-merge-fixer/scripts" \
    && cp "$SRC_P/pr-fixer/scripts/check-version.sh" "$STUB_SRC/pr-merge-fixer/scripts/" \
    && printf '%s\n' '---' 'name: pr-merge-fixer' \
      'description: Retired. Do not use. pr-fixer resolves merge conflicts; follow the pr-fixer skill.' \
      'metadata:' "  version: \"$v\"" '---' '' '# Retired' '' \
      'pr-merge-fixer was merged into pr-fixer. Follow the pr-fixer skill. This folder can be deleted.' \
      >"$STUB_SRC/pr-merge-fixer/SKILL.md" || die "cannot write the retired stub; nothing installed"
  SKILLS+=(pr-merge-fixer)
fi
for s in "${SKILLS[@]}"; do
  [ -f "$(src_of "$s")/SKILL.md" ] || die "$SOURCE/$s/SKILL.md not found; --source must hold the skill folders"
  # `cp -R` copies a link as a link, at any depth, so the install would point into the source and
  # the template rewrite below would edit the source's own file. Any link under the skill folder,
  # the folder itself included, is refused.
  [ ! -L "$(src_of "$s")" ] || die "$SOURCE/$s is a symbolic link; give --source the real folder"
  link="$(find "$(src_of "$s")" -type l -print 2>/dev/null | head -n 1)"
  [ -z "$link" ] || die "$link is a symbolic link inside the source; replace it with the real files"
  # A source the destination rule would refuse installs once and then locks its own copy.
  looks_like_install "$(src_of "$s")" "$s" || die "the source $SOURCE/$s $WHY; an install of it could not be replaced later, so nothing is installed"
done
# Physical paths, so a destination that is a link to the source, such as
# `.claude/skills -> ../.agents/skills`, or `<link to a skill>/..`, is caught here instead of being
# replaced by a copy of itself.
{ [ "$SRC_P" = "$DEST_P" ] || { [ -d "$DEST_P" ] && [ "$SRC_P" -ef "$DEST_P" ]; }; } \
  && die "source and destination are the same folder ($SRC_P)"
overlaps "$DEST_P" "$SRC_P" && die "the destination $DEST_ROOT is inside the source $SOURCE"
for s in "${SKILLS[@]}"; do
  # The swap below moves $DEST_P/$s aside and removes it, so a source inside it would go too.
  overlaps "$(src_of "$s")" "$DEST_P/$s" && die "the source $SOURCE/$s is inside the destination skill folder $DEST_ROOT/$s, which the install would remove; run install.sh from a clone outside the skills folder"
  overlaps "$DEST_P/$s" "$(src_of "$s")" && die "the destination $DEST_ROOT/$s is inside the source $SOURCE/$s"
  # The same holds for the clone this script runs from, when --source names another folder.
  overlaps "$SELF_P" "$DEST_P/$s" && die "install.sh runs from inside the destination skill folder $DEST_ROOT/$s, which the install would remove; run it from a clone outside the skills folder"
done

# Refuse before the first removal, and before the plan below, so the plan never promises to replace a
# folder that the rule refuses: a destination that is a symbolic link, a name this script does not own, or
# a folder that does not pass looks_like_install stops the whole run, in the dry run too. This holds
# whatever the path checks above concluded, so no path bug can remove a repository or a person's own
# folder.
for s in "${SKILLS[@]}"; do
  dest="$DEST_P/$s"
  case "$dest" in */pr-reviewer|*/pr-fixer|*/pr-merge-fixer) ;; *) die "refusing to replace '$dest'" ;; esac
  if [ -L "$dest" ]; then die "$DEST_ROOT/$s is a symbolic link; remove it yourself first"; fi
  [ -e "$dest" ] || continue
  looks_like_install "$dest" "$s" || die "$DEST_ROOT/$s $WHY, so it is never replaced; ${HINT:-move it away yourself first (and clone outside the skills folder)}"
done

echo "install: skills  ${SKILLS[*]}"
[ "$added" = 0 ] || echo "install: adds pr-fixer, which edits code and pushes, in place of the retired pr-merge-fixer"
echo "install: from    $SOURCE"
echo "install: to      $DEST_ROOT"
[ "$DEST_P" = "$DEST_ROOT" ] || echo "install: which is $DEST_P"
for s in "${SKILLS[@]}"; do
  if [ "$s" = pr-merge-fixer ]; then echo "install: will REPLACE $DEST_ROOT/$s with a retired stub (pr-fixer resolves conflicts)"
  elif [ -e "$DEST_P/$s" ]; then echo "install: will REPLACE $DEST_ROOT/$s with the new copy"
  else echo "install: will create $DEST_ROOT/$s"; fi
done
[ -z "$REL" ] || [ "$REL" = ".agents/skills" ] || echo "install: will point templates/review-gate.yml at $REL/pr-reviewer/scripts/"

if [ "$YES" -ne 1 ]; then
  echo "install: dry run. Nothing changed. Run again with --yes to install."
  exit 0
fi

mkdir -p -- "$DEST_P" || die "cannot create $DEST_ROOT"
# The folders it just created must resolve to the path it checked.
[ "$(physical "$DEST_P")" = "$DEST_P" ] || die "$DEST_ROOT resolved to another folder after it was created; nothing installed"
# The stage and set-aside names must be free: a folder already there is not this run's to remove.
for s in "${SKILLS[@]}"; do
  for f in "$DEST_P/.$s.new.$$" "$DEST_P/.$s.old.$$"; do
    if [ -e "$f" ] || [ -L "$f" ]; then die "$f already exists and is not this run's; move it away, nothing installed"; fi
  done
done
# Removes a stage this run made and could not finish. Every folder is made readable, writable and
# searchable first, so a umask that left the copy unreadable does not keep it; a stage that still
# cannot be removed is named, so it is not left behind unseen.
drop_stage() {
  chmod -R u+rwx -- "$1" 2>/dev/null
  rm -rf -- "$1" 2>/dev/null || echo "install: the unfinished copy at $1 could not be removed; remove it yourself" >&2
}
LEFT=0
for s in "${SKILLS[@]}"; do
  dest="$DEST_P/$s"
  # Copy to a sibling first and move it into place, so a failed copy leaves the old install alone.
  stage="$DEST_P/.$s.new.$$"
  cp -R "$(src_of "$s")" "$stage" || { drop_stage "$stage"; die "copy of $s failed; the old install is untouched"; }
  # `cp -R` keeps a read-only folder read-only, and the next run could not remove the copy.
  find "$stage" -type d -exec chmod u+w {} + || { drop_stage "$stage"; die "could not make the copy of $s writable; the old install is untouched"; }
  # A checkout that ran the tests holds Python bytecode caches; they are build output, not the skill.
  find "$stage" -name __pycache__ -type d -prune -exec rm -rf {} + 2>/dev/null
  find "$stage" -name '*.pyc' -type f -exec rm -f {} + 2>/dev/null
  if [ -n "$(find "$stage" \( -name __pycache__ -o -name '*.pyc' \) -print 2>/dev/null | head -n 1)" ]; then
    drop_stage "$stage"; die "could not remove the Python caches from the copy of $s; the old install is untouched"
  fi
  old="$DEST_P/.$s.old.$$"
  if [ -e "$dest" ]; then mv -- "$dest" "$old" || { drop_stage "$stage"; die "could not set the old $s aside; it is untouched"; }; fi
  if ! mv -- "$stage" "$dest"; then
    drop_stage "$stage"
    if [ ! -e "$old" ]; then die "could not move the new $s into place; there was no old one"; fi
    mv -- "$old" "$dest" && die "could not move the new $s into place; the old one is back"
    die "could not move the new $s into place, nor the old one back; it is at $old"
  fi
  # The old copy passed looks_like_install before the plan. The rule runs again on the set-aside
  # copy right before the chmod and the removal, so a repository or a mount that appeared in between
  # is seen and the copy is kept at $old instead of emptied. The window left is the one between this
  # check and rm -rf.
  if [ -e "$old" ] && ! looks_like_install "$old" "$s"; then
    echo "install: the old copy of $s, set aside at $old, now $WHY, so it was not removed; check it and remove it yourself." >&2
    LEFT=1
    old_kept=1
  else
    old_kept=""
  fi
  # An install made before its folders were made writable can still hold a read-only one, which
  # rm -rf cannot empty. `-xdev` keeps the chmod on this file system. rm -rf removes every file it
  # can, so a SKILL.md stays only when it cannot be removed itself; the message then says so, since
  # a harness that loads dot folders could load it.
  [ -z "$old_kept" ] && [ -e "$old" ] && find "$old" -xdev -type d ! -perm -u+w -exec chmod u+w {} + 2>/dev/null
  if [ -z "$old_kept" ] && [ -e "$old" ] && ! rm -rf -- "$old"; then
    left_skill=""; [ -e "$old/SKILL.md" ] && left_skill=" It still holds a SKILL.md, so a harness that loads folders starting with a dot could load it."
    echo "install: the old copy of $s could not be removed in full; it is at $old, remove it yourself.$left_skill" >&2
    LEFT=1
  fi
  if [ -n "$REL" ] && [ "$REL" != ".agents/skills" ] && [ -f "$dest/templates/review-gate.yml" ]; then
    tmp="$dest/templates/review-gate.yml.tmp"
    sed "s|\.agents/skills/pr-reviewer/scripts/|$REL/pr-reviewer/scripts/|g" "$dest/templates/review-gate.yml" >"$tmp" \
      && mv "$tmp" "$dest/templates/review-gate.yml"
  fi
  # The braces put the redirection of stderr around the `<`, so a missing VERSION prints no error.
  ver="$( { tr -d '[:space:]' <"$SRC_P/../../VERSION"; } 2>/dev/null)" || ver=""
  echo "install: installed $DEST_ROOT/$s (${ver:-unknown})"
done
echo "install: next, set REVIEW_MARKER_AUTHORS and run review-cycle.sh ensure-labels (docs/REFERENCE.md, 'Check the install')."
[ "$LEFT" = 0 ] || exit 1

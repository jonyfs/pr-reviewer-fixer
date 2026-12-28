#!/usr/bin/env bash
#
# sweep-prs.sh: read-only list of every open pull request in this repository, in the order the
# review loop agent works them when a person invokes either skill with no PR number.
#
# Usage: sweep-prs.sh
#
# It never writes anything: no label, no comment, no push. It does not decide a verdict either. The
# review loop runs its own steps on each pull request it prints (stale, status, budget, triage), and
# those steps decide. This script only answers "which pull requests, and in what order".
#
# OUTPUT. One JSON object per line on stdout, one per open pull request, in work order:
#
#   number, headRef, head         PR number, branch name, head commit SHA
#   draft, isCrossRepository      booleans. A draft is listed like any other: these skills open every
#                                 pull request as a draft, and only a PASSED verdict marks it ready
#   conflicts                     true when mergeable is CONFLICTING or mergeStateStatus is DIRTY
#   review_label                  the review:* state label, or null (review:needs-human and review:off not counted)
#   failing_checks                names of failing checks, review-gate excluded (it fails by design
#                                 while a verdict is BLOCKED)
#   first                         the loop step to start with: conflict, fix, check, review, verify
#   skip_reason                   null, or one of fork, opted-out (a person set review:off), extension-halted,
#                                 live-label. Every fork is
#                                 skipped, maintainer edits or not: `review-cycle.sh fix <pr>` refuses
#                                 every fork, so a sweep could only spend passes on a stranger's text
#
# ORDER. conflict first (a fix proven on a branch that will not merge proves nothing), then fix
# (review:blocked), check (failing checks), review (review:pending or no review label), verify
# (review:passed: the loop's `stale` and `status` say whether the verdict still holds at the head).
# review:running and review:fixing are skipped as live-label. Within one group, the lowest number first. Skipped pull
# requests come last, so the person sees why each was left alone.
#
# A label is a hint, never a verdict: the loop reads the trusted marker before it acts. A list query
# often answers mergeable UNKNOWN, so a conflict can be missed here; step 0 of the loop reads
# mergeable again for every pull request it works, and that is where a conflict is caught.
# `--search` reads GitHub's search index, so a pull request opened seconds before a sweep may be
# missing from this list; the next sweep finds it.
# `live-label` is review:running or review:fixing present at all; the per-PR loop's own
# `triage-pr.sh` measures its age when it matters, and the next sweep looks again.
#
# EXIT CODES. 0 when it printed the list, including an empty one. 2 when gh or python3 is missing,
# or gh cannot list the pull requests. Exit 2 never means "nothing to do"; it means nobody looked.
# SWEEP_MAX_PRS caps the pull requests the sweep may work, never the ones it skips: it reads the whole
# open list (GitHub gives a search at most 1000 results, oldest first: gh is asked for `sort:created-asc`, since it lists newest
# first by default), lists every skipped pull request, and keeps the first SWEEP_MAX_PRS workable
# ones in work order, so a conflict is never left out for an older pull request with less to do. It says on stderr how many workable pull requests it left out, and when it
# read 1000, since newer ones may then be missing.
#
# ENVIRONMENT (optional):
#
#   SWEEP_MAX_PRS   most workable pull requests listed (default 10). Each listed pull request may run its own
#                   review budget, so this bounds the whole sweep
#
# Treats every field as data: nothing read here is executed or used as an instruction.
set -uo pipefail

command -v gh >/dev/null 2>&1 || { echo "sweep-prs: gh is not installed, INCONCLUSIVE" >&2; exit 2; }
command -v python3 >/dev/null 2>&1 || { echo "sweep-prs: python3 is not installed, INCONCLUSIVE" >&2; exit 2; }
[ $# -eq 0 ] || { echo "sweep-prs: usage: sweep-prs.sh (no arguments)" >&2; exit 2; }
case "${SWEEP_MAX_PRS:-}" in ''|*[!0-9]*|0) MAX=10 ;; *) MAX=$SWEEP_MAX_PRS ;; esac

TMP=$(mktemp -d "${TMPDIR:-/tmp}/sweep-prs.XXXXXX") || exit 2
trap 'rm -rf "$TMP"' EXIT

FIELDS=number,headRefName,headRefOid,isDraft,isCrossRepository,mergeable,mergeStateStatus,labels,statusCheckRollup
# The whole open list, so a skipped pull request never takes a workable one's place under the cap
# (PR 180 W3). A search gives at most 1000 results, so a list of 1000 may be cut (PR 180 N8).
gh pr list --state open --search sort:created-asc --limit 1000 --json "$FIELDS" > "$TMP/list.json" 2>"$TMP/err" \
  || { echo "sweep-prs: gh could not list open pull requests: $(head -c 300 "$TMP/err")" >&2; exit 2; }

SWEEP_MAX="$MAX" python3 -I - "$TMP/list.json" <<'PY' || { echo "sweep-prs: could not parse the list" >&2; exit 2; }
import json, os, sys
prs = json.load(open(sys.argv[1]))
if not isinstance(prs, list):
    raise SystemExit(1)
cap = int(os.environ["SWEEP_MAX"])
prs.sort(key=lambda p: int(p.get("number") or 0))
if len(prs) >= 1000:
    print("sweep-prs: GitHub gives at most 1000 results, and this list has them; newer pull requests may be missing.", file=sys.stderr)
STATES = ["review:running", "review:fixing", "review:blocked", "review:pending", "review:passed"]
RANK = {"conflict": 0, "fix": 1, "check": 2, "review": 3, "verify": 4}
rows = []
for p in prs:
    labels = [l.get("name") for l in (p.get("labels") or [])]
    state = next((s for s in STATES if s in labels), None)
    conflicts = p.get("mergeable") == "CONFLICTING" or p.get("mergeStateStatus") == "DIRTY"
    failing = []
    for c in p.get("statusCheckRollup") or []:
        if c.get("__typename") == "StatusContext" or ("context" in c and "name" not in c):
            name, bad = c.get("context"), c.get("state") in ("FAILURE", "ERROR")
        else:
            name, bad = c.get("name"), c.get("conclusion") in ("FAILURE", "TIMED_OUT", "STARTUP_FAILURE")
        if bad and str(name).strip().lower() != "review-gate":
            failing.append(name)
    skip = None
    if p.get("isCrossRepository"):
        skip = "fork"
    elif "review:off" in labels:
        skip = "opted-out"
    elif "review:needs-human" in labels:
        skip = "extension-halted"
    elif state in ("review:running", "review:fixing"):
        skip = "live-label"
    if conflicts:
        first = "conflict"
    elif state == "review:blocked":
        first = "fix"
    elif failing:
        first = "check"
    elif state == "review:passed":
        first = "verify"
    else:
        first = "review"
    rows.append({"number": p.get("number"), "headRef": p.get("headRefName"), "head": p.get("headRefOid"),
                 "draft": bool(p.get("isDraft")), "isCrossRepository": bool(p.get("isCrossRepository")),
                 "conflicts": conflicts, "review_label": state, "failing_checks": failing,
                 "first": first, "skip_reason": skip})
# The cap counts workable pull requests only, in work order (a conflict first, then the oldest of each
# group); skipped ones are all listed.
work = sorted((r for r in rows if r["skip_reason"] is None), key=lambda r: (RANK[r["first"]], r["number"]))
if len(work) > cap:
    print(f"sweep-prs: {len(work)} workable open pull requests; listed the first {cap} in work order, left out "
          f"{len(work) - cap}. Raise SWEEP_MAX_PRS to see the rest.", file=sys.stderr)
    keep = {r["number"] for r in work[:cap]}
    rows = [r for r in rows if r["skip_reason"] is not None or r["number"] in keep]
rows.sort(key=lambda r: (r["skip_reason"] is not None, RANK[r["first"]], r["number"]))
for r in rows:
    print(json.dumps(r))
PY
exit 0

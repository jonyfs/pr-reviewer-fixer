#!/usr/bin/env python3
"""close-feedback.py: the two writes that end a piece of feedback, resolving its thread or filing an issue.

  close-feedback.py resolve <pr> [--dry-run]
  close-feedback.py issue <pr> --kind bug|tech-debt (--comment URL | --check NAME | --finding ID)
                    --title TEXT --body-file FILE [--dry-run]

Both act only on an open pull request whose head carries a trusted PASSED verdict, as
`review-cycle.sh budget` reads it, and both read the head again before the first write. Both need
REVIEW_MARKER_AUTHORS and refuse when gh is signed in to a login that is not on it.

RESOLVE. A thread anyone opened is resolved once its fix was reviewed, never at the push. All of these hold:
  - the pull request carries the label review:passed (no correction is in flight);
  - the last comment of the thread that is not minimized is the fixer's, unedited by another login, so
    nobody has written since, and nobody edited an earlier comment since that reply;
  - the fixer's newest reply other than `Declined (ack)` is `Closed in <sha> (`: a thread it declined,
    escalated or filed as an issue stays open for a person;
  - that commit is the head or an ancestor of it (GitHub's compare), so the PASSED verdict covers it;
  - GitHub says this login may resolve the thread.
It prints one JSON line per unresolved thread: thread_id, url, path, result (resolved, would-resolve,
left-open or failed) and reason.

ISSUE. One issue per source, written by the fixer in its own words:
  --comment URL   a review comment, review body or issue comment of this pull request that
                  fetch-feedback.py lists as `act` or `verify` (never one another login edited, a
                  resolved, a minimized or a withdrawn one, one the fixer escalated to a person, or one that
                  holds the reviewer's own findings, which --finding files). Refused too: a comment by a login in
                  REVIEW_MARKER_AUTHORS that opens with the banner of pr-reviewer or pr-fixer, or with the id, as in
                  [W2], of a finding of the verdict at the head that is, or may be, about security. No other
                  spelling, place or login is looked at
  --check NAME    a check triage-pr.sh lists as failing, or WORKFLOW/NAME, which is required when two
                  workflows have a failing check of that name
  --finding ID    a WARNING or NOTE (W2, N1) of the trusted verdict at the head, or a CRITICAL whose status is
                  pre-existing (any other CRITICAL is fixed, never filed). A finding of the
                  security, dependencies, supply chain or privacy dimension, with none, or with an owasp or cwe
                  field, is refused: an issue is public. A pre-existing one is refused under any dimension that
                  is not known to be safe in public
A check that reports a security problem is not refused, since its name does not say so: never file one.
The text is refused when the secret screen or scan-hidden.py reports it, or when it holds an `@name`
anywhere, code included: reading Markdown the way GitHub does is not something to get nearly right. The first line of the issue is a marker with a
hash of the source. An issue by a login in REVIEW_MARKER_AUTHORS that has the same marker at the start of a line is reused
(result `exists`), and one by anyone else is not looked at, so nobody can pre-empt an issue. For a
comment or a finding an issue in any state counts; for a check only an open one, from any pull request,
since a check that fails again after its issue was closed is a new problem. At most
FIXER_MAX_ISSUES_PER_PR (5) issues are filed per pull request. It prints one JSON object: result
(created, exists or would-create), number, url, title (of a reused issue only: compare it, since anyone
can compute a marker and a person may have pasted it) and, for a thread, the reply to post.

EXIT CODES: 0 done (nothing to do included), 1 refused or a write failed, 2 usage or an input could not
be read (nothing was written), 3 the issue cap is reached. Exit 2 never means "nothing to do".
"""
import hashlib
import html
import json
import os
import re
import shlex
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
PASSED = "verdict at the head is PASSED"
CLOSED_IN = re.compile(r"Closed in ([0-9a-f]{7,40}) \(", re.ASCII)
MARKER = re.compile(r"^<" r"!-- pr-fixer-issue: pr=([0-9]+) source=([a-z]+:[0-9a-f]{16}) -->", re.ASCII | re.M)
FINDING_ID = re.compile(r"\[[CWN][0-9]+\]", re.ASCII)
BANNER = re.compile(r"(?:\U0001F916 \*\*Written by pr-reviewer\*\*|[\U0001F527\U0001F500] \*\*Written by pr-fixer\*\*)")
MUTATION = ("mutation CloseFeedbackResolve($thread:ID!){resolveReviewThread(input:{threadId:$thread})"
            "{thread{id isResolved}}}")
LABELS = {"bug": ("d73a4a", "Something isn't working"),
          "tech-debt": ("c5def5", "Known shortcut or gap, accepted for now")}


class Stop(Exception):
    def __init__(self, code, msg):
        super().__init__(msg)
        self.code = code


def run(argv, timeout=120):
    try:
        return subprocess.run(argv, capture_output=True, text=True, timeout=timeout, stdin=subprocess.DEVNULL)
    except (OSError, subprocess.TimeoutExpired):
        return None


def read(argv, what, ok=(0,)):
    r = run(argv, 300)
    if r is None or r.returncode not in ok:
        raise Stop(2, "could not read %s: %s" % (what, (r.stderr.strip()[:300] if r else "the command did not run")))
    return r.stdout


def read_json(argv, what, kind):
    try:
        out = json.loads(read(argv, what))
    except ValueError:
        out = None
    if not isinstance(out, kind):
        raise Stop(2, "%s came in an unexpected shape" % what)
    return out


def script(name, *args):
    path = os.path.join(HERE, name)
    return ([sys.executable, "-I", path] if name.endswith(".py") else ["bash", path]) + list(args)


def allowlist():
    out = {e.strip(" \t\r\n").lower() for e in os.environ.get("REVIEW_MARKER_AUTHORS", "").split(",")}
    return {e for e in out if re.fullmatch(r"[a-z0-9][a-z0-9_-]*", e, re.ASCII)}


def passed_pr(number):
    """The open pull request with a trusted PASSED verdict at its head, or a Stop."""
    authors = allowlist()
    if not authors:
        raise Stop(1, "REVIEW_MARKER_AUTHORS names no login, so no verdict can be trusted")
    me = read(["gh", "api", "user", "--jq", ".login"], "the login gh is signed in to").strip().lower()
    if me not in authors:
        raise Stop(1, "gh is signed in to %r, which is not on REVIEW_MARKER_AUTHORS" % me)
    pr = read_json(script("pr-json.py", number), "the pull request", dict)
    if pr.get("state") != "OPEN":
        raise Stop(1, "pull request #%s is not open" % number)
    budget = {}
    for line in read(script("review-cycle.sh", "budget", number), "the review budget").splitlines():
        key, _, val = line.partition("=")
        budget[key] = "".join(shlex.split(val))
    if budget.get("B_NEXT") != "none" or budget.get("B_WHY") != PASSED:
        raise Stop(1, "no trusted PASSED verdict at the head (%s)" % (budget.get("B_WHY") or budget.get("B_NEXT")))
    m = re.match(r"https?://[^/]+/([^/]+/[^/]+)/pull/\d+", str(pr.get("url") or ""), re.ASCII)
    if not m:
        raise Stop(2, "the pull request has no usable url")
    return pr, m.group(1), authors


def same_head(pr, number):
    now = read(["gh", "pr", "view", number, "--json", "headRefOid", "--jq", ".headRefOid"], "the head").strip()
    if now != pr["headRefOid"]:
        raise Stop(1, "the head moved while this ran; the verdict no longer covers it")


# ---- resolve ---------------------------------------------------------------------------------------
def why_open(items, repo, head):
    """None when the thread may be resolved, else why it stays open."""
    seen = [i for i in items if not i["minimized"]]
    if not seen or not seen[-1]["fixer_authored"]:
        return "the last word is not the fixer's"
    if any((i["edited_at"] or "") >= seen[-1]["created_at"] for i in seen if not i["fixer_authored"]):
        return "a comment was edited after the fixer's last reply"
    replies = [i for i in seen if i["fixer_authored"]]
    if any(i["edited"] and (i["editor"] or "").lower() != (i["author"] or "").lower() for i in replies):
        return "another login edited a fixer reply"
    real = [i for i in replies if not i["body"].lstrip().startswith("Declined (ack)")]
    m = CLOSED_IN.match(real[-1]["body"].lstrip()) if real else None
    if not m:
        return "the fixer did not fix it (declined, escalated or filed)"
    if not items[0]["viewer_can_resolve"]:
        return "this login may not resolve it"
    r = run(["gh", "api", "repos/%s/compare/%s...%s" % (repo, m.group(1), head), "--jq", ".status"])
    if r is None or r.returncode != 0 or r.stdout.strip() not in ("ahead", "identical"):
        return "commit %s is not in the reviewed head" % m.group(1)
    return None


def cmd_resolve(number, dry):
    pr, repo, _ = passed_pr(number)
    if "review:passed" not in [l.get("name") for l in pr.get("labels") or []]:
        raise Stop(1, "the label review:passed is missing, so a review or a correction may be in flight")
    threads = {}
    for it in read_json(script("fetch-feedback.py", number), "the feedback", list):
        if it["source"] == "review_thread" and it["state"] != "resolved":
            threads.setdefault(it["thread_id"], []).append(it)
    plan = [(tid, items, why_open(items, repo, pr["headRefOid"])) for tid, items in threads.items()]
    same_head(pr, number)
    failed = False
    for tid, items, why in plan:
        result = "left-open" if why else "would-resolve"
        if not why and not dry:
            r = run(["gh", "api", "graphql", "-f", "query=" + MUTATION, "-f", "thread=" + tid])
            try:
                done = r.returncode == 0 and json.loads(r.stdout)["data"]["resolveReviewThread"]["thread"]["isResolved"] is True
            except (AttributeError, ValueError, KeyError, TypeError):
                done = False
            result, why = ("resolved", None) if done else ("failed", "GitHub did not resolve it")
            failed = failed or not done
        print(json.dumps({"thread_id": tid, "url": items[0]["url"], "path": items[0]["path"], "result": result, "reason": why}))
    return 1 if failed else 0


# ---- issue -----------------------------------------------------------------------------------------
def finding(pr, authors, value):
    """(the verdict comment at the head, the entry of its findings block with that id, or None)."""
    head = pr["headRefOid"].lower()
    opener = "<" "!-- adversarial-review: sha=" + head
    newest = [c for c in pr["comments"] if ((c.get("author") or {}).get("login") or "").lower() in authors
              and c["body"].startswith(opener)][-1]
    with tempfile.TemporaryDirectory(prefix="close-feedback.") as d:
        path = os.path.join(d, "report.md")
        with open(path, "w", encoding="utf-8") as f:
            f.write(newest["body"])
        block = read_json(script("review-cycle.sh", "findings-block", "--report", path), "the findings block", dict)
    entry = next((e for e in block["entries"] if e["id"] == value), None)
    return newest, entry


# The words the dimension of a pre-existing finding may be made of. The same list and function are in review-cycle.sh
# (lint-report); tests/close-feedback compares the two copies, and the list with dimensions.md.
PUBLIC_DIMENSIONS = set("""correctness functionality design architecture complexity readability maintainability style performance
    testing tests test coverage error errors concurrency api backward backwards compat compatibility docs doc documentation
    observability integrity migration migrations reliability resilience scalability capacity operability deployability
    accessibility""".split())


def public_dimension(dim):
    """Whether every word of `dim` is known to be safe in public, and there is one. `data` and `handling` count only in
    these phrases: alone, or together, they can name a privacy defect."""
    words = " %s " % " ".join(re.findall(r"[^\W_]+", dim.lower()))
    words = re.sub(r" data (?=integrity |(?:and )?migrations? )", " ", re.sub(r" (errors?) handling ", r" \1 ", words))
    words = set(words.split()) - {"and"}
    return bool(words) and words <= PUBLIC_DIMENSIONS


def may_be_public(value, entry):
    """Refuses a finding that is, or may be, about security: an issue is public."""
    if not entry.get("dimension"):
        raise Stop(1, "%s names no dimension, so it may be a security finding: name a person as its owner" % value)
    if "security" in entry["dimension"].lower():
        raise Stop(1, "%s is a security finding, and an issue is public: name a person as its owner" % value)
    if (re.search("dependenc|supply|privacy", entry["dimension"].lower()) or "owasp" in entry or "cwe" in entry
            or entry.get("status") == "pre-existing" and not public_dimension(entry["dimension"])):
        raise Stop(1, "%s may be about security, and an issue is public: name a person as its owner" % value)


def source_of(number, pr, authors, kind, value):
    """(text for the issue, the key that is hashed, whether it is a thread). Refuses an unknown source."""
    if kind == "comment":
        items = read_json(script("fetch-feedback.py", number), "the feedback", list)
        for n, it in enumerate(items):
            if it["url"] == value:
                if it["action"] not in ("act", "verify: author not trusted"):
                    raise Stop(1, "that comment is %s" % it["action"])
                # As in fetch-feedback.py: only a thread comment that opens with an id is a finding of the reviewer. The
                # same words in an issue comment are a person's, who may share the reviewer's login; when they name a finding
                # of the verdict, what holds for that finding holds for them.
                text = it["body"].lstrip()
                if (it["author"] or "").lower() in authors:
                    named = FINDING_ID.match(text)
                    if BANNER.match(text) or named and it["source"] == "review_thread":
                        raise Stop(1, "one of the two skills wrote that comment: file a finding, a W or an N, with --finding and "
                                      "its id (a C is fixed, never filed)")
                    entry = finding(pr, authors, named.group()[1:-1])[1] if named else None
                    if entry:
                        may_be_public(entry["id"], entry)
                if it["thread_id"] and any(o["thread_id"] == it["thread_id"] and o["fixer_authored"]
                                           and o["body"].lstrip().startswith("Escalated") for o in items[n:]):
                    raise Stop(1, "the fixer escalated that comment to a person, so it is not filed in public")
                note = "" if it["trusted"] else ", by an account without write access; the claim was checked against the code"
                return value + note, value, it["source"] == "review_thread"
        raise Stop(1, "no feedback on pull request #%s has that url" % number)
    if kind == "check":
        triage = read_json(script("triage-pr.sh", number), "the checks", dict)
        full = {"%s/%s" % (c["workflow"] or "", c["name"]): c for c in triage["failing_checks"]}
        keys = [k for k in full if k == value] or [k for k, c in full.items() if c["name"] == value]
        if len(keys) > 1:
            raise Stop(1, "more than one failing check has that name; say which: %s" % ", ".join(sorted(keys)))
        if not keys:
            raise Stop(1, "no failing check of pull request #%s has that name" % number)
        url = full[keys[0]]["url"]
        return "a failing check, run %s" % url if url else "a failing check", keys[0], False
    newest, entry = finding(pr, authors, value)
    if entry is None:
        raise Stop(1, "the verdict at the head names no finding %s" % value)
    if value.startswith("C") and entry.get("status") != "pre-existing":
        raise Stop(1, "%s is a CRITICAL of this change, which is fixed, never filed" % value)
    may_be_public(value, entry)
    return "review finding %s, %s" % (value, newest["url"]), "%s#%s" % (number, value), False


def screen(text):
    # An e-mail address has a letter or a digit before the at sign, and GitHub reads no mention there.
    # An entity can hide what stands beside the sign, so none is trusted there: one after the sign counts as a name, one
    # with no semicolon right before it (which ends in a letter or a digit) counts as no letter, and a sign that is
    # itself an entity is refused wherever it stands. One with a semicolon before the sign ends in no letter anyway.
    if (re.search(r"(?<![A-Za-z0-9])@[A-Za-z0-9&]|&#?[A-Za-z0-9]+@", text)
            or html.unescape(text).count("@") != text.count("@")):
        raise Stop(1, "the text holds an @name, which could notify someone; write it without the at sign")
    with tempfile.TemporaryDirectory(prefix="close-feedback.") as d:
        path = os.path.join(d, "issue.md")
        with open(path, "w", encoding="utf-8") as f:
            f.write(text)
        for argv, what in ((script("review-cycle.sh", "screen", "--file", path), "a secret"),
                           (script("scan-hidden.py", "--file", path), "hidden text")):
            r = run(argv, 300)
            if r is None or r.returncode not in (0, 1):
                raise Stop(2, "the check for %s could not run" % what)
            if r.returncode == 1:
                raise Stop(1, "the text looks like it holds %s; nothing was posted" % what)


def known_issues(repo, authors):
    """(number, open, url, pr, source, title) of every issue a trusted login filed with the marker."""
    out = []
    flt = ".[] | select(.pull_request == null) | {number, state, title, url: .html_url, body: (.body // \"\")}"
    for login in sorted(authors):
        path = "repos/%s/issues?creator=%s&state=all&per_page=100" % (repo, login)
        for line in read(["gh", "api", "--paginate", path, "--jq", flt], "the issues already filed").splitlines():
            try:
                i = json.loads(line)
            except ValueError:
                raise Stop(2, "the issue list came in an unexpected shape")
            m = MARKER.search(i["body"])
            if m:
                out.append((i["number"], i["state"] == "open", i["url"], m.group(1), m.group(2), i["title"]))
    return out


def cmd_issue(number, opts, dry):
    try:
        with open(opts["--body-file"], encoding="utf-8") as f:
            body = f.read().strip()
    except (OSError, ValueError):
        raise Stop(2, "the body file cannot be read")
    title = opts["--title"].strip()
    if not body or not title or "\n" in title or len(title) > 200:
        raise Stop(2, "an issue needs a body and a title of one line, at most 200 characters")
    cap = os.environ.get("FIXER_MAX_ISSUES_PER_PR") or "5"
    if not re.fullmatch(r"[0-9]{1,3}", cap, re.ASCII):
        raise Stop(2, "FIXER_MAX_ISSUES_PER_PR is not a number")
    kind = next(k for k in ("comment", "check", "finding") if "--" + k in opts)
    pr, repo, authors = passed_pr(number)
    text, key, is_thread = source_of(number, pr, authors, kind, opts["--" + kind])
    shown = "\U0001F527 **Written by pr-fixer** · found on #%s\n\n%s\n\n**Source:** %s\n" % (number, body, text)
    screen(title + "\n\n" + shown)
    source = "%s:%s" % (kind, hashlib.sha256(key.encode("utf-8")).hexdigest()[:16])
    known = known_issues(repo, authors)
    out = {"result": "would-create", "number": None, "url": None, "title": None, "reply": None}
    hit = next((i for i in known if i[4] == source and (i[1] or kind != "check")), None)
    if hit:
        out.update(result="exists", number=hit[0], url=hit[2], title=hit[5])
    elif sum(1 for i in known if i[3] == number) >= int(cap):
        raise Stop(3, "pull request #%s already has %s issues filed; declare this one as debt instead" % (number, cap))
    elif not dry:
        same_head(pr, number)
        label = opts["--kind"]
        # The repository of the pull request, never the one the current folder happens to be in.
        target = "%s/%s" % (re.match(r"https?://([^/]+)/", pr["url"]).group(1), repo)
        # Without --force an existing label is left as the repository has it, and gh exits 1.
        run(["gh", "label", "create", label, "--repo", target, "--color", LABELS[label][0], "--description", LABELS[label][1]])
        with tempfile.TemporaryDirectory(prefix="close-feedback.") as d:
            path = os.path.join(d, "issue.md")
            with open(path, "w", encoding="utf-8") as f:
                f.write("<" "!-- pr-fixer-issue: pr=%s source=%s -->\n%s" % (number, source, shown))
            r = run(["gh", "issue", "create", "--repo", target, "--title", title, "--body-file", path, "--label", label])
        m = re.search(r"https?://\S+/issues/([0-9]+)\s*\Z", r.stdout, re.ASCII) if r and r.returncode == 0 else None
        if not m:
            raise Stop(1, "gh did not confirm a new issue: %s" % ((r.stderr if r else "").strip()[:300] or "no url printed"))
        out.update(result="created", number=int(m.group(1)), url=m.group(0).strip())
    if is_thread and out["number"]:
        out["reply"] = "Filed as #%d (%s)" % (out["number"], opts["--kind"])
    print(json.dumps(out))
    return 0


def main(argv):
    dry = "--dry-run" in argv
    argv = [a for a in argv if a != "--dry-run"]
    if len(argv) < 2 or not re.fullmatch(r"[1-9][0-9]*", argv[1], re.ASCII):
        raise Stop(2, "usage: close-feedback.py resolve|issue <pr> ... (see the header)")
    cmd, number, rest = argv[0], argv[1], argv[2:]
    if cmd == "resolve" and not rest:
        return cmd_resolve(number, dry)
    opts = dict(zip(rest[::2], rest[1::2]))
    sources = [k for k in ("--comment", "--check", "--finding") if k in opts]
    if (cmd != "issue" or len(rest) != 2 * len(opts) or not sources
            or set(opts) != {"--kind", "--title", "--body-file", sources[0]} or opts["--kind"] not in LABELS
            or not re.fullmatch(r"[CWN][0-9]+", opts.get("--finding", "W1"), re.ASCII)):
        raise Stop(2, "usage: close-feedback.py resolve|issue <pr> ... (see the header)")
    return cmd_issue(number, opts, dry)


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except Stop as e:
        print("close-feedback: %s" % e, file=sys.stderr)
        sys.exit(e.code)

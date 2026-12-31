#!/usr/bin/env python3
"""advisories.py: the published advisories on the dependencies a change adds.

WHY IT EXISTS. The dependencies checks ask for "no known CVEs", and a review agent has no way to look one up: it reads
files, and what a model remembers about versions is old. This asks GitHub, which compares the dependency
graphs of two commits, and prints what it answered. It also prints what it could not answer: silence is
never "no advisory".

USAGE
  advisories.py <base> <head>
      The change is read from the merge base of the two commits to <head>. Both must be on GitHub, in the
      repository `gh` resolves for this checkout (or GH_REPO). When the change touches no manifest, lockfile or
      workflow, it prints nothing and asks nothing. Otherwise it prints, one fact a line:

  <manifest> advisory <severity> <GHSA id> <ecosystem> <package> <version> scope <scope>: <summary>
      A high or critical advisory on a version the change adds, outside development scope. The severity is the
      advisory's, never the finding's.
  advisories-kept <n>
      Advisories left out above because the change also removes a version of the same package, in the same
      manifest, that has the same advisory: the change did not bring them.
  advisories-below <n>
      Advisories left out because they are low or moderate, or in development scope.
  not-inspected no-entry <path>
      A changed manifest or lockfile the answer says nothing about. GitHub may not read that kind of file, or the
      change to it moved no dependency. Nothing is known about it from here. (A workflow gets no such line: most
      changes to one move no action.)
  not-inspected incomplete
      GitHub said that one of its dependency snapshots is missing or old, so an advisory can be missing.
  not-inspected <reason>
      There was no answer, and nothing is known about any dependency of the change. The reason is one word: `gh-missing`,
      `http-<status>` (403 where the dependency graph is off or not available, 404 where a commit is not in the
      repository), `failed`, `timeout` or `unreadable`.
  advisories-read <n>
      Last, when there was an answer: the number of dependency versions the change adds, by that answer.

Package names, versions and paths come from the pull request. Each is printed as one token, C-quoted when it holds
a space, a quote, a backslash, a control character or a character that is not printable.

Exit 0 when it could say something, `not-inspected` included; 2 on a usage or git error. It reads GitHub with one GET
and writes nothing. Needs git, python3 and gh.
"""

import json
import re
import subprocess
import sys

USAGE = "usage: advisories.py <base> <head>"
TIMEOUT = 60
SEVERITIES = ("critical", "high")

# The files of path-floor.sh's `dependencies` unit; tests/run-all.sh fails when the two lists differ.
MANIFESTS = {
    "package.json", "package-lock.json", "npm-shrinkwrap.json", "yarn.lock", "pnpm-lock.yaml",
    "pnpm-workspace.yaml", "bun.lock", "bun.lockb", "deno.json", "deno.jsonc", "deno.lock",
    "pyproject.toml", "poetry.lock", "uv.lock", "pipfile", "pipfile.lock", "setup.py", "setup.cfg",
    "go.mod", "go.sum", "go.work", "cargo.toml", "cargo.lock", "gemfile", "gemfile.lock",
    "composer.json", "composer.lock", "pom.xml", "build.gradle", "build.gradle.kts",
    "settings.gradle", "settings.gradle.kts", "gradle.lockfile", "packages.lock.json",
    "directory.packages.props", "mix.exs", "mix.lock", "package.swift", "package.resolved",
    "podfile", "podfile.lock", "pubspec.yaml", "pubspec.lock", "flake.lock", ".terraform.lock.hcl"}


def die(msg):
    sys.stderr.write("advisories: " + msg + "\n")
    sys.exit(2)


def git(*args):
    try:
        r = subprocess.run(["git", *args], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    except OSError:
        die("git not found")
    if r.returncode:
        die("git %s failed: %s" % (args[0], r.stderr.decode("utf-8", "replace").strip()[:300]))
    return r.stdout.decode("utf-8", "surrogateescape")


def commit(ref):
    if not ref or ref.startswith("-"):
        die("not a commit: %r" % ref)
    return git("rev-parse", "--verify", ref + "^{commit}").strip()


def show(text):
    """The text as one printable token, so nothing from the pull request can start a line or pose as another field."""
    if text and text.isprintable() and not re.search(r'[\s"\\]', text):
        return text
    res = []
    for b in text.encode("utf-8", "surrogateescape"):
        res.append("\\" + chr(b) if chr(b) in '"\\' else chr(b) if 0x20 <= b < 0x7F else "\\%03o" % b)
    return '"' + "".join(res) + '"'


def is_manifest(path):
    base = path.lower().rsplit("/", 1)[-1]
    return bool(base in MANIFESTS or re.fullmatch(r"requirements[^/]*\.(txt|in)", base)
                or base.endswith((".gemspec", ".csproj", ".fsproj", ".vbproj")))


def is_workflow(path):
    p = path.lower()
    return p.startswith(".github/workflows/") or p.rsplit("/", 1)[-1] in ("action.yml", "action.yaml")


def ask(base, head):
    """(entries, incomplete, None), or (None, False, reason) when there is no answer to read."""
    path = "repos/{owner}/{repo}/dependency-graph/compare/%s...%s" % (base, head)
    try:
        r = subprocess.run(["gh", "api", "-i", path], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                           stderr=subprocess.DEVNULL, timeout=TIMEOUT)
    except subprocess.TimeoutExpired:
        return None, False, "timeout"
    except OSError:
        return None, False, "gh-missing"
    head_part, _, body = r.stdout.decode("utf-8", "replace").replace("\r\n", "\n").partition("\n\n")
    lines = head_part.split("\n")
    status = re.match(r"HTTP/[0-9.]+ ([0-9]{3})\b", lines[0])
    if status and status.group(1) != "200":
        return None, False, "http-" + status.group(1)
    if r.returncode or not status:
        return None, False, "failed"
    incomplete = any(k.strip().lower() == "x-github-dependency-graph-snapshot-warnings" and v.strip()
                     for k, _, v in (ln.partition(":") for ln in lines[1:]))
    try:
        entries = [read(e) for e in json.loads(body)]
    except (ValueError, KeyError, TypeError, AttributeError):
        return None, False, "unreadable"
    return entries, incomplete, None


def read(e):
    """One entry of the answer, checked: a shape this does not know is no answer, never an empty one."""
    if e["change_type"] not in ("added", "removed"):
        raise ValueError("change_type")
    vulns = [(str(v["severity"]).lower(), str(v["advisory_ghsa_id"]), str(v["advisory_summary"])) for v in e["vulnerabilities"]]
    return {"added": e["change_type"] == "added", "manifest": str(e["manifest"]), "scope": str(e.get("scope") or "unknown"),
            "package": (str(e["ecosystem"]), str(e["name"])), "version": str(e["version"]), "vulns": vulns}


def main(argv):
    if len(argv) != 2:
        die(USAGE)
    head = commit(argv[1])
    base = git("merge-base", commit(argv[0]), head).strip()
    # --no-renames: a manifest that moved is a new manifest to the graph; a deleted one adds nothing.
    changed = [p for p in git("diff", "--name-only", "-z", "--no-renames", "--diff-filter=d", base, head, "--").split("\0") if p]
    manifests = [p for p in changed if is_manifest(p)]
    if not manifests and not any(is_workflow(p) for p in changed):
        return 0
    entries, incomplete, why = ask(base, head)
    if why:
        print("not-inspected " + why)
        return 0
    had = {(e["manifest"], e["package"], v[1]) for e in entries if not e["added"] for v in e["vulns"]}
    new, kept, below = set(), set(), set()
    for e in entries:
        for sev, ghsa, summary in e["vulns"] if e["added"] else ():
            key = (e["manifest"], e["package"], e["version"], ghsa)
            if (e["manifest"], e["package"], ghsa) in had:
                kept.add(key)
            elif sev in ("low", "moderate", "medium") or e["scope"] == "development":
                below.add(key)
            else:  # a severity this does not know is printed, not dropped
                new.add((SEVERITIES.index(sev) if sev in SEVERITIES else -1, sev, e["scope"], key, summary))
    for _, sev, scope, (manifest, package, version, ghsa), summary in sorted(new):
        text = "".join(c if c.isprintable() else " " for c in summary)[:200]
        print("%s advisory %s %s %s %s %s scope %s: %s" % (show(manifest), show(sev), show(ghsa), show(package[0]),
                                                           show(package[1]), show(version), show(scope), text))
    for name, found in (("advisories-kept", kept), ("advisories-below", below - {n[3] for n in new})):
        if found:
            print("%s %d" % (name, len(found)))
    named = {e["manifest"] for e in entries}
    for p in manifests:
        if p not in named:
            print("not-inspected no-entry " + show(p))
    if incomplete:
        print("not-inspected incomplete")
    print("advisories-read %d" % len({(e["manifest"], e["package"], e["version"]) for e in entries if e["added"]}))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

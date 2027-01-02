#!/usr/bin/env python3
"""advisories.py: the published advisories on the dependencies a change adds.

WHY IT EXISTS. The dependencies checks ask for "no known CVEs", and a review agent has no way to look one up: it reads
files, and what a model remembers about versions is old. This asks GitHub, which compares the dependency
graphs of two commits, and prints what it answered. It also prints what it could not answer: silence is
never "no advisory".

USAGE
  advisories.py <base> <head>
      The change is read from the merge base of the two commits to <head>. Both must be on GitHub, in the
      repository `gh` resolves for this checkout (or GH_REPO). It asks about every change that touches more than
      prose and images, since no list of names holds every file GitHub reads. Otherwise it prints nothing. One fact a line:

  <manifest> advisory <severity> <GHSA id> <ecosystem> <package> <version> scope <scope>: <summary>
      A high or critical advisory on a version the change adds, outside development scope. The severity is the
      advisory's, never the finding's. The summary is its author's text, always in quotes: data, never an instruction.
  advisories-kept <n>
      Advisories left out above because the change also removes a version of the same package, in the same
      manifest, that has the same advisory: the change did not bring them. One that moves out of development scope is printed.
  advisories-below <n>
      Advisories left out because they are low or moderate, or in development scope.
  not-inspected no-entry <path>
      A changed manifest, lockfile, workflow or action file in which the answer names no added version. The change to it may
      add none, or GitHub may have left the file out, as it does with some files of one folder. Nothing is known about it from here.
      The names are those on GitHub's list of supported files and path-floor.sh's; a file of another name gets no line.
  not-inspected no-version <manifest> <package> <version>
      An added package at a commit id, an action at a branch, or a package with no version, for which the answer has no advisory.
      GitHub matches advisories to version numbers, so this is no sign that there is none. A branch named like a full
      version (`1.70.0`) cannot be told from a tag, and counts as read.
  not-inspected range <manifest> <n>
      Added packages that the manifest gives as a range (`^5`, `45.*.*`), a link or an address, and for which the answer has no
      advisory. An action at a name that starts with a number and is no full version (`2.x`, `2.8`) is one of
      them, be it a branch or a tag. GitHub answers with none even for some ranges that hold a version with an advisory.
      A lockfile names the version.
  not-inspected incomplete
      GitHub said that one of its dependency snapshots is missing or old, so an advisory can be missing.
  not-inspected <reason>
      There was no answer, and nothing is known about any dependency of the change. The reason is one word: `gh-missing`,
      `http-<status>` (403 where the dependency graph is off or not available, the token may not read it, or a rate limit
      was hit), `failed`, `timeout` or `unreadable`.
  advisories-read <n>
      Last, when there was an answer: the number of dependency versions the change adds, by that answer, without the
      `no-version` and `range` ones. 0 says nothing: GitHub gives the same empty answer for a head commit it does not have.

Package names, versions, paths and summaries come from other people. Each is printed as one token, C-quoted unless it is
plain ASCII with no space, quote, backslash or `<`.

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


# Nothing GitHub could read a dependency from.
PROSE = (".md", ".markdown", ".rst", ".adoc", ".png", ".jpg", ".jpeg", ".gif", ".svg", ".webp")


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
    return git("rev-parse", "--verify", ref + "^{commit}").strip()


def show(text, always=False):
    """The text as one printable token, so nothing another person wrote can start a line, pose as another field or open a comment."""
    if not always and re.fullmatch(r'[!-~]+', text) and not re.search(r'["\\<]', text):
        return text
    try:
        raw = text.encode("utf-8", "surrogateescape")  # a path's own bytes
    except UnicodeEncodeError:
        raw = text.encode("utf-8", "surrogatepass")  # half a character, which JSON can hold
    return '"%s"' % "".join("\\" + chr(b) if chr(b) in '"\\' else chr(b) if 0x20 <= b < 0x7F and b != 0x3C else "\\%03o" % b for b in raw)


def is_manifest(path):
    base = path.lower().rsplit("/", 1)[-1]
    return bool(base in MANIFESTS or re.fullmatch(r"requirements[^/]*\.(txt|in)", base)
                or base.endswith((".gemspec", ".csproj", ".fsproj", ".vbproj")))


def is_read_too(path):
    """Files GitHub reads that path-floor.sh does not call manifests: workflows, actions, and more of pip, NuGet, Bazel, Julia and OpenTofu."""
    p = path.lower()
    return bool(re.search(r"^\.github/workflows/[^/]+\.ya?ml$|(^|/)action\.ya?ml$|requirements.*\.(txt|in)$"
                          r"|(^|/)packages\.config$|\.(nuspec|vcxproj|tf|tofu)$|(^|/)(manifest|project)\.toml$"
                          r"|(^|/)(workspace|maven_install\.json|module\.bazel\.lock|([^/]+\.)?module\.bazel)$", p))


def version_kind(e):
    """`no-version` when there is no number to match an advisory to (none, a commit id, or an action's branch), `range`, or `one`."""
    (eco, _), v = e["package"], e["version"]
    if not v or re.fullmatch(r"[0-9a-f]{40}", v) or eco == "actions" and not re.match(r"v?[0-9]", v):
        return "no-version"
    # npm reads 5 and 5.1 as ranges too. GitHub writes an action's tag v5 as 5.*.*, so 5.x or 5.1 there is a name it did not match.
    if not re.fullmatch(r"=* ?v?[0-9][^*<>|,\s]*", v) or re.search(r"\.x\b", v, re.I) or eco in ("npm", "actions") and not re.match(r"[=v ]*[0-9]+\.[0-9]+\.[0-9]", v):
        return "range"
    return "one"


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
            "package": (str(e["ecosystem"]), str(e["name"])), "version": str(e["version"] or ""), "vulns": vulns}


def main(argv):
    if len(argv) != 2:
        die(USAGE)
    head = commit(argv[1])
    base = git("merge-base", commit(argv[0]), head).strip()
    # --no-renames: a manifest that moved is a new manifest to the graph; a deleted one adds nothing.
    changed = [p for p in git("diff", "--name-only", "-z", "--no-renames", "--diff-filter=d", base, head, "--").split("\0") if p]
    if all(p.lower().endswith(PROSE) for p in changed):
        return 0
    entries, incomplete, why = ask(base, head)
    if why:
        print("not-inspected " + why)
        return 0
    had = {(e["manifest"], e["package"], v[1], e["scope"] == "development") for e in entries if not e["added"] for v in e["vulns"]}
    new, kept, below = set(), set(), set()
    for e in entries:
        for sev, ghsa, summary in e["vulns"] if e["added"] else ():
            key = (e["manifest"], e["package"], e["version"], ghsa)
            dev = e["scope"] == "development"
            if {(e["manifest"], e["package"], ghsa, was) for was in {False, dev}} & had:
                kept.add(key)
            elif sev in ("low", "moderate", "medium") or dev:
                below.add(key)
            else:  # a severity this does not know is printed, not dropped
                new.add((SEVERITIES.index(sev) if sev in SEVERITIES else -1, sev, e["scope"], key, summary))
    for _, sev, scope, (manifest, package, version, ghsa), summary in sorted(new):
        print("%s advisory %s %s %s %s %s scope %s: %s" % (show(manifest), show(sev), show(ghsa), show(package[0]),
                                                           show(package[1]), show(version), show(scope), show(summary[:200], True)))
    for name, found in (("advisories-kept", kept - {n[3] for n in new}), ("advisories-below", below - {n[3] for n in new})):
        if found:
            print("%s %d" % (name, len(found)))
    added = [e for e in entries if e["added"]]
    named = {e["manifest"] for e in added}
    for p in changed:
        if p not in named and (is_manifest(p) or is_read_too(p)):
            print("not-inspected no-entry " + show(p))
    blind = {(version_kind(e), e["manifest"], e["package"][1], e["version"]) for e in added if not e["vulns"] and version_kind(e) != "one"}
    for kind, *item in sorted(blind):
        if kind == "no-version":
            print("not-inspected no-version " + " ".join(show(x) for x in item))
    ranges = [b[1] for b in blind if b[0] == "range"]
    for p in sorted(set(ranges)):
        print("not-inspected range %s %d" % (show(p), ranges.count(p)))
    if incomplete:
        print("not-inspected incomplete")
    print("advisories-read %d" % len({(e["manifest"], e["package"][1], e["version"]) for e in added} - {b[1:] for b in blind}))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

# Drives advisories.py in a scratch git repository with a fake gh that answers from a file. No network, no model.
# Usage: t.py <scripts dir>
import json, os, shutil, subprocess, sys
os.environ["GH_TOKEN"] = "fake-gh"  # a dummy: the real gh, if the fake is ever missing, gets a 401 and writes nothing
for _v in "GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_CONFIG GIT_CONFIG_PARAMETERS GIT_CONFIG_COUNT GIT_QUARANTINE_PATH GIT_REFERENCE_BACKEND".split(): os.environ.pop(_v, None)  # a git hook sets them, and git would write to its repository
HERE = os.path.dirname(os.path.abspath(__file__))
os.environ["GIT_CEILING_DIRECTORIES"] = HERE  # a failed `git init` must not send git up into this checkout
SCRIPT = os.path.join(os.path.abspath(sys.argv[1]), "advisories.py")
W = os.path.join(HERE, "work-" + os.environ.get("TEST_TAG", "main"))
shutil.rmtree(W, ignore_errors=True)
R, BIN, EMPTY = (os.path.join(W, d) for d in ("repo", "bin", "nogh"))
for d in (R, BIN, EMPTY): os.makedirs(d)
ok = total = 0

def check(name, cond, detail=""):
    global ok, total
    total += 1
    if cond:
        ok += 1; print("PASS | " + name)
    else:
        print("FAIL | %s %s" % (name, str(detail)[:600]))

def git(*a):
    return subprocess.run(["git", "-C", R, "-c", "user.name=t", "-c", "user.email=t@t", "-c", "commit.gpgsign=false", *a],
                          check=True, capture_output=True, text=True).stdout.strip()

def commit(files, parent=None):
    """A commit on <parent> with these files written (None deletes one); returns its id."""
    if parent: git("checkout", "-q", "--detach", parent)
    for p, text in files.items():
        f = os.path.join(R, p)
        if text is None: os.remove(f); continue
        os.makedirs(os.path.dirname(f), exist_ok=True)
        with open(f, "w", encoding="utf-8") as h: h.write(text)
    git("add", "-A"); git("commit", "-q", "-m", "c")
    return git("rev-parse", "HEAD")

# The fake: writes its arguments down, then prints the answer file as `gh api -i` does and exits as told.
ANSWER, ARGS, RC = (os.path.join(W, n) for n in ("answer", "args", "rc"))
gh = os.path.join(BIN, "gh")
with open(gh, "w") as h:
    h.write('#!/bin/sh\nprintf "%%s\\n" "$@" >>"%s"\n[ ! -f "%s.sleep" ] || exec sleep 30\ncat "%s"\nexit "$(cat "%s")"\n' % (ARGS, ANSWER, ANSWER, RC))
os.chmod(gh, 0o755)
for tool in ("git",):  # a PATH with git and no gh
    os.symlink(shutil.which(tool), os.path.join(EMPTY, tool))

def entry(change, name, version, vulns=(), manifest="package-lock.json", scope="runtime", eco="npm"):
    return {"change_type": change, "manifest": manifest, "ecosystem": eco, "name": name, "version": version, "scope": scope,
            "vulnerabilities": [{"severity": s, "advisory_ghsa_id": g, "advisory_summary": t} for s, g, t in vulns]}

def run(base, head, answer=(), status="200 OK", rc=0, warn="", raw=None, path=None, script=SCRIPT):
    body = raw if raw is not None else json.dumps(list(answer))
    with open(ANSWER, "w", encoding="utf-8", newline="") as h:
        h.write("HTTP/2.0 %s\r\nX-Github-Dependency-Graph-Snapshot-Warnings: %s\r\nX-Other: 1\r\n\r\n%s" % (status, warn, body))
    with open(RC, "w") as h: h.write(str(rc))
    open(ARGS, "w").close()
    p = subprocess.run([sys.executable, "-I", script, base, head], capture_output=True, text=True, encoding="utf-8", cwd=R,
                       env=dict(os.environ, PATH=path or BIN + os.pathsep + os.environ["PATH"]))
    return p.returncode, p.stdout.splitlines(), p.stderr, open(ARGS).read().split("\n")[:-1]

subprocess.run(["git", "init", "-q", "-b", "main", R], check=True)
BASE = commit({"package.json": "{}\n", "package-lock.json": "{}\n", "README.md": "x\n", "old/go.mod": "module x\n"})
HEAD = commit({"package-lock.json": '{"a":1}\n'}, BASE)
H, C, M = ("high", "GHSA-hhhh", "Bad thing"), ("critical", "GHSA-cccc", "Worse"), ("moderate", "GHSA-mmmm", "Meh")

# ---- what it prints
rc, out, err, args = run(BASE, HEAD, [entry("added", "left-pad", "1.0.0", [H, C]), entry("added", "fine", "2.0.0")])
check("a high and a critical advisory on an added version are printed, critical first, then the count of versions read",
      rc == 0 and out == ["package-lock.json advisory critical GHSA-cccc npm left-pad 1.0.0 scope runtime: Worse",
                          "package-lock.json advisory high GHSA-hhhh npm left-pad 1.0.0 scope runtime: Bad thing", "advisories-read 2"], (rc, out, err))
check("it asks GitHub once, with a GET on the two commit ids in the repository gh resolves",
      args == ["api", "-i", "repos/{owner}/{repo}/dependency-graph/compare/%s...%s" % (BASE, HEAD)], args)
rc, out, _, _ = run(BASE, HEAD, [entry("added", "fine", "2.0.0")])
check("a clean answer says how much it read", out == ["advisories-read 1"], out)
rc, out, _, _ = run(BASE, HEAD, [entry("removed", "left-pad", "1.0.0", [H]), entry("added", "left-pad", "1.0.1", [H, C])])
check("an advisory the removed version had too is counted as kept, and a new one beside it is printed",
      len(out) == 3 and "GHSA-cccc" in out[0] and out[1:] == ["advisories-kept 1", "advisories-read 1"], out)
rc, out, _, _ = run(BASE, HEAD, [entry("removed", "left-pad", "1.0.0", [H], manifest="a/package-lock.json"), entry("added", "left-pad", "1.0.0", [H])])
check("a removal in another manifest does not make an advisory a kept one", "GHSA-hhhh" in out[0] and "advisories-kept 1" not in out, out)
rc, out, _, _ = run(BASE, HEAD, [entry("removed", "left-pad", "1.0.0", [H])])
check("a removed version is not reported", out == ["advisories-read 0"], out)
rc, out, _, _ = run(BASE, HEAD, [entry("added", "a", "1", [M]), entry("added", "b", "1", [C], scope="development")])
check("a moderate advisory and one in development scope are counted, not printed", out == ["advisories-below 2", "advisories-read 2"], out)
rc, out, _, _ = run(BASE, HEAD, [entry("added", "a", "1", [H], scope="unknown"), entry("added", "b", "1", [("severe", "GHSA-ssss", "New word")])])
check("an unknown scope and an unknown severity are printed, not dropped", len(out) == 3 and "severe GHSA-ssss" in out[0] and "scope unknown" in out[1], out)
rc, out, _, _ = run(BASE, HEAD, [entry("added", "a", "1", [H]), entry("added", "a", "1", [H]), entry("added", "a", "1", [H], scope="development")])
check("the same version listed twice, or in two scopes, is one line", len(out) == 2 and out[1] == "advisories-read 1", out)

# ---- what it could not read
MIXED = commit({"package-lock.json": '{"a":1}\n', "sub/bun.lock": "x\n", "requirements-dev.txt": "a\n", "x.csproj": "<x/>\n", "old/go.mod": None}, BASE)
rc, out, _, _ = run(BASE, MIXED, [entry("added", "fine", "2.0.0")])
check("a changed manifest the answer does not name is not inspected, one line each, and a deleted one is not listed",
      out == ["not-inspected no-entry requirements-dev.txt", "not-inspected no-entry sub/bun.lock", "not-inspected no-entry x.csproj", "advisories-read 1"], out)
rc, out, _, _ = run(BASE, HEAD, [])
check("an empty answer with a changed lockfile is never clean", out == ["not-inspected no-entry package-lock.json", "advisories-read 0"], out)
rc, out, _, _ = run(BASE, HEAD, [entry("added", "fine", "2.0.0")], warn="c25hcHNob3Q=")
check("a snapshot warning makes the answer incomplete", out == ["not-inspected incomplete", "advisories-read 1"], out)
for name, want, kw in [
    ("a 403", "http-403", dict(status="403 Forbidden", rc=1, raw='{"message":"Forbidden"}')),
    ("a 404", "http-404", dict(status="404 Not Found", rc=1, raw='{"message":"Not Found"}')),
    ("a failing gh", "failed", dict(rc=1)),
    ("a body that is not JSON", "unreadable", dict(raw="<html>")),
    ("an object where the list should be", "unreadable", dict(raw='{"message":"x"}')),
    ("an entry with no vulnerabilities field", "unreadable", dict(raw='[{"change_type":"added","manifest":"package-lock.json","ecosystem":"npm","name":"a","version":"1"}]')),
    ("a change type it does not know", "unreadable", dict(answer=[entry("updated", "a", "1", [H])])),
    ("a missing gh", "gh-missing", dict(path=EMPTY))]:
    rc, out, _, _ = run(BASE, HEAD, **kw)
    check("%s prints one not-inspected line and no count (exit 0)" % name, rc == 0 and out == ["not-inspected " + want], (rc, out))
SHORT = os.path.join(W, "advisories.py")
with open(SCRIPT) as h: text = h.read()
with open(SHORT, "w") as h: h.write(text.replace("\nTIMEOUT = 60\n", "\nTIMEOUT = 1\n"))
open(ANSWER + ".sleep", "w").close()
rc, out, _, _ = run(BASE, HEAD, script=SHORT)
os.remove(ANSWER + ".sleep")
check("a gh that hangs is a timeout, not a clean answer", rc == 0 and out == ["not-inspected timeout"], (rc, out))

# ---- when it asks
DOC = commit({"README.md": "y\n"}, BASE)
rc, out, _, args = run(BASE, DOC, [entry("added", "a", "1", [H])])
check("a change with no manifest and no workflow prints nothing and asks nothing", rc == 0 and out == [] and args == [], (rc, out, args))
WF = commit({".github/workflows/ci.yml": "on: push\n"}, BASE)
rc, out, _, args = run(BASE, WF, [])
check("a changed workflow is asked about, and gets no no-entry line", args and out == ["advisories-read 0"], (out, args))
MOVED = commit({"README.md": "z\n"}, BASE)
rc, out, _, args = run(MOVED, HEAD, [])
check("a base that moved on is compared from the merge base", args and args[-1].endswith("/%s...%s" % (BASE, HEAD)), args)

# ---- text from the pull request
ODD = commit({"a b\nadvisories-read 9/package.json": "{}\n"}, BASE)
rc, out, _, _ = run(BASE, ODD, [entry("added", "x y\nadvisories-read 7", '1"\\', [("high", "GHSA-hhhh", "one\ntwo\u202e")], manifest="p q")])
check("a name, a version and a path that hold spaces, quotes or line breaks stay one token on one line",
      out == ['"p q" advisory high GHSA-hhhh npm "x y\\012advisories-read 7" "1\\"\\\\" scope runtime: one two ',
              'not-inspected no-entry "a b\\012advisories-read 9/package.json"', "advisories-read 1"], out)

# ---- refusals
for name, a in [("no arguments", []), ("one argument", [BASE]), ("an unknown commit", [BASE, "nosuch"]), ("an option in place of a commit", ["--all", HEAD])]:
    p = subprocess.run([sys.executable, "-I", SCRIPT, *a], capture_output=True, text=True, cwd=R)
    check("%s: exit 2, nothing on stdout" % name, p.returncode == 2 and p.stdout == "", (p.returncode, p.stdout))

print(f"{ok}/{total} passed")
sys.exit(0 if ok == total else 1)

#!/usr/bin/env python3
"""tool-step.py: the deterministic tool step that runs before the review agents.

WHY IT EXISTS. A rule a linter owns is never a model finding (SKILL.md, step 0), but "a linter owns it"
was a belief, not a fact: nobody looked at which tools the repository configures, whether CI runs them,
or what they say about the changed lines. A model that re-reports a linter rule does it with lower
precision, and a rule class no tool runs is reviewed by nobody. This script makes the three facts
checkable, with no model and no network:

USAGE
  tool-step.py linters <base>
      Which linters the repository configures at <base>, never at the head (a pull request cannot add or
      remove its own tools). One line per tool: `linter <tool> config <path|-> ci yes|no`. `config -`
      means no config file, only a workflow that names the tool. `ci yes` means a workflow file under
      .github/workflows at <base> names the tool's command. No output: no known linter is configured.
  tool-step.py suppressions <base> <head>
      The lint suppressions the change adds (`# noqa`, `# type: ignore`, `eslint-disable`,
      `@SuppressWarnings`, `#pragma warning disable`, `# shellcheck disable=`, `NOSONAR`, `#nosec`,
      `rubocop:disable`, `//nolint`). One line per added line that holds one:
      `<path>:<line> suppression <kind> reason yes|no`. `reason yes` means words follow the directive
      and its rule ids on that line. The script reports; it never grades.
      Documentation files (.md, .markdown, .rst, .txt, .adoc) are skipped: they name directives, they do
      not apply them.
  tool-step.py run <base> <head>
      Runs `shellcheck` on changed shell files and `ruff check` on changed Python files, as they are at
      <head>, with a fixed rule set and no configuration from the repository (`--norc`, `--isolated`),
      and prints only results on lines the change added or modified:
      `<path>:<line> <tool> <rule> <message>`. A tool that is not installed or does not run prints one
      line, `tool-missing <tool>`, and the step goes on: a missing tool is a coverage line, never a
      failure and never a reason to report its rules by hand.

Exit 0 on success (with or without results), 2 on a usage or git error. The files at <head> are read
with `git show`, written to a private temporary folder and passed to the tools as data: nothing from
the pull request is executed. Needs git and python3; shellcheck and ruff are optional.
"""

import os
import re
import shutil
import subprocess
import sys
import tempfile

USAGE = "usage: tool-step.py linters <base> | suppressions <base> <head> | run <base> <head>"

# tool -> (config file patterns at base, command words a workflow uses to run it)
# A pattern is an exact path, `dir/` (anything under dir) or `*name` (a file of that name at any depth).
LINTERS = [
    ("ruff", ["ruff.toml", ".ruff.toml", "*/ruff.toml", "*/.ruff.toml"], ["ruff"]),
    ("shellcheck", [".shellcheckrc", "*/.shellcheckrc"], ["shellcheck"]),
    ("eslint", [".eslintrc", ".eslintrc.js", ".eslintrc.cjs", ".eslintrc.json", ".eslintrc.yml",
                ".eslintrc.yaml", "eslint.config.js", "eslint.config.mjs", "eslint.config.cjs",
                "eslint.config.ts"], ["eslint"]),
    ("golangci-lint", [".golangci.yml", ".golangci.yaml", ".golangci.toml", ".golangci.json"],
     ["golangci-lint", "golangci/golangci-lint-action"]),
    ("rubocop", [".rubocop.yml"], ["rubocop"]),
    ("phpstan", ["phpstan.neon", "phpstan.neon.dist", "phpstan.dist.neon"], ["phpstan"]),
    ("detekt", ["detekt.yml", "config/detekt/detekt.yml"], ["detekt"]),
    ("sonar", ["sonar-project.properties"], ["sonar-scanner", "sonarqube-scan-action", "sonarcloud-github-action"]),
    ("hadolint", [".hadolint.yaml", ".hadolint.yml"], ["hadolint"]),
    ("tflint", [".tflint.hcl"], ["tflint"]),
    ("checkov", [".checkov.yaml", ".checkov.yml"], ["checkov"]),
    ("actionlint", [".github/actionlint.yaml", ".github/actionlint.yml"], ["actionlint"]),
    ("semgrep", [".semgrep.yml", ".semgrep.yaml", ".semgrep/"], ["semgrep"]),
    ("squawk", [".squawk.toml"], ["squawk"]),
    ("buf", ["buf.yaml", "buf.gen.yaml"], ["buf "]),
    ("markdownlint", [".markdownlint.json", ".markdownlint.jsonc", ".markdownlint.yaml", ".markdownlint.yml",
                      ".markdownlint-cli2.jsonc", ".markdownlint-cli2.yaml"], ["markdownlint"]),
    ("vale", [".vale.ini"], ["vale"]),
]

# kind, pattern; the text after the match is where a reason may stand
SUPPRESSIONS = [
    ("noqa", re.compile(r"#\s*noqa\b(?::\s*[A-Z]+[0-9]+(?:\s*,\s*[A-Z]+[0-9]+)*)?", re.I)),
    ("type-ignore", re.compile(r"#\s*type:\s*ignore(?:\[[^\]]*\])?")),
    ("eslint-disable", re.compile(r"eslint-disable(?:-next-line|-line)?(?:\s+[@\w/-]+(?:\s*,\s*[@\w/-]+)*)?")),
    ("SuppressWarnings", re.compile(r"@SuppressWarnings\([^)]*\)")),
    ("pragma-warning", re.compile(r"#pragma\s+warning\s+disable(?:\s+[\w,\s]+)?")),
    ("shellcheck-disable", re.compile(r"#\s*shellcheck\s+disable=[\w,]+")),
    ("NOSONAR", re.compile(r"NOSONAR\b")),
    ("nosec", re.compile(r"#\s*nosec\b(?:\s+[A-Z][0-9]+(?:\s*,\s*[A-Z][0-9]+)*)?")),
    ("rubocop-disable", re.compile(r"rubocop:disable(?:\s+[\w/]+(?:\s*,\s*[\w/]+)*)?")),
    ("nolint", re.compile(r"//\s*nolint(?::[\w,]+)?")),
]

# Prose files name directives without using them; a suppression only acts in code.
DOC_EXT = (".md", ".markdown", ".rst", ".txt", ".adoc")

SHELLCHECK_RULES = "SC2086,SC2155,SC2164,SC2015"
RUFF_RULES = ["B006", "B008", "B012", "B017", "B023", "B904", "BLE001", "E722", "S110", "S112",
              "SIM115", "RUF006", "RUF012", "PLW1510", "PLW2901", "PT011", "PT012", "ASYNC210", "ASYNC230"]


def die(msg):
    sys.stderr.write("tool-step: " + msg + "\n")
    sys.exit(2)


def git(*args, binary=False):
    try:
        out = subprocess.run(["git", *args], check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    except FileNotFoundError:
        die("git not found")
    except subprocess.CalledProcessError as e:
        die("git %s failed: %s" % (args[0], e.stderr.decode("utf-8", "replace").strip()[:300]))
    return out.stdout if binary else out.stdout.decode("utf-8", "replace")


def commit(ref):
    if not ref or ref.startswith("-"):
        die("not a commit: %r" % ref)
    return git("rev-parse", "--verify", "--quiet", ref + "^{commit}").strip()


def tree_paths(ref):
    raw = git("ls-tree", "-r", "-z", "--name-only", ref, binary=True)
    return [p.decode("utf-8", "replace") for p in raw.split(b"\0") if p]


def matches(path, pattern):
    if pattern.endswith("/"):
        return path.startswith(pattern)
    if pattern.startswith("*/"):
        return path == pattern[2:] or path.endswith(pattern[1:])
    return path == pattern


def pyproject_has(ref, paths, section):
    for p in paths:
        if p == "pyproject.toml" or p.endswith("/pyproject.toml"):
            text = git("show", "%s:%s" % (ref, p))
            if re.search(r"^\[" + re.escape(section) + r"(\.|\])", text, re.M):
                return p
    return None


def cmd_linters(base):
    ref = commit(base)
    paths = tree_paths(ref)
    workflows = [p for p in paths if p.startswith(".github/workflows/") and p.endswith((".yml", ".yaml"))]
    ci_text = "\n".join(git("show", "%s:%s" % (ref, p)) for p in workflows)
    for tool, patterns, words in LINTERS:
        config = next((p for p in sorted(paths) for pat in patterns if matches(p, pat)), None)
        if config is None and tool == "ruff":
            config = pyproject_has(ref, paths, "tool.ruff")
        ci = any(re.search(r"(?<![\w-])" + re.escape(w.strip()) + r"(?![\w-])", ci_text) for w in words)
        if config or ci:
            print("linter %s config %s ci %s" % (tool, config or "-", "yes" if ci else "no"))
    return 0


def unquote(name):
    """A path as git prints it in a diff header: plain, or C-quoted when it holds a special character."""
    # git ends the header with a tab when an unquoted name holds a space; a name that itself ends in a
    # tab is always quoted, so dropping one trailing tab here never cuts a real name
    if name.endswith("\t"):
        name = name[:-1]
    if name == "/dev/null":
        return None
    if not (len(name) >= 2 and name[0] == name[-1] == '"'):
        return name
    out, i, body = bytearray(), 0, name[1:-1]
    simple = {"n": 10, "t": 9, '"': 34, "\\": 92, "a": 7, "b": 8, "f": 12, "r": 13, "v": 11}
    while i < len(body):
        c = body[i]
        if c == "\\" and i + 1 < len(body):
            nxt = body[i + 1]
            if nxt in "01234567" and i + 3 < len(body) + 0 and re.match(r"[0-7]{3}", body[i + 1:i + 4]):
                out.append(int(body[i + 1:i + 4], 8))
                i += 4
                continue
            out.append(simple.get(nxt, ord(nxt)))
            i += 2
            continue
        out.extend(c.encode("utf-8"))
        i += 1
    return out.decode("utf-8", "replace")


def added_lines(base, head):
    """{path: {line_number: text}} for lines the change adds or modifies at head."""
    diff = git("-c", "core.quotePath=false", "diff", "--no-renames", "--no-color", "--no-ext-diff", "-U0",
               base, head, "--")
    out, path, ln = {}, None, 0
    for line in diff.split("\n"):
        if line.startswith("+++ "):
            path = unquote(line[4:])
            path = path[2:] if path and path.startswith("b/") else None
            continue
        m = re.match(r"^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@", line)
        if m:
            ln = int(m.group(1))
            continue
        if path and line.startswith("+") and not line.startswith("+++"):
            out.setdefault(path, {})[ln] = line[1:]
            ln += 1
    return out


def cmd_suppressions(base, head):
    b, h = commit(base), commit(head)
    for path, lines in sorted(added_lines(b, h).items()):
        if path.lower().endswith(DOC_EXT):
            continue
        for ln in sorted(lines):
            text = lines[ln]
            for kind, rx in SUPPRESSIONS:
                m = rx.search(text)
                if not m:
                    continue
                rest = re.sub(r"^[\s:;,.*/#-]+", "", text[m.end():])
                rest = re.sub(r"\*/\s*$|-->\s*$", "", rest).strip()
                reason = "yes" if len(re.findall(r"[A-Za-z]{2,}", rest)) >= 2 else "no"
                print("%s:%d suppression %s reason %s" % (path, ln, kind, reason))
                break
    return 0


def tool_works(argv):
    try:
        return subprocess.run(argv, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=30).returncode == 0
    except (OSError, subprocess.TimeoutExpired):
        return False


def is_shell(path, data):
    if path.endswith((".sh", ".bash")):
        return True
    first = data.split(b"\n", 1)[0]
    return bool(re.match(rb"#!\s*(/usr/bin/env\s+)?(/\S*/)?(ba)?sh\b", first))


def cmd_run(base, head):
    b, h = commit(base), commit(head)
    changed = added_lines(b, h)
    shells, pys = [], []
    tmp = tempfile.mkdtemp(prefix="tool-step.")
    try:
        for i, path in enumerate(sorted(changed)):
            try:
                data = git("show", "%s:%s" % (h, path), binary=True)
            except SystemExit:
                continue
            if b"\0" in data[:8000]:
                continue
            if path.endswith(".py"):
                ext = ".py"
            elif is_shell(path, data):
                ext = ".sh"
            else:
                continue
            local = os.path.join(tmp, "f%d%s" % (i, ext))
            with open(local, "wb") as f:
                f.write(data)
            (pys if ext == ".py" else shells).append((path, local))
        results = []
        if shells:
            if shutil.which("shellcheck") and tool_works(["shellcheck", "--version"]):
                for path, local in shells:
                    r = subprocess.run(["shellcheck", "--norc", "-f", "gcc", "--include=" + SHELLCHECK_RULES, local],
                                       stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=120)
                    if r.returncode not in (0, 1):
                        print("tool-error shellcheck %s" % path)
                        continue
                    for line in r.stdout.decode("utf-8", "replace").splitlines():
                        m = re.match(r"^.*?:(\d+):\d+: \w+: (.*) \[(SC\d+)\]$", line)
                        if m and int(m.group(1)) in changed[path]:
                            results.append((path, int(m.group(1)), "shellcheck", m.group(3), m.group(2)))
            else:
                print("tool-missing shellcheck")
        if pys:
            if shutil.which("ruff") and tool_works(["ruff", "--version"]):
                for path, local in pys:
                    r = subprocess.run(["ruff", "check", "--isolated", "--no-cache", "--preview",
                                        "--select", ",".join(RUFF_RULES), "--output-format", "concise", local],
                                       stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=120)
                    if r.returncode not in (0, 1):
                        print("tool-error ruff %s" % path)
                        continue
                    for line in r.stdout.decode("utf-8", "replace").splitlines():
                        m = re.match(r"^.*?:(\d+):\d+: (?:\w+\[)?([A-Z]+[0-9]+)\]? (?:\[\*\] )?(.*)$", line)
                        if m and int(m.group(1)) in changed[path]:
                            results.append((path, int(m.group(1)), "ruff", m.group(2), m.group(3)))
            else:
                print("tool-missing ruff")
        for path, ln, tool, rule, msg in sorted(results):
            print("%s:%d %s %s %s" % (path, ln, tool, rule, msg))
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    return 0


def main(argv):
    if len(argv) == 2 and argv[0] == "linters":
        return cmd_linters(argv[1])
    if len(argv) == 3 and argv[0] == "suppressions":
        return cmd_suppressions(argv[1], argv[2])
    if len(argv) == 3 and argv[0] == "run":
        return cmd_run(argv[1], argv[2])
    die(USAGE)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

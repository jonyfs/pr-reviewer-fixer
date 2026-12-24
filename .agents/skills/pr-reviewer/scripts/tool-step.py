#!/usr/bin/env python3
"""tool-step.py: the deterministic tool step that runs before the review agents.

WHY IT EXISTS. A style rule a linter enforces is never a model finding (SKILL.md, step 0), but "a linter
enforces it" was a belief, not a fact: nobody looked at which tools the repository configures, whether CI runs them,
or what they say about the changed lines. A model that re-reports a linter rule does it with lower
precision, and a rule class no tool runs is reviewed by nobody. This script makes the three facts
checkable, with no model and no network:

USAGE
  tool-step.py linters <base>
      Which linters the repository configures at <base>, never at the head (a pull request cannot add or
      remove its own tools). One line per tool: `linter <tool> config <path|-> ci yes|no`. `config -`
      means no config file, only a workflow that names the tool. `ci yes` means a workflow file under
      .github/workflows at <base> names the tool's command or its known action (`uses:`); YAML comments and
      step names do not count. No output: no known linter is configured.
  tool-step.py suppressions <base> <head>
      The lint suppressions the change adds (`# noqa`, `# type: ignore`, `eslint-disable`,
      `# ruff: noqa` for a whole file, `# ruff: disable[...]`, `@SuppressWarnings`, `#pragma warning disable`, `# shellcheck disable=`, `NOSONAR`, `#nosec`,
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
      line, `tool-missing <tool>`, and the step goes on. A file the tool did not check in full prints
      `tool-error <tool> <reason> <path>`, after any result it found. The reason is one word:
        failed       the tool exited with an error or could not start
        timeout      the tool ran past its time on this file
        budget       the step ran past its whole budget before this file
        syntax       the tool reported a syntax error (ruff `invalid-syntax`, a shellcheck SC1xxx error), or
                     the file ends in the middle of something (`a &&`)
        incomplete   the tool stopped before the end of the file and said nothing about why
        skipped      ruff skipped the file (one that is not UTF-8)
        unsupported  shellcheck does not support the file's shell (a zsh or fish shebang)
      A file git cannot read prints `tool-error git unreadable <path>`. The reason comes before the path,
      which can hold spaces. Each file is passed with a sentinel line at its end that the fixed rule set
      must flag: without that result the file was not checked in full. The file is also read without
      the sentinel, which can hide an unfinished end (a shell file only when `bash -n`, which runs nothing,
      rejects it). Tools run with a minimal
      environment (no setting of theirs reaches them) and colour off.
      Each file's results print as soon as its tool returns. Submodules are skipped.

A path that holds a control character, a quote, a backslash or bytes that are not UTF-8 is printed
C-quoted, as git quotes it, so a file name can never make a line of its own.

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
import time

USAGE = "usage: tool-step.py linters <base> | suppressions <base> <head> | run <base> <head>"

# tool -> (config file patterns at base, command words a workflow uses to run it)
# A pattern is an exact path, `dir/` (anything under dir) or `*name` (a file of that name at any depth).
LINTERS = [
    ("ruff", ["ruff.toml", ".ruff.toml", "*/ruff.toml", "*/.ruff.toml"],
     ["ruff", "astral-sh/ruff-action", "chartboost/ruff-action"]),
    ("shellcheck", [".shellcheckrc", "*/.shellcheckrc"],
     ["shellcheck", "ludeeus/action-shellcheck", "reviewdog/action-shellcheck"]),
    ("eslint", [".eslintrc", ".eslintrc.js", ".eslintrc.cjs", ".eslintrc.json", ".eslintrc.yml",
                ".eslintrc.yaml", "eslint.config.js", "eslint.config.mjs", "eslint.config.cjs",
                "eslint.config.ts"], ["eslint"]),
    ("golangci-lint", [".golangci.yml", ".golangci.yaml", ".golangci.toml", ".golangci.json"],
     ["golangci-lint", "golangci/golangci-lint-action"]),
    ("rubocop", [".rubocop.yml"], ["rubocop"]),
    ("phpstan", ["phpstan.neon", "phpstan.neon.dist", "phpstan.dist.neon"], ["phpstan"]),
    ("detekt", ["detekt.yml", "config/detekt/detekt.yml"], ["detekt"]),
    ("sonar", ["sonar-project.properties"], ["sonar-scanner", "sonarqube-scan-action", "sonarcloud-github-action"]),
    ("hadolint", [".hadolint.yaml", ".hadolint.yml"], ["hadolint", "hadolint/hadolint-action"]),
    ("tflint", [".tflint.hcl"], ["tflint"]),
    ("checkov", [".checkov.yaml", ".checkov.yml"], ["checkov", "bridgecrewio/checkov-action"]),
    ("actionlint", [".github/actionlint.yaml", ".github/actionlint.yml"],
     ["actionlint", "raven-actions/actionlint", "reviewdog/action-actionlint"]),
    ("semgrep", [".semgrep.yml", ".semgrep.yaml", ".semgrep/"], ["semgrep", "semgrep/semgrep-action",
                                                                 "returntocorp/semgrep-action"]),
    ("squawk", [".squawk.toml"], ["squawk"]),
    ("buf", ["buf.yaml", "buf.gen.yaml"], ["buf "]),
    ("markdownlint", [".markdownlint.json", ".markdownlint.jsonc", ".markdownlint.yaml", ".markdownlint.yml",
                      ".markdownlint-cli2.jsonc", ".markdownlint-cli2.yaml"],
     ["markdownlint", "DavidAnson/markdownlint-cli2-action"]),
    ("vale", [".vale.ini"], ["vale", "errata-ai/vale-action"]),
]

# kind, pattern; the text after the match is where a reason may stand
SUPPRESSIONS = [
    ("file-noqa", re.compile(r"#\s*(?:ruff|flake8)\s*:\s*noqa\b(?::\s*[A-Z]+[0-9]+(?:\s*,\s*[A-Z]+[0-9]+)*)?", re.I)),
    ("ruff-disable", re.compile(r"#\s*ruff\s*:\s*disable\[[^\]]*\]", re.I)),
    ("noqa", re.compile(r"#\s*noqa\b(?::\s*[A-Z]+[0-9]+(?:\s*,\s*[A-Z]+[0-9]+)*)?", re.I)),
    ("type-ignore", re.compile(r"#\s*type:\s*ignore(?:\[[^\]]*\])?")),
    ("eslint-disable", re.compile(r"eslint-disable(?:-next-line|-line)?(?:\s+[@\w/-]+(?:\s*,\s*[@\w/-]+)*)?")),
    ("SuppressWarnings", re.compile(r"@SuppressWarnings\([^)]*\)")),
    ("pragma-warning", re.compile(r"#pragma\s+warning\s+disable(?:\s+[\w,\s]+)?")),
    ("shellcheck-disable", re.compile(r"#\s*shellcheck\s(?:[^\n]*?\s)?disable=[\w,-]+")),
    ("NOSONAR", re.compile(r"NOSONAR\b")),
    ("nosec", re.compile(r"#\s*nosec\b(?:\s+[A-Z][0-9]+(?:\s*,\s*[A-Z][0-9]+)*)?")),
    ("rubocop-disable", re.compile(r"rubocop:disable(?:\s+[\w/]+(?:\s*,\s*[\w/]+)*)?")),
    ("nolint", re.compile(r"//\s*nolint(?::[\w,]+)?")),
]

# Prose files name directives without using them; a suppression only acts in code.
DOC_EXT = (".md", ".markdown", ".rst", ".txt", ".adoc")

SHELLCHECK_RULES = ("SC2086", "SC2155", "SC2164", "SC2015")
# Did the tool check the whole file? The copy it reads ends with a sentinel, a line its fixed rule set must
# flag (SC2086 for shellcheck, B006 for ruff). Without the sentinel's result the tool stopped early or skipped
# the file, whatever it printed, and the file is a `tool-error`; a stop a later release adds fails closed too.
# The sentinel's lines come after the file's own, so they are never a changed line and never a result.
# The sentinel can also complete a file whose last construct is unfinished (`a &&`, a decorator, a backslash),
# which hides its syntax error, so check_file() reads the file without the sentinel too.
SENTINEL = {".sh": b"\necho $__tool_step_end\n", ".py": b"\ndef __tool_step_end(a=[]):\n    pass\n"}
SENTINEL_RULE = {"shellcheck": "SC2086", "ruff": "B006"}
# shellcheck runs with every check on, and only SHELLCHECK_RULES become results. An SC1xxx code at `error`
# severity is a syntax error, whether or not shellcheck went on after it: `unsupported` for SC1071 (a shell it
# does not support, such as a zsh or fish shebang), `syntax` for the rest. The exceptions are not errors of the
# shell's grammar: a carriage return, a non-breaking space, `&;`, a UTF-8 BOM, `$(( ))` spacing, a `shell=`
# directive, a shebang not on line 1, and `$a[0]` or `$10`, which are valid and mean something else. The
# sentinel still shows whether shellcheck went on after one, so a code missing here only over-reports. With no such error and no sentinel the reason is `incomplete`.
SHELLCHECK_HARMLESS = ("SC1017", "SC1018", "SC1045", "SC1082", "SC1102", "SC1103", "SC1128", "SC1037", "SC1087")
SHELLCHECK_UNSUPPORTED = "SC1071"
SHELLCHECK_LINE = re.compile(r"^.*?:(\d+):\d+: (\w+): (.*) \[(SC\d+)\]$")
# ruff's line for a syntax error: `error[invalid-syntax]` in recent releases, `SyntaxError:` or `E999`
# in older ones. It marks a file ruff could not parse and also an error found after a full parse (a
# duplicate parameter), and no field of ruff's output tells the two apart; either way the file is not
# valid Python, so it is a `tool-error ruff syntax` and the agents read it.
RUFF_PARSE_ERROR = re.compile(r"^.*?:\d+:\d+: (?:error\[invalid-syntax\]|SyntaxError:|E999 )")
# A shellcheck directive comment, to the end of its line.
SC_DIRECTIVE = re.compile(rb"#[ \t]*shellcheck[ \t][^\n]*")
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
    return out.stdout if binary else out.stdout.decode("utf-8", "surrogateescape")


def blob(ref, path):
    """The bytes of <path> at <ref>, or None when git cannot show it (a submodule, a vanished path)."""
    try:
        r = subprocess.run(["git", "show", "%s:%s" % (ref, path)], stdout=subprocess.PIPE,
                           stderr=subprocess.DEVNULL)
    except OSError:
        return None
    return r.stdout if r.returncode == 0 else None


def show(path):
    """A path as one printable token, C-quoted the way git quotes it when it holds a control character, a
    quote, a backslash or bytes that are not UTF-8. A path from the pull request can then never start a
    line of its own or pose as another kind of line."""
    raw = path.encode("utf-8", "surrogateescape")
    try:
        chars = [(ch, ord(ch)) for ch in raw.decode("utf-8")]
    except UnicodeDecodeError:
        chars = [(chr(c), c) if c < 0x80 else (None, c) for c in raw]
    if all(ch is not None and o >= 0x20 and o != 0x7F and ch not in '"\\' for ch, o in chars):
        return path
    res = []
    for ch, o in chars:
        if ch is not None and ch in '"\\':
            res.append("\\" + ch)
        elif ch is None or o < 0x20 or o == 0x7F:
            res.append("\\%03o" % o)
        else:
            res.append(ch)
    return '"' + "".join(res) + '"'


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


def ci_lines(text):
    """The parts of a workflow that can run a tool: YAML comments and step or job names are dropped, so
    `# TODO: add semgrep` or `name: Run ruff later` never counts as running it."""
    keep = []
    for line in text.split("\n"):
        line = re.sub(r"(^|\s)#.*$", "", line)
        if re.match(r"^\s*(-\s+)?(name|description)\s*:", line) or re.search(r"\becho\b", line):
            continue
        keep.append(line)
    return "\n".join(keep)


def cmd_linters(base):
    ref = commit(base)
    paths = tree_paths(ref)
    workflows = [p for p in paths if p.startswith(".github/workflows/") and p.endswith((".yml", ".yaml"))]
    ci_text = "\n".join(ci_lines(git("show", "%s:%s" % (ref, p))) for p in workflows)
    for tool, patterns, words in LINTERS:
        config = next((p for p in sorted(paths) for pat in patterns if matches(p, pat)), None)
        if config is None and tool == "ruff":
            config = pyproject_has(ref, paths, "tool.ruff")
        ci = any(re.search(r"(?<![\w-])" + re.escape(w.strip()) + r"(?![\w-])", ci_text) for w in words)
        if config or ci:
            print("linter %s config %s ci %s" % (tool, show(config) if config else "-", "yes" if ci else "no"))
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
    return out.decode("utf-8", "surrogateescape")


def added_lines(base, head):
    """{path: {line_number: text}} for lines the change adds or modifies at head."""
    # Pinned so neither the repository nor the user's config changes what is read: -a and --no-textconv
    # keep a `-diff` or textconv attribute (which the head can commit) from hiding a file's lines, the
    # prefixes and --no-relative keep `diff.noprefix` and `diff.relative` from changing the headers, and
    # -M reports a pure rename as no added line.
    diff = git("-c", "core.quotePath=false", "diff", "-a", "--no-textconv", "--no-ext-diff", "--no-color",
               "--no-relative", "--src-prefix=a/", "--dst-prefix=b/", "--inter-hunk-context=0", "-M", "-U0", base, head, "--")
    out, path, ln, old_left, new_left = {}, None, 0, 0, 0
    for line in diff.split("\n"):
        if old_left == 0 and new_left == 0:
            # between hunks: only here is a `+++ ` line a header; inside a hunk it is an added line
            # whose text starts with "++ "
            if line.startswith("+++ "):
                path = unquote(line[4:])
                path = path[2:] if path and path.startswith("b/") else None
                continue
            if line.startswith("diff --git "):
                path = None
                continue
            m = re.match(r"^@@ -\d+(?:,(\d+))? \+(\d+)(?:,(\d+))? @@", line)
            if m:
                old_left = int(m.group(1)) if m.group(1) is not None else 1
                ln = int(m.group(2))
                new_left = int(m.group(3)) if m.group(3) is not None else 1
            continue
        if line.startswith("-"):
            old_left -= 1
        elif line.startswith("+"):
            if path:
                out.setdefault(path, {})[ln] = line[1:]
            ln += 1
            new_left -= 1
        elif line.startswith("\\"):
            continue
        else:
            # a line the counts did not expect: stop reading this hunk rather than misplace lines
            old_left = new_left = 0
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
                print("%s:%d suppression %s reason %s" % (show(path), ln, kind, reason))
                break
    return 0


def tool_works(argv):
    try:
        return subprocess.run(argv, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=30,
                              env=tool_env()).returncode == 0
    except (OSError, subprocess.TimeoutExpired):
        return False


def is_shell(path, data):
    if path.endswith((".sh", ".bash")):
        return True
    first = data.split(b"\n", 1)[0]
    return bool(re.match(rb"#!\s*(/usr/bin/env\s+)?(/\S*/)?(ba)?sh\b", first))


# Limits in seconds, since a crafted file can make a tool run for minutes. TOOL_STEP_FILE_TIMEOUT (the name is older than
# the second run) bounds one run of one tool, and a file takes up to three: the copy with the sentinel, `bash -n`, and the
# plain copy. TOOL_STEP_BUDGET bounds the whole step and is read before each file, so one file can pass it by those runs.
FILE_TIMEOUT = int(os.environ.get("TOOL_STEP_FILE_TIMEOUT") or 60)
STEP_BUDGET = int(os.environ.get("TOOL_STEP_BUDGET") or 300)


# ruff's stderr line for a file it skipped (one that is not UTF-8): it still prints
# "All checks passed!" and exits 0.
RUFF_SKIPPED = re.compile(r"^(?:warning|error): Failed to (?:lint|parse|read)\b", re.M)
# ANSI colour (CSI) and hyperlink (OSC 8) sequences. FORCE_COLOR or CLICOLOR_FORCE in the environment make
# ruff colour its output even into a pipe, and NO_COLOR does not override them; colour would hide every line.
ANSI = re.compile(r"\x1b\[[0-?]*[ -/]*[@-~]|\x1b\][^\x07\x1b]*(?:\x07|\x1b\\)")


# What the tools may read from the environment: where to find themselves (and a version manager's shim, such
# as pyenv's, the settings it needs), the locale they decode files with, and temporary folders. Anything
# else stays out, so a setting a tool reads today or a later release starts to read cannot change its output
# (FORCE_COLOR, CLICOLOR_FORCE, SHELLCHECK_OPTS and RUFF_* do today).
ENV_KEEP = ("PATH", "HOME", "TMPDIR", "TMP", "TEMP", "LANG", "LANGUAGE", "XDG_DATA_HOME", "SYSTEMROOT",
            "USERPROFILE")
ENV_KEEP_PREFIX = ("LC_", "PYENV_", "ASDF_", "MISE_")


def tool_env():
    env = {k: v for k, v in os.environ.items() if k in ENV_KEEP or k.startswith(ENV_KEEP_PREFIX)}
    env["NO_COLOR"] = "1"
    return env


def run_tool(argv):
    """(returncode, stdout text, stderr text, None), or (None, "", "", reason) when the tool timed out
    (`timeout`) or could not start (`failed`). Colour is turned off and any left is stripped."""
    try:
        r = subprocess.run(argv, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=FILE_TIMEOUT,
                           env=tool_env())
    except subprocess.TimeoutExpired:
        return None, "", "", "timeout"
    except OSError:
        return None, "", "", "failed"
    return (r.returncode, ANSI.sub("", r.stdout.decode("utf-8", "replace")),
            ANSI.sub("", r.stderr.decode("utf-8", "replace")), None)


def shellcheck_lines(text, changed_lines, end):
    """(results on changed lines in SHELLCHECK_RULES, the tool-error reason or None). `end` is the
    sentinel's line: without its SC2086 the file was not checked to the end."""
    found, codes, reached = [], set(), False
    for line in text.split("\n"):  # not splitlines(): a form feed in a message would start a forged line
        m = SHELLCHECK_LINE.match(line)
        if not m:
            continue
        ln, severity, msg, code = int(m.group(1)), m.group(2), m.group(3), m.group(4)
        if ln == end and code == SENTINEL_RULE["shellcheck"]:
            reached = True
        elif code.startswith("SC1") and severity == "error" and code not in SHELLCHECK_HARMLESS:
            codes.add(code)
        elif code in SHELLCHECK_RULES and ln in changed_lines:
            found.append((ln, code, msg))
    if SHELLCHECK_UNSUPPORTED in codes:
        return found, "unsupported"
    if codes:
        return found, "syntax"
    return found, None if reached else "incomplete"


def ruff_lines(text, err, changed_lines, end):
    """(results on changed lines, the tool-error reason or None). `end` is the sentinel's line: without
    its B006 the file was not checked to the end. A syntax error is reported even when the sentinel is
    found: the file is not valid Python."""
    found, reason, reached = [], "skipped" if RUFF_SKIPPED.search(err) else None, False
    for line in text.split("\n"):
        if RUFF_PARSE_ERROR.match(line):
            reason = "syntax"
            continue
        m = re.match(r"^.*?:(\d+):\d+: (?:\w+\[)?([A-Z]+[0-9]+)\]? (?:\[\*\] )?(.*)$", line)
        if m and int(m.group(1)) == end and m.group(2) == SENTINEL_RULE["ruff"]:
            reached = True
        elif m and int(m.group(1)) in changed_lines:
            found.append((int(m.group(1)), m.group(2), m.group(3)))
    return found, reason or (None if reached else "incomplete")


def check(tool, argv, changed_lines, end):
    """(results on changed lines, the tool-error reason or None) of one run of a tool on one file."""
    rc, text, err, why = run_tool(argv)
    if rc not in (0, 1):
        return [], why or "failed"
    if tool == "shellcheck":
        return shellcheck_lines(text, changed_lines, end)
    return ruff_lines(text, err, changed_lines, end)


def check_file(tool, argv, plain, changed_lines, end):
    """check() on the copy with the sentinel, then on the plain one: an error the tool finds only there means the
    sentinel completed the file's last construct. For shell the second run is skipped when bash parses the plain
    copy (`-n` runs nothing): that file is complete, even where shellcheck alone objects (a directive as the last
    line). With no bash, or where bash rejects valid shell, that objection is a false `syntax`: it fails closed."""
    found, why = check(tool, argv, changed_lines, end)
    if why is None and (tool == "ruff" or run_tool(["bash", "-n", plain])[0] != 0):
        why = check(tool, argv[:-1] + [plain], {}, 0)[1]
        if why == "incomplete":  # there is no sentinel to find
            why = None
    return found, why


def cmd_run(base, head):
    b, h = commit(base), commit(head)
    changed = added_lines(b, h)
    shells, pys = [], []
    # submodules are commits, not files: there is nothing to lint
    raw = git("ls-tree", "-r", "-z", h, binary=True)
    gitlinks = {e.split(b"\t", 1)[1].decode("utf-8", "surrogateescape") for e in raw.split(b"\0")
                if e.startswith(b"160000 ")}
    tmp = tempfile.mkdtemp(prefix="tool-step.")
    try:
        for i, path in enumerate(sorted(changed)):
            if path in gitlinks:
                continue
            data = blob(h, path)
            if data is None:
                print("tool-error git unreadable %s" % show(path))
                continue
            if b"\0" in data[:8000]:
                continue
            if path.endswith(".py"):
                ext = ".py"
            elif is_shell(path, data):
                ext = ".sh"
            else:
                continue
            if ext == ".sh":
                # a `disable=` in a shellcheck directive (even `=all`, even after `source=`) would hide the
                # fixed rule set; `suppressions` lists it. Only the key is renamed: the directive keeps its
                # `shellcheck` word, which shellcheck needs to parse the file, and its other keys, and
                # shellcheck reports the unknown key as SC1107, a warning, which is neither a result nor an error.
                # No newline is added or removed, so every line number holds.
                data = SC_DIRECTIVE.sub(lambda m: re.sub(rb"(?<![\w-])disable=", b"ignored-disable=", m.group(0)), data)
            local = os.path.join(tmp, "f%d%s" % (i, ext))
            if not data.endswith(b"\n"):  # never a second one: a blank line would complete a last backslash
                data += b"\n"
            with open(local + ".plain" + ext, "wb") as f:
                f.write(data)
            with open(local, "wb") as f:
                f.write(data + SENTINEL[ext])
            # The sentinel's line: data now ends in one newline, SENTINEL opens with an empty line
            # and holds the name on its second, so that is the last line of data + 2. SENTINEL has to keep that shape.
            (pys if ext == ".py" else shells).append((path, local, data.count(b"\n") + 2))
        # Each file's results print as soon as its tool returns, so a later timeout loses nothing.
        deadline = time.monotonic() + STEP_BUDGET
        jobs = []
        if shells:
            if shutil.which("shellcheck") and tool_works(["shellcheck", "--version"]):
                # no --include: it would hide the syntax error that names the reason
                jobs += [("shellcheck", path, end, ["shellcheck", "--norc", "-f", "gcc", local])
                         for path, local, end in shells]
            else:
                print("tool-missing shellcheck")
        if pys:
            if shutil.which("ruff") and tool_works(["ruff", "--version"]):
                # --ignore-noqa: a `# ruff: noqa` line the change adds would otherwise hide the whole file
                jobs += [("ruff", path, end, ["ruff", "check", "--isolated", "--no-cache", "--preview", "--ignore-noqa",
                                              "--select", ",".join(RUFF_RULES), "--output-format", "concise", local])
                         for path, local, end in pys]
            else:
                print("tool-missing ruff")
        for tool, path, end, argv in jobs:
            if time.monotonic() > deadline:
                print("tool-error %s budget %s" % (tool, show(path)))
                continue
            plain = argv[-1] + ".plain" + os.path.splitext(argv[-1])[1]
            found, why = check_file(tool, argv, plain, changed[path], end)
            for ln, rule, msg in sorted(found):
                print("%s:%d %s %s %s" % (show(path), ln, tool, rule, msg))
            if why:
                print("tool-error %s %s %s" % (tool, why, show(path)))
            sys.stdout.flush()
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

#!/usr/bin/env python3
"""context-check.py: hold a remote review's report to the project context it was given.

context-pack.py reads what a repository says about itself and prints a pack. This script is the other half: it
checks that the report says which of those files it used, and that a finding which leans on a project rule names
the file that states the rule. It reads two files and nothing else, and it never writes.

  context-check.py lines --pack PACK               the two lines to paste into the coverage note
  context-check.py check --pack PACK --report REPORT

`lines` prints, for example:

    Project context: base 232cbdf0a1e2, read 7 (binding 3, descriptive 2, hint 2).
    Context confidence: high.

`check` fails (exit 1, one `context-check: FAIL` block listing each problem) when:

  1. the report has no `Project context:` line, has more than one, or its numbers or base differ from the pack's;
  2. the report has no `Context confidence:` line, or states a level higher than the one derived from the pack
     (a report may be more modest than the pack, never bolder). Derived: `low` with no binding file read;
     `medium` with a binding file read but any file skipped (tainted, symlink, binary, unusual name, too large, pack full) or cut;
     `high` otherwise;
  3. a finding has a `rule:` field (`<path>` or `<path>#<anchor>`) whose path is not a file the pack read, or whose
     anchor is not a heading (GitHub's slug of it) or a line (`L<n>`) of that file as the pack shows it;
  4. a CRITICAL or WARNING finding cites, in `rule:`, a file that is not `binding` (a README, an ADR or a spec
     can inform a NOTE; only an instruction file, a constitution or a contributing guide states a rule);
  5. a finding says `source: project-rule` and has no `rule:` (cite the file, or drop the claim to a NOTE
     without the source).

Exit 0 = ok, 1 = problems, 2 = a file could not be read. A pack that read no file requires `Context confidence: low`.
"""
import html
import re
import sys

TIER_LINE = re.compile(r"^  - (\S+) \[(binding|descriptive|hint), blob [0-9a-f]+, \d+ bytes(, truncated)?\]$")
SKIP_LINE = re.compile(r"^  - skipped (.+?): (.+)$")
REPORT_CTX = re.compile(r"^Project context: base ([0-9a-f]{12}), read (\d+) \(binding (\d+), descriptive (\d+), hint (\d+)\)\.$")
REPORT_CONF = re.compile(r"^Context confidence: (high|medium|low)\.$")
RANK = {"low": 0, "medium": 1, "high": 2}


class Unreadable(Exception):
    pass


def slurp(path):
    try:
        return open(path, encoding="utf-8", errors="replace").read()
    except OSError as e:
        raise Unreadable("cannot read %s: %s" % (path, e))


def parse_pack(text):
    """base, read [(path, tier, truncated)], skipped [(path, why)], bodies {path: text}."""
    base, read, skipped, bodies = "", [], [], {}
    for m in re.finditer(r"^<<<CONTEXT-FILE path=(\S+) tier=\S+ blob=\S+ bytes=\d+( truncated)?>>>\n(.*?)\n(?:\[truncated\]\n)?<<<END-CONTEXT-FILE>>>$",
                         text, re.S | re.M):
        bodies[m.group(1)] = m.group(3)
    # The summary is the last section of the pack. A file's own text may hold a line that reads `Project context:`
    # and lines shaped like read entries, so the LAST such line is the real one and nothing before it counts.
    all_lines = text.split("\n")
    starts = [i for i, ln in enumerate(all_lines) if ln == "Project context:"]
    for ln in (all_lines[starts[-1] + 1:] if starts else []):
        b = re.match(r"^- base: ([0-9a-f]{12})$", ln)
        if b:
            base = b.group(1)
        t = TIER_LINE.match(ln)
        if t:
            read.append((t.group(1), t.group(2), bool(t.group(3))))
            continue
        s = SKIP_LINE.match(ln)
        if s:
            skipped.append((s.group(1), s.group(2)))
    if not base:
        raise Unreadable("the pack has no `Project context:` summary with a base; it is not a context-pack.py output")
    return base, read, skipped, bodies


def derive(read, skipped):
    if not any(t == "binding" for _, t, _ in read):
        return "low"
    degraded = any(cut for _, _, cut in read) or bool(skipped)  # any file left out lowers it: it may have been a rule
    return "medium" if degraded else "high"


def counts(read):
    c = {"binding": 0, "descriptive": 0, "hint": 0}
    for _, t, _ in read:
        c[t] += 1
    return c


def lines(base, read, conf):
    c = counts(read)
    return ["Project context: base %s, read %d (binding %d, descriptive %d, hint %d)." % (base, len(read), c["binding"], c["descriptive"], c["hint"]),
            "Context confidence: %s." % conf]


def slug(heading):
    """GitHub's heading anchor, from the rendered text: links keep their text, emphasis marks and backticks go, an HTML
    entity is decoded, punctuation other than `-` and `_` is dropped, the text is lower-cased and spaces become `-`.
    Repeated slugs in a document get `-1`, `-2` ... (done in anchors())."""
    h = heading.strip()
    h = re.sub(r"!?\[([^\]]*)\]\([^)]*\)", r"\1", h)          # [text](url) and ![alt](url)
    h = re.sub(r"\[([^\]]*)\]\[[^\]]*\]", r"\1", h)           # [text][ref]
    h = html.unescape(h)
    h = re.sub(r"[`*]", "", h)
    h = re.sub(r"(?<![\w])_+([^_]+?)_+(?![\w])", r"\1", h)       # _emphasis_ at word boundaries; snake_case stays
    h = re.sub(r"[^\w\- ]", "", h.lower(), flags=re.U)
    return h.replace(" ", "-")


FENCE_ANY = re.compile(r"^[ \t>+*\-0-9.)]*(`{3,}|~{3,})")
FENCE_TOP = re.compile(r"^(`{3,}|~{3,})(.*)$")


def anchors(body):
    """Anchors of a file as the pack shows it: every line (`L<n>`) and the ATX headings that are surely headings.

    Deliberately conservative, because a false accept lets a line of code pass as a rule, and a false refusal costs
    nothing (cite `L<n>`). A heading counts only if it starts in column 0, follows a blank line (or the start of the
    file), is outside a fenced block, outside an HTML block, and no earlier line of the file made fence parity
    uncertain. Setext headings are never anchors.

      - a fence opens only on a column-0 line of 3 or more backticks or tildes (a backtick opener whose info string holds
        a backtick is not one) and closes only on a column-0 line of the same character, at least as long, with nothing
        after it;
      - a fence-like line anywhere else (indented, in a list item, in a blockquote), also inside a fence, is something
        this reader will not classify: no heading after it counts;
      - an HTML block (a column-0 line that starts with `<` and a letter, `/`, `!` or `?`, until the next blank line, and
        for <pre>, <script>, <style>, <textarea> and comments until their closing text) holds no heading and no fence."""
    out, seen, fence, html_end, html_run, stop, prev_blank = set(), {}, None, None, False, False, True
    for i, ln in enumerate(body.replace("\r\n", "\n").split("\n"), 1):
        out.add("L%d" % i)
        blank = not ln.strip()
        if fence is not None:
            if re.match(r"^%s{%d,}[ \t]*$" % (re.escape(fence[0]), len(fence)), ln):
                fence = None
            elif FENCE_ANY.match(ln) and not FENCE_TOP.match(ln):
                stop = True
            prev_blank = blank
            continue
        if html_end is not None:
            if re.search(html_end, ln, re.I):
                html_end = None
            prev_blank = blank
            continue
        if blank:
            html_run, prev_blank = False, True
            continue
        if not html_run:
            ft = FENCE_TOP.match(ln)
            if ft and not (ft.group(1)[0] == "`" and "`" in ft.group(2)):
                fence = ft.group(1)
                prev_blank = False
                continue
            if FENCE_ANY.match(ln):
                stop = True
        if re.match(r"^<[A-Za-z/!?]", ln):
            html_run = True
        hm = re.search(r"<(pre|script|style|textarea)\b", ln, re.I)
        if hm and not re.search(r"</%s[ \t]*>" % hm.group(1), ln[hm.end():], re.I):
            html_end = r"</%s[ \t]*>" % hm.group(1)
        elif "<!--" in ln and "-->" not in ln[ln.index("<!--") + 4:]:
            html_end = r"-->"
        m = re.match(r"^#{1,6}[ \t]+(.+?)[ \t]*#*[ \t]*$", ln)
        if m and prev_blank and not stop and not html_run and html_end is None:
            s_ = slug(m.group(1))
            n = seen.get(s_, 0)
            seen[s_] = n + 1
            out.add(s_ if n == 0 else "%s-%d" % (s_, n))
        prev_blank = False
    return out


def report_parts(text):
    """(lines outside the findings block, entries of the block). Entries: dict of id, severity, rule, source."""
    all_lines = text.replace("\r\n", "\n").split("\n")
    idx = [i for i, ln in enumerate(all_lines) if ln == "```findings"]
    head, block = (all_lines, []) if len(idx) != 1 else (all_lines[:idx[0]], all_lines[idx[0] + 1:])
    entries, e = [], None
    for ln in block:
        s = re.match(r"\s*-\s+id:\s*(\S+)", ln)
        if s:
            e = {"id": s.group(1).strip("\"'")}
            entries.append(e)
            continue
        kv = re.match(r"\s{2,}(severity|rule|source|file):\s*(.*?)\s*$", ln)
        if kv and e is not None:
            e[kv.group(1)] = kv.group(2).strip("\"'")
    return head, entries, len(idx)


def check(pack_text, report_text):
    base, read, skipped, bodies = parse_pack(pack_text)
    conf = derive(read, skipped)
    c = counts(read)
    head, entries, nblocks = report_parts(report_text)
    problems = []
    if nblocks != 1:
        problems.append("the report has %d lines that are exactly ```findings; write exactly one (a quoted example counts, so quote it without that line), so no rule can be checked" % nblocks)
    ctx = [REPORT_CTX.match(ln.strip()) for ln in head if ln.strip().startswith("Project context:")]
    if not ctx:
        problems.append("the report has no `Project context:` line; paste `context-check.py lines --pack <pack>`")
    elif len(ctx) > 1:
        problems.append("the report has %d `Project context:` lines; write exactly one" % len(ctx))
    elif ctx[0] is None:
        problems.append("the `Project context:` line is not `Project context: base <12 hex>, read <n> (binding <b>, descriptive <d>, hint <h>).`")
    else:
        got = (ctx[0].group(1), int(ctx[0].group(2)), int(ctx[0].group(3)), int(ctx[0].group(4)), int(ctx[0].group(5)))
        want = (base, len(read), c["binding"], c["descriptive"], c["hint"])
        if got != want:
            problems.append("the `Project context:` line says base %s read %d (binding %d, descriptive %d, hint %d); the pack says base %s read %d (binding %d, descriptive %d, hint %d)"
                            % (got + want))
    cf = [REPORT_CONF.match(ln.strip()) for ln in head if ln.strip().startswith("Context confidence:")]
    if not cf:
        problems.append("the report has no `Context confidence: high|medium|low.` line")
    elif len(cf) > 1 or cf[0] is None:
        problems.append("write exactly one `Context confidence: high|medium|low.` line")
    elif RANK[cf[0].group(1)] > RANK[conf]:
        problems.append("the report claims `Context confidence: %s`; the pack supports at most `%s`" % (cf[0].group(1), conf))
    tiers = {p: t for p, t, _ in read}
    for e in entries:
        rule, sev, eid = e.get("rule", ""), e.get("severity", "").upper(), e["id"]
        if e.get("source", "") == "project-rule" and not rule:
            problems.append("finding %s says `source: project-rule` and has no `rule:`; cite the file that states the rule, or drop the claim to a NOTE with no `source`" % eid)
        if not rule:
            continue
        path, _, anchor = rule.partition("#")
        if path not in tiers:
            problems.append("finding %s cites `rule: %s`, which is not a file the project context read" % (eid, rule))
            continue
        if anchor:
            if path not in bodies:
                problems.append("finding %s cites `%s`, whose text the pack does not show, so the anchor cannot be checked" % (eid, rule))
            elif anchor not in anchors(bodies[path]):
                problems.append("finding %s cites anchor `#%s`, which is not a heading or `L<n>` line of %s as the pack shows it" % (eid, anchor, path))
        if sev in ("CRITICAL", "WARNING") and tiers[path] != "binding":
            problems.append("finding %s is %s but its rule is in %s, a %s file; only a binding file (instructions, constitution, contributing) can justify a CRITICAL or a WARNING that cites a rule, so make it a NOTE" % (eid, sev, path, tiers[path]))
    return problems


def main(argv):
    mode = argv[0] if argv else ""
    opts, i = {}, 1
    while i < len(argv) and argv[i] in ("--pack", "--report") and i + 1 < len(argv):
        opts[argv[i]] = argv[i + 1]
        i += 2
    if mode not in ("lines", "check") or i != len(argv) or "--pack" not in opts or (mode == "check" and "--report" not in opts):
        print("context-check: usage: context-check.py lines --pack PACK | check --pack PACK --report REPORT", file=sys.stderr)
        return 2
    try:
        pack = slurp(opts["--pack"])
        if mode == "lines":
            base, read, skipped, _ = parse_pack(pack)
            print("\n".join(lines(base, read, derive(read, skipped))))
            return 0
        problems = check(pack, slurp(opts["--report"]))
    except Unreadable as e:
        print("context-check: %s" % e, file=sys.stderr)
        return 2
    if problems:
        print("context-check: FAIL. %d problem(s):" % len(problems))
        for p in problems:
            print("  - " + p)
        return 1
    print("context-check: ok.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

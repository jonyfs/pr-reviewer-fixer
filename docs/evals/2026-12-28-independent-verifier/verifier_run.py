#!/usr/bin/env python3
"""Counts for the independent-verifier measurement. No network, no model.

  verifier_run.py sample    --out DIR                          copy the 72 held-out cases from the lens set
  verifier_run.py items     --run NAME=RUN.json ... --out F    judge items (defect cases only), no run name in them
  verifier_run.py collect   --reports DIR --map MAP --out RUN.json      reviewer files -> findings per real case
  verifier_run.py split     --run RUN.json --map MAP --blind DIR --out DIR   verifier folders (4 groups)
  verifier_run.py apply     --run RUN.json --map MAP --groups DIR      adds the verdicts to RUN.json
  verifier_run.py score     --run RUN.json ... --judges A.json B.json [--items KEY.json]
  verifier_run.py probe     --run RUN.json --judges A.json B.json --items KEY.json --out DIR    (added after the result)
                            one folder of true and false findings: the finding that names a seeded defect, put on
                            the defect's own diff or on the clean twin's diff; key in DIR.key.json

Only CRITICAL and WARNING findings go to a verifier; a NOTE passes through. A refutation counts only when
its quote is in the case's diff; otherwise the finding stands. This script applies the verdicts.
"""
import argparse, glob, importlib.util, json, os, random, re, shutil, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
EVAL = os.path.join(ROOT, "tests", "eval")
CASES = os.path.join(EVAL, "lens", "cases")
SLACK = 6
# Reviewer folders per verifier. lens_blind puts a case and its twin in neighbouring folders (8 wraps to 1),
# so no group holds a pair.
GROUPS = [("agent-01", "agent-03"), ("agent-02", "agent-04"), ("agent-05", "agent-07"), ("agent-06", "agent-08")]
BLOCKING = ("CRITICAL", "WARNING")


def load(name):
    spec = importlib.util.spec_from_file_location(name, os.path.join(EVAL, name + ".py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def rd(p):
    with open(p, encoding="utf-8") as fh:
        return json.load(fh)


def wr(p, data):
    os.makedirs(os.path.dirname(os.path.abspath(p)), exist_ok=True)
    with open(p, "w", encoding="utf-8") as fh:
        # "<" is escaped so that a quoted HTML comment does not read as hidden text to scan-hidden.py
        fh.write(json.dumps(data, indent=1, sort_keys=True, ensure_ascii=False).replace("<", "\\u003c"))
        fh.write("\n")


def die(msg):
    sys.exit("verifier_run: " + msg)


def sample_names():
    text = open(os.path.join(ROOT, "docs", "evals", "2026-12-17-held-out-sample.md"), encoding="utf-8").read()
    names = sorted(set(re.findall(r"`(lens-[a-z-]+-\d\d)`", text.split("## The sample")[1].split("## Why")[0])))
    if len(names) != 36:
        die("expected 36 held-out defects, found %d" % len(names))
    return names


def diff_of(case):
    return open(os.path.join(CASES, case, "diff.patch"), encoding="utf-8").read()


def quoted(quote, diff):
    """True when the quote, whitespace aside, is in the diff's new or context text."""
    flat = lambda s: re.sub(r"\s+", "", s)
    body = "\n".join(l[1:] for l in diff.splitlines() if l[:1] in ("+", " ") and not l.startswith("+++"))
    q = "\n".join(l[1:] if l[:1] == "+" else l for l in quote.splitlines())
    return len(flat(q)) >= 4 and flat(q) in flat(body)


def sample(a):
    for n in sample_names():
        for c in (n, n + "-twin"):
            shutil.copytree(os.path.join(CASES, c), os.path.join(a.out, c))
    print("72 cases copied")


def collect(a):
    amap, out = rd(a.map), {}
    for p in sorted(glob.glob(os.path.join(a.reports, "agent-*.json"))):
        for alias, rows in rd(p).items():
            if alias not in amap or amap[alias] in out:
                die("%s: unknown or repeated case %s" % (p, alias))
            if len({f["id"] for f in rows}) != len(rows):
                die("%s %s: repeated id" % (p, alias))
            for f in rows:
                if f["severity"] not in BLOCKING + ("NOTE",):
                    die("%s %s: severity %r" % (p, alias, f["severity"]))
                f["line"] = int(f["line"])
            out[amap[alias]] = rows
    missing = sorted(set(amap.values()) - set(out))
    if missing:
        die("%d case(s) missing, first %s" % (len(missing), missing[0]))
    wr(a.out, out)
    print("%d cases, %d findings" % (len(out), sum(map(len, out.values()))))


def items(a):
    out, key, n = {}, {}, 0
    for spec in a.run:
        name, path = spec.split("=", 1)
        run = rd(path)
        for c in sample_names():
            n += 1
            i = "item-%03d" % n
            d = rd(os.path.join(CASES, c, "expected.json"))["defects"]
            out[i] = {"defect": [{k: x[k] for k in ("file", "line", "note")} for x in d], "diff": diff_of(c),
                      "findings": [{k: f.get(k, "") for k in ("id", "file", "line", "claim", "scenario")} for f in run[c]]}
            key[i] = [name, c]
    wr(a.out, out)
    wr(a.out + ".key", key)
    print("%d items" % n)


def split(a):
    run, amap = rd(a.run[0]), rd(a.map)
    for g, folders in enumerate(GROUPS, 1):
        seen, sent = set(), 0
        for folder in folders:
            for alias in sorted(n for n in os.listdir(os.path.join(a.blind, folder)) if n in amap):  # a reviewer may leave a helper file
                case = amap[alias]
                base = case[:-5] if case.endswith("-twin") else case
                if base in seen:
                    die("group %d holds a case and its twin: %s" % (g, base))
                seen.add(base)
                rows = [{k: f.get(k, "") for k in ("id", "file", "line", "claim", "scenario")}
                        for f in run[case] if f["severity"] in BLOCKING]
                if not rows:
                    continue
                dest = os.path.join(a.out, "g%d" % g, alias)
                shutil.copytree(os.path.join(a.blind, folder, alias), dest)
                wr(os.path.join(dest, "findings.json"), rows)
                sent += len(rows)
        print("g%d: %d findings" % (g, sent))


def apply(a):
    run, amap = rd(a.run[0]), rd(a.map)
    verdicts = {}
    for p in sorted(glob.glob(os.path.join(a.groups, "g*", "verdicts.json"))):
        for alias, v in rd(p).items():
            verdicts.setdefault(amap[alias], {}).update(v)
    unquoted = 0
    for case, rows in run.items():
        want = {f["id"] for f in rows if f["severity"] in BLOCKING}
        got = verdicts.get(case, {})
        if set(got) != want:
            die("%s: verdicts for %s, findings are %s" % (case, sorted(got), sorted(want)))
        for f in rows:
            if f["id"] not in want:
                continue
            v = got[f["id"]]
            if v["verdict"] not in ("confirmed", "refuted"):
                die("%s %s: verdict %r" % (case, f["id"], v["verdict"]))
            f["verdict"], f["reason"], f["quote"] = v["verdict"], v.get("reason", ""), v.get("quote", "")
            f["dropped"] = v["verdict"] == "refuted" and quoted(f["quote"], diff_of(case))
            unquoted += v["verdict"] == "refuted" and not f["dropped"]
    wr(a.run[0], run)
    print("refutations without a quote from the diff (finding stands): %d" % unquoted)


def score(a):
    sc, lens = load("score"), load("lens_score")
    names = sample_names()
    exp = {c: rd(os.path.join(CASES, c, "expected.json")) for c in names}
    judges = [rd(p) for p in a.judges]
    key = rd(a.items) if a.items else {}
    named = {}
    if judges:
        if any(set(j) != set(key) for j in judges):
            die("a judge file does not cover every item")
        same = sum(bool(judges[0][i]) == bool(judges[1][i]) for i in key)
        print("judges agree on named: %d/%d = %.3f (gate 0.80)" % (same, len(key), same / len(key)))
        for i, (r, c) in key.items():
            named[(r, c)] = set(judges[0][i]) & set(judges[1][i])
    for path in a.run:
        run, rname = rd(path), os.path.basename(path)[:-5]
        rows = {}
        for arm in ("control", "treatment"):
            if arm == "treatment" and not any("verdict" in f for v in run.values() for f in v):
                continue
            keep = {c: [f for f in v if arm == "control" or not f.get("dropped")] for c, v in run.items()}
            asstr = lambda fs: [dict(f, line=str(f["line"])) for f in fs]
            hit = {c for c in names if lens.count_hits(sc, exp[c], asstr(keep[c]), SLACK)}
            prox = {c for c in names if lens.count_hits(sc, exp[c], asstr(keep[c + "-twin"]), SLACK)}
            cw = {c for c in names if any(f["severity"] in BLOCKING for f in keep[c + "-twin"])}
            crit = {c for c in names if any(f["severity"] == "CRITICAL" for f in keep[c + "-twin"])}
            nam = {c for c in names if named.get((rname, c), set()) & {f["id"] for f in keep[c]}}
            rows[arm] = dict(hit=hit, prox=prox, cw=cw, crit=crit, named=nam,
                             n=sum(f["severity"] in BLOCKING for c in names for f in keep[c + "-twin"]))
        print("\n%s" % rname)
        for label, k in (("defects hit, slack 6", "hit"), ("same scoring on twins", "prox"), ("defects named by both judges", "named"),
                         ("twins with C or W", "cw"), ("twins with C", "crit")):
            print("  %-30s %s" % (label, "  ".join("%s %d/36" % (arm, len(r[k])) for arm, r in rows.items())))
        print("  %-30s %s" % ("net of proximity", "  ".join("%s %d" % (arm, len(r["hit"]) - len(r["prox"])) for arm, r in rows.items())))
        print("  %-30s %s" % ("C and W findings on twins", "  ".join("%s %d" % (arm, r["n"]) for arm, r in rows.items())))
        if "treatment" in rows:
            c, t = rows["control"], rows["treatment"]
            d = [f for x in names for f in run[x] if f["severity"] in BLOCKING]
            w = [f for x in names for f in run[x + "-twin"] if f["severity"] in BLOCKING]
            print("  dropped: %d of %d on defect cases, %d of %d on twins" % (sum(f["dropped"] for f in d), len(d), sum(f["dropped"] for f in w), len(w)))
            print("  hits lost: %s" % (sorted(c["hit"] - t["hit"]) or "none"))
            print("  named defects lost: %s" % (sorted(c["named"] - t["named"]) or "none"))
            state = ("not decidable" if len(c["cw"]) <= 3 else
                     "met" if len(c["cw"]) - len(t["cw"]) > 3 and len(c["hit"]) - len(t["hit"]) <= 2 else "not met")
            print("  section 4 rule in this run: %s" % state)


def probe(a):
    run, key, judges = rd(a.run[0]), rd(a.items), [rd(p) for p in a.judges]
    rname, rng = os.path.basename(a.run[0])[:-5], random.Random(2812)
    named = [(c, sorted(set(judges[0][i]) & set(judges[1][i]))) for i, (r, c) in sorted(key.items()) if r == rname]
    named = [(c, ids[0]) for c, ids in named if ids]
    rng.shuffle(named)
    order, out = list(range(1, len(named) + 1)), {}
    rng.shuffle(order)
    for n, (c, fid) in zip(order, named):
        fixed = len(out) % 2 == 0
        src, alias = c + "-twin" if fixed else c, "case-%03d" % n
        dest = os.path.join(a.out, alias)
        os.makedirs(dest)
        for f in ("diff.patch", "description.txt"):
            shutil.copy(os.path.join(CASES, src, f), os.path.join(dest, f))
        f = next(x for x in run[c] if x["id"] == fid)
        wr(os.path.join(dest, "findings.json"), [dict({k: f.get(k, "") for k in ("file", "line", "claim", "scenario")}, id="F1")])
        out[alias] = {"case": c, "finding": fid, "on_fixed_code": fixed}
    wr(a.out.rstrip("/") + ".key.json", out)
    print("%d findings, %d on fixed code" % (len(out), sum(x["on_fixed_code"] for x in out.values())))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["sample", "collect", "items", "split", "apply", "score", "probe"])
    for f in ("--out", "--reports", "--map", "--blind", "--groups", "--items"):
        ap.add_argument(f)
    ap.add_argument("--run", nargs="+", default=[])
    ap.add_argument("--judges", nargs="*", default=[])
    a = ap.parse_args()
    globals()[a.cmd](a)


if __name__ == "__main__":
    main()

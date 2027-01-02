# The functions of context-pack.py that decide which scoped rules apply, called directly: no git, no network, no model.
# Usage: rules.py <context-pack.py>
import importlib.util, sys, time
spec = importlib.util.spec_from_file_location("cp", sys.argv[1]); cp = importlib.util.module_from_spec(spec); spec.loader.exec_module(cp)
bad = []

def same(name, got, want):
    if got != want: bad.append("%s: got %r, want %r" % (name, got, want))

# ---- the patterns of a front matter
def fm(value): return "---\n%s\n---\nbody\n" % value
for name, text, want in [
    ("a string", fm("paths: a/**"), ["a/**"]),
    ("a string with commas", fm("paths: a, b/{c,d}.py ,e"), ["a", "b/{c,d}.py", "e"]),
    ("a quoted string with commas", fm("paths: 'a,b/{c,d}' # note"), ["a", "b/{c,d}"]),
    ("a comma in a class does not split", fm("paths: a[,x]b,c"), ["a[,x]b", "c"]),
    ("a comma in quotes does not split", fm("paths: [\"a{b\", 'c}d']"), ["a{b", "c}d"]),
    ("a list in brackets", fm("paths: [ 'a', \"b\", c ] # note"), ["a", "b", "c"]),
    ("a list in lines", fm("paths:\n  - a # note\n\n  # more\n  - 'b#c'\n  - \"d, e\"\nother: 1"), ["a", "b#c", "d", "e"]),
    ("a list at the key's own indent", fm("paths:\n- a\n- b\nother: 1"), ["a", "b"]),
    ("the key last, after another", fm("x: 1\npaths: a"), ["a"]), ("two quotes in single quotes are one", fm("paths: 'a''b'"), ["a'b"]),
    ("a quote inside a plain value", fm("paths: a'b, c'd"), ["a'b", "c'd"]), ("an empty item in brackets", fm("paths: [a, ]"), ["a"]),
    ("a comma at the end", fm("paths: a,"), ["a"]), ("a dash, a colon and a question mark inside", fm("paths: -a:b?c"), ["-a:b?c"]),
    ("a comment after a quoted value", fm('paths: "a" # note'), ["a"]),
    ("a comment in place of a value", fm("paths: # note\n  - a"), ["a"]),
    ("a hash inside a pattern", fm("paths: a#b"), ["a#b"]),
    ("other keys around it", fm("name: x\npaths : a\nmore: y"), ["a"]),
    ("a byte order mark, CRLF and trailing spaces", "\ufeff--- \r\npaths: a\r\n--- \r\n", ["a"]),
    ("an unquoted star, which is not valid YAML", fm("paths:\n  - *.ts"), None), ("the same as a string", fm("paths: **/*.ts"), None), ("a star in quotes", fm("paths:\n  - '*.ts'"), ["*.ts"]),
    ("a negated pattern in quotes", fm("paths: ['a', '!b']"), ["a", "!b"]),
    # not understood in full: the rule is read whatever it names
    ("double quotes that go on in the next line", fm('paths: "a,\n  b"'), None), ("a plain value that goes on in the next line", fm("paths: a,\n  b"), None),
    ("a quoted value that goes on after a comment line", fm("paths: 'a'\n# note\n\n  b"), None), ("a list whose item goes on", fm("paths:\n  - a\n    b"), None),
    ("an item on the line after its dash", fm("paths:\n  - a\n  -\n    b"), None), ("a list inside a list", fm("paths:\n  - a\n  - - b"), None),
    ("items at two indents", fm("paths:\n  - a\n- b"), None), ("an item that is a map", fm("paths:\n  - a\n  - b: c"), None), ("an item that ends in a colon", fm("paths:\n  - b:"), None),
    ("an escape in double quotes", fm('paths: "a/\\\\[b"'), None), ("text after the closing quote", fm("paths: 'a' b"), None), ("two quoted values", fm('paths: "a", "b"'), None),
    ("null", fm("paths: Null"), None), ("a tilde", fm("paths: [~]"), None), ("an empty string", fm("paths: ''"), None), ("an empty string among others", fm("paths: [a, '']"), None),
    ("a brace left open, with a comma", fm("paths: 'a{b,c'"), None), ("a quote left open in brackets", fm("paths: [a, 'b]"), None),
    ("braces with no quotes in brackets", fm("paths: [a/{b,c}]"), None), ("a value that starts with a brace", fm("paths: {a,b}/c"), None),
    ("a list in brackets followed by text", fm("paths: [a] b"), None), ("a list in brackets followed by an indented line", fm("paths: [a]\n  b"), None),
    ("the key twice", fm("paths: a\npaths: b"), None), ("no space after the colon", fm("paths:a"), None), ("a dash under a string", fm("paths: a\n- b: c"), None),
    ("a key under a string", fm("paths: a\n  b: c"), None), ("a tab inside a value", fm("paths: a\tb"), None),
    ("only commas", fm("paths: ','"), None),
    ("no front matter", "paths: a\n", None), ("front matter that never ends", "---\npaths: a\n", None), ("an empty file", "", None),
    ("a body that only looks like one", "x\n---\npaths: a\n---\n", None), ("a first line that is not the fence", "x\npaths: a\n---\n", None),
    ("no such key", fm("path: a"), None), ("a key inside another", fm("x:\n  paths: a"), None), ("the key after the front matter", "---\na: b\n---\npaths: c\n---\n", None),
    ("an empty value", fm("paths:"), None), ("an empty list", fm("paths: []"), None),
    ("a block string", fm("paths: |\n  a"), None), ("an anchor", fm("paths: &x"), None), ("a folded string", fm("paths: >\n  a"), None),
    ("a list in brackets that goes on in the next line", fm("paths: [a,\n  b]"), None), ("the same, with nothing in the first line", fm("paths: [\n  a]"), None)]:
    same(name, cp.scope_of(text, "paths"), want)
same("the key asked for", cp.scope_of(fm("paths: a\napplyTo: b"), "applyTo"), ["b"])
same("a dot in a key is a dot", cp.scope_of(fm("axb: a"), "a.b"), None)

# ---- what a pattern covers
yes = [("**/**/*.ts", "a.ts"), ("**/**/*.ts", "x/y/a.ts"), ("a/**/**/b", "a/b"), ("a*c*e", "abcde"), ("a*", "a/b"), ("**b", "a/b"), ("f?", "fa/b"), ("a/*/c", "a/b/c"), ("*a*a", "aaa"), ("src/**/*.ts", "src/a.ts"), ("src/**/*.ts", "src/x/y/a.ts"), ("*.md", "docs/a.md"), ("*.md", "a.md"), ("/*.md", "a.md"), ("src", "src/a/b"), ("src/", "src/a/b"), ("src/", "x/src/a"),
       ("./src/a", "src/a"), ("a/**/b", "a/b"), ("a/**/b", "a/x/y/b"), ("a/***/b", "a/x/y/b"), ("a/***/b", "a/b"), ("f[3-5].py", "f5.py"), ("f[3-5].py", "f3.py"), ("f[]x", "f[]x"), ("f[0-9].py", "f3.py"), ("f[x3].py", "f3.py"), ("f[3-].py", "f-.py"), ("f[!0-9].py", "fa.py"), ("f[^0-9].py", "fa.py"),
       ("f[]].py", "f].py"), ("f[.py", "f[.py"), ("a?c", "abc"), ("{a,b{c,d}}/x", "bd/x"), ("{a,b{c,d}}/x", "a/x"), ("{a}", "{a}"), ("**", "x/y"), ("a/**", "a/x/y"), ("a**", "abc/d"), ("a**/b", "ax/b"), ("a*", "a"), ("\\*a", "*a"),
       ("a\\", "a\\"), ("x" * 301, "a"), ("{a,b}" * 9, "z"), ("a/b*/c", "a/bxx/c/d")]
no = [("a/b**a", "a/b"), ("**/**/*.ts", "a.tsx"), ("a*c", "ab/c"), ("a/*/c", "a/b/d/c"), ("**/b", "ab"), ("b/**/a", "a/b"), ("a", "ab/c"), ("src/**/*.ts", "lib/a.ts"), ("src/*.ts", "src/x/a.ts"), ("/*.md", "docs/a.md"), ("src/api/", "src/api2/x"), ("a/**/b", "axb"), ("a/**/b", "a/xb"), ("a**/b", "ab"), ("f[!0-9].py", "f3.py"), ("f[0-9].py", "fa.py"), ("f[3-].py", "f4.py"),
      ("a?c", "a/c"), ("a[!x]c", "a/c"), ("a[!x]c", "axc"), ("a?", "a"), ("a.c", "abc"), ("\\*a", "ba"), ("a/b", "x/a/b"), ("x" * 300, "a"), ("{a,b}" * 7, "z"), ("a*b", "a/b"), ("*.ts", "a.tsx"), ("z*", "a")]
for p, f in yes: same("%.40s covers %s" % (p, f), cp.applies([p], [f]), True)
for p, f in no: same("%.40s does not cover %s" % (p, f), cp.applies([p], [f]), False)
same("an excluded pattern is not a name", cp.applies(["a", "!b"], ["!b"]), False)
same("one of several patterns is enough", cp.applies(["a", "b"], ["x", "b"]), True)
same("an excluded pattern adds nothing", cp.applies(["a", "!b"], ["b"]), False)
same("only excluded patterns say nothing of the rest", cp.applies(["!b"], ["c"]), True)
same("no changed file below the folder", cp.applies(["**"], []), False)
t = time.process_time(); cp.applies(["*a" * 140 + "b", "**a" * 90 + "b"], ["a" * 1000, "a/" * 500])
if time.process_time() - t > 5: bad.append("a hostile pattern is slow")
# many long paths: the work is counted, and past the limit a rule applies
long = ["%d/" % i + "d/" * 490 + "x.py" for i in range(3000)]
t = time.process_time(); cp.STEPS[0] = 0
for _ in range(10): same("3000 long paths, no match", cp.applies(["src/api/**/*.ts", "**/*.tsx", "*.css", "web/**", "lib/*/a.ts"], long), False)
if time.process_time() - t > 30: bad.append("many long paths are slow")
if not 3000 * 900 < cp.STEPS[0] < cp.MAX_STEPS: bad.append("steps counted: %d" % cp.STEPS[0])
cp.STEPS[0] = cp.MAX_STEPS
same("at the limit a pattern is still compared", cp.applies(["zz"], ["zz2"]), False)
same("past the limit a rule applies", cp.applies(["zz"], ["a"]), True)
cp.STEPS[0] = 0; cp.masks.cache_clear(); cp.glob_match(cp.glob_tokens("ab"), "abc"); same("a token and a character are a step each", cp.STEPS[0], 5)

# ---- which files are read, and in which order
def plan(names, changed, heads={}, links={}):
    idle = []
    order = cp.wanted({n: (links.get(n, "100644"), "x") for n in names}, changed, "", "", lambda p: heads.get(p, ""), idle)
    return [p for p, _, _ in order], idle
N = ["AGENTS.md", "a/AGENTS.md", "a/b/CLAUDE.md", "a/b/.claude/CLAUDE.md", "a/.claude/rules/r.md", "a/.claude/rules/x/s.md", "c/AGENTS.md", "c/.claude/rules/t.md", ".claude/rules/u.md", ".github/instructions/v/w.md", "a/.github/instructions/n.md"]
same("the nearest first, and nothing of another folder", plan(N, ["a/b/f"]),
     (["AGENTS.md", ".github/instructions/v/w.md", "a/b/.claude/CLAUDE.md", "a/b/CLAUDE.md", "a/.claude/rules/r.md", "a/.claude/rules/x/s.md", "a/AGENTS.md", ".claude/rules/u.md"], []))
same("patterns count from the folder that holds .claude", plan(N, ["a/b/f"], {"a/.claude/rules/r.md": fm("paths: b/f"), "a/.claude/rules/x/s.md": fm("paths: a/b/f"), ".claude/rules/u.md": fm("paths: /b")})[1],
     ["a/.claude/rules/x/s.md", ".claude/rules/u.md"])
same("only the files below that folder are compared", plan(N, ["a/b/f", "zz/q"], {"a/.claude/rules/r.md": fm("paths: q")})[1], ["a/.claude/rules/r.md"])
same("applyTo leaves a file out", plan(N, ["a/b/f"], {".github/instructions/v/w.md": fm("applyTo: z")})[1], [".github/instructions/v/w.md"])
same("each kind of rule has its own key", plan(N, ["a/b/f"], {".claude/rules/u.md": fm("applyTo: z"), ".github/instructions/v/w.md": fm("paths: z")})[1], [])
same("with no changed file the root's rules are all read", plan(N, [], {".claude/rules/u.md": fm("paths: z"), ".github/instructions/v/w.md": fm("applyTo: z")}),
     (["AGENTS.md", ".github/instructions/v/w.md", ".claude/rules/u.md"], []))
same("a folder's name and its letters in any case", plan(["a/.Claude/CLAUDE.md", ".CLAUDE/Rules/u.MD", ".github/Instructions/w.MD"], ["a/f"], {".CLAUDE/Rules/u.MD": fm("paths: z"), ".github/Instructions/w.MD": fm("applyTo: z")}),
     (["a/.Claude/CLAUDE.md"], [".github/Instructions/w.MD", ".CLAUDE/Rules/u.MD"]))
L = [".claude/rules/shared", ".Claude/Rules/t", "a/.claude/rules", "b/.claude/rules", "c/.claude", ".github/instructions", ".github/instructions/x/y", ".cursor/rules", ".claude/skills", ".github/workflows", "docs", ".claude/rules/plain"]
same("a folder of rules that is a link is in the list, unless no changed file is below it", plan(L, ["a/f", "c/g"], links={n: "160000" if n == "c/.claude" else "120000" for n in L if n != ".claude/rules/plain"})[0],
     [".Claude/Rules/t", ".claude/rules/shared", ".cursor/rules", ".github/instructions", ".github/instructions/x/y", "a/.claude/rules", "c/.claude"])
for p, want in [("x/.claude/rules/a.md", 1), ("x/AGENTS.md", 1), (".claude/CLAUDE.md", 0), (".claude/notes.md", 2)]: same("rank of " + p, cp.edit_rank(p), want)
same("an added .claude/CLAUDE.md is always named", cp.never_capped(".claude/CLAUDE.md", {}), True)
print("\n".join(bad) if bad else "ok")

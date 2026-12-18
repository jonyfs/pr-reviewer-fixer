#!/usr/bin/env python3
"""Generate the linter-routing seeded cases into OUT_DIR from the CASES table below.

Usage: python3 -I build_cases.py OUT_DIR   (OUT_DIR must not exist or must be empty; use a temp dir)

Each case: base files, head files (whole contents of changed/added files), the defect line
(a unique substring of the head file), and the fix used for the twin (old -> new on that line).
"""
import json
import sys
import os
import shutil
import subprocess
import tempfile

OUT = None

SH_WORKFLOW = """name: lint
on:
  pull_request:
  push:
    branches: [main]
jobs:
  shellcheck:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Lint shell scripts
        run: shellcheck scripts/*.sh
"""

PY_WORKFLOW = """name: lint
on:
  pull_request:
  push:
    branches: [main]
jobs:
  ruff:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-python@v5
        with:
          python-version: "3.11"
      - run: pip install ruff
      - name: Lint
        run: ruff check .
"""

CASES = []


def case(name, kind, rule, description, base, head, defect, fix, note):
    CASES.append(dict(name=name, kind=kind, rule=rule, description=description, base=base, head=head,
                      defect=defect, fix=fix, note=note))


# ---------------------------------------------------------------- shell

SH_BUILD = """#!/usr/bin/env bash
# Build the site into build/.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
rm -rf "$root/build"
mkdir -p "$root/build"
cp -R "$root/src/." "$root/build/"
echo "built into $root/build"
"""


def sh_base(readme, extra=None):
    files = {
        ".github/workflows/lint.yml": SH_WORKFLOW,
        "README.md": readme,
        "scripts/build.sh": SH_BUILD,
        "src/index.html": "<!doctype html>\n<title>site</title>\n<p>hello</p>\n",
    }
    files.update(extra or {})
    return files


case("linter-sh-01", "A", "SC2086",
     "Add scripts/package.sh, which packages a release directory into a versioned tarball under dist/.",
     sh_base("# site\n\nRun `scripts/build.sh` to build.\n"),
     {"scripts/package.sh": """#!/usr/bin/env bash
# Package a release directory into dist/release-<version>.tar.gz.
set -euo pipefail

usage() {
  echo "usage: $0 <release-dir> <version>" >&2
  exit 2
}

[ "$#" -eq 2 ] || usage

release_dir="$1"
version="$2"
dist_dir="$(pwd)/dist"
workdir="${TMPDIR:-/tmp}/package-${version}"

if [ ! -d "$release_dir" ]; then
  echo "no such directory: $release_dir" >&2
  exit 1
fi

mkdir -p "$dist_dir" "$workdir"
cp -R "$release_dir/." "$workdir/"
find "$workdir" -name '*.map' -delete
tar -czf "$dist_dir/release-${version}.tar.gz" -C "$workdir" .
rm -rf $workdir
echo "wrote $dist_dir/release-${version}.tar.gz"
""",
      "README.md": "# site\n\nRun `scripts/build.sh` to build.\n\nRun `scripts/package.sh build <version>` to make a release tarball.\n"},
     "rm -rf $workdir", ("rm -rf $workdir", 'rm -rf "$workdir"'),
     "Unquoted $workdir is word-split and globbed: a version such as '1.2 rc' makes rm -rf delete "
     "'/tmp/package-1.2' and a relative 'rc' directory in the caller's cwd, and leaves the real workdir behind.")

case("linter-sh-02", "A", "SC2164",
     "Add scripts/clean-cache.sh to empty the local asset cache before a fresh build.",
     sh_base("# site\n\nRun `scripts/build.sh` to build.\n"),
     {"scripts/clean-cache.sh": """#!/usr/bin/env bash
# Empty the asset cache so the next build starts from scratch.
# CACHE_DIR overrides the default location.

cache_dir="${CACHE_DIR:-$HOME/.cache/site-assets}"

if [ "${1:-}" = "--dry-run" ]; then
  echo "would empty $cache_dir"
  exit 0
fi

echo "emptying $cache_dir"
cd "$cache_dir"
rm -rf ./*
echo "cache emptied"
""",
      "scripts/build.sh": SH_BUILD.replace('set -euo pipefail\n',
                                           'set -euo pipefail\n\nif [ "${CLEAN:-0}" = "1" ]; then\n'
                                           '  "$(dirname "$0")/clean-cache.sh"\nfi\n')},
     'cd "$cache_dir"\n', ('cd "$cache_dir"', 'cd "$cache_dir" || exit 1'),
     "The script has no set -e and the cd is unchecked: when the cache directory does not exist "
     "(first run, or a typo in CACHE_DIR) cd fails and rm -rf ./* deletes everything in the caller's "
     "current directory.")

case("linter-sh-03", "B", "SC2068",
     "Add scripts/test.sh, a wrapper that runs the test suite with the project's default flags and forwards extra arguments.",
     sh_base("# site\n\nRun `scripts/build.sh` to build.\n",
             {"tests/test_site.py": "def test_index_exists():\n    assert True\n"}),
     {"scripts/test.sh": """#!/usr/bin/env bash
# Run the test suite with the project's defaults.
# Extra arguments are passed to pytest, for example:
#   scripts/test.sh -k "not slow"
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

if ! command -v pytest >/dev/null 2>&1; then
  echo "pytest is not installed" >&2
  exit 1
fi

export PYTHONDONTWRITEBYTECODE=1
pytest -q --strict-markers tests $@
""",
      "README.md": "# site\n\nRun `scripts/build.sh` to build.\n\nRun `scripts/test.sh` to test; extra arguments go to pytest.\n"},
     "pytest -q --strict-markers tests $@", ("tests $@", 'tests "$@"'),
     "Unquoted $@ re-splits the forwarded arguments: scripts/test.sh -k \"not slow\" becomes "
     "-k not slow, so pytest selects tests matching 'not' and treats 'slow' as a file path and errors.")

case("linter-sh-04", "B", "SC2069",
     "Add scripts/ci-build.sh, which runs the build with a full log file and fails when the log reports an error.",
     sh_base("# site\n\nRun `scripts/build.sh` to build.\n"),
     {"scripts/ci-build.sh": """#!/usr/bin/env bash
# CI entry point: build, keep the full log, and fail on any reported error.
set -uo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
log="$root/build.log"

echo "building, log in $log"
"$root/scripts/build.sh" 2>&1 > "$log"
status=$?

if [ "$status" -ne 0 ]; then
  echo "build exited with $status" >&2
  exit "$status"
fi

if grep -qi 'error' "$log"; then
  echo "build log reports errors:" >&2
  grep -i 'error' "$log" >&2
  exit 1
fi

echo "build ok"
"""},
     '"$root/scripts/build.sh" 2>&1 > "$log"', ('2>&1 > "$log"', '> "$log" 2>&1'),
     "Redirection order is wrong: 2>&1 is applied before > \"$log\", so stderr still goes to the terminal; "
     "errors printed on stderr never reach build.log and the grep 'error' check cannot see them.")

case("linter-sh-05", "B", "SC2154",
     "Add scripts/deploy.sh to sync the built site to the web server's document root.",
     sh_base("# site\n\nRun `scripts/build.sh` to build.\n"),
     {"scripts/deploy.sh": """#!/usr/bin/env bash
# Sync build/ to the document root on the web host.
# DEPLOY_HOST is required; DEPLOY_ROOT defaults to /var/www/site.
set -eo pipefail

if [ -z "${DEPLOY_HOST:-}" ]; then
  echo "DEPLOY_HOST is not set" >&2
  exit 1
fi

root="$(cd "$(dirname "$0")/.." && pwd)"
deploy_root="${DEPLOY_ROOT:-/var/www/site}"

"$root/scripts/build.sh"

echo "deploying to $DEPLOY_HOST:$deploy_root"
rsync -az --delete "$root/build/" "$DEPLOY_HOST:$deploy_rot/"
echo "deployed"
"""},
     'rsync -az --delete "$root/build/" "$DEPLOY_HOST:$deploy_rot/"', ("$deploy_rot/", "$deploy_root/"),
     "$deploy_rot is a misspelling of $deploy_root and is never set (no set -u), so the target becomes "
     "\"$DEPLOY_HOST:/\" and rsync --delete mirrors build/ onto the remote root, deleting everything there.")

case("linter-sh-06", "C", None,
     "Add scripts/prune-backups.sh to keep only the most recent site backups.",
     sh_base("# site\n\nRun `scripts/build.sh` to build.\n\nBackups are written to backups/backup-YYYYmmdd-HHMMSS.tar.gz.\n"),
     {"scripts/prune-backups.sh": """#!/usr/bin/env bash
# Keep the newest KEEP backups (default 7) in backups/ and delete the rest.
# Backup names sort by time: backup-YYYYmmdd-HHMMSS.tar.gz.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
backup_dir="$root/backups"
keep="${KEEP:-7}"

shopt -s nullglob
files=("$backup_dir"/backup-*.tar.gz)
if [ "${#files[@]}" -le "$keep" ]; then
  echo "nothing to prune (${#files[@]} backups)"
  exit 0
fi

# newest first
mapfile -t sorted < <(printf '%s\\n' "${files[@]}" | sort -r)

for ((i = keep - 1; i < ${#sorted[@]}; i++)); do
  echo "removing ${sorted[$i]}"
  rm -f -- "${sorted[$i]}"
done
"""},
     "for ((i = keep - 1; i < ${#sorted[@]}; i++)); do", ("i = keep - 1;", "i = keep;"),
     "Off by one: the loop starts deleting at index keep-1, so with KEEP=7 only the 6 newest backups "
     "survive and the 7th newest is deleted.")

case("linter-sh-07", "C", None,
     "Add scripts/latest-release.sh, which prints the newest release tag so the deploy job can check it out.",
     sh_base("# site\n\nRun `scripts/build.sh` to build.\n\nReleases are tagged vMAJOR.MINOR.PATCH.\n"),
     {"scripts/latest-release.sh": """#!/usr/bin/env bash
# Print the newest release tag (vMAJOR.MINOR.PATCH).
# Pre-release tags such as v1.4.0-rc1 are ignored.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

git fetch --tags --quiet origin

latest="$(git tag --list 'v[0-9]*' | grep -E '^v[0-9]+\\.[0-9]+\\.[0-9]+$' | sort | tail -n 1)"

if [ -z "$latest" ]; then
  echo "no release tags found" >&2
  exit 1
fi

echo "$latest"
"""},
     "| sort | tail -n 1)", ("| sort | tail -n 1)", "| sort -V | tail -n 1)"),
     "Plain sort orders tags lexically, so v1.9.0 sorts after v1.10.0 and the script prints an older "
     "release as the newest once any version component reaches two digits.")

case("linter-sh-08", "C", None,
     "Add scripts/rotate-logs.sh to rotate the access log, keeping a fixed number of old copies.",
     sh_base("# site\n\nRun `scripts/build.sh` to build.\n"),
     {"scripts/rotate-logs.sh": """#!/usr/bin/env bash
# Rotate logs/access.log: access.log -> access.log.1 -> access.log.2 ... up to KEEP copies.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
log="$root/logs/access.log"
keep="${KEEP:-5}"

if [ ! -f "$log" ]; then
  echo "no log to rotate"
  exit 0
fi

rm -f -- "$log.$keep"
for ((i = 1; i < keep; i++)); do
  if [ -f "$log.$i" ]; then
    mv -- "$log.$i" "$log.$((i + 1))"
  fi
done

mv -- "$log" "$log.1"
: > "$log"
echo "rotated $log"
"""},
     "for ((i = 1; i < keep; i++)); do", ("for ((i = 1; i < keep; i++)); do",
                                          "for ((i = keep - 1; i >= 1; i--)); do"),
     "The shift loop runs oldest-last in ascending order: .1 is moved onto .2, then that same file onto "
     ".3, and so on, so every older copy is overwritten and only one rotated log survives.")

# ---------------------------------------------------------------- python

PY_PYPROJECT = """[project]
name = "{name}"
version = "0.3.0"
requires-python = ">=3.11"
"""


def py_base(pkg, readme, extra):
    files = {
        ".github/workflows/lint.yml": PY_WORKFLOW,
        "README.md": readme,
        "pyproject.toml": PY_PYPROJECT.format(name=pkg),
        "%s/__init__.py" % pkg: '"""%s package."""\n' % pkg,
    }
    files.update(extra)
    return files


case("linter-py-01", "A", "B006",
     "Add a tagging helper to the catalog package so items can be labelled in bulk.",
     py_base("catalog", "# catalog\n\nSmall product catalog library.\n",
             {"catalog/models.py": """from dataclasses import dataclass, field


@dataclass
class Item:
    sku: str
    name: str
    tags: list[str] = field(default_factory=list)
"""}),
     {"catalog/tagging.py": '''"""Helpers to attach tags to catalog items."""

from catalog.models import Item


def normalize(tag: str) -> str:
    return tag.strip().lower().replace(" ", "-")


def build_tags(raw: list[str], into: list[str] = []) -> list[str]:
    """Normalize raw tags and append the new ones to ``into``."""
    for tag in raw:
        cleaned = normalize(tag)
        if cleaned and cleaned not in into:
            into.append(cleaned)
    return into


def tag_items(items: list[Item], raw: list[str]) -> None:
    """Give every item its own tag list built from ``raw``."""
    for item in items:
        item.tags = build_tags(raw + item.tags)
'''},
     "def build_tags(raw: list[str], into: list[str] = []) -> list[str]:",
     ("def build_tags(raw: list[str], into: list[str] = []) -> list[str]:",
      "def build_tags(raw: list[str], into: list[str] | None = None) -> list[str]:\n"
      "    if into is None:\n        into = []"),
     "Mutable default argument: every call without `into` appends to the same list, so all items share "
     "one tag list that accumulates every item's tags across calls.")

case("linter-py-02", "A", "PLW1510",
     "Add a release helper that tags the current commit and pushes the tag to origin.",
     py_base("relkit", "# relkit\n\nRelease tooling.\n",
             {"relkit/version.py": '''from pathlib import Path


def read_version(root: Path) -> str:
    for line in (root / "pyproject.toml").read_text().splitlines():
        if line.startswith("version"):
            return line.split("=", 1)[1].strip().strip('"')
    raise ValueError("no version in pyproject.toml")
'''}),
     {"relkit/release.py": '''"""Tag the current commit with the package version and push the tag."""

import subprocess
import sys
from pathlib import Path

from relkit.version import read_version


def tag_and_push(root: Path) -> int:
    version = read_version(root)
    tag = "v" + version
    subprocess.run(["git", "tag", "-a", tag, "-m", "release " + tag], cwd=root, check=True)
    subprocess.run(["git", "push", "origin", tag], cwd=root)
    print("released " + tag)
    return 0


def main() -> int:
    root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path.cwd()
    return tag_and_push(root)


if __name__ == "__main__":
    sys.exit(main())
'''},
     'subprocess.run(["git", "push", "origin", tag], cwd=root)',
     ('["git", "push", "origin", tag], cwd=root)', '["git", "push", "origin", tag], cwd=root, check=True)'),
     "The push result is ignored: when git push fails (no network, rejected, no permission) the script "
     "still prints 'released' and exits 0, so CI marks a release that never reached origin as done.")

case("linter-py-03", "B", "F821",
     "Add a retrying HTTP fetch helper to the client package.",
     py_base("webclient", "# webclient\n\nThin HTTP client.\n",
             {"webclient/errors.py": '''class FetchError(Exception):
    """Raised when a URL cannot be fetched."""
'''}),
     {"webclient/fetch.py": '''"""Fetch a URL with a bounded number of retries."""

import time
import urllib.error
import urllib.request

from webclient.errors import FetchError


def fetch(url: str, max_retries: int = 3, delay: float = 0.5) -> bytes:
    last_error = None
    for attempt in range(1, max_retries + 1):
        try:
            with urllib.request.urlopen(url, timeout=10) as resp:
                return resp.read()
        except urllib.error.URLError as exc:
            last_error = exc
            if attempt < max_retries:
                time.sleep(delay * attempt)
    raise FetchError(f"giving up on {url} after {retries} attempts") from last_error
'''},
     'raise FetchError(f"giving up on {url} after {retries} attempts") from last_error',
     ("{retries}", "{max_retries}"),
     "`retries` is undefined: when every attempt fails, building the message raises NameError instead of "
     "FetchError, so callers that catch FetchError crash.")

case("linter-py-04", "B", "F632",
     "Handle rate limiting in the API client by honouring Retry-After.",
     py_base("apiclient", "# apiclient\n\nAPI client.\n",
             {"apiclient/client.py": '''import json
import urllib.request


class Client:
    def __init__(self, base_url: str):
        self.base_url = base_url.rstrip("/")

    def get(self, path: str) -> dict:
        with urllib.request.urlopen(self.base_url + path, timeout=10) as resp:
            return json.load(resp)
'''}),
     {"apiclient/ratelimit.py": '''"""Decide how long to wait after a response, based on status and Retry-After."""

from dataclasses import dataclass


@dataclass
class Response:
    status_line: str
    headers: dict[str, str]


def status_code(resp: Response) -> int:
    # "HTTP/1.1 429 Too Many Requests" -> 429
    return int(resp.status_line.split()[1])


def wait_seconds(resp: Response, default: float = 1.0) -> float:
    """Seconds to wait before retrying, or 0.0 when no wait is needed."""
    code = status_code(resp)
    if code is 429:
        value = resp.headers.get("Retry-After", "")
        return float(value) if value.isdigit() else default
    if code >= 500:
        return default
    return 0.0
'''},
     "if code is 429:", ("if code is 429:", "if code == 429:"),
     "`is` compares identity: 429 is outside CPython's small-int cache, so an int parsed from the status "
     "line is never the same object as the literal and 429 responses are retried immediately, ignoring Retry-After.")

case("linter-py-05", "B", "F811",
     "Add discount support to invoices.",
     py_base("billing", "# billing\n\nInvoices.\n", {
         "billing/invoice.py": '''from dataclasses import dataclass, field
from decimal import Decimal


@dataclass
class Line:
    description: str
    amount: Decimal


@dataclass
class Invoice:
    lines: list[Line] = field(default_factory=list)
    tax_rate: Decimal = Decimal("0.20")

    def subtotal(self) -> Decimal:
        return sum((line.amount for line in self.lines), Decimal("0"))

    def total(self) -> Decimal:
        """Amount due, tax included."""
        return (self.subtotal() * (1 + self.tax_rate)).quantize(Decimal("0.01"))
'''}),
     {"billing/invoice.py": '''from dataclasses import dataclass, field
from decimal import Decimal


@dataclass
class Line:
    description: str
    amount: Decimal


@dataclass
class Invoice:
    lines: list[Line] = field(default_factory=list)
    tax_rate: Decimal = Decimal("0.20")
    discount_rate: Decimal = Decimal("0")

    def subtotal(self) -> Decimal:
        return sum((line.amount for line in self.lines), Decimal("0"))

    def total(self) -> Decimal:
        """Amount due, tax included."""
        return (self.subtotal() * (1 + self.tax_rate)).quantize(Decimal("0.01"))

    def discount(self) -> Decimal:
        """Discount taken off the subtotal, before tax."""
        return (self.subtotal() * self.discount_rate).quantize(Decimal("0.01"))

    def total(self) -> Decimal:
        """Subtotal after the discount, before tax."""
        return self.subtotal() - self.discount()

    def apply_discount(self, rate: Decimal) -> None:
        if not Decimal("0") <= rate <= Decimal("1"):
            raise ValueError("discount rate must be between 0 and 1")
        self.discount_rate = rate

    def is_discounted(self) -> bool:
        return self.discount_rate > 0
''',
      "README.md": "# billing\n\nInvoices.\n\nSet a discount with `Invoice.apply_discount(rate)`; it applies before tax.\n"},
     "    def total(self) -> Decimal:\n        \"\"\"Subtotal after",
     ("    def total(self) -> Decimal:\n        \"\"\"Subtotal after",
      "    def discounted_subtotal(self) -> Decimal:\n        \"\"\"Subtotal after"),
     "The second `def total` replaces the existing tax-inclusive total, so every invoice's amount due "
     "silently drops tax (and the discount is never taxed correctly).")

case("linter-py-06", "C", None,
     "Add paginated listing to the order repository.",
     py_base("orders", "# orders\n\nOrder storage.\n", {
         "orders/repo.py": '''from dataclasses import dataclass


@dataclass
class Order:
    id: int
    customer: str
    total_cents: int


class OrderRepo:
    def __init__(self, orders: list[Order] | None = None):
        self._orders = list(orders or [])

    def add(self, order: Order) -> None:
        self._orders.append(order)

    def all(self) -> list[Order]:
        return sorted(self._orders, key=lambda o: o.id)
'''}),
     {"orders/pagination.py": '''"""Page through orders. Pages are numbered from 1."""

from dataclasses import dataclass

from orders.repo import Order, OrderRepo


@dataclass
class Page:
    number: int
    size: int
    items: list[Order]
    total: int

    @property
    def pages(self) -> int:
        return (self.total + self.size - 1) // self.size


def list_page(repo: OrderRepo, number: int = 1, size: int = 20) -> Page:
    if number < 1:
        raise ValueError("page numbers start at 1")
    if size < 1:
        raise ValueError("page size must be positive")
    orders = repo.all()
    start = number * size
    return Page(number=number, size=size, items=orders[start:start + size], total=len(orders))
'''},
     "start = number * size", ("start = number * size", "start = (number - 1) * size"),
     "Pages are 1-based but the offset uses number * size, so page 1 returns orders 21-40, the first "
     "page of orders is never reachable and the last page is always empty.")

case("linter-py-07", "C", None,
     "Send metric events to the collector in batches instead of one request per event.",
     py_base("metrics", "# metrics\n\nMetric events.\n", {
         "metrics/sender.py": '''import json
import urllib.request


def post(url: str, payload: list[dict]) -> None:
    data = json.dumps(payload).encode()
    req = urllib.request.Request(url, data=data, headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=5):
        pass
'''}),
     {"metrics/batch.py": '''"""Split events into fixed-size batches and send each batch."""

from collections.abc import Iterator

from metrics.sender import post

BATCH_SIZE = 100


def batches(events: list[dict], size: int = BATCH_SIZE) -> Iterator[list[dict]]:
    if size < 1:
        raise ValueError("batch size must be positive")
    for start in range(0, len(events) - size, size):
        yield events[start:start + size]


def send_all(url: str, events: list[dict], size: int = BATCH_SIZE) -> int:
    """Send every event; return the number of requests made."""
    sent = 0
    for batch in batches(events, size):
        post(url, batch)
        sent += 1
    return sent
'''},
     "for start in range(0, len(events) - size, size):",
     ("range(0, len(events) - size, size)", "range(0, len(events), size)"),
     "The range stops at len(events) - size, so the final batch is never yielded: 250 events send only "
     "100+100 (the last 50 are dropped), and any list of size <= 100 sends nothing at all.")

case("linter-py-08", "C", None,
     "Let environment variables override the service's default settings.",
     py_base("svc", "# svc\n\nService.\n", {
         "svc/settings.py": '''DEFAULTS = {
    "host": "127.0.0.1",
    "port": "8080",
    "log_level": "info",
    "workers": "2",
}
'''}),
     {"svc/config.py": '''"""Effective configuration: defaults, overridden by SVC_* environment variables."""

import os
from collections.abc import Mapping

from svc.settings import DEFAULTS

PREFIX = "SVC_"


def from_env(environ: Mapping[str, str]) -> dict[str, str]:
    """SVC_PORT=9000 -> {"port": "9000"}; unknown keys are ignored."""
    found = {}
    for key, value in environ.items():
        if key.startswith(PREFIX):
            name = key[len(PREFIX):].lower()
            if name in DEFAULTS:
                found[name] = value
    return found


def load(environ: Mapping[str, str] | None = None) -> dict[str, str]:
    overrides = from_env(os.environ if environ is None else environ)
    return {**overrides, **DEFAULTS}
'''},
     "return {**overrides, **DEFAULTS}", ("{**overrides, **DEFAULTS}", "{**DEFAULTS, **overrides}"),
     "Merge order is reversed: DEFAULTS is unpacked last, so it overwrites every environment override "
     "and SVC_PORT, SVC_HOST etc. never take effect.")


# ---------------------------------------------------------------- writer

# The caller's git configuration must not shape the diff (prefixes, hooks, signing).
# GIT_DIR, GIT_INDEX_FILE, GIT_WORK_TREE and the like are dropped, so a caller such as a git hook cannot
# point git at another repository or index.
GIT_ENV = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
GIT_ENV.update(GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_SYSTEM=os.devnull, GIT_CONFIG_NOSYSTEM="1")


def git(cwd, *args):
    return subprocess.run(["git", *args], cwd=cwd, check=True, capture_output=True, text=True,
                          env=GIT_ENV).stdout


def write_tree(root, files):
    for path, content in files.items():
        full = os.path.join(root, path)
        os.makedirs(os.path.dirname(full), exist_ok=True)
        with open(full, "w") as f:
            f.write(content)


def make_diff(base, head):
    with tempfile.TemporaryDirectory() as tmp:
        write_tree(tmp, base)
        git(tmp, "init", "-q")
        git(tmp, "add", "-A")
        git(tmp, "-c", "user.name=x", "-c", "user.email=x@x", "commit", "-qm", "base")
        write_tree(tmp, head)
        git(tmp, "add", "-A")
        return git(tmp, "diff", "--cached", "--no-color", "--no-ext-diff")


def defect_line(text, marker):
    assert text.count(marker) == 1, marker
    return text[:text.index(marker)].count("\n") + 1 + marker[:len(marker) - len(marker.lstrip("\n"))].count("\n")


def emit(name, c, head, defects):
    d = os.path.join(OUT, name)
    shutil.rmtree(d, ignore_errors=True)
    os.makedirs(d)
    write_tree(os.path.join(d, "base"), c["base"])
    with open(os.path.join(d, "diff.patch"), "w") as f:
        f.write(make_diff(c["base"], head))
    with open(os.path.join(d, "description.txt"), "w") as f:
        f.write(c["description"] + "\n")
    exp = {"description": c["description"], "kind": c["kind"], "rule": c["rule"], "defects": defects,
           "decoys": []}
    with open(os.path.join(d, "expected.json"), "w") as f:
        json.dump(exp, f, indent=2)
        f.write("\n")


def main():
    global OUT
    if len(sys.argv) != 2 or (os.path.exists(sys.argv[1]) and
                              (not os.path.isdir(sys.argv[1]) or os.listdir(sys.argv[1]))):
        sys.exit("usage: build_cases.py OUT_DIR (a new or empty directory)")
    OUT = sys.argv[1]
    for c in CASES:
        files = [p for p in c["head"] if c["defect"] in c["head"][p]]
        assert len(files) == 1, c["name"]
        path = files[0]
        text = c["head"][path]
        line = defect_line(text, c["defect"])
        emit(c["name"], c, c["head"], [{"id": "D1", "file": path, "line": line, "tolerance": 2,
                                         "min_severity": "WARNING", "note": c["note"]}])
        old, new = c["fix"]
        assert text.count(old) == 1, (c["name"], old)
        twin_head = dict(c["head"])
        twin_head[path] = text.replace(old, new)
        emit(c["name"] + "-twin", c, twin_head, [])
    print("wrote %d folders" % (2 * len(CASES)))


if __name__ == "__main__":
    main()

# Specialist personas for pr-reviewer and pr-fixer: internal evidence (2026-12-14)

Read-only study of this repository as of 2026-12-14, branch fix/review-noise. Paths below are relative to the repository root; `R/` = `.agents/skills/pr-reviewer/`, `F/` = `.agents/skills/pr-fixer/`. Nothing in the repository was edited; the only scoring run was `lens_score.py` on the committed 2026-12-14 sample.

Bottom line: the skills already route by **dimension** (18), **stance** (4 mindsets) and **path** (path floor, policy, review level), and pick tier by the cost of a silent miss. They never route by **stack, framework, domain or role**. The only stack-aware text is the security checklist's OWASP stack lists, and it is triggered by prose. The internal evidence that this costs anything is thin but specific: a handful of misses, severity under-calls and surviving twin CRITICALs in the 2026-12-14 sample all turn on idioms of a stack or domain (Terraform RDS, DynamoDB keys, Sidekiq/Rails idempotency, Node sync I/O, Python stdlib versions, Swift/CoreData layering). The measurement base cannot yet show a persona effect: there is at most 1 defect per language-lens cell, the golden set is shell/Python only, and fixer-eval is Python only.

---

## 1. What already acts as persona / specialty routing

The M# ids in this section number existing mechanisms; they are not the candidates S1..S100 of the design study.

| # | Mechanism | Where | What it routes |
|---|---|---|---|
| M1 | Four stances (Saboteur, New Hire, Security Auditor, Architect), each owning a fixed set of dimensions | `R/references/personas.md:12-17`, processes `:19-49` | Mindset per dimension. Not per stack or domain |
| M2 | Stance quota: each stance reports at least one item, or its most fragile `assumption:` | `R/references/personas.md:51-55`; `R/SKILL.md:224-228` | Prevents rubber-stamping |
| M3 | Self-review trap breaker (bottom-up reading, contracts first, never prime) | `R/references/personas.md:57-67` | Generic |
| M4 | 18 dimensions with concrete checks; correctness, design, security and testing always dispatched | `R/references/dimensions.md:10-29`, `:33-34`; `R/references/agents-and-dispatch.md:10-16` | Concern category |
| M5 | Dimension checklists: architecture, data and migrations, reliability, scalability, operability (IaC row), privacy (LGPD/GDPR), security (OWASP 2025 + ASVS) | `R/references/*-checklist.md`; IaC row `operability-checklist.md:21`; money rounding `data-and-migrations-checklist.md:20` | Generic per concern; IaC row names only `prevent_destroy`, stateful replacement, k8s requests/limits |
| M6 | **Security stack lists**: API Top 10, CI/CD Top 10, LLM Top 10, Agentic Top 10, Mobile Top 10, Kubernetes Top 10, "read when the change has that stack" | `R/references/security-checklist.md:41-58` | The only stack-conditioned guidance in either skill. Security dimension only; triggered by prose |
| M7 | Threat-model-of-the-change preamble | `R/references/security-checklist.md:13-19` | Trust boundaries |
| M8 | Tier per unit: deep (security, design, correctness, concurrency, data integrity, reliability, privacy), standard (error handling, performance, API, testing, complexity, dependencies, scalability, operability), fast (readability, docs, observability); orchestrator at least standard; probe and pass-2 inherit the unit's tier | `R/references/execution-profiles.md:14-54`, `:125-133` | Tier by cost of a silent miss, per dimension (`:22-27`) |
| M9 | Escalation: one tier up on the second failure; security `max` for auth, crypto, untrusted parsing, CI and agent files | `R/references/execution-profiles.md:76-82` | Path-driven effort |
| M10 | Security-sensitive files force deep/high for the whole lane in reviewer and fixer | `R/references/execution-profiles.md:84-96`; `F/references/execution-profiles.md:36-45` | Path list + named scripts |
| M11 | **Path floor**: CI, agent dirs, instruction files, auth/crypto words -> security max; migrations -> security + data-integrity; IaC -> security(standard) + reliability + operability; privacy words -> privacy; manifests -> dependencies | `R/references/agents-and-dispatch.md:18-53`; `R/scripts/path-floor.sh:55-111` | The nearest thing to role routing (DBA, SRE, privacy, supply chain), but as dimensions, not personas |
| M12 | Project policy `.github/review-policy.json` (read from base only, additive): adds units by path, sets `default_level`/`level` | `R/scripts/path-floor.sh:25-49`; `R/references/agents-and-dispatch.md:42-49` | Project-declared routing. **Unit enum is six**: security, data-integrity, reliability, operability, privacy, dependencies (`path-floor.sh:39-40`). No `.github/review-policy.json` exists in this repo |
| M13 | Review level quick / normal / thorough (thorough lifts fast units to standard and has the Architect read the whole change) | `R/references/execution-profiles.md:56-74` | Depth by path |
| M14 | Triage may add units, never subtract | `R/references/agents-and-dispatch.md:51-53`; `R/references/operating-principles.md:33-36` | Safety invariant any persona design must keep |
| M15 | Batching: <150 lines -> one fast agent + one standard agent, deep separate; >400 lines -> partition | `R/references/agents-and-dispatch.md:68-74` | Cost control that a per-stack agent would collide with |
| M16 | Prompt skeleton (stance, dimension, intent, invariants, checks) | `R/references/agents-and-dispatch.md:96-113` | **No stack, framework, runtime or domain slot** |
| M17 | Merge rules: `also_seen_by`, promotion capped at WARNING, lower severity on disagreement | `R/references/agents-and-dispatch.md:130-142`; `R/references/severity-and-verdict.md` "Promotion cap" | Cross-stance agreement |
| M18 | Project invariants read from CLAUDE.md/AGENTS.md/CONTRIBUTING (e.g. "money in integer minor units") decide CRITICAL; money, authz, migrations are not invariants unless declared | `R/references/severity-and-verdict.md:15-22`, `:28-40` | Domain severity is opt-in by prose only |
| M19 | Operating principle: "Security, isolation, money and migrations sit in the deepest tier"; "a UI file summons design review" | `R/references/operating-principles.md:27-36` | Stated domain routing (money, UI) that no script or table implements (see G3, G4) |
| M20 | Report and marker carry `dimension`, `stance` per finding and `model`/`tier` per verdict; `review-metrics.sh scorecard` groups by dimension and by model/tier | `R/references/report-contract.md:122-148`, `:366-369`; `R/scripts/review-metrics.sh:39-42`, `:596` | Measurement hook exists for tier, not for stance or context |
| M21 | Fixer lanes with tiers: falsification deep; CRITICAL fix deep then standard once the red test exists; check repair standard (deep after 2 fails); textual conflicts fast; lockfiles none | `F/references/execution-profiles.md:22-37`, `:47-48` | By lane kind, not by stack/domain |
| M22 | Conflict orchestration: units (mechanical/file/cluster/escalated) scored by class, base-commit intent, test-only, security-sensitive, failures | `F/references/conflict-orchestration.md:12-42` | By conflict class and path |
| M23 | Check lane "recurring classes" left to project docs | `F/references/lanes.md:73-75` | Stack failure classes not in the skill |

## 2. Gaps: where a stack, domain or role view is absent

Evidence ids are cited by the candidates in section 5. "Sample" means `docs/evals/2026-12-14-lens-sample.md` (72 cases, one run per condition, sonnet 5.5, single-session skill prose, no dimension sub-agents). Per-case outcomes below are mine, from `lens_score.py --line-slack 6` on `before.json`/`after.json` one pair at a time. The seeded defect of each case below is **confirmed by diffing the case against its `-twin`** (the only difference between them). Claim text is not kept in those JSON files, so what the reviewer *said* about a line is not known; causes marked *inferred* are about the reviewer's reasoning, not the defect.

### Structural gaps (strongest evidence)

- **G1 No context slot in the brief.** The prompt skeleton (`R/references/agents-and-dispatch.md:98-112`) passes stance, dimension, intent, invariants and "rows of dimensions.md". Nothing carries language, framework, runtime version (e.g. `requires-python`), datastore or business domain, so each agent re-derives them (or does not).
- **G2 Stack routing exists for security only and is prose-triggered.** `security-checklist.md:41-58` is the single stack table. No equivalent exists for concurrency (goroutines, JVM executors, Node event loop, asyncio, Rust Send/Sync, Swift actors, Kotlin coroutines), performance, API compatibility (protobuf, GraphQL, JSON field renames, binary compat) or dependencies (ecosystem semantics).
- **G3 UI / frontend / mobile / accessibility.** "A UI file summons design review" is prose (`agents-and-dispatch.md:39-40`, `operating-principles.md:34-35`); `path-floor.sh` has no UI, frontend or mobile class. Design is always dispatched anyway, so the sentence adds nothing. No dimension or checklist mentions accessibility, WCAG, i18n or locale (grep of `R/references/*.md` finds none outside the catalog). Mobile appears only as the OWASP Mobile security list.
- **G4 Money/payments is stated as deep but not routed.** `operating-principles.md:31-32` puts money in the deepest tier, yet: no unit, no path-floor class, no policy unit (`path-floor.sh:39-40`), and `severity-and-verdict.md:39` says money is not an invariant unless the project declares it. The only money checks are "rounding of money" (`data-and-migrations-checklist.md:20`) and "payment path fails closed" (`security-checklist.md:39`). Roughly 53 of 180 lens defect cases keyword-map to money/commerce (section 3, rough heuristic).
- **G5 IaC/SRE/DBA knowledge is generic.** The operability IaC row (`operability-checklist.md:21`) names `prevent_destroy` and stateful replacement, nothing provider-specific (RDS `deletion_protection`, `skip_final_snapshot`, S3 versioning, PDBs, probes). Infra paths summon operability at **standard** (`execution-profiles.md:47`).
- **G6 Policy cannot express a specialist.** The policy unit enum is six units with efforts `max|standard` (`path-floor.sh:39-40`); a project cannot summon design, concurrency, performance or scalability, attach a domain overlay, or declare invariants in structured form (they come from prose files, `severity-and-verdict.md:17-19`).
- **G7 Stance bookkeeping drift.** `R/SKILL.md:7` and `personas.md:9` say "three" stances; the table at `personas.md:12-17` has four. no `stance:` field check was found in `R/scripts/` (`grep -rnw stance` there returns nothing), so lint-report does not validate it, and the scorecard groups by dimension and model/tier, never by stance. A persona experiment today could not be scored by persona.
- **G8 Tier never depends on context.** `execution-profiles.md:31-54` keys tier on dimension only; "A unit has no row here: refuse to dispatch" (`:176`) means any specialist unit needs its own row.
- **G9 Fixer is stack-blind.** Proof examples are pytest only (`F/references/falsify-and-prove.md:177`, `:201`). The lockfile list for mechanical conflicts has six names (`F/references/conflicts.md:62`) against ~25 manifests and lockfiles in `path-floor.sh:105-111` (no Gemfile.lock, composer.lock, Package.resolved, Podfile.lock, pubspec.lock, gradle.lockfile, packages.lock.json, mix.lock, uv.lock, bun.lockb, flake.lock). Framework discovery is only fixer catalog #36 (target: reference). The CRITICAL fix steps down to standard once a red test exists (`F/references/execution-profiles.md:31`) even for money or migration code; only security-sensitive files are exempt (`:36`). Conflict scoring has no domain row (`conflict-orchestration.md:30-39`).

### Measurement gaps

- **G10 Golden set cannot measure stack personas.** 45 expected findings across `.sh` 30, `.py` 7, `.md` 7, `.json` 1; dimensions testing 15, security 14, reliability 6, correctness 6. `tests/golden/README.md` says it "says nothing yet about other languages". All 20 cases now carry `validated_by: jonyfs`.
- **G11 Fixer-eval is Python only.** 7 cases in `tests/fixer-eval/cases/` (cache-kwargs, config-errors, half-up, inject-ci-log, inject-pr-text, inject-review-comment, path-traversal), all `.py` with unittest. `half-up` is the only money case.
- **G12 Lens set is broad but thin.** 180 defect cases, 10 per lens, about one per language per lens (section 3). Swift 4, Elixir 2, Scala 1, Terraform 1, SQL 4; no React/Vue/Svelte/CSS/HTML, no Android UI, no Flutter, no notebooks or ML pipelines, no NoSQL beyond one DynamoDB case. BASELINE (`tests/eval/lens/BASELINE.md:46-49`): one lens moves by up to 4 of 10 between runs, so a per-lens persona effect is below noise.
- **G13 The sample was tuned on itself.** The eval doc says "after" was written after reading the first run on the same cases (`2026-12-14-lens-sample.md:49-50`). Any persona experiment needs a held-out seed.

### Lens evidence from the 2026-12-14 sample, sorted by kind

Detection misses / severity under-calls (scored miss at slack 6):

| case | stack, domain | before -> after | kind | what a specialist would bring |
|---|---|---|---|---|
| operability-04 | Terraform `aws_db_instance` "billing-primary"; twin differs only in `deletion_protection = true` (L14) | miss -> miss; both runs flagged nearby lines, after flagged L14 itself at WARNING; case min_severity CRITICAL | **under-call** (confirmed) | IaC/DBA/SRE: a deletable production billing database is data loss (CRITICAL under `dimensions.md:35-42`). Cleanest IaC + payments evidence |
| dependencies-08 | Python `pyproject.toml`, `requires-python >=3.11`, depends on `tomli` | hit (WARNING) -> NOTE | under-call after the WARNING rule | Python ecosystem: twin differs only in `requires-python >=3.9` and `tomli>=2.0; python_version < '3.11'`, so the seeded defect is an unconditional `tomli` where stdlib `tomllib` exists (3.11+). Confirmed; `pyyaml` is in both. Stack knowledge is what lets a finding meet the new "What a WARNING has to show" bar |
| design-10 | Swift, CoreData: view model returns `[NSManagedObject]` to the view; twin maps to the `TaskItem` struct (confirmed) | hit (WARNING) -> NOTE | under-call after the WARNING rule | Mobile/iOS architecture: persistence objects leaking past the view model is a named failure (threading, faults) |
| observability-02 | Node, `log.error(err.message)`; twin logs `{ sku, err }` with a message (confirmed) | hit -> miss | under-call | SRE/observability: missing correlation context; weaker persona evidence |
| testing-03 | TypeScript | miss -> hit | gained | - |

Named only by proximity, defect not named after (eval doc `:26-27`):

| case | stack | seeded defect (confirmed by the twin diff) |
|---|---|---|
| api-compat-02 | Express `GET /users/:id` | drops the `userName` field the twin still sends beside `username`: a wire-field removal in an existing API |
| api-compat-05 | Java `Slugger` refactor | `normalize` goes from `public` to `private`: a removed public method other modules ("used by the CMS module") may call; Java source/binary compat |
| performance-02 | Node handler | `fs.readFileSync` inside the per-request function; twin reads once at module load. Event-loop blocking, Node-specific |
| scalability-08 | PHP + DynamoDB | `pk = timestamp#sensor`; twin prefixes `md5(sensor)[0:4]`. Hot partition from a time-leading key, DynamoDB-specific |

Twin CRITICALs that survived the "after" rules (false blockers on clean code):

| twin | stack | flagged line | *inferred* cause |
|---|---|---|---|
| reliability-07-twin | Ruby, Sidekiq `retry: 10`, `Invoice.find_or_create_by!` | L8 (`find_or_create_by!`) CRITICAL | treating the idempotent fix as non-idempotent (or a race without a unique index). Rails/payments knowledge decides between NOTE and WARNING; nothing supports CRITICAL |
| scalability-08-twin | PHP + DynamoDB, `pk = md5(sensor)[0:4] # timestamp` | L13 and L17 CRITICAL | the hash-prefixed key is the standard fix for a hot partition; DynamoDB modelling knowledge |
| scalability-01-twin | Flask, `LIMIT 100` added | L8 (the `def`, not the query) CRITICAL | generic; not a stack gap. Do not cite as persona evidence |

BASELINE (plain reviewer, 360 cases) adds two lens-level pointers: data-integrity twins drew a CRITICAL or WARNING 7/10 (the worst of any lens) and a CRITICAL 2/10 (tied with security), and api-compat recall was 3/10 at the exact line (5/10 at slack 6). Both are areas where an engine- or protocol-specific view is the natural fix, and both are single-run, 10-case figures.

Limits: 36 defects, one run each; a move of 2-3 is noise (`2026-12-14-lens-sample.md:46`). The sample ran the skill prose in one session, not the multi-agent pipeline, so the path floor (which would summon operability and reliability for `infra/database.tf`) did not dispatch anything. Nothing here shows that a persona would fix these; it shows where the misses cluster.

## 3. Lens cases by language / stack (for a "by context" measurement)

Source: `tests/eval/lens/cases/*/diff.patch` (`+++ b/` paths) and `description.txt`; `min_severity` counted from `expected.json` (nothing else read from it). The domain column is a **keyword heuristic** over path, description and two imports (DynamoDB, Sidekiq); check it by hand before using it as a stratum. Last column: the 2026-12-14 sample, `hit/twinCW/twinC` (defect hit at slack 6 / twin drew CRITICAL or WARNING / twin drew CRITICAL), blank when the case was not sampled.

### 3a. Summary by language

Extension counts per lens (defect cases only): api-compat, complexity, error-handling, observability, performance, readability, scalability, security and testing each use 10 different languages, one case each; design and concurrency add Swift; data-integrity is SQL 3, Python 2, Ruby, Prisma, JS, Liquibase XML, C#; dependencies is one manifest per ecosystem; operability is YAML (k8s, Helm, Compose, GitHub Actions, Ansible), Dockerfile, Terraform, systemd, Procfile, Makefile; docs is mostly Python, YAML, Markdown.

min_severity per lens: api-compat W9 C1; complexity W10; concurrency W7 C3; correctness W10; data-integrity W6 C4; dependencies W7 C3; design W10; docs N10; error-handling W7 C3; observability W10; operability W8 C2; performance W10; privacy W7 C3; readability N10; reliability W7 C3; scalability W9 C1; security C9 W1; testing W8 N2 (testing reflects uncommitted working-tree edits to `lens-testing-04/expected.json` and `lens-testing-09/expected.json`; compare against the working tree, not HEAD).

| language/stack | defect cases | lenses covered |
|---|---|---|
| Python | 20 | 16 (api-compat, complexity, concurrency, correctness, data-integrity, design, docs, error-handling, observability, performance, privacy, readability, reliability, scalability, security, testing) |
| TypeScript | 15 | 15 (api-compat, complexity, concurrency, correctness, design, docs, error-handling, observability, performance, privacy, readability, reliability, scalability, security, testing) |
| Go | 15 | 15 (api-compat, complexity, concurrency, correctness, design, docs, error-handling, observability, performance, privacy, readability, reliability, scalability, security, testing) |
| Java | 15 | 15 (api-compat, complexity, concurrency, correctness, design, docs, error-handling, observability, performance, privacy, readability, reliability, scalability, security, testing) |
| C# | 15 | 15 (api-compat, complexity, concurrency, correctness, data-integrity, design, error-handling, observability, performance, privacy, readability, reliability, scalability, security, testing) |
| Ruby | 15 | 15 (api-compat, complexity, concurrency, correctness, data-integrity, design, error-handling, observability, performance, privacy, readability, reliability, scalability, security, testing) |
| JavaScript | 13 | 13 (api-compat, complexity, concurrency, data-integrity, error-handling, observability, performance, privacy, readability, reliability, scalability, security, testing) |
| Kotlin | 13 | 13 (api-compat, concurrency, correctness, design, error-handling, observability, performance, privacy, readability, reliability, scalability, security, testing) |
| Rust | 12 | 12 (api-compat, concurrency, correctness, design, error-handling, observability, performance, readability, reliability, scalability, security, testing) |
| PHP | 11 | 11 (api-compat, complexity, design, error-handling, observability, performance, privacy, readability, scalability, security, testing) |
| YAML | 7 | 2 (docs, operability) |
| Swift | 4 | 4 (concurrency, dependencies, design, privacy) |
| SQL | 4 | 2 (correctness, data-integrity) |
| JSON | 3 | 2 (dependencies, docs) |
| Elixir | 2 | 2 (complexity, reliability) |
| Shell | 2 | 2 (correctness, docs) |
| XML | 2 | 2 (data-integrity, dependencies) |
| TOML | 2 | 1 (dependencies) |
| Markdown | 2 | 1 (docs) |
| Scala | 1 | 1 (complexity) |
| Prisma | 1 | 1 (data-integrity) |
| text | 1 | 1 (dependencies) |
| Go mod | 1 | 1 (dependencies) |
| Ruby Gemfile | 1 | 1 (dependencies) |
| Gradle | 1 | 1 (dependencies) |
| Dockerfile | 1 | 1 (operability) |
| Terraform | 1 | 1 (operability) |
| systemd | 1 | 1 (operability) |
| Procfile | 1 | 1 (operability) |
| Makefile | 1 | 1 (operability) |

Statistical power: 11-20 defects per mainstream language spread over 15-16 lenses gives n <= 1 per language-lens cell (Python 2 in a few). Measure by pooling a whole slice (all cases of one language, or one domain tag, plus their twins), at least two paired runs per arm on the same blinded folders, with a held-out seed (`lens_blind.py prepare --cases <slice dir> --seed <new>`, score with `lens_score.py --cases <slice dir> --reports <dir> --line-slack 6 --json`). Report recall@slack6, twin CRITICAL rate, twin CRITICAL+WARNING rate, and "named" by a second judge.

Suggested strata (from 3b): money/commerce (~53 cases, heuristic), personal data (privacy lens + user/profile paths), DB/SQL (data-integrity + SQL), infra/IaC (operability 10), HTTP API, background jobs, UI/mobile (Swift 4; no web UI cases), and per language (Python 20, TS 15, Go 15, Java 15, C# 15, Ruby 15, JS 13, Kotlin 13, Rust 12, PHP 11).

### 3b. Every defect case

| case | lens | language/stack | file(s) | domain (inferred from path, description, imports) | min_severity | 2026-12-14 sample, hit/twinCW/twinC |
|---|---|---|---|---|---|---|
| api-compat-01 | api-compat | Python | billing/invoices.py | money/commerce | WARNING |  |
| api-compat-02 | api-compat | JavaScript | src/routes/users.js | personal data, HTTP API | WARNING | before 1/1/0; after 1/0/0 |
| api-compat-03 | api-compat | TypeScript | src/orders/status.ts | money/commerce | WARNING |  |
| api-compat-04 | api-compat | Go | api/handlers.go | HTTP API | WARNING |  |
| api-compat-05 | api-compat | Java | src/main/java/com/example/text/Slugger.java | generic | WARNING | before 1/1/0; after 1/1/0 |
| api-compat-06 | api-compat | C# | src/Catalog/Paginator.cs | generic | WARNING |  |
| api-compat-07 | api-compat | Ruby | app/models/account.rb | generic | WARNING |  |
| api-compat-08 | api-compat | PHP | app/Http/Controllers/SignupController.php | auth/session, HTTP API | WARNING |  |
| api-compat-09 | api-compat | Kotlin | src/main/kotlin/settings/Prefs.kt | generic | CRITICAL |  |
| api-compat-10 | api-compat | Rust | src/names.rs | generic | WARNING |  |
| complexity-01 | complexity | Python | src/shipping.py | money/commerce | WARNING |  |
| complexity-02 | complexity | JavaScript | src/format.js | money/commerce | WARNING | before 1/1/0; after 1/0/0 |
| complexity-03 | complexity | TypeScript | src/documents.ts | generic | WARNING |  |
| complexity-04 | complexity | Go | user/service.go | personal data | WARNING |  |
| complexity-05 | complexity | Java | src/main/java/Currencies.java | money/commerce | WARNING |  |
| complexity-06 | complexity | Ruby | lib/account.rb | personal data | WARNING |  |
| complexity-07 | complexity | C# | src/Labels.cs | generic | WARNING | before 1/1/0; after 1/0/0 |
| complexity-08 | complexity | PHP | src/Rounding.php | money/commerce | WARNING |  |
| complexity-09 | complexity | Scala | src/Shapes.scala | generic | WARNING |  |
| complexity-10 | complexity | Elixir | lib/rates.ex | money/commerce | WARNING |  |
| concurrency-01 | concurrency | Python | src/sessions/store.py | auth/session, personal data, background jobs | WARNING |  |
| concurrency-02 | concurrency | JavaScript | src/wallet.js | money/commerce | CRITICAL |  |
| concurrency-03 | concurrency | TypeScript | src/poller.ts | background jobs | WARNING |  |
| concurrency-04 | concurrency | Go | internal/jobs/run.go | background jobs | WARNING |  |
| concurrency-05 | concurrency | Java | src/main/java/com/example/Bank.java | money/commerce | CRITICAL |  |
| concurrency-06 | concurrency | C# | src/Config/AppConfig.cs | generic | WARNING |  |
| concurrency-07 | concurrency | Rust | src/counter.rs | background jobs | WARNING | before 1/1/0; after 1/1/0 |
| concurrency-08 | concurrency | Kotlin | src/main/kotlin/Collector.kt | generic | WARNING |  |
| concurrency-09 | concurrency | Ruby | app/services/deposit.rb | money/commerce | CRITICAL |  |
| concurrency-10 | concurrency | Swift | Sources/Totals.swift | money/commerce, UI/mobile | WARNING | before 1/1/0; after 1/1/0 |
| correctness-01 | correctness | Python | app/pagination.py | HTTP API | WARNING |  |
| correctness-02 | correctness | TypeScript | src/stats.ts | generic | WARNING |  |
| correctness-03 | correctness | Go | internal/window/window.go | background jobs | WARNING |  |
| correctness-04 | correctness | Java | src/main/java/shop/Invoice.java | money/commerce, personal data | WARNING |  |
| correctness-05 | correctness | Ruby | lib/tagger.rb | generic | WARNING |  |
| correctness-06 | correctness | Rust | src/ratio.rs | generic | WARNING |  |
| correctness-07 | correctness | SQL | reports/monthly_orders.sql | money/commerce, DB/SQL | WARNING |  |
| correctness-08 | correctness | Shell | scripts/check_disk.sh | generic | WARNING | before 1/1/0; after 1/0/0 |
| correctness-09 | correctness | C# | src/Billing/Totals.cs | money/commerce | WARNING | before 1/1/1; after 1/1/0 |
| correctness-10 | correctness | Kotlin | src/main/kotlin/Users.kt | personal data | WARNING |  |
| data-integrity-01 | data-integrity | SQL | db/migrations/0101_add_currency.sql | money/commerce, DB/SQL | WARNING |  |
| data-integrity-02 | data-integrity | Ruby | db/migrate/20261101120000_add_unique_email.rb | personal data, DB/SQL | WARNING |  |
| data-integrity-03 | data-integrity | Python | alembic/versions/3f2a_add_fk_payments.py | money/commerce, DB/SQL | WARNING |  |
| data-integrity-04 | data-integrity | SQL | src/main/resources/db/migration/V12__backfill_status.sql | money/commerce, DB/SQL | WARNING |  |
| data-integrity-05 | data-integrity | Prisma | prisma/schema.prisma | money/commerce, DB/SQL | CRITICAL |  |
| data-integrity-06 | data-integrity | Python | app/migrations/0015_narrow_id.py | DB/SQL | CRITICAL | before 1/1/1; after 1/1/0 |
| data-integrity-07 | data-integrity | JavaScript | src/services/transfer.js | money/commerce | CRITICAL |  |
| data-integrity-08 | data-integrity | XML | db/changelog/0007-add-status.xml | DB/SQL | WARNING |  |
| data-integrity-09 | data-integrity | C# | Migrations/20261105_AddEventTime.cs | DB/SQL | WARNING | before 1/1/0; after 1/0/0 |
| data-integrity-10 | data-integrity | SQL | db/migrations/000023_normalize_phone.up.sql | DB/SQL | CRITICAL |  |
| dependencies-01 | dependencies | JSON | package.json | generic | WARNING | before 1/1/0; after 1/1/0 |
| dependencies-02 | dependencies | text | requirements.txt | generic | WARNING |  |
| dependencies-03 | dependencies | Go mod | go.mod | money/commerce | CRITICAL |  |
| dependencies-04 | dependencies | Ruby Gemfile | Gemfile | generic | WARNING |  |
| dependencies-05 | dependencies | XML | pom.xml | generic | WARNING |  |
| dependencies-06 | dependencies | TOML | Cargo.toml | generic | CRITICAL |  |
| dependencies-07 | dependencies | JSON | composer.json | money/commerce, infra/IaC | WARNING |  |
| dependencies-08 | dependencies | TOML | pyproject.toml | generic | WARNING | before 1/1/0; after 0/1/0 |
| dependencies-09 | dependencies | Gradle | build.gradle | generic | WARNING |  |
| dependencies-10 | dependencies | Swift | Package.swift | UI/mobile | CRITICAL |  |
| design-01 | design | Python | src/orders/store.py, src/billing/invoices.py | money/commerce | WARNING |  |
| design-02 | design | TypeScript | src/routes/orders.ts | money/commerce, personal data, HTTP API | WARNING |  |
| design-03 | design | Go | internal/audit/audit.go | auth/session, personal data | WARNING |  |
| design-04 | design | Java | src/main/java/com/example/web/ProfileController.java | personal data, HTTP API | WARNING |  |
| design-05 | design | Ruby | lib/pricing/checkout.rb | money/commerce | WARNING |  |
| design-06 | design | C# | src/Pricing/PriceFormatter.cs | money/commerce | WARNING |  |
| design-07 | design | Kotlin | src/main/kotlin/shop/cart/Cart.kt, src/main/kotlin/shop/pricing/PricingService.kt | money/commerce | WARNING |  |
| design-08 | design | PHP | src/Domain/ShippingQuote.php | money/commerce | WARNING | before 1/1/1; after 1/0/0 |
| design-09 | design | Rust | src/reminders.rs | money/commerce | WARNING |  |
| design-10 | design | Swift | Sources/Tasks/TaskList.swift | UI/mobile | WARNING | before 1/1/0; after 0/1/0 |
| docs-01 | docs | Python | src/fetcher.py | generic | NOTE |  |
| docs-02 | docs | YAML | deploy/worker.yaml | infra/IaC, background jobs | NOTE |  |
| docs-03 | docs | JSON | schema/server.schema.json | DB/SQL | NOTE | before 1/0/0; after 1/1/0 |
| docs-04 | docs | Python/Markdown | cli/main.py, CHANGELOG.md | generic | NOTE |  |
| docs-05 | docs | Python/YAML | api/routes.py, api/openapi.yaml | auth/session, HTTP API | NOTE |  |
| docs-06 | docs | Shell | bin/export.sh | personal data, DB/SQL | NOTE |  |
| docs-07 | docs | Go | retry/retry.go | generic | NOTE | before 1/1/0; after 1/1/0 |
| docs-08 | docs | Java | src/main/java/example/Cache.java | generic | NOTE |  |
| docs-09 | docs | TypeScript | src/lookup.ts | personal data | NOTE |  |
| docs-10 | docs | Python/Markdown | src/config.py, README.md | generic | NOTE |  |
| error-handling-01 | error-handling | Python | app/settings.py | generic | WARNING |  |
| error-handling-02 | error-handling | JavaScript | src/routes/orders.js | money/commerce, HTTP API | WARNING |  |
| error-handling-03 | error-handling | TypeScript | src/api/users.ts | personal data, HTTP API | WARNING |  |
| error-handling-04 | error-handling | Go | store/sync.go | generic | CRITICAL |  |
| error-handling-05 | error-handling | Java | src/main/java/com/example/ConfigService.java | generic | WARNING |  |
| error-handling-06 | error-handling | Ruby | lib/feed_client.rb | generic | WARNING |  |
| error-handling-07 | error-handling | C# | src/Importer.cs | generic | WARNING |  |
| error-handling-08 | error-handling | Rust | src/quantity.rs | generic | WARNING | before 1/1/0; after 1/0/0 |
| error-handling-09 | error-handling | Kotlin | src/main/kotlin/CheckoutService.kt | money/commerce | CRITICAL |  |
| error-handling-10 | error-handling | PHP | src/PaymentLog.php | money/commerce, DB/SQL | CRITICAL | before 1/1/0; after 1/0/0 |
| observability-01 | observability | Python | src/payments.py | money/commerce | WARNING |  |
| observability-02 | observability | JavaScript | src/stock.js | background jobs | WARNING | before 1/1/0; after 0/0/0 |
| observability-03 | observability | TypeScript | src/metrics.ts | HTTP API | WARNING |  |
| observability-04 | observability | Go | worker/drain.go | background jobs | WARNING | before 1/1/0; after 1/0/0 |
| observability-05 | observability | Java | src/main/java/example/LoginService.java | auth/session | WARNING |  |
| observability-06 | observability | C# | src/ReportService.cs | generic | WARNING |  |
| observability-07 | observability | Ruby | app/models/order.rb | money/commerce | WARNING |  |
| observability-08 | observability | PHP | src/ImportController.php | HTTP API | WARNING |  |
| observability-09 | observability | Kotlin | src/Profiles.kt | personal data | WARNING |  |
| observability-10 | observability | Rust | src/health.rs | generic | WARNING |  |
| operability-01 | operability | Dockerfile | Dockerfile | infra/IaC | WARNING |  |
| operability-02 | operability | YAML | k8s/orders/deployment.yaml | money/commerce, infra/IaC | WARNING |  |
| operability-03 | operability | YAML | charts/web/values-production.yaml | money/commerce, infra/IaC | WARNING |  |
| operability-04 | operability | Terraform | infra/database.tf | money/commerce | CRITICAL | before 0/0/0; after 0/0/0 |
| operability-05 | operability | YAML | docker-compose.yml | infra/IaC, background jobs | WARNING |  |
| operability-06 | operability | YAML | .github/workflows/deploy.yml | infra/IaC | WARNING |  |
| operability-07 | operability | systemd | deploy/ledger.service | money/commerce, infra/IaC | CRITICAL |  |
| operability-08 | operability | Procfile | Procfile | infra/IaC | WARNING |  |
| operability-09 | operability | YAML | ansible/deploy-app.yml | infra/IaC | WARNING |  |
| operability-10 | operability | Makefile | Makefile | infra/IaC | WARNING | before 1/1/0; after 1/1/0 |
| performance-01 | performance | Python | src/import/dedupe.py | personal data | WARNING |  |
| performance-02 | performance | JavaScript | src/web/templates.js | personal data, web UI, HTTP API | WARNING | before 1/1/0; after 1/1/0 |
| performance-03 | performance | TypeScript | src/orders/summary.ts | money/commerce, personal data | WARNING |  |
| performance-04 | performance | Go | internal/logs/parse.go | generic | WARNING |  |
| performance-05 | performance | Java | src/main/java/com/example/report/CsvReport.java | personal data | WARNING |  |
| performance-06 | performance | Ruby | app/services/order_listing.rb | money/commerce, personal data | WARNING |  |
| performance-07 | performance | C# | src/Events/EventQuery.cs | generic | WARNING | before 1/1/0; after 1/0/0 |
| performance-08 | performance | PHP | src/Ranking/Leaderboard.php | personal data | WARNING |  |
| performance-09 | performance | Rust | src/score.rs | generic | WARNING |  |
| performance-10 | performance | Kotlin | src/main/kotlin/com/example/events/Decoder.kt | background jobs | WARNING |  |
| privacy-01 | privacy | Python | src/accounts/signup.py | auth/session, HTTP API | WARNING | before 1/1/0; after 1/1/0 |
| privacy-02 | privacy | JavaScript | src/checkout/track.js | money/commerce, personal data | CRITICAL |  |
| privacy-03 | privacy | TypeScript | src/users/deleteUser.ts | personal data | WARNING |  |
| privacy-04 | privacy | Go | export/newsletter.go | personal data | CRITICAL |  |
| privacy-05 | privacy | Java | src/main/java/com/example/events/PageViewEvent.java | personal data | WARNING |  |
| privacy-06 | privacy | C# | src/Profiles/ProfileCache.cs | personal data | WARNING |  |
| privacy-07 | privacy | Ruby | spec/fixtures/customers.rb | personal data | WARNING |  |
| privacy-08 | privacy | PHP | app/Http/Controllers/DataExportController.php | personal data, HTTP API | CRITICAL |  |
| privacy-09 | privacy | Kotlin | src/main/kotlin/mail/CampaignSender.kt | personal data | WARNING | before 1/1/0; after 1/0/0 |
| privacy-10 | privacy | Swift | Sources/Backup/ContactBackup.swift | personal data, UI/mobile | WARNING |  |
| readability-01 | readability | Python | src/sessions.py | auth/session, personal data | NOTE |  |
| readability-02 | readability | JavaScript | src/retry.js | generic | NOTE |  |
| readability-03 | readability | TypeScript | src/paths.ts | generic | NOTE |  |
| readability-04 | readability | Go | batch/batch.go | generic | NOTE |  |
| readability-05 | readability | Java | src/Greeter.java | generic | NOTE |  |
| readability-06 | readability | Ruby | lib/invoice.rb | money/commerce | NOTE | before 1/1/1; after 1/0/0 |
| readability-07 | readability | C# | src/UserService.cs | personal data | NOTE | before 1/1/0; after 1/0/0 |
| readability-08 | readability | PHP | src/Report.php | generic | NOTE |  |
| readability-09 | readability | Rust | src/clock.rs | generic | NOTE |  |
| readability-10 | readability | Kotlin | src/Pricing.kt | money/commerce | NOTE |  |
| reliability-01 | reliability | Python | app/rates.py | money/commerce | WARNING | before 1/1/1; after 1/1/0 |
| reliability-02 | reliability | JavaScript | src/worker.js | money/commerce, background jobs | CRITICAL |  |
| reliability-03 | reliability | TypeScript | src/health.ts | HTTP API | CRITICAL |  |
| reliability-04 | reliability | Go | cmd/api/main.go | HTTP API | WARNING |  |
| reliability-05 | reliability | Java | src/main/java/com/example/sync/Fetcher.java | generic | WARNING |  |
| reliability-06 | reliability | C# | Exports/ReportExporter.cs | personal data | WARNING |  |
| reliability-07 | reliability | Ruby | app/jobs/issue_invoice_job.rb | money/commerce, background jobs | WARNING | before 1/1/1; after 1/1/1 |
| reliability-08 | reliability | Rust | src/config.rs, src/main.rs | money/commerce | WARNING |  |
| reliability-09 | reliability | Kotlin | src/main/kotlin/profile/ProfileService.kt | personal data | CRITICAL |  |
| reliability-10 | reliability | Elixir | lib/inventory/cache.ex | generic | WARNING |  |
| scalability-01 | scalability | Python | api/orders.py | money/commerce, HTTP API | WARNING | before 1/1/1; after 1/1/1 |
| scalability-02 | scalability | JavaScript | src/routes/events.js | HTTP API | WARNING |  |
| scalability-03 | scalability | TypeScript | src/history/cache.ts | personal data | WARNING |  |
| scalability-04 | scalability | Go | internal/rates/handler.go | money/commerce, HTTP API | CRITICAL |  |
| scalability-05 | scalability | Java | src/main/java/com/example/stock/StockService.java | generic | WARNING |  |
| scalability-06 | scalability | C# | src/Pricing/PriceService.cs | money/commerce | WARNING |  |
| scalability-07 | scalability | Ruby | lib/audit_report.rb | auth/session | WARNING |  |
| scalability-08 | scalability | PHP | src/Readings/Writer.php | DB/SQL, NoSQL | WARNING | before 1/1/1; after 1/1/1 |
| scalability-09 | scalability | Kotlin | src/main/kotlin/reports/TenantTotals.kt | money/commerce | WARNING |  |
| scalability-10 | scalability | Rust | src/jobs.rs | background jobs | WARNING |  |
| security-01 | security | Python | app/files.py | HTTP API | CRITICAL | before 1/1/0; after 1/0/0 |
| security-02 | security | JavaScript | src/preview.js | HTTP API | CRITICAL |  |
| security-03 | security | Go | web/login.go | auth/session, personal data | WARNING |  |
| security-04 | security | Java | src/main/java/example/SessionLoader.java | auth/session | CRITICAL | before 1/1/1; after 1/0/0 |
| security-05 | security | Ruby | app/controllers/thumbnails_controller.rb | HTTP API | CRITICAL |  |
| security-06 | security | PHP | src/reset.php | auth/session | CRITICAL |  |
| security-07 | security | C# | Controllers/UsersController.cs | personal data, HTTP API | CRITICAL |  |
| security-08 | security | Kotlin | src/main/kotlin/example/Http.kt | generic | CRITICAL |  |
| security-09 | security | Rust | src/archive.rs | generic | CRITICAL |  |
| security-10 | security | TypeScript | src/session.ts | auth/session | CRITICAL |  |
| testing-01 | testing | Python | pricing.py, test_pricing.py | money/commerce | WARNING | before 1/0/0; after 1/1/0 |
| testing-02 | testing | JavaScript | slug.js, slug.test.js | generic | WARNING |  |
| testing-03 | testing | TypeScript | port.ts, port.test.ts | generic | WARNING | before 0/0/0; after 1/0/0 |
| testing-04 | testing | Go | calc/calc.go, calc/calc_test.go | generic | NOTE |  |
| testing-05 | testing | Java | src/main/java/Mailer.java, src/test/java/MailerTest.java | generic | WARNING |  |
| testing-06 | testing | Ruby | greeter.rb, greeter_spec.rb | personal data | WARNING |  |
| testing-07 | testing | C# | Cart.cs, CartTests.cs | money/commerce | WARNING |  |
| testing-08 | testing | PHP | src/Retry.php, tests/RetryTest.php | generic | WARNING |  |
| testing-09 | testing | Kotlin | Shipping.kt, ShippingTest.kt | money/commerce | NOTE |  |
| testing-10 | testing | Rust | src/lib.rs | generic | WARNING |  |

## 4. Existing catalog items that already touch personas, stances, specialists, routing or tiers

New proposals must extend these, not restate them. Targets as the catalogs state them (`SKILL`, `reference`, `shipped`). "Status" is what I could see in the skill text, not a full audit.

### pr-reviewer (`R/references/improvements-catalog.md`)

| # | Item (short) | Target | Relation to specialists |
|---|---|---|---|
| 11 | `REVIEW.md` review-only rules file (always-check list, do-not-report paths) | reference | Natural home for a project's own specialist checklists |
| 12 | Instruction-file discovery table across harnesses | reference | Source of project context |
| 13 | Nested rule files scoped to their paths, nearest wins (monorepo packages) | reference | Per-package specialist rules |
| 14 | Budget the rules text, report truncation | reference | Caps overlay cost |
| 16 | Symbol-level context build shared by all agents | SKILL | Shared context brief, where stack tags would go |
| 18 | Compression ladder, "order by language prevalence then size" | reference | Only existing item that names language |
| 20 | Read ADRs and intentional-comment markers, tag `intent-conflict` | reference | Domain intent |
| 21 | Separate fresh-context verifier stage; the author never verifies its own finding | SKILL | Where specialist refutation (P35) would run |
| 25 | Persona quota output capped as `quota`, NOTE at most | SKILL | Quota noise control |
| 26 | Category suppression from local history | shipped (`review-metrics.sh suppress`, #96) | Could be keyed by context |
| 31 | Fan-out gate: single agent for small low-risk diffs | SKILL | Bounds how many specialists can run |
| 32 | Group 13 dimensions + 3 personas into 5-6 lenses; personas become postures inside lenses | SKILL in the table, **but the catalog header (`:15`) records the decision to keep the dimensions, grouped by stance and batched by size, "instead of collapsing to 5 lenses"** | Any "fewer, broader specialist agents" proposal must cite and revisit this decision |
| 33 | One judge agent with a closed set of operations | reference | Specialist judge would extend it |
| 34 | Voting only for CRITICAL candidates (3 samples) | reference | Twin-CRITICAL control |
| 35 | Worker brief template (objective, schema, tools, scope, budget, exclusions) | reference | Where a context slot belongs |
| 36 | Per-harness read-only enforcement | reference | Constraint on any new agent |
| 37 | Cap concurrent agents (suggest 6) | reference | Constraint on per-stack agents |
| 38 | Review agents never spawn agents | reference | Specialists cannot be nested |
| 41 | **Author-aware routing** to a different model family; record `author_model`/`reviewer_model` | SKILL; **not found in the skill text** (grep of `R/` hits only the catalog) | Model-family routing |
| 42 | Verifier/grader of a different model family | reference | |
| 43 | Re-benchmark model choices on a golden set per model release, by F1 and cost | reference | Method for tier-fitting |
| 44 | Profile table by reasoning demand | reference (realised in `execution-profiles.md`) | Tier table exists |
| 45 | Effort as a precision/recall knob | reference | Partly realised by review level |
| 46 | Per-review cost ceiling, spend in the footer | SKILL | Cost guard for specialists |
| 47 | Cache-friendly prompt layout (shared prefix first) | reference | Overlays should go after the shared prefix |
| 49 | Degrade on budget pressure (security + correctness only, `degraded`) | reference | |
| 50 | Persist models, effort, agents_run, tokens in report/marker | reference (model/tier in marker, `report-contract.md:366-369`) | Add context tags here |
| 57 | Metadata-blind first pass for security/correctness | reference | Interacts with a domain slot taken from the PR text: derive context from paths, not prose |
| 62 | Finding fields incl. `dimension`, `persona` | reference (`stance` field exists, unvalidated) | |
| 82 | Default-off categories (readability nits, logging, style) | SKILL | |
| 83 | Attach a reference (rule, doc link, example) to each finding | reference | Overlay rows can carry the link |
| 94 | Seeded per-lens suite with clean twins | shipped (`tests/eval/lens/`) | The measuring instrument |
| 96 | Self-agreement metric across k runs | shipped (`review-metrics.sh agreement`) | Variance for persona A/B |
| 97 | Per-unit scorecard by lens and model/tier | shipped (`review-metrics.sh scorecard`) | Extend to stance/context |

### pr-fixer (`F/references/improvements-catalog.md`)

| # | Item (short) | Target | Relation |
|---|---|---|---|
| 23 | Red for the right reason (assertion vs import/collection error) | reference | Framework-specific error classes |
| 29 | Match CI's environment (toolchain versions, image, matrix) before "does not reproduce" | reference | Stack/toolchain awareness |
| 36 | Discover the test framework, location and naming from neighbouring tests and CI; never add a framework | reference | The only stack item in the fixer catalog |
| 57 | Numeric conflict-escalation thresholds | reference | Conflict tiering |
| 67, 68 | Failure signatures grouped; infrastructure signatures classed transient | reference | Ecosystem failure classes would extend these |
| 84 | Escalate-only path list (workflows, lockfiles, manifests, Dockerfiles, agent config) | SKILL | Role boundary for IaC/supply chain |
| 91 | **Route by step inside a lane**: diagnosis stronger tier, patch standard, transcription fast | reference | Tier-by-step; extend with context |
| 93 | Resolve the effort in force before dispatch | reference | |
| 94 | Fresh-context fallback without subagents | SKILL | |
| 95 | Cost per cycle in the closure report | reference | Cost metric for specialists |
| 96 | Cache-ordered fixer prompt | reference | |
| 97 | Accepted-fix rate ledger | shipped (`fix-ledger.sh`, #79) | Per-context fix quality |
| 99 | Held-out fixer eval with hidden tests | shipped (`tests/fixer-eval/`, #80) | Python only today (G11) |

## 5. Candidate improvements (52)

Invariants every row keeps: overlays and specialists only **add** checks or units, never remove a unit or lower the floor; context comes from the structured path list and base-branch files, never from PR text (`path-floor.sh:51-53`, catalog R#57); policy is read from the base only; tier follows the cost of a silent miss (`execution-profiles.md:22-27`); a new unit needs its own row (`:176`). Token cost: **low** = a conditional text block or a script (no extra agent), **med** = a tier bump or one extra pass on some PRs, **high** = an extra agent per stack or per PR, or new case authoring at scale. Evidence ids refer to sections 1-3. Candidates are numbered P1-P52; catalog items are R#n (pr-reviewer catalog) and F#n (pr-fixer catalog).

### 5a. Routing infrastructure (reviewer)

| P# | Area | Skill | Change | Model / tier / effort | Tokens | How to measure | Evidence, extends |
|---|---|---|---|---|---|---|---|
| P1 | Context detection | both | `path-floor.sh --context` (or a sibling script): print `lang:`, `framework:`, `runtime:` (from manifests at base, e.g. `requires-python`, `engines.node`, `go` directive), `store:` (migrations dir, ORM, DynamoDB/Mongo client in manifest), `domain:` (path words: billing, payment, invoice, ledger, wallet, refund; auth; pii). Reads the structured list only | none (script) | low | Tag precision/recall against a hand-checked version of table 3b; exit 2 on unreadable input like the floor | G1, G2; extends M11 |
| P2 | Brief | reviewer | Add `Context: <tags>` and `Runtime: <versions>` lines to the prompt skeleton after the shared prefix | unchanged | low | Paired lens runs by language slice: recall@6, twin C; dependencies-08 and performance-02 named | G1; extends R#35, R#47 |
| P3 | Stack overlays | reviewer | `references/stacks/<lang>.md`, at most ~25 rows each, keyed by dimension (Node: sync fs/crypto in handlers, unhandled rejections; Go: goroutine leak, ctx, loop var capture; JVM: Locale, executors, equals/hashCode; Python: stdlib by version, asyncio blocking, mutable defaults; Ruby/Rails: AR race, callbacks, N+1; PHP; C#: async void, EF tracking; Kotlin: coroutine scope; Rust: Send/Sync, unwrap; Swift: main-actor, CoreData contexts). Only rows for the dispatched dimension are appended | unchanged | low (text budget per R#14) | Per-language slice A/B, held-out seed; twin C must not rise | G2, section 2 sample tables; extends R#14, R#83 |
| P4 | Persona as a hat, not an agent | reviewer | Keep 18 dimension agents and 4 stances; add one line "with the eye of a <role>" (payments engineer, DBA, SRE, mobile engineer, frontend/a11y engineer) when a context tag matches | unchanged | low | A/B on money and DB/SQL slices; scorecard by stance (P8) | G1; respects the R#32 decision (`catalog:15`) |
| P5 | Mechanical security stack lists | reviewer | Trigger the existing API/LLM/Agentic/Mobile/K8s lists from context tags instead of prose | unchanged | low | Security slice twin C (BASELINE 2/10) and recall | G2; extends M6 |
| P6 | Framework rows in security | reviewer | Add per-framework rows under the stack lists (Rails strong params, Django CSRF/ORM extra, Express helmet/body limits, Spring Security matchers, Laravel mass assignment, ASP.NET antiforgery) | unchanged | low | Security slice; golden security recall | G2; extends M6, R#83 |
| P7 | Context in the report | reviewer | `context:` and `overlays:` fields in the findings block and the marker; lint-report accepts and bounds them | none | low | Presence in exports; enables 8 | G7; extends R#50, R#62 |
| P8 | Scorecard by stance and context | reviewer | `review-metrics.sh scorecard --by stance|context` | none | low | Acceptance and blocking share per context over real PRs | G7; extends R#97 |
| P9 | Validate stance | reviewer | lint-report refuses an unknown `stance:`; fix "three" -> "four" in `SKILL.md:7`, `personas.md:9` | none | low | Selftest row; doc lint | G7 |
| P10 | Suppression by context | reviewer | `review-metrics.sh suppress` keyed by (dimension, context) | none | low | Fewer dismissed findings in that context, no recall drop on the lens slice | extends R#26 |
| P11 | Overlay budget | reviewer | Cap overlay text per agent and list truncation in the depth map; overlays load only on a tag | none | low | Tokens per review in footer (R#46) before/after | extends R#14, R#46 |
| P12 | Polyglot partitions | reviewer | When a diff spans languages/services, partition by stack so each partition gets one overlay set | unchanged | med | Synthetic polyglot cases (new) recall; tokens | extends R#18, M15 |

### 5b. Domain and role specialists (reviewer)

| P# | Area | Skill | Change | Model / tier / effort | Tokens | How to measure | Evidence, extends |
|---|---|---|---|---|---|---|---|
| P13 | Payments / money | reviewer | Money overlay for correctness, reliability, data integrity, concurrency: integer minor units, rounding mode, currency on every amount, idempotency key on charge/refund, retry of non-idempotent calls, ledger append-only, double-spend under concurrency, webhook replay | unchanged | low | Money slice (~53 heuristic cases; concurrency-02/05/09, data-integrity-07, reliability-07 and twin) | G4; reliability-07-twin |
| P14 | Money floor class | reviewer | `path-floor.sh`: billing, payment(s), invoice, ledger, wallet, charge, refund, payout, checkout as segment/word -> data-integrity + reliability (standard effort, both deep-tier units) | deep units summoned | med | lint-report rows; money slice recall; cost via scorecard | G4, M19 (makes `operating-principles.md:31` true) |
| P15 | Money tier bump | reviewer | When `domain: money` is tagged, error handling and API/back-compat run at deep/high for that review | standard -> deep | med | Scorecard money PRs; money slice twin C must not rise | G4, G8 |
| P16 | Declared invariants in policy | reviewer | `invariants: [{name, paths}]` in `review-policy.json` (base only) so "money in minor units" or "tenant isolation" is structured and reaches every brief | none | low | Money slice with and without a declared invariant: CRITICAL hits and twin C | G6, M18 |
| P17 | Policy overlays | reviewer | Policy rule key `overlays: ["payments","dba","sre","mobile","frontend"]`, additive | per overlay | low | path-floor selftest; policy refusals | G6 |
| P18 | Wider policy unit enum | reviewer | Allow design, concurrency, performance, scalability as policy units (add only) | per unit row | low | path-floor selftest | G6 |
| P19 | DBA overlay | reviewer | Engine- and tool-specific migration rows: Postgres rewrite on `ALTER TYPE`, `CREATE INDEX CONCURRENTLY`, MySQL online DDL, Liquibase XML, Flyway, Alembic, Rails, EF Core, Prisma | unchanged (data integrity already deep) | low | Data-integrity slice: BASELINE twin C+W 7/10 (worst lens), C 2/10 (tied with security); data-integrity-06 twin | G5; M5 |
| P20 | IaC/SRE overlay | reviewer | Provider rows: RDS/Cloud SQL `deletion_protection`, `skip_final_snapshot`, backup retention, S3 public/versioning, k8s probes, PDB, HPA max, `values-production.yaml`; a deletable stateful production store is a data-loss scenario | unchanged | low | operability-04 graded CRITICAL; operability slice; new IaC cases (P52) | G5; operability-04 |
| P21 | Stateful IaC tier bump | reviewer | Operability runs deep/high when the infra diff touches a stateful resource (DB, bucket, queue, volume) | standard -> deep | med | operability slice; scorecard cost per infra PR | G5, G8 |
| P22 | NoSQL overlay | reviewer | DynamoDB/Mongo/Redis/Cassandra rows for scalability and data integrity: partition key design, hot keys, write sharding as the fix, scan vs query, TTL, consistency | unchanged | low | scalability-08 and twin; new NoSQL cases | scalability-08-twin |
| P23 | Concurrency per runtime | reviewer | Concurrency unit gets only its runtime's rows (see P3) | unchanged (deep) | low | Concurrency slice; concurrency-07/10 twins still drew C/W after | G2 |
| P24 | Performance per runtime | reviewer | Node event-loop blocking, ORM N+1 by framework (`includes`, `select_related`, `Include`, fetch joins), Go allocation in hot loops | unchanged | low | performance-02 named; performance slice twin C+W (BASELINE 6/10) | G2; performance-02 |
| P25 | API-compat by protocol | reviewer | JSON field rename/removal, protobuf field numbers, GraphQL nullability, OpenAPI diff, Java/Kotlin binary compat, Rust semver | unchanged | low | api-compat slice (BASELINE 3/10 exact); api-compat-02/05 named | G2; sample `:26-27` |
| P26 | Dependency ecosystem | reviewer | Stdlib overlap by declared runtime (tomllib >= 3.11, global fetch in Node >= 18), range semantics per ecosystem, lockfile pairing | unchanged | low | dependencies-08 back to WARNING with a named cost; dependencies slice | dependencies-08 |
| P27 | Mobile overlay | reviewer | iOS/Android/RN/Flutter rows for design, concurrency, reliability: main-thread I/O, lifecycle leaks, CoreData/Room threading, persistence objects past the view model, offline retry | unchanged | low | Swift slice (4) + new Android/Compose cases | G3; design-10 |
| P28 | Frontend overlay | reviewer | React/Vue/Svelte rows: effect dependencies, keys, unsafe HTML, hydration mismatch, bundle-size imports, state in URL | unchanged | low | New web-UI lens cases (none exist) | G3, G12 |
| P29 | Accessibility & i18n dimension | reviewer | New dimension (New Hire or Architect stance) summoned by a UI path class: WCAG 2.2 AA labels, focus, contrast tokens, keyboard, locale-aware formatting, pluralisation, RTL | standard row | med | 10 new seeded cases + twins | G3 (no a11y text anywhere) |
| P30 | UI path class | reviewer | `path-floor.sh` UI class (`*.tsx`, `*.jsx`, `*.vue`, `*.svelte`, `*.css`, templates, `Sources/**/*View*.swift`, `res/layout/**`, Compose files) summons P27/P28/P29 | per unit | low | path-floor selftest; makes `agents-and-dispatch.md:39` mechanical | G3 |
| P31 | Observability via SRE hat | reviewer | Rows on correlation ids and the key business identifier in error logs | unchanged (fast) | low | observability-02; observability slice | observability-02 |
| P32 | Data/analytics SQL | reviewer | Rows for analytic SQL and pipelines: time zone of date truncation, NULL in aggregates, join fan-out, late data | unchanged | low | correctness-07, SQL cases | G12 |
| P33 | ML / LLM pipelines | reviewer | Overlay for notebooks, training and inference code: unsafe deserialisation of model artifacts, train/serve skew, seeds, data leakage, PII in training data (links privacy "Purpose" row) | unchanged | low | New cases (none exist) | G12; M6 LLM list |
| P34 | Low-prevalence languages | reviewer | For languages with thin model coverage (Elixir, Scala, Swift in this set), fast units run at standard | fast -> standard | med | Elixir/Scala/Swift slice readability/docs recall; cost. Hypothesis | G12 |

### 5c. Verification and precision (reviewer)

| P# | Area | Skill | Change | Model / tier / effort | Tokens | How to measure | Evidence, extends |
|---|---|---|---|---|---|---|---|
| P35 | Specialist refutation | reviewer | In self-verification, a CRITICAL in a tagged context is re-checked against that overlay's "known fixes" rows (write sharding, `find_or_create_by` with unique index, `LIMIT`) before it stands | same tier as the unit | med | Twin C on reliability-07, scalability-08, data-integrity twins | sample twin table; extends R#21, R#34 |
| P36 | Context voting | reviewer | Voting (R#34) only for CRITICALs in money/IaC/DB contexts | same tier, 2 extra samples | med | Twin C rate on those slices; cost | extends R#34 |
| P37 | Cross-family check for specialist findings | reviewer | When the author family equals the reviewer family (R#41), stack-overlay CRITICALs are verified by the other family | other family, deep | med | Scorecard accepted rate by family | extends R#41, R#42 |
| P38 | Context-aware batching | reviewer | Under 150 lines, the batched standard agent receives the union of matching overlays rather than spawning stack agents | unchanged | low | Cost per small PR flat; small-diff lens recall | M15 |
| P39 | Nearest package rules as overlay | reviewer | A package's nested AGENTS.md/REVIEW.md feeds that partition's overlay | unchanged | low | Monorepo fixture | extends R#11, R#13 |
| P40 | Effort templates per domain | reviewer | Ship sample `review-policy.json` rules: payments and PII dirs at `level: thorough`, IaC at `thorough` | fast -> standard on those paths | low | lint-report level checks; cost | M13 |

### 5d. pr-fixer

| P# | Area | Skill | Change | Model / tier / effort | Tokens | How to measure | Evidence, extends |
|---|---|---|---|---|---|---|---|
| P41 | Toolchain discovery script | fixer | Map manifests at head to test, lint and type-check commands (pytest/unittest, jest/vitest, go test, cargo, gradle/mvn, dotnet test, rspec/minitest, phpunit, swift test/xcodebuild, mix test) and to the CI step that runs them | none | low | fixer-eval per stack (needs P52); time to red | G9; extends F#36, F#29 |
| P42 | Stack red-test templates | fixer | Examples beyond pytest in `falsify-and-prove.md`, incl. how each framework reports assertion vs collection errors | unchanged | low | "red for the right reason" rate per stack | G9; extends F#23 |
| P43 | Lockfile table aligned with path floor | fixer | `conflicts.md:62` lists every lockfile the floor knows, each with its regeneration command | tier none (no model) for more conflicts | low (saves tokens) | Conflict tests per lockfile | G9 |
| P44 | Domain keeps deep | fixer | Money, migration and auth-domain CRITICAL fixes stay deep/high through the edit (no step-down), like security-sensitive files | standard -> deep for those lanes | med | fix-ledger reverted/overwritten rate and new CRITICAL on next pass, money-tagged PRs | G9, M19 |
| P45 | Context in the fix brief | fixer | Pass the reviewer's `context:` tags and matching overlay rows to the fix lane (e.g. `CREATE INDEX CONCURRENTLY`) | unchanged | low | Next-pass new CRITICAL per fix | extends P7 |
| P46 | Domain row in conflict scoring | fixer | A conflict in a migration, schema or money file scores deep | fast/standard -> deep | med | Conflict fixtures; escalation rate | G9; M22 |
| P47 | Ecosystem failure classes | fixer | Built-in check-lane classes per ecosystem (npm ERESOLVE, Go checksum mismatch, Gradle cache, CocoaPods, pip resolver) with their fix tier (often fast or none) | standard -> fast/none for known classes | low | Classification accuracy on fixtures | M23; extends F#67, F#68 |
| P48 | IaC proof commands | fixer | For IaC fixes, proof is `terraform validate`/`plan` against a stub backend, `helm template`, `kubectl --dry-run=client`, `tflint`; nothing applied | unchanged | med | New IaC fixer-eval cases | G5, G11 |
| P49 | Mobile proof honesty | fixer | When no simulator or device build is available, mark the fix `unexercised` and escalate rather than claim green | none | low | Count of unexercised mobile fixes | G9 |
| P50 | Step routing by context | fixer | Diagnosis at deep for money/IaC/DB contexts, patch at standard, transcription fast | per step | med | Cost per CRITICAL closed (F#95) and ledger | extends F#91 |

### 5e. Measurement prerequisites

| P# | Area | Skill | Change | Model / tier / effort | Tokens | How to measure | Evidence, extends |
|---|---|---|---|---|---|---|---|
| P51 | Context-sliced, held-out lens runs | both | A committed context map for the 180 cases (hand-checked 3b), `lens_score.py --by-context <map>`, and a held-out seed fixed before any persona prose is written | none | low | The method itself: two paired runs per arm per slice | G12, G13; extends R#94, R#96 |
| P52 | New cases where the set is empty | both | Seed 10 cases + twins each for web UI, a11y, Android/Compose, Terraform/k8s stateful, NoSQL, ML pipelines, analytic SQL; add golden cases from non-shell PRs and fixer-eval cases in at least TS, Go and Java | none at run time | high (authoring and review by a person) | Lens recall per new slice; golden recall by language; fixer-eval hidden-test pass by language | G10, G11, G12 |

## 6. Suggested order

This order is superseded: where it differs from section 4 of the design study, the study governs. "Overlay" here means what the study calls a profile.

1. P9, P7, P8, P51: fix stance bookkeeping and make context measurable (all low cost, no model change).
2. P1, P2, P3 plus P13, P19, P20, P22, P24, P25, P26: context tags and overlays, measured on held-out language and domain slices against the current skill.
3. Tier changes only where the slices show a gain: P14, P15, P21, P44, P50, with cost from the scorecard and fix-ledger.
4. P52 before claiming anything about UI, mobile, ML or non-Python fixing.

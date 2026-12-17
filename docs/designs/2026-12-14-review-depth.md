# Deeper review through perspective packs: design study

Date: 2026-12-14. Status: a study, not an implementation. Nothing below is built and nothing is measured. It extends the prior study [2026-12-14-specialist-personas.md](2026-12-14-specialist-personas.md) (S1..S100) and uses its rules as fixed constraints. The rows are in the catalog, [2026-12-14-review-depth-catalog.md](2026-12-14-review-depth-catalog.md) (X1..X434). Evidence: five research tables (647 raw rows, A to E), the repository at this date, and a count of what `tests/eval/lens/cases` can and cannot gate.

## 1. Answer first

- The research produced 647 raw items. The researchers marked 392 of them adopt. After merging the same change across tables, 434 distinct rows remain. 199 raw rows were merged into another row. 14 were dropped because they only restate R#, F#, S# or an existing checklist row.
- Final verdicts, by this consolidation's own reading: 249 adopt, 164 defer, 21 reject (X382 moved from defer to reject by the person on 2026-12-16). 76 catalog rows that a researcher marked adopt are deferred here. None was upgraded.
- "Deeper personas" does not mean stronger role labels. The prior study rejected them and the new method research agrees: in a replication, user, tester and designer perspectives did not differ in detection (X38). What helped human inspectors, as far as the sources read show (the Bosch study only through a search summary, its page refused the fetch), was the procedure: build a small work product from the change, then answer fixed questions (X8). That is the model here. It is an experiment arm, not a default, because the evidence is from human inspection.
- A perspective pack is a trigger, rows, a work product, known-fix refutations and a floor. There are 20 packs plus a core set of method rules. Adopt rows per pack: correctness 20, architecture 14, code-quality and tooling 11, security-appsec 4, supply-chain and CI 10, dba and migrations 20, api-contract 16, messaging and jobs 6, reliability and SRE 19, observability 3, performance and scalability 9, test and QA 18, frontend, accessibility and i18n 0, mobile 0, ML and LLM applications 2, docs and technical writing 13, product and requirements 3, legal, licensing, privacy and compliance 13, release and changelog 7, fixer-proof 36. Core has 25.
- Two packs have zero adopt rows: frontend with accessibility and i18n, and mobile. The lens set has no web UI or Android case and only four Swift cases, so no such row can pass the precision gate (rule 5). ML and LLM rows are in the same position; only a known fix and a script are adopted there. Their rows are written down and deferred until S14 seeds cases.
- Precision is still the measured weakness. So refutation rows and deterministic scripts are adopted first. New finding types are adopted only where a lens dimension has cases to gate them.
- SonarQube-style rules become a tool-first step, not model rows: detect linters at base (X2), run the local ones (X102), suppress linter-owned classes, scan for new suppressions (X98), and map tool severity to this skill's severity (X1). No Sonar server is required or allowed (X111).
- Documents become review targets through `doc:` tags and scripts (X326, X328, X329), with a severity cap: prose is a NOTE (X327).

## 2. Model: perspective pack

A perspective pack extends the specialist profile of the prior study (section 2 there). It adds one field, the work product.

| field | content | example (dba pack) |
|---|---|---|
| trigger | paths and manifests at base; never PR text | `db/migrations/**`, `*.sql`, ORM in a manifest at base |
| rows | at most about 25 per agent, each with a failure and a rule id (X10) | `CREATE INDEX CONCURRENTLY` inside a framework transaction |
| work product | a small table the reader must build before it may report | per statement: lock taken, rewrite yes or no, deploy order, down path |
| known fixes | patterns that refute a finding when present | constant default; `NOT VALID` then `VALIDATE` |
| floor | minimum tier for the enriched units; additive only | data integrity is already deep; no change |

How it differs from a role label. A role label tells the model who it is ("you are a senior DBA"). It adds no fact and no step. The prior study found no gain from it and some loss. A pack tells the reader what to build and what refutes a finding. A finding that the work product does not support is a `question:` (X8). The role-label question stays open only as an ablation: role line only, question list only, work product plus question list (X9).

How it differs from the four stances. The stances (Saboteur, New Hire, Security Auditor, Architect) stay. They are processes and they own the dimension units. A pack does not create an agent and does not own a unit. It feeds the stance that owns the unit named in `enriches`: rows go into that agent's brief, row-only, after the shared prefix. The work product replaces passive reading inside the stance's process. Adding one agent per perspective is rejected (X38), as rule 6 of the prior study already says.

Rules that carry over unchanged: selection by script (rule 1), row-only loading (rule 2), additive only (rule 3), precision gate (rule 5), no extra agents (rule 6). One note on the cap: the fixer pack has 36 adopt rows, more than 25. Its rows load by finding class, so no fix lane sees them all. If a class would exceed the cap, rows are cut by measured hits (X10).

## 3. Packs

Triggers are paths and manifests at base. The adopt count is the number of rows worth writing and gating, not a number to ship.

| id | trigger | enriches | work product | adopt |
|---|---|---|---|---|
| P1 correctness | any source file in the diff; `lang:` and `runtime:` tags (S17) select the stack rows | correctness, error handling, concurrency | test cases with expected results per changed function, the list of untouched sibling sites, and `callers read n/m` per changed signature | 20 |
| P2 architecture | any source file at standard depth or above; edits to architecture-rule baselines (ArchUnit store, import-rule ignore lists) | design / architecture, complexity | a boundary table: each new or changed interface, helper or flag with its callers at head (grep count), and the next change a maintainer would make with the files it needs | 14 |
| P3 code-quality and tooling | `linters:` tag: linter configs at base and whether a workflow at base runs them (`ruff`, `.shellcheckrc`, `eslint.config.*`, `.golangci.yml`, `.rubocop.yml`, `phpstan.neon`, `detekt.yml`) | readability / maintainability, complexity | the cognitive-complexity count before and after for each function the diff makes worse, and the list of suppressions the diff adds with their reasons | 11 |
| P4 security-appsec | existing security floor paths; `openapi*.{yaml,json}`; UI templates; CLI entry points (`bin/**`, `cmd/**`) | security | a trust-boundary path per finding: source, each call, sink, one quoted line per hop | 4 |
| P5 supply-chain and CI | `.github/workflows/**`, `Dockerfile*`, manifests and lockfiles, `CODEOWNERS`, release scripts | dependencies, security | a table per changed workflow job: trigger, token permissions, secrets in reach, third-party code it runs, artifacts it consumes | 10 |
| P6 dba and migrations | `db/migrations/**`, `alembic/versions/**`, `*.sql`, `prisma/schema.prisma`, ORM or driver in manifests at base, `dbt_project.yml` | data integrity / migrations, scalability, concurrency | a table per migration statement: lock taken, table rewrite yes or no, deploy order (before or after the code), down path | 20 |
| P7 api-contract | `openapi*.{yaml,json}`, `*.proto`, `buf.yaml`, `*.graphql`, exported symbols of a published package, CLI entry points (`bin/**`, `cmd/**`) | API / backward-compat, error handling | a base-versus-head contract table per changed function, endpoint or command: inputs, return, errors, side effects, nullability, defaults, exit codes | 16 |
| P8 messaging and jobs | broker, queue or job client in manifests at base (Sidekiq, Celery, BullMQ, Kafka or SQS clients); `jobs/**`, `workers/**`, `consumers/**` | reliability / resilience, concurrency | a delivery table per handler: effect when it runs twice, runs concurrently, crashes before the ack, crashes after the effect | 6 |
| P9 reliability and SRE | `*.tf`, Kubernetes YAML (kind/apiVersion), `Chart.yaml`, `Dockerfile*` and entrypoint scripts, alert rule files, `runbooks/**`, HTTP or gRPC client construction in changed files | reliability / resilience, operability / deployability | a failure table per new external call or infra resource: where the timeout comes from, which layer retries, what happens on a dependency outage, a restart and a deploy; for IaC the plan effect per resource (create, update, replace, destroy) | 19 |
| P10 observability | metrics or tracing SDK in manifests at base (OpenTelemetry, Prometheus client); logging or metric calls on changed lines | observability, privacy / data protection | a signal list per changed operation: each metric with the value set of every attribute (bounded or not) and what on-call sees when it fails | 3 |
| P11 performance and scalability | ORM, cache or HTTP client in manifests at base; a query, loop or fan-out on changed lines of a request or batch path | performance, scalability / capacity | a growth table: each new query, loop or fan-out with the variable that grows and the bound that limits it, or `unbounded` | 9 |
| P12 test and QA | test path class: `test_*.py`, `*_test.go`, `*.spec.*`, `*.test.*`, `src/test/**`, `__snapshots__/**`, `*.feature` | testing / coverage | the named mutant per changed behaviour: "undo hunk X; which test fails?" with the test name or `none`; changed tests are read before production code | 18 |
| P13 frontend, accessibility and i18n | UI path class (S57): `*.tsx`, `*.jsx`, `*.vue`, `*.svelte`, `*.css`; `locales/**`, `*.po`, `*.xliff`, `*.arb`; framework in `package.json` at base | correctness, security; a new accessibility and i18n row set (S56) once cases exist | a state table per changed component (each effect with its setup, cleanup and dependencies) and the keyboard path for each new interactive element | 0 |
| P14 mobile | `AndroidManifest.xml`, Android Gradle plugin, `*.xcodeproj`, `Podfile`, React Native or Flutter manifests at base | correctness, reliability / resilience, security (Mobile list) | a lifecycle table: for each new piece of state or background work, what survives rotation, process death and backgrounding | 0 |
| P15 ML and LLM applications | ML library or LLM SDK in manifests at base; prompt template or model-id files; an eval directory at base | security, correctness, testing / coverage | a data-flow table: untrusted content, prompt, model output, sink, with the tools and credentials in reach; for training code the order of split and fit calls | 2 |
| P16 docs and technical writing | `doc:` tags: `doc:readme`, `doc:adr`, `doc:runbook`, `doc:api`, `doc:migration`, docs/**; prose linter configs at base | docs | a doc-facts list: every path, flag, command, default and link named on changed doc lines, each marked found or missing at head | 13 |
| P17 product and requirements | `doc:spec` (specs/**, docs/rfcs/**, docs/designs/**, `*.feature`); acceptance criteria from the linked issue only after the metadata-blind pass; tracking-plan file at base | correctness, testing / coverage, docs | a requirement-to-test table: each acceptance criterion or numbered requirement with the test that exercises it, or `untraced` | 3 |
| P18 legal, licensing, privacy and compliance | `LICENSE*`, `COPYING`, `NOTICE`, `LICENSES/**`, `REUSE.toml`, manifest licence fields, `vendor/**`, `third_party/**`; data inventory or privacy notice at base; new outbound SDK in manifests | dependencies, privacy / data protection | an evidence list: each new dependency or vendored file with its licence source (tool output or manifest quote, else `not inspected`); each new personal-data field with purpose and recipient | 13 |
| P19 release and changelog | `CHANGELOG*`, `.changeset/**`, `newsfragments/**`, `VERSION` and manifest version fields, `.github/release.yml`, release automation config | docs, API / backward-compat | a release table: change class from tool facts (break, feature, fix), bump class, changelog section, agreement of every version-bearing file | 7 |
| P20 fixer-proof | the finding's class and the reviewer's `context:` tags passed to the fix lane (S92); never PR text | fixer proof conventions: falsify-and-prove, lanes, closure report, escalate-only paths | the fix ledger: reproduction red for the right reason, at least two candidate fault locations, the patch, green for the right reason, sibling sites | 36 |

Core rows are not a pack. They are method, routing and precision rules that apply to every unit: 25 adopt, 10 defer, 4 reject.

## 4. What SonarQube-style rules become

The request named SonarQube. Its rule set is useful as a map of what a deterministic tool already decides. It is not a source of model rows. The design is tool-first.

1. **Detect linters at base.** `path-floor.sh --context` prints a `linters:` tag: which configs exist at base and whether a workflow at base runs them (X2). Ownership is read from base, never from PR text or model belief.
2. **Run the local tools first.** `shellcheck` on changed shell and `ruff check` with bug-class selectors on changed Python, filtered to changed lines (X102). This repository is shell and Python, and both tools run with no service. Other stacks follow with their profiles (X108).
3. **Linter-owned rows are suppressed.** A rule class owned by a configured tool is never a model finding. The depth map says `delegated to <tool>`. With no tool, there is one coverage line, not N findings. The catalog keeps one reject row that lists the classes (X112, X113).
4. **Suppression scan.** A script lists suppressions the diff adds (`# noqa`, `# type: ignore`, `eslint-disable`, `@SuppressWarnings`, `# shellcheck disable=`, `NOSONAR`, `#nosec`). Each needs a reason (X98). The fixer never closes a finding with one (X383). A migration-linter suppression is reviewed the same way (X155).
5. **Severity mapping.** A tool's type and severity are input only. BUG is a candidate WARNING with a reachable trigger. CODE_SMELL is a NOTE unless it names a maintenance cost in this diff. A tool "BLOCKER" never becomes CRITICAL by itself (X1).
6. **Thresholds come from config.** Length, parameter and complexity thresholds are cited only from the repo's linter config at base (X97). Complexity findings count by cognitive-complexity rules and report the delta the diff causes (X95). Duplication needs a 10-line block (X72). Ratio findings need at least 20 new lines (X93).
7. **Semantic rows the tools miss stay with the model.** Examples: a condition the diff makes constant (X41), copy-paste slips (X42), swapped same-typed arguments (X43), a handler that swallows an error and reports success (X45), a broad handler that eats cancellation (X46), `set -e` blind spots in shell gates (X50).
8. **No Sonar server.** A required SonarQube or SonarCloud analysis, the Sonar-way gate (80% new-code coverage, 3% duplication), ratings and debt ratio are rejected (X111). They need a service and a token, and coverage gates contradict "Where missing tests land". SARIF and CI-annotation ingestion is deferred (X107). Model rows for classes with no tool are deferred too, because they add findings in the weak direction (X105).

## 5. Documents as review targets

Today a docs-only PR gets the generic Docs check. The catalog turns documents into targets with scripts first and a hard severity cap.

- **Routing.** `doc:` tags from paths: changelog, ADR, spec, runbook, postmortem, API spec, README, migration guide (X326).
- **Severity cap.** Prose is a NOTE. A WARNING needs an executable or contractual document (runbook command, install step, migration step, API contract, breaking changelog entry, licence text) and a contradiction shown against code at head (X327).
- **Grounding scripts.** `doc-facts` checks that paths, flags, env vars and commands named on changed doc lines exist at head (X328). Reverse drift greps docs for a name the diff renamed or removed (X329). Relative links and anchors are resolved (X331). Reference tables are compared with code constants (X332). README runtime versions are compared with manifests (X336).
- **Decision records.** An accepted ADR changes only its status line; supersession is two-sided (X334). "Needs an ADR" fires only on a deterministic trigger (X325). Required sections come from the host template (X333).
- **Release documents.** Changelog mechanism detection, released sections, version consistency (section 6, item 11).
- **Operational documents.** Destructive commands in runbooks need a precondition and a scope (X214). A new alert carries a runbook link (X213). Postmortem rows are deferred: they are rare in PRs.
- **Prose style is tool-owned.** Vale, markdownlint and spec linters run when configured at base. With no config there is no prose-style finding (X330). Diataxis, tone, INVEST and README completeness are rejected (X343).
- **Fixer.** The failing-first proof for a document finding is the script, red then green (X395). The fixer never edits licence text (X396) or an accepted ADR (X398). When a document and the code disagree, a spec decides the direction; the fixer does not rewrite the document to describe the bug (X399).
- **Measurement.** Document pairs must exist first: stale flag in a README, edited ADR, entry under a released version (X7).

Product, legal and privacy rows follow the same pattern: host-artifact bound, question or NOTE by default, and `needs-human:` where the reading is legal (X365, X357). The model never states a licence from memory (X355).

## 6. Recommended first 10, in order

These come after the prior study's first five (1: S2 with S3 and S4, held-out paired measurement; 2: S17 with S1, context detection; 3: S64 with S67, refute before a finding stands; 4: S18 and S20 with the first content rows; 5: S12, role-label ablation). They are numbered 6 to 15. All use that study's measurement plan. "Twin C+W" is the count of clean twins that draw a CRITICAL or WARNING.

**6. Linter ownership and the tool-first step (X2, X102, X98).** Extends item 2 (S17 prints one more tag) and S62. Why: it makes "never report what a linter owns" decidable, and two of the five research tables call it their largest precision lever. Cost: low, scripts only. Drop rule: do not route on the tag if its precision against a hand-checked list of base configs is below 0.9; drop the tool step if findings duplicated by linter output do not fall.

**7. Script checks on finding structure (X1, X3, X20, X23, X24).** Result (2026-12-15): the principle-name check shipped in 0.36.0 as a format rule, unmeasured (a replay on past verdicts could not refuse anything); the identifier and per-hop checks were left out. Extends item 3. Why: `lint-report` can demote a WARNING that rests on a principle name, refuse a claim that names an identifier absent from the tree, require one quoted line per hop, and require a three-part failure scenario. No model call. Cost: low. Drop rule: drop any check where twin C+W do not fall by more than 3 in both paired runs, or defects hit at slack 6 fall by more than 2.

**8. Known-fix sets for rows that exist today, each with a twin (X4, X10, X136, X137, X140, X142, X147, X209, X218, X217, X247, X76, X80, X196).** Extends items 3 and 4: this is the `known_fixes` content S64 needs. Why: data integrity is the worst twin lens (7 of 10 twins drew C or W in the baseline), and reliability-07-twin drew a CRITICAL on the standard fix. Cost: low for text, medium for twins. Drop rule: per pack, drop the set if twin C+W on that pack's slice do not fall, or if hits fall by more than 2. Result (2026-12-15): measured in a paired blinded run and dropped; twin C+W did not fall (22/30 in both arms). See [the run](../evals/2026-12-15-known-fixes-ab.md).

**9. Work-product arm for the four stances (X8, X9, X15).** Extends item 5: the S12 ablation becomes three arms, and a quota-off arm runs beside it. Why: it is the direct answer to "deeper personas". Cost: medium (more arms, same folders). Drop rule: drop an arm that raises twin C+W at all, or that gains less than 3 net of proximity in both runs; keep the checklist for any artefact class where the work-product arm loses.

**10. Documents as targets (X326, X327, X328, X329, X331, X7).** Extends item 2 (tags) and item 1 (new pairs). Why: this repository is mostly Markdown, and document review has no grounding today. Cost: low for scripts, medium for 8 to 10 document pairs. Drop rule: drop a script whose findings on the document twins are not zero; drop the cap wording if document twins still draw a WARNING.

**11. Release pack scripts (X374, X375, X378, X377).** Extends item 10. Why: this repository already needs version consistency across `VERSION`, skill metadata and the site, and "missing changelog entry" is a known false finding where fragments are used. Cost: low. Drop rule: drop a script that fires on any of the repository's own last 10 release PRs without a real defect.

**12. Test pack (X268, X254, X255, X256, X265, X266, X269).** Extends item 4 (row-only loading by path class). Why: the severity file already says a test that cannot fail is a defect; these rows give it a refutable shape, and the fixer's proof rests on it. Cost: low. Drop rule: on the testing slice, drop rows if twin C+W rise by more than 2 or net of proximity does not gain more than 3 in both runs.

**13. Shell and Python correctness rows (X50, X47, X46, X45).** Extends item 4 (S31 and the stack rows). Why: the skills' own scripts are gates, and a gate that fails open is their worst defect; the golden set already covers shell and Python. Cost: low. Drop rule: same as item 4; a row with no held-out gain is dropped even if a golden case is now named.

**14. Fixer proof scripts (X410, X411, X412, X383, X386, X385).** Extends S88 and S89 of the prior study and F#38. Why: they close the cheapest ways a fix can pass without being right: an edited test, a special case, a skipped test, a suppression, a vacuous new test, a faked red test for a refactor. Cost: low. Drop rule: on fixer-eval, drop a check if the hidden-test pass rate falls or if it refuses a correct fix in any case.

**15. Contract table for API changes (X184, X58, X182, X175, X183).** Extends item 4 (S44). Why: api-compat has low exact-line recall in the baseline (3 of 10 exact), and a base-versus-head table catches a changed default or exit code that line reading misses. Cost: medium (more reading per changed signature). Drop rule: drop if exact-line recall on the api-compat slice does not rise in both runs, or tokens per review rise by more than a fifth with no gain.

Order logic: 6 to 8 lower false positives and cost only scripts and text. 9 answers the question asked. 10 and 11 fit this repository. 12 to 15 add finding types, so they come last and each has a slice that can gate it.

## 7. Not recommended

- **Role-label personas and one agent per role or perspective.** Rejected by the prior study, and the new evidence agrees (X38). Kept only as ablation arms.
- **SonarQube as a required service, its quality gate, ratings or debt ratio** (X111). Local linters do the job.
- **Model rows for linter-owned rules** (X112, X113), and model triage of linter hits.
- **Rows that name a principle without a failure:** tell-don't-ask, OCP and DIP extension points, GRASP, anemic model, Clean Code maxims, DDD doctrine (X91, X92).
- **Shipping frontend, accessibility, i18n, mobile, ML or LLM rows unmeasured.** 41 rows are deferred for lack of cases. Several are concrete and greppable (X284, X287, X295). They are the first candidates once S14 seeds pairs.
- **Compliance overlays by default** (HIPAA, PCI), SOC 2 change-control attestation, export-control and breach-readiness checks (X371, X372, X373). They are host-declared or not visible in a diff.
- **Triggers that read PR text:** commit type versus diff, security-label changelog checks (X382). Rejected on 2026-12-16 by the person: a trigger read from PR text breaks R#57. A version read only from base files would be a new row.
- **More reviewers without a verifier, top-N truncation, a more aggressive finder** (X39). Each trades precision or real defects away.
- **Mutation testing inside the review, test-mix judgements, quarantine as a fix** (X280).
- **Policy keys before the policy work exists:** `large_tables` would demote every locking finding in the lens set, where no policy is declared (X157).
- **A numeric per-row false-positive bar now** (X32). With at most one case per cell it cannot be read.

## 8. Limits

- Nothing here is measured. Every adopt row is a candidate for the precision gate on the held-out sample. The verdicts are a reading, by one consolidation pass, of what fits this project.
- The fit test leaned on what the lens set can gate. The lens set has 180 defect cases over 18 dimensions in Python, TypeScript, JavaScript, Ruby, Java, Go, C#, Kotlin, Rust, PHP, Swift, SQL, Elixir and Scala. It has about one pair each for Terraform, Kubernetes, a Dockerfile, a workflow and OpenAPI, and none for web UI, Android, ML, LLM apps, GraphQL, protobuf, message brokers (Kafka, RabbitMQ, SQS), dbt, MySQL, C or C++. Background jobs have one Sidekiq case (reliability-07) and one Celery Procfile (operability-08). These counts come from a file-type and keyword scan, not a hand-checked map (S1 is still needed).
- Merging is a judgement. 199 raw rows were folded into others; the catalog appendix maps every raw id so a merge can be undone.
- Source caveats stated by the researchers. Code quality: Sonar rule pages now redirect, the public rules API returned metadata but no description text, so rule exceptions come from other sources; Ruby keys returned 404; the CACM article on static analysis at Google and the OSDI 2014 paper body were not read. Architecture and data: the Apache Kafka documentation, parts of the Apache Beam pages and the Debezium outbox page were not obtained; claims that depended on them were dropped or narrowed. Product and documents: ISO/IEC/IEEE 29148 is paywalled and was not read; PCI DSS and SOC 2 rows cite paraphrases, not the official texts; four sites returned 403 and are not cited. Engineering specialists: three Google Testing Blog posts gave titles only; the Kubernetes pod-lifecycle and pod-security pages were truncated; MASVS pages gave control ids, not statements; no Apple page was fetched, so iOS rows are absent. Method and repair: most sources were read at abstract or search-summary level; the Fraunhofer page for the Bosch perspective-based reading study refused the fetch; vendor figures are self-reported.
- The perspective-based reading evidence is from human inspectors reading requirements and code documents. No study isolates it for an LLM reviewer. Item 9 is an experiment.
- The fixer has evidence only from Python fixer-eval (7 cases). The fixer rows rest on repository gaps and repair literature.
- The limits of the prior study still hold: low power per cell, one run per condition in the sample, no second judge yet.

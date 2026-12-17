# Review depth catalog: perspective packs for pr-reviewer and pr-fixer

Date: 2026-12-14. Status: a catalog of candidates; nothing below is built and nothing is measured. It accompanies the design study [2026-12-14-review-depth.md](2026-12-14-review-depth.md) and follows the prior study `2026-12-14-specialist-personas.md` (S1..S100), whose conclusions bind: no role-label personas, specialist = context pack plus deterministic routing, precision gate (rule 5), at most about 20 packs, row-only loading capped at about 25 rows per agent.

Inputs: five research tables with 647 raw rows (A1..A120 code quality, B1..B146 architecture and data, C1..C153 product and documents, D1..D138 engineering specialists, E1..E90 review method and repair). After merging the same change across tables and dropping rows that only restate R#, F#, S# or an existing checklist row, 434 distinct rows remain: 249 adopt, 164 defer, 21 reject (X382 moved from defer to reject on 2026-12-16). 199 raw rows were merged into another row and 14 were dropped; the appendix lists every raw id.

Columns: `id` is the catalog id (X1.. in table order). `src` holds every raw research id merged into the row. `skill` is reviewer, fixer or both. `change` is one concrete row, script or rule. `known fix / refutation` is the pattern that, when present in the diff or reachable code, drops the finding. `linter-owned` says whether a deterministic tool decides it (then it is a tool step, never a model finding). `enriches` names the existing dimension unit that gets the row. `overlaps` names R# (reviewer catalog), F# (fixer catalog), S# (prior study), existing checklist rows, or raw ids of related rows (the appendix maps raw ids to X ids). `source` keeps every URL the researchers gave.

Verdicts are this consolidation's own reading, not the researchers'. **adopt** = worth writing into a pack or a script now and running through the precision gate on the held-out sample; it does not mean ship. **defer** = plausible, but no lens case can gate it yet, or it depends on a fact, a tool or a policy key that does not exist. **reject** = linter-owned, taste, doctrine, or against a rule of the project. A row whose finding type has no case in `tests/eval/lens/cases` (web UI, mobile, ML and LLM apps, GraphQL, protobuf, brokers, dbt, MySQL, C and C++) is deferred even when it is concrete. Refutation rows and deterministic scripts are adopted more readily than new finding types, because the measured weakness is false WARNINGs on clean twins.

A pack is a perspective, not an identity: a trigger, rows, a work product its reader must build, known-fix refutations and a floor. Rows load only into the dimension unit named in `enriches`, by the stance that already owns that unit.

## Totals

| pack | adopt | defer | reject | rows |
|---|---|---|---|---|
| Core: method, routing and precision rules (not a pack; applies to every unit) | 25 | 10 | 4 | 39 |
| P1 correctness | 20 | 12 | 0 | 32 |
| P2 architecture | 14 | 5 | 2 | 21 |
| P3 code-quality and tooling | 11 | 7 | 3 | 21 |
| P4 security-appsec | 4 | 2 | 1 | 7 |
| P5 supply-chain and CI | 10 | 5 | 0 | 15 |
| P6 dba and migrations | 20 | 12 | 1 | 33 |
| P7 api-contract | 16 | 8 | 1 | 25 |
| P8 messaging and jobs | 6 | 5 | 0 | 11 |
| P9 reliability and SRE | 19 | 12 | 0 | 31 |
| P10 observability | 3 | 1 | 0 | 4 |
| P11 performance and scalability | 9 | 3 | 1 | 13 |
| P12 test and QA | 18 | 8 | 2 | 28 |
| P13 frontend, accessibility and i18n | 0 | 25 | 1 | 26 |
| P14 mobile | 0 | 9 | 0 | 9 |
| P15 ML and LLM applications | 2 | 7 | 0 | 9 |
| P16 docs and technical writing | 13 | 5 | 1 | 19 |
| P17 product and requirements | 3 | 6 | 0 | 9 |
| P18 legal, licensing, privacy and compliance | 13 | 7 | 1 | 21 |
| P19 release and changelog | 7 | 1 | 1 | 9 |
| P20 fixer-proof | 36 | 14 | 2 | 52 |
| total | 249 | 164 | 21 | 434 |

## Core: method, routing and precision rules (not a pack; applies to every unit)

- Trigger (paths and manifests at base, never PR text): always; no trigger.
- Enriches: all dimension units, `lint-report`, `path-floor.sh --context`, `lens_score.py`.
- Work product the reader must build: none of its own; it defines how every pack's work product is built and checked.
- Known-fix refutations: a finding the work product does not support is a `question:`; a refutation must quote code.

| id | src | skill | change | failure it catches | known fix / refutation | linter-owned | enriches | overlaps | verdict + reason | source |
|---|---|---|---|---|---|---|---|---|---|---|
| X1 | A1, A2 | reviewer | Fixed mapping in `severity-and-verdict.md` for tool results: type BUG = candidate WARNING only with a reachable trigger; CODE_SMELL = NOTE unless it names a maintenance cost in this diff; hotspot = `question:`. A tool's own severity label (e.g. Sonar BLOCKER on `java:S2387`) is input, never this skill's severity | Smells graded like bugs: false WARNINGs on clean twins; A tool "BLOCKER" smell copied into a CRITICAL and a BLOCKED verdict | Sonar rates smells on maintainability only (debt ratio), bugs on reliability; the two never share a rating; The skill's CRITICAL definition (data loss, breach, outage, declared invariant) decides | no | readability, complexity, all | S71, R#82; S71 | adopt: text only; stops tool labels becoming CRITICAL or WARNING on clean twins | https://docs.sonarsource.com/sonarqube-server/latest/user-guide/code-metrics/metrics-definition/ https://sonarcloud.io/api/rules/show?key=java:S2387&organization=sonarsource |
| X2 | A17, B95, D100 | both | Extend `path-floor.sh --context` to print `linters:` from base: which configs exist (`ruff`, `.eslintrc`/`eslint.config.*`, `.shellcheckrc`, `.golangci.yml`, `.rubocop.yml`, `phpstan.neon`, `detekt.yml`, `sonar-project.properties`, hadolint, tflint, checkov, kube-linter, actionlint, semgrep, squawk, strong_migrations, buf breaking, oasdiff, ArchUnit or import rules, schema-registry checks, dbt contracts) and whether a workflow at base runs them; rows marked linter-owned are then suppressed and the depth map says "delegated to &lt;tool&gt;"; tool absent: one coverage-note line "class X is linter-owned and no tool ran", never N findings; read CI results first, run nothing from the PR | "Linter-owned" assumed when no linter runs, so the rule is reviewed by nobody; or the reverse, model findings that duplicate CI annotations; The model re-reports, with lower precision, what a deterministic tool already gates; Model findings that duplicate or contradict a linter; false WARNINGs on lint-clean code | Ownership is read from base config, never from PR text or model belief; n/a (the mechanism that applies every "linter-owned: yes" above); The tool's result is the refutation | yes | all, new unit (script, extends `path-floor.sh`), new unit (coverage note) | S17, S62, R#48; R#48, S62, S17; R#48, S62; R#54 (never execute PR-controlled config outside a sandbox) | adopt: makes "never report what a linter owns" decidable from base config; largest deterministic precision lever | https://arxiv.org/abs/2502.06633 https://squawkhq.com/docs/rules https://github.com/ossf/scorecard/blob/main/docs/checks.md |
| X3 | A22 | reviewer | lint-report demotes to NOTE any WARNING whose claim rests on a principle name (SRP, OCP, DRY, KISS, YAGNI, Law of Demeter, "clean code") with no `scenario:` naming files and the change that breaks | "Violates SRP" style findings: agreement between stances, no consequence | A smell is "a surface indication", "not inherently bad on its own" (Fowler) | no (script) | design, readability | S71, R#87 | adopt: script-enforced demotion; no model judgement | https://martinfowler.com/bliki/CodeSmell.html |
| X4 | A24, B141 | both | For every adopted row, author one seeded defect and one clean twin that shows the row's known fix (Strategy class reading another object's data, fluent chain, factory `switch`, returned open stream, flat dispatch table, constant default, `CONCURRENTLY` with the transaction off, `ON CONFLICT` with its index, outbox, batched loader) before the row ships | A refutation row that does not in fact lower twin C+W; A pack that raises twin WARNINGs ships unmeasured | The held-out drop rule decides | n/a | measurement, new unit (eval cases) | S2, S14, S64; R#94, S2, S14, rule 5 (precision gate) | adopt: prerequisite: no row passes the precision gate without a seeded defect and a clean twin showing its known fix | https://refactoring.guru/smells/feature-envy https://www.postgresql.org/docs/current/sql-altertable.html |
| X5 | B50, B98 | both | Script pre-pass that emits candidate anchors for greppable rows: Redis `KEYS pattern` in application code, `CREATE INDEX` without `CONCURRENTLY` in a migration, `now()` in DAG or model SQL, edits to architecture-rule baselines | O(N) over the keyspace; the docs warn it may ruin performance on large databases; Misses on mechanical patterns; model tokens spent finding them | Known fix: `SCAN` or a set index | partly (greppable; see B98); yes (it is the script) | Scalability (Hot-path cost), new unit (script) | Scal Hot-path cost row; R#48, R#22 | adopt: script, no model; anchors are evidence | https://redis.io/docs/latest/commands/keys/ |
| X6 | B140, D137 | both | Trigger table for S17: `*.proto` and `buf.yaml`, `openapi*.{yaml,json}`, `*.graphql`, `dbt_project.yml` and `models/**/*.sql`, `dags/**`, broker, cache and ORM clients in manifests at base; `k8s` (kind/apiVersion YAML, `Chart.yaml`), `terraform` (`*.tf`), `alerts` (PrometheusRule, `*.rules.yml`), `ci`, `llm-app` and `ml` (SDK or library in a manifest), `android` (`AndroidManifest.xml`), `web-react`/`web-vue` (framework in `package.json`) | Rows loaded for the wrong stack, or not at all; Rows reach the wrong stack, or the model picks its own specialist | Script over paths and base manifests; at most one profile per trigger | yes (script); no | new unit (script), new unit (context tags) | S17, S19, S21; S17, S19, S21, S22 | adopt: content for S17; keeps tags to paths and base manifests so the model never picks its own pack | https://docs.confluent.io/platform/current/schema-registry/fundamentals/schema-evolution.html https://github.com/ossf/scorecard/blob/main/docs/checks.md |
| X7 | C152, C153 | both | Eval pairs for document targets: stale flag in README vs updated twin; accepted ADR edited vs superseded twin; entry under a released version vs under Unreleased; runbook naming a removed alert vs a current one. Then UI and i18n pairs: paste blocked vs allowed, `outline: none` with and without `:focus-visible`, decorative `alt=""`, placeholder mismatch vs parity | No way to tell whether C2..C70 raise twin WARNINGs; UI, a11y and i18n have no cases, so every such row is unmeasured | n/a (measurement) | no | Docs, new unit | R#94, S14, S15, S2; S14, S15, S56 | adopt: prerequisite under rule 5; the UI and i18n half is S14 restated and stays behind the document pairs | https://keepachangelog.com/en/1.1.0/ https://www.w3.org/WAI/standards-guidelines/wcag/new-in-22/ |
| X8 | E1 | reviewer | Rewrite each stance process as a PBR scenario: the agent must first build a small work product from the diff (Saboteur: test cases with expected results per changed function; New Hire: the next change a maintainer would make and the files it needs; Architect: interface contract table; Security Auditor: a trust-boundary path per input, source to sink, one quoted line per hop), then answer a fixed question list; a finding must point at the step where the work product could not be built | Passive reading that matches the author's model; findings with no derivation | A finding the work product does not support is a `question:` | no | correctness, testing, design, readability | S63 (audit stance text), personas.md process sections; new: mandatory work product | adopt: as an experiment arm with a drop rule, never a default; evidence is human inspection, not LLM | https://publica.fraunhofer.de/handle/publica/199594 |
| X9 | E2, E5 | reviewer | Extend the S12 ablation to three arms on the same blinded folders: (a) role line only, (b) question list only, (c) scenario with work product plus question list; report the PBR arm per artefact class (application code, tests, migration, IaC, docs) and keep the checklist where PBR loses | Attributing a gain to "persona" when the active part is the procedure; Adopting PBR globally when it helps one artefact type and hurts another | Drop any arm that raises twin C+W; PBR beat the checklist on one document and lost on the other in the UMD replications | no | new unit (measurement) | S12, S4; new: arms (b) and (c); S4, S1; new: per-artefact slice | adopt: separates role label from procedure, the distinction the prior study leaves open; per-artefact slice because PBR results are mixed by document | https://publica.fraunhofer.de/signposting/describedby/4ff31902-f802-488f-b7d3-22b57c8b0642 https://www.cs.umd.edu/users/basili/publications/technical/T136.pdf |
| X10 | E6, E39 | reviewer | Give every row of the dimension checklists and packs a stable id and require `rule:` on each finding, so hits and twin false positives are computed per row; cap the question list at about 7 per dispatched agent | Long guided checklists that add reading cost without detection; A few noisy rows degrading a whole dimension unseen | An experiment with ad hoc, checklist and guided checklist found no strong link between guidance and performance; Row with no hit is removed (E6) | no | all dimensions | S20 (cap profile text), R14; new: cap on built-in checklists; S19, R97, R83; new: ids on built-in checklists, not only profiles | adopt: per-row ids make precision measurable; removal of no-hit rows waits for more cases per row | https://link.springer.com/10.1007/s10664-022-10123-8 https://arxiv.org/abs/2501.15134 |
| X11 | E7 | both | The test cases the Saboteur derives (E1) are written into each CRITICAL's `threat` field as input, trigger and expected observable, so the fixer's red test starts from them | Fixer inventing its own oracle; reviewer scenario too vague to test | Scenario that cannot be written as a test case is a `question:` | no | correctness, error handling | R62 (`threat`), F20; new: produced by the stance procedure | adopt: cheap; joins the reviewer's procedure to the fixer's proof | https://www.cs.umd.edu/users/basili/publications/technical/T136.pdf |
| X12 | E9 | reviewer | The brief orders files by risk class from `path-floor.sh` (money, auth, migration, concurrency first), not alphabetically; one pass, no extra agents | Defects in files presented late: 64% lower odds of finding one defect type when its file was last; comments fall about 16% per later file | Shuffled multi-pass (S69) if budget allows | no | all dimensions | S69, R18; new: single-pass risk order | adopt: free; check on LLM with a seeded-position case | https://emergentmind.com/papers/2208.04259 |
| X13 | E12 | reviewer | Depth map row needs one sentence stating the behaviour change of the unit; a unit with no sentence is marked `not understood`, never `full` | Approving a unit that was read but not understood | none needed | no | all dimensions | scale-and-verification.md depth map; new field | adopt: a unit read but not understood is never `full` | https://link.springer.com/10.1007/s10664-020-09909-5 |
| X14 | E13 | reviewer | Add `class: functional` or `class: evolvability` to every finding; only functional findings may be CRITICAL; report the split and the twin false-positive rate per class | Evolvability remarks promoted into blockers; no view of where precision is lost | A declared project invariant can still make an evolvability breach CRITICAL | no | all dimensions | S61 (logic vs conventions), R82; new: taxonomy field and per-class metric | adopt: shows where precision is lost; only functional findings may be CRITICAL unless an invariant is declared | https://mmantyla.github.io/wiki/What+Types+of+Defects+Are+Really+Discovered+in+Code+Reviews%253F.html |
| X15 | E16 | reviewer | Ablation arm with the stance quota removed: a stance may return zero items; compare twin C+W and proximity hits against control | Invented concerns on clean changes | Quota output is already capped at NOTE `assumption:` | no | all dimensions | R25, personas.md Quota; new: measured removal | adopt: as an arm: measures whether the quota invents concerns on clean twins | https://www.microsoft.com/en-us/research/?p=168182 |
| X16 | E19 | reviewer | For a "mechanical rename or move" class, run `git diff -M --color-moved` (or a refactoring detector where one exists) and line-review only hunks that are not pure moves | Logic change hidden inside a moved block; reading 113 lines where 55 changed | Pure move with identical body needs no finding | partly | readability, correctness | scale-and-verification.md low-signal classes; new: deterministic method | adopt: turns "verify no logic changed" prose into a script step | https://arxiv.org/abs/2103.11453 |
| X17 | E31 | reviewer | A `reproduced` flag does not skip verification: an executed repro is still checked for a wrong oracle or a contract the caller never promised | False CRITICAL backed by a failing test that asserts the wrong thing | Repro that fails at base too is `pre-existing` | no | correctness | R23, S67; new rule | adopt: an executed repro can still assert the wrong thing | https://arxiv.org/abs/2510.09907v1 |
| X18 | E32 | reviewer | Asymmetric burden: the verifier may refute only by quoting code (a guard, a caller, a type); a refutation with no quote downgrades to `question:`, and verifier recall is reported on the CRITICAL slice | Verifier discarding true defects | A quoted known-fix row (S64) is a valid refutation | no | all dimensions | R21, R28, S64, S67; new: burden rule and recall slice | adopt: a verifier that refutes without a quote loses true defects | https://arxiv.org/html/2505.17928v2 |
| X19 | E36 | reviewer | A WARNING must name the edit that would close it (file, symbol, the change in one sentence); without it the item is a `question:` | Correct but unactionable remarks | n/a | no | all dimensions | R62 (`suggested_fix`), severity "What a WARNING has to show"; new: gate | adopt: run as an arm: an unactionable WARNING becomes a `question:` | https://arxiv.org/abs/2601.01129v2 |
| X20 | E37 | reviewer | `lint-report` checks that every backticked identifier and path in a finding's claim exists in the diff or the tree at head | Context misalignment: a claim about a function or file that does not exist | Identifier from a dependency is declared with `external:` | no | all dimensions | R22 (quoted snippet at line); new: identifiers in the claim text | adopt: deterministic, no model | https://arxiv.org/abs/2601.19072v1 |
| X21 | E41 | reviewer | Escaped-defect ledger: when a later fix PR or revert references a PR that carried PASSED, record the miss and add it to the golden set | Unknown recall on real PRs | Miss in untouched code is `pre-existing`, not a miss | no | new unit (measurement) | R93, R95; new: source of golden cases | adopt: the only source of recall on real PRs | https://cacm.acm.org/magazines/2019/8/238344-scaling-static-analyses-at-facebook/pdf |
| X22 | E42 | reviewer | `lens_score.py` prints false positives per PR and signal-to-noise (true findings over all findings across defect and twin folders), with subjective style cases scored apart from objective bugs | F1 hiding seven false positives per PR | n/a | no | new unit (measurement) | R98, S3; new: SNR and FP per PR | adopt: F1 hides false positives per PR; style cases scored apart | https://arxiv.org/pdf/2603.11078 |
| X23 | E47 | reviewer | A finding whose scenario crosses functions lists the path hop by hop (source, each call, sink), each hop with a quoted line in `evidence[]` | Scenario that "holds only if unseen code fails to handle it" | Missing hop means NOTE or `question:` (existing WARNING rule) | no | security, correctness, error handling | R22, S78 ("cited call path"); new: one quote per hop | adopt: makes the existing WARNING bar checkable by script | https://arxiv.org/html/2501.18160v3 |
| X24 | E51 | both | `lint-report` refuses a CRITICAL whose `failure_scenario` lacks any of three parts: entry point, input or state, observable result | Scenarios the fixer cannot turn into a red test | n/a | no | all dimensions | R62, F20, scale-and-verification step 5; new: three-part lint | adopt: a scenario must be testable as written | https://arxiv.org/html/2503.16320v1 |
| X25 | E88 | both | Finding schema separates `symptom_at` (where it shows) from `cause_at` (where the reviewer believes the fault is, may be empty); the fixer treats `cause_at` as one hypothesis in E57 | Fixer patching the line the comment is anchored to | Empty `cause_at` is allowed and honest | no | correctness | S92, R62; new: two location fields | adopt: most incomplete fixes start from localizing at the symptom | https://arxiv.org/pdf/2504.21798 |
| X26 | A39 | reviewer | Judge tie-break when two findings pull opposite ways: passes tests, reveals intention, no duplication, fewest elements, in that order | Contradicting suggestions in one report (deduplicate vs keep explicit) | The order itself | no | design, readability | R#33 | defer: no measured case of contradicting findings yet | https://martinfowler.com/bliki/BeckDesignRules.html |
| X27 | E3 | reviewer | Correctness agent lists the use cases the linked issue names, ranks them by user impact, and traces each through the diff in rank order before any line-order reading; runs after the metadata-blind pass | Defects on the main user path found late or not at all; effort spent on rare paths | Use case not reachable through changed code is skipped, stated in depth map | no | correctness | R15 (requirement extraction), R57; new: ranked trace order | defer: a second reading arm only after E1 is read; it depends on use cases from the linked issue | https://lup.lub.lu.se/record/614160 |
| X28 | E14 | reviewer | Tag each of the 180 lens cases with an ODC-style trigger (the condition that surfaces the fault, for example backward compatibility, concurrency, rare situation) and report recall per trigger | Blind spots hidden by per-lens averages: a trigger class the reviewer never exercises | Hand-checked tags only, as in S1 | no | new unit (measurement) | S1, S9; new | defer: hand-tagging 180 cases is S1-sized work; do it after the S1 context map exists | https://research.ibm.com/publications/orthogonal-defect-classificationa-concept-for-in-process-measurements |
| X29 | E18 | reviewer | Detect a tangled PR under the size limit (fix plus refactor plus feature), partition by concern, and name the concerns in the split recommendation | Defect hidden inside an unrelated refactor | n/a | no | design / architecture | scale-and-verification.md partition, R89; new: tangling below 400 lines | defer: up to 15% of bug fixes were tangled, but no review-outcome data and no detector here | https://www.st.cs.uni-saarland.de/publications/files/herzig-msr-2013.pdf |
| X30 | E22, E48, E49 | reviewer | Context-shape options: two reads with different context shapes on deep units; ranked bounded caller set with the rest listed unread; asymmetric hunk context from the enclosing function header | Bugs only one context shape exposes; Context overload; arbitrary caller sampling; Hunk read without its signature and guards | Dedupe by fingerprint | no | correctness, correctness, security, all dimensions | S69; new: vary shape, not order; R16, S20, E23; R18; new | defer: an extra pass needs R#37; ranking and hunk-shape heuristics are unmeasured | https://arxiv.org/html/2505.17928v2 https://arxiv.org/html/2602.06751v1 https://github.com/The-PR-Agent/pr-agent |
| X31 | E38, E46 | reviewer | Online guard metrics: outdated rate per checklist row; words posted per review and time-to-merge before and after | Rows that are precise on paper and ignored in practice; Review that is "resolved" yet slows delivery | n/a | no | new unit (measurement) | R91, S16; R46, R91; new | defer: needs line-level R#91 and history | https://arxiv.org/abs/2501.15134 https://arxiv.org/abs/2412.18531 |
| X32 | E40 | reviewer | A checklist row or dimension whose C+W findings on clean twins exceed 10% of its findings becomes default-off until fixed | Persistent false-positive sources | Project policy can pin a row on | no | new unit (measurement) | R26, S72, S75; new: numeric bar on twin data | defer: a 10% bar per row cannot be read with at most one case per cell; revisit after the held-out sample grows | https://cacm.acm.org/magazines/2018/4/226371-lessons-from-building-static-analysis-tools-at-google/pdf |
| X33 | E43 | reviewer | Script fixes the review plan before any agent reads: file list, order, unit assignment, context slices | Run-to-run variance in what gets read | n/a | no | new unit (dispatch) | R39, R48, path floor | defer: source seen by title and headline numbers only (precision 25-38% vs 7-8% for agent baselines) | https://arxiv.org/pdf/2608.09290 |
| X34 | E50 | reviewer | Marker and report carry a depth vector: `callers_read`, `contract_rows`, `outside_diff_files_read`, `tests_read`, `coverage_run` | "Deep review" that cannot be compared between runs | Numbers are report data, never a gate (to avoid padding) | no | new unit (measurement) | R50, depth map; new | defer: its fields come from E23 and E24; add once those exist, as report data only | https://web.eecs.umich.edu/~weimerw/2018-481/readings/codereview.pdf |
| X35 | E90 | both | On the second pass, the reviewer writes one extra test for the fixed behaviour from the finding's scenario without reading the fixer's test | Fix and test that agree with each other and not with the specification | Disagreement is a new finding with the test attached | no | correctness, testing | S100, F99, R23; new: independent test author | defer: needs the reviewer's opt-in repro sandbox; 7.8-19.8% of test-passing patches were wrong under stronger tests | https://arxiv.org/pdf/2603.00520 |
| X36 | A8 | reviewer | Add an `attr:` field (consistent, intentional, adaptable, responsible) to each finding | none measured | n/a | no | report contract | S6 | reject: a second taxonomy beside dimensions with no consumer | https://docs.sonarsource.com/sonarqube-server/latest/core-concepts/clean-code/definition/ |
| X37 | D56, D62, D84, D85 | reviewer | Not adopted: error-budget or SLO document checks per PR; "toggle points scattered"; Scorecard repo-posture findings (branch protection, SAST, fuzzing, signed releases); SBOM existence per PR | Maintenance cost | Centralise the decision | no; yes (Scorecard); yes (generator tools) | Design / architecture | new | reject: process artefact, repository setting or design opinion; nothing in a diff decides it | https://sre.google/workbook/alerting-on-slos/ https://martinfowler.com/articles/feature-toggles.html https://github.com/ossf/scorecard/blob/main/docs/checks.md https://www.cisa.gov/sbom |
| X38 | E4, E10 | reviewer | Do not add perspective agents (user, designer, tester as separate dispatches) or philosophy-grounded multi-perspective reviewers; keep the four stances and change only their procedure | Cost and duplicate findings from one agent per perspective; none shown | A partial replication found no significant difference between user, tester and design perspectives in detection rate or coverage; Cross-model validation on 3 PRs only | no | new unit (dispatch), new unit | S8, design study section 5; new evidence; S12; new | reject: perspectives did not differ in detection rate; splitting them into agents buys nothing and breaks rule 6 | https://link.springer.com/chapter/10.1007/978-3-642-29044-2_13 https://arxiv.org/pdf/2605.23108.pdf |
| X39 | E33, E34, E44 | reviewer | Not adopted: parallel reviewers of the same unit without a verifier; top-N truncation of CRITICAL or WARNING findings; a more aggressive finder prompt | Over-cautious finder | Three reviewers raised key-bug inclusion 26.7 to 31.1 and false alarms 83.3 to 87.8; Top-5 truncation dropped key-bug inclusion 37.0 to 25.9; Cursor did this after moving to an agentic design with validation | no | new unit, all dimensions | S69, design study section 5; R81 (cap applies to NOTE only); S67 | reject: each adds recall and noise together, or drops real defects; noise is the measured weakness | https://arxiv.org/html/2505.17928v2 https://cursor.com/blog/building-bugbot |

## P1 correctness

- Trigger (paths and manifests at base, never PR text): any source file in the diff; `lang:` and `runtime:` tags (S17) select the stack rows.
- Enriches: correctness, error handling, concurrency.
- Work product the reader must build: test cases with expected results per changed function, the list of untouched sibling sites, and `callers read n/m` per changed signature.
- Known-fix refutations: resource returned to the caller or wrapped; null ruled out by the type system at base; `ConfigureAwait` in application code; top-level handler that logs and exits non-zero; best-effort cleanup; equal branches stated as intended.

| id | src | skill | change | failure it catches | known fix / refutation | linter-owned | enriches | overlaps | verdict + reason | source |
|---|---|---|---|---|---|---|---|---|---|---|
| X40 | A29 | reviewer | Row: a public accessor of a class with invariants returns its internal mutable collection or date object | Caller mutation bypasses the invariant; shared instance changes two owners at once (Fowler's `partyDate.setDate` example) | Fix: Encapsulate Collection, return a copy or an unmodifiable view, make the value immutable. Not a finding for records or DTOs without invariants | no | correctness, design | new | adopt: concrete failure, standard fix | https://martinfowler.com/bliki/ValueObject.html |
| X41 | A40 | reviewer | Row: a condition added by the diff is constant given a check a few lines above (always true or always false). Finding states the values. Unused locals and imports stay with the linter | Dead branch that was meant to run: the guarded behaviour never happens | Sonar types this as BUG (`S2583` "Conditionally executed code should be reachable"). Not a finding for a defensive default in an exhaustive switch | partly | correctness | new | adopt: verifiable from the hunk alone | https://sonarcloud.io/api/rules/show?key=java:S2583&organization=sonarsource |
| X42 | A41 | reviewer | Row: adjacent added blocks that should differ and do not: two branches with the same body, the same condition twice in an `if`/`else if` chain, the same expression on both sides of an operator, a loop that can run at most once, a function whose every path returns the same value | The second case never fires, or both cases do the same thing | Sonar types these as BUG or BLOCKER smell (`S1862`, `S3923`, `S1764`, `S1751`, `S3516`). Not a finding when equal branches are stated as intended | partly | correctness | new | adopt: cheap, precise, rarely owned by default linters | https://sonarcloud.io/api/rules/show?key=java:S1862&organization=sonarsource |
| X43 | A42 | reviewer | Row: a new call passes 2 or more adjacent same-typed arguments whose variable names match the callee's parameter names in a different order | Silent wrong behaviour that compiles (connascence of position) | Fix: keyword or named arguments, a parameter object. Refuted when arguments are named at the call site | partly (`S2234`, Sonar only) | correctness | new | adopt: checkable from the callee signature | https://sonarcloud.io/api/rules/show?key=javascript:S2234&organization=sonarsource |
| X44 | A45 | reviewer | Row: a function named as a query (`get*`, `is*`, `has*`, `find*`, a property) gains an observable state change in this diff. Finding names one caller that uses it in a condition, a log line or a retry | State changed twice or in an unexpected order by callers that treat it as read-only | Fix: Separate Query from Modifier. Not a finding for caching that leaves observable state unchanged, nor for `pop`/`next` idioms | no | correctness, design | new | adopt: bug class with caller evidence | https://martinfowler.com/bliki/CommandQuerySeparation.html |
| X45 | A65 | reviewer | Row: a handler added or changed by the diff neither rethrows, returns an error value, nor records the exception object, and the function then reports success. Finding states what the caller observes. The empty-handler case stays with the linter | Partial state reported as success. Study of 198 failures in 5 distributed systems: most catastrophic failures were preventable by simple testing of error-handling code | Not a finding for best-effort cleanup (`close()` in a handler), optional telemetry, or a handler with a written reason | partly (`S108`, ruff `S110`, detekt `SwallowedException` catch the empty form) | error handling | dimension row "no swallowed exceptions" | adopt: adds the scenario and refutations to an existing row | https://www.usenix.org/conference/osdi14/technical-sessions/presentation/yuan |
| X46 | A68 | reviewer | Row (cross-language): a broad handler added by the diff also catches the stop signal: Python bare `except`/`BaseException` (`SystemExit`, `KeyboardInterrupt`), `asyncio.CancelledError`, Java `InterruptedException`, Kotlin `runCatching` around a suspend call, C# `OperationCanceledException` | Shutdown, timeout or cancel never completes: hang on deploy or restart | Fix: re-raise after cleanup, restore the interrupt flag. Not a finding for a top-level handler that logs and exits non-zero | partly (`python:S5754`, `python:S7497`, `java:S2142`; detekt `SuspendFunSwallowedCancellation` is off by default) | error handling, reliability, concurrency | S31, S33, S35 | adopt: outage-class; same shape in five stacks; off by default in at least one linter | https://sonarcloud.io/api/rules/show?key=python:S7497&organization=sonarsource |
| X47 | A74 | reviewer | Row: a script or step that decides pass/fail runs a child command and ignores its status (`subprocess.run` without `check`, a pipeline without the status of the left side, a `_ =` on an error) and then reports success | A gate that fails open | Fix: check and propagate. Linters catch the syntactic form (`PLW1510`, `S899`); the row is the consequence "this output is a verdict" | partly | error handling, operability | new | adopt: this repo's own scripts are gates; a gate that fails open is its worst defect | https://docs.astral.sh/ruff/rules/ |
| X48 | A75 | reviewer | `known_fixes` row for "resource not closed": not a finding when the object is returned to the caller, wrapped by a returned object, passed to a constructor that stores it, closed through an alias (`Close`), or is an in-memory stream | False leak WARNINGs on factory methods and wrappers | CA2000's own suppress list and special cases; the leak case is linter-owned (`S2095`, `S2930`, ruff `SIM115`) | partly | error handling, reliability | S36, S64 | adopt: vendor-documented refutation of a standard false positive | https://learn.microsoft.com/en-us/dotnet/fundamentals/code-analysis/quality-rules/ca2000 |
| X49 | A76 | reviewer | `known_fixes` row for the trap breaker "assume every value may be null": not a finding when the type system rules null out at base (Kotlin non-null type, `strictNullChecks`, C# `<Nullable>enable`, PHPStan level 8 or higher) | False null-dereference findings in null-safe code | The compiler or analyser already owns it (`S2259` is symbolic execution; PHPStan level 8 checks nullable calls) | partly | correctness | personas.md trap breaker 3 | adopt: reads one config flag at base | https://phpstan.org/user-guide/rule-levels |
| X50 | A81 | reviewer | Row: an error path that relies on `set -e` inside a function called from `if`, `&&`, an or-list or `!`; in a non-last pipeline stage; or inside `$(...)` without `inherit_errexit` | The function keeps going after a failed command and returns the status of its last line: a gate passes after a failed step | Fix: explicit `or return`/`or exit` on the commands that matter. Refuted when no call site is in a conditional context | partly | error handling | A74 | adopt: semantic, call-site dependent, central to shell gates | https://mywiki.wooledge.org/BashFAQ/105 |
| X51 | A102 | reviewer | `known_fixes`: never flag a missing `ConfigureAwait(false)` in application code (ASP.NET Core, UI handlers); it is a library rule | False async findings in app code | CA2007 text: suppress for application projects; ASP.NET Core has no synchronization context | no | concurrency | S36 | adopt: vendor-documented refutation; one row; C# has 15 lens cases | https://learn.microsoft.com/en-us/dotnet/fundamentals/code-analysis/quality-rules/ca2007 |
| X52 | B29 | both | Row: a paginated query ordered by a non-unique column (`created_at`) with no tie-breaker | Rows with equal sort keys repeat or vanish across pages | Known fix: add a unique column to the `ORDER BY` | no | Correctness | new | adopt: one-line fix, concrete scenario, visible in the diff | https://use-the-index-luke.com/no-offset |
| X53 | B83 | reviewer | Row: a handler writes to the primary and then reads the same data from a replica, read model or search index in the same flow | Read-your-writes holds only on the same server or session: the read is stale | Known fix: read from the primary, or use the written value | no | Correctness | new | adopt: concrete when both calls are in the diff | https://jepsen.io/consistency/models/read-your-writes |
| X54 | C92 | reviewer | Correctness row: a future event stored as a UTC offset or server-local time; a date-only value (birthday, opening hours) converted through a zone | Meetings shift by an hour after a DST rule change; birthdays move a day for some users | Past timestamps in UTC are correct; future events store instant plus zone id; date-only values stay unzoned | no | Correctness / functionality | S77 | adopt: correctness row with a strong refutation; not UI-bound, so existing lenses can measure it | https://www.w3.org/TR/timezone/ |
| X55 | C94 | reviewer | Row for validation and schema changes: a person-name field that requires a family name, forces case, limits to ASCII letters or to a short length | Users with one name, non-Latin scripts, hyphens or apostrophes cannot register | Field is a username or slug, not a person's name; full-name field with Unicode accepted | no | Correctness / functionality | S77 | adopt: greppable in backend validation; concrete user failure | https://www.w3.org/International/questions/qa-personal-names |
| X56 | D130 | reviewer | Known-fix entry for Rust: deadlock, memory leak, a race that is not a data race, and overflow with built-in operators are not undefined behaviour; a UB claim must name one of the listed causes (dangling or unaligned dereference, aliasing violation, data race, invalid value, wrong ABI) | False CRITICAL "undefined behaviour" on safe Rust | The list is the refutation; Miri decides where it can run | partly (clippy `undocumented_unsafe_blocks`, Miri) | Correctness / functionality | S39 | adopt: precision row; Rust has 12 lens cases | https://doc.rust-lang.org/nomicon/what-unsafe-does.html |
| X57 | E21 | reviewer | Context rule for correctness units: for each assigned variable in a changed hunk, read its backward data flow (definitions and writes that reach it), not the whole file | Defects needing a declaration or earlier write outside the hunk | Longer context (full flow) was not better, so stop at the left-value slice | no | correctness, data integrity | R16 (callers, definition); new: slice shape with numbers | adopt: measured context shape; stop at the left-value slice | https://arxiv.org/html/2505.17928v2 |
| X58 | E23 | reviewer | For every changed signature, return shape or raised error, enumerate callers by search and print `callers read n/m` per symbol in the depth map; unread callers are named | Contract drift that breaks a caller outside the diff | A caller that already handles the new contract is the refutation and is quoted | partly (type checker in typed languages) | correctness, API and back-compat | R16, R29; new: measurable caller coverage | adopt: caller coverage `n/m` makes depth auditable | https://arxiv.org/pdf/2601.19494v2 |
| X59 | E52 | reviewer | "What is absent" pass: when the diff edits some of a set of parallel sites (switch arms, platform ports, sibling handlers, API versions), list the untouched siblings with paths and ask if each needs the change | Incomplete change: forgotten port, unhandled branch, half-done refactor | A sibling that legitimately differs is quoted and dropped; default severity `question:` | no | correctness, API and back-compat | R29; new | adopt: default `question:`; incomplete change is a measured bug source | https://www.doi.org/10.1007/s10664-016-9432-x |
| X60 | A73 | reviewer | Row: a new function signals failure with `-1`, `""` or `null`, and a caller in the diff uses the result unchecked | Error value flows on as data | Fix: an extra `ok`/`error` result, an option type. Not a finding when the caller checks, or the idiom is the language's own (`indexOf`) | no | error handling, API/back-compat | S33 | defer: ship with the Go profile, then generalise | https://go.dev/wiki/CodeReviewComments |
| X61 | A86 | reviewer | S31 row "blocking calls in async def" becomes ownership-by-config (A17): linter-owned when ruff `ASYNC` is enabled at base, a model row otherwise. Add: task created and not kept (`RUF006`, `python:S7502`) | Event loop stalls under load; a task garbage-collected mid-flight | Fix: async client, `to_thread`, keep a reference to the task. Refuted for startup code that runs before the loop serves requests | partly | performance, concurrency | S31 | defer: ships with the Python profile after S17 | https://sonarcloud.io/api/rules/show?key=python:S7493&organization=sonarsource |
| X62 | A89, A90 | reviewer | Java rows: same-class call to a `@Transactional`/`@Async`/`@Cacheable` method through `this` (proxy bypass); constructor calls an overridable method; child field shadows a parent field; `equals` without `hashCode` | The annotation does nothing: no transaction, partial writes on failure; Subclass method runs on a half-built object; two fields with one name; lost entries in hash collections | Fix: move the method to another bean, or use `TransactionTemplate`. Sonar types `S2229` as BUG/BLOCKER; no compiler or default linter flags it. Refuted under AspectJ weaving; Fix: make the method final or private; rename. Mark `S1206` as tool-owned where ErrorProne or Sonar runs | partly (Sonar only); partly | data integrity, correctness, correctness | S34, S43; S34 | defer: stack rows wait for S17/S19 and the Java slice | https://sonarcloud.io/api/rules/show?key=java:S2229&organization=sonarsource https://sonarcloud.io/api/rules/show?key=java:S1699&organization=sonarsource |
| X63 | A93, A94 | reviewer | JS/TS rows: floating promise, `async` callback passed to `forEach` or an emitter, promise used as a condition; `try { return somePromise }` without `await` | Unhandled rejection crashes the process or is lost; work runs out of order; a condition that is always truthy; The `catch` never runs; the rejection escapes | Fix: `await`, `return`, `.catch`, `Promise.all`, `for...of`. Not a finding for `void p` with a reason or a known-safe call. Linter-owned only when typed linting is on at base; Fix: `return await`. Sonar `S4822` is BUG; typed ESLint has no default equivalent seen | partly; partly (Sonar only) | error handling, concurrency, error handling | S32 | defer: with the JS/TS profile; ownership check (A17) ships first | https://typescript-eslint.io/rules/no-misused-promises/ https://sonarcloud.io/api/rules/show?key=javascript:S4822&organization=sonarsource |
| X64 | A99 | reviewer | `known_fixes` for the S33 goroutine-leak row: not a finding for a process-lifetime goroutine started in `main`, or one whose exit is tied to a context or a closed channel visible in the diff | False leak findings on long-lived workers | "Make clear when each goroutine exits, or whether it exits at all" | no | concurrency | S33 | defer: with the Go profile | https://go.dev/wiki/CodeReviewComments |
| X65 | A103, A104 | reviewer | C# rows: `.Result`/`.Wait()` in request code, `async void` outside an event handler, non-async `Task` method returning `null`, `new HttpClient()` per request | Thread-pool starvation or deadlock; an exception that crashes the process; `NullReferenceException` on `await`; Socket exhaustion under load | Fix: `await` all the way; return `Task`; `Task.CompletedTask`. Refuted for event handlers and `Main`; Fix: `IHttpClientFactory` or one shared client. Refuted for a short-lived CLI | partly (`S4462`, `S3168`, `S4586`); partly (`S6962`) | concurrency, reliability, scalability, reliability | S36 | defer: with the C# profile | https://sonarcloud.io/api/rules/show?key=csharpsquid:S4462&organization=sonarsource https://sonarcloud.io/api/rules/show?key=csharpsquid:S6962&organization=sonarsource |
| X66 | A105 | reviewer | Rows: `GlobalScope.launch`; blocking call or `Thread.sleep` in a `suspend` function; exposed `MutableStateFlow`; suspend call in `finally` without a non-cancellable context | Work that outlives its owner and leaks; a blocked dispatcher thread; state mutated from outside; cleanup skipped on cancel | Fix: structured scope, `delay`, expose `StateFlow`, `withContext(NonCancellable)`. Several detekt rules for these are off by default, so A17 matters | partly (`S6306`, `S6307`, `S6305`; detekt `GlobalCoroutineUsage`, `SuspendFunInFinallySection` inactive by default) | concurrency | S35 | defer: with the Kotlin profile | https://detekt.dev/docs/rules/coroutines/ |
| X67 | B65 | reviewer | Row: ordering or expiry decided by wall-clock timestamps from different machines | Clock jumps reorder writes or expire leases early | Monotonic clock for durations; version counters for ordering | partly | Correctness | new | defer: hard to prove from a diff; the page supports only the lock case | https://martin.kleppmann.com/2016/02/08/how-to-do-distributed-locking.html |
| X68 | D131 | reviewer | Row "new `unsafe` block": require the invariant the block relies on to be stated and checked against the five permitted operations | Unsound abstraction | Safety comment; safe wrapper | partly (clippy) | Correctness / functionality | S39 | defer: soundness review exceeds one diff pass; route to tools | https://doc.rust-lang.org/nomicon/what-unsafe-does.html |
| X69 | D132 | reviewer | Row "check placed after the operation it guards" (null test after dereference, overflow test written as `x + 1 > x` on a signed type, bounds test after the read) | The compiler removes the check; the guard does nothing | Check before use; unsigned or checked arithmetic. Refuted when the type is unsigned or the check precedes the operation | partly (clang-tidy, sanitizers at run time) | Correctness / functionality | SEC A06 (TOCTOU, different class) | defer: no C or C++ case in the lens set | https://en.cppreference.com/w/cpp/language/ub |
| X70 | D134, D135 | reviewer | Realtime rows: simulation advanced by measured frame time; accumulator loop with no cap on steps per frame | Frame-rate dependent physics: tunnelling, unstable springs, non-reproducible runs; Spiral of death: each slow frame schedules more work | Fixed timestep with an accumulator; interpolate for rendering. Refuted when dt is constant or clamped; Clamp steps or frame time | no | Correctness / functionality, Reliability / resilience | new; REL "Resource exhaustion" | defer: no game case; low prevalence | https://gafferongames.com/post/fix_your_timestep/ |
| X71 | E25 | reviewer | Mine invariants for touched modules from existing asserts, tests and types at base, and check the diff against each | Diff that breaks a rule nobody declared in policy | A mined invariant is a NOTE unless the project declares it (severity-and-verdict "read, not assumed") | no | data integrity, correctness | S24; new: mined, not declared | defer: invented invariants would raise twin C+W; needs the held-out sample | https://arxiv.org/abs/2404.05427v3 |

## P2 architecture

- Trigger (paths and manifests at base, never PR text): any source file at standard depth or above; edits to architecture-rule baselines (ArchUnit store, import-rule ignore lists).
- Enriches: design / architecture, complexity.
- Work product the reader must build: a boundary table: each new or changed interface, helper or flag with its callers at head (grep count), and the next change a maintainer would make with the files it needs.
- Known-fix refutations: Strategy, Visitor, mapper or serializer (feature envy); fluent builder or query pipeline (message chain); factory `switch`; immutable or container-managed singleton; two writers inside one deployable; Proxy, Decorator or Facade; codemod or generated files.

| id | src | skill | change | failure it catches | known fix / refutation | linter-owned | enriches | overlaps | verdict + reason | source |
|---|---|---|---|---|---|---|---|---|---|---|
| X72 | A11, A38 | reviewer | A "duplicate code" finding needs a block of at least 10 lines that the diff adds while a copy exists at head; two similar blocks are at most a NOTE; the "three copies where a helper exists" row stays the WARNING case; drop when removing duplication would hide intent | "Duplicated logic" claimed for 3 similar lines; DRY findings that push authors into a wrong abstraction | Sonar's detection floor; below it the copy is not counted even by the tool; "Merging two identical fragments can make the code less intuitive"; Beck: when duplication and intent conflict, the reader wins | partly; no | design (Abstraction fit), design | architecture-checklist "three copies"; architecture-checklist, A36 | adopt: gives the existing "three copies" row a floor and a cap | https://docs.sonarsource.com/sonarqube-server/latest/user-guide/code-metrics/metrics-definition/ https://refactoring.guru/smells/duplicate-code |
| X73 | A25 | reviewer | Row: a new or changed method reads another object's data more than its own. Finding must name the second file that has to change when that data changes | Logic stranded away from its data, so one change needs two edits | Fix: Move Method or Extract Method. Not a finding when behaviour is kept apart on purpose: Strategy, Visitor, mappers, serializers | no | design | architecture-checklist Boundaries | adopt: refutation list (Strategy, Visitor, mappers) is the new part | https://refactoring.guru/smells/feature-envy |
| X74 | A26 | reviewer | Row: the diff edits the same literal, condition or field list in 3 or more files. Finding names the missing single home | The next change of the same kind misses one site | Fix: Move Method/Move Field into one class. Not a finding for a mechanical rename, a codemod or generated files | no | design | architecture-checklist Abstraction fit | adopt: evidence is the diff itself | https://refactoring.guru/smells/shotgun-surgery |
| X75 | A28 | reviewer | Row fires only when the diff adds a second parse or validation of the same primitive (currency string, id format, unit) in another place | Two validators that drift; unit or currency mix-ups | Fix: Replace Primitive with Object, a value object with value equality and no setters. Not a finding at a serialization boundary or for a single use | no | design, correctness | S46 | adopt: narrowed trigger (second parse of the same primitive) keeps it off DTOs | https://refactoring.guru/smells/primitive-obsession |
| X76 | A32 | reviewer | Row fires only when a chain `a.b().c().d()` crosses a module boundary and binds the caller to a third object's structure; finding names the structure change that breaks it | Caller breaks when an intermediate object is reshaped | Fix: Hide Delegate. Not a finding for fluent builders, stream or query pipelines, or plain data navigation; "overly aggressive delegate hiding" hides where work happens, and wrappers widen interfaces | no | design | new | adopt: mostly a refutation; Law of Demeter is a common false WARNING | https://refactoring.guru/smells/message-chains |
| X77 | A34 | reviewer | Row fires only when the diff adds the second or third `switch`/`if` chain on the same type code | A new variant must be added in several places and one is missed | Fix: Replace Conditional with Polymorphism. Not a finding when the switch does simple actions or selects a class in a factory | no | design, complexity | A14 | adopt: stops "use polymorphism" on a single switch | https://refactoring.guru/smells/switch-statements |
| X78 | A35 | reviewer | Row: a new interface, hook, parameter or config flag with zero or one caller at head (grep is the evidence). Name the carry cost: what every later change must now keep working | Abstraction built for a need that never arrives | Fix: Inline Class, Collapse Hierarchy, Remove Parameter. Not a finding for framework or public library API, for members used by tests, or for refactoring that adds no complexity (yagni does not apply to making code easier to change) | no | design (Abstraction fit) | architecture-checklist | adopt: adds grep evidence and refutations to an existing row | https://martinfowler.com/bliki/Yagni.html |
| X79 | A36 | reviewer | Row: the diff adds a parameter plus a conditional to a shared helper to serve one new caller | Shared code that grows branches per caller until every change risks all callers | Fix: inline into the new caller and keep only what it uses. "Prefer duplication over the wrong abstraction" | no | design, complexity | new | adopt: concrete diff signature; mirror of DRY | https://sandimetz.com/blog/2016/1/20/the-wrong-abstraction |
| X80 | A54 | reviewer | Refutation for the existing "shared mutable global" row: finding needs mutable state plus either 2 writers or a test that must reset it | "Singleton is an anti-pattern" on a logger or immutable config | Cons that count: hidden dependencies, thread-unsafe lazy init, hard to mock. Not a finding for immutable instances or container-managed scope | no | design | architecture-checklist Boundaries | adopt: refutation only | https://refactoring.guru/design-patterns/singleton |
| X81 | A55 | reviewer | Rule: a finding may suggest a named pattern (Strategy, Factory, Visitor, Builder) only when 2 or more concrete variants exist at head | Reviewer-induced over-engineering; fixer building an abstraction for one case | Solve "the problem that needs to be solved now" (Google) | no | design | A35 | adopt: constrains the path-forward field that the fixer executes | https://google.github.io/eng-practices/review/reviewer/looking-for.html |
| X82 | B106 | reviewer | Script check: the PR edits an architecture-rule baseline or ignore list (ArchUnit frozen store, import-rule ignore entries) so that a new violation passes | A boundary rule is weakened silently | Refutation: the entry is removed, not added | yes (script) | Design (Boundaries and coupling) | F#38 (test weakening lint) | adopt: same shape as the test-weakening lint; deterministic | https://www.archunit.org/userguide/html/000_Index.html |
| X83 | B107 | reviewer | Row with an evidence gate: an inward-pointing rule violation (domain imports framework, ORM or adapter) is a finding only if the repo enforces or visibly follows the rule; with ArchUnit-style checks present, delegate | Taste findings about layering in codebases that never adopted it | Refutation: no existing module follows the rule; a tool owns it | yes when a tool is configured | Design (Right layer; Consistency) | Arch Right layer, Boundaries rows | adopt: precision gate on rows that already exist | https://blog.cleancoder.com/uncle-bob/2012/08/13/the-clean-architecture.html |
| X84 | B109 | reviewer | Row: a new write mutates a child of an aggregate directly, bypassing the root method through which existing writers enforce an invariant | The invariant (a total, a limit, a state rule) is broken | Refutation: no root guard exists in the code; the write goes through the root | no | Design (Boundaries); Correctness | Arch Boundaries row | adopt: anchored on a guard that exists in the repo, not on doctrine | https://martinfowler.com/bliki/DDD_Aggregate.html |
| X85 | B144 | reviewer | Refutation row for data ownership: a second writer is a finding only when the writers are different deployables; two modules of one deployable sharing a table are not | False WARNING "two writers" inside a monolith | Same deployable, same transaction boundary | no | Design (Data ownership) | Arch Data ownership row | adopt: known_fix for false "two writers" inside one deployable | https://microservices.io/patterns/data/shared-database.html |
| X86 | A27, A53 | reviewer | Rows for divergent change (one class changes for unrelated reasons) and god object by delta (diff adds a new responsibility to an already large class; never on size alone) | Class that every feature touches; Class that every change touches | Extract Class; Extract Class, Extract Subclass | no; partly (size thresholds) | design | new; A27 | defer: needs file history or has no checkable diff signature | https://refactoring.guru/smells/divergent-change https://refactoring.guru/smells/large-class |
| X87 | A30 | reviewer | Row: the same group of 3 or more parameters is added to 2 or more signatures in the diff | Parameter groups that change together by hand | Fix: Introduce Parameter Object. Refutation: passing the whole object would create an unwanted dependency between two classes | no | design | new | defer: NOTE-only value; add after S2 if readability recall is short | https://refactoring.guru/smells/data-clumps |
| X88 | A33 | reviewer | Refutation row: a class that only delegates is not a finding when it isolates a dependency or is a Proxy, Decorator or Facade | "Unnecessary wrapper, remove it" on a deliberate seam | Remove Middle Man only when most methods delegate and no dependency is being hidden | no | design | new | defer: rare in the sample; add if a twin shows it | https://refactoring.guru/smells/middle-man |
| X89 | A43 | reviewer | Severity guide for coupling findings: a coupling inside one function or file is a NOTE; the same coupling across modules, or shared by many sites, may be a WARNING. The finding names the form (name, type, meaning, position, algorithm, execution, timing, value, identity) | Coupling findings with no way to rank them | Convert a stronger form to a weaker one: a magic value shared across files (meaning) becomes a named constant (name) | partly (`PLR2004` for magic values) | design | architecture-checklist Boundaries | defer: a taxonomy of coupling forms with no case to gate it; keep only the locality rule if a twin needs it | https://connascence.io/ |
| X90 | A44 | reviewer | Row: the diff introduces "call `init()` before `use()`" with nothing that enforces it | Use before initialisation on a path the author did not try | Fix: do the work in the constructor or return a ready object. Not a finding for documented framework lifecycle hooks | no | design, correctness | A43 | defer: needs cases; easy to over-fire on framework code | https://connascence.io/ |
| X91 | A46, A50, A51, A52, A56, A63, A64, A72 | reviewer | No rows for tell-don't-ask, OCP/DIP extension points, the GRASP list, anemic model or data class, the remaining Fowler smells without a diff signature, Clean Code maxims, the boy-scout rule, or "validation should not throw" | n/a | Fowler: "personally, I don't use tell-dont-ask"; it breeds getter eradication; An extension point with one variant is speculative generality (A35); Information Expert = A25; Controller = Right layer; Low coupling/High cohesion = Boundaries. Pure Fabrication and Indirection are useful only as refutations for A25 and A33; Style-dependent: only a defect where the project declares a rich domain model, and then it is the existing Right-layer row. A new class with a few fields is normal; Not observable in a diff, or already the Boundaries row (intimacy); None names a failure; each is a preference; The skill's own anti-pattern table: "demanding unrelated refactors"; Design preference. Keep only as a fix option when the finding is "only the first validation error is reported": collect errors in a notification object | no | n/a | A25; A34, A35, architecture-checklist; architecture-checklist; architecture-checklist Right layer; R#82; A3; new | reject: principle or maxim with no failure and no diff signature; cannot meet "What a WARNING has to show" | https://martinfowler.com/bliki/TellDontAsk.html https://en.wikipedia.org/wiki/SOLID https://en.wikipedia.org/wiki/GRASP_(object-oriented_design) https://martinfowler.com/bliki/AnemicDomainModel.html https://refactoring.guru/refactoring/smells https://gist.github.com/wojteklu/73c6914cc446146b8b533c0988cf8d29 https://martinfowler.com/articles/replaceThrowWithNotification.html |
| X92 | B79, B110, B111, B112 | reviewer | No rows for "event that is really a command", "one aggregate per transaction", shared model across bounded contexts, or "CQRS/event sourcing for a simple domain" | Flow is hard to follow; Doctrine violation; Coupled change; Risky complexity | Name it a command; Context map, separate models; Simple model | no | Design, Design (Boundaries), Design (Abstraction fit) | Arch Contracts row; Arch Abstraction fit; Arch Boundaries row; Arch Abstraction fit row | reject: doctrine with no failure in a diff unless the project declares it; load only through `invariants` | https://martinfowler.com/articles/201701-event-driven.html https://martinfowler.com/bliki/DDD_Aggregate.html https://martinfowler.com/bliki/BoundedContext.html https://martinfowler.com/bliki/CQRS.html |

## P3 code-quality and tooling

- Trigger (paths and manifests at base, never PR text): `linters:` tag: linter configs at base and whether a workflow at base runs them (`ruff`, `.shellcheckrc`, `eslint.config.*`, `.golangci.yml`, `.rubocop.yml`, `phpstan.neon`, `detekt.yml`).
- Enriches: readability / maintainability, complexity.
- Work product the reader must build: the cognitive-complexity count before and after for each function the diff makes worse, and the list of suppressions the diff adds with their reasons.
- Known-fix refutations: flat dispatch table; why-comment; threshold absent from repo config; rule owned by a configured tool; two cited neighbour files that follow the same pattern.

| id | src | skill | change | failure it catches | known fix / refutation | linter-owned | enriches | overlaps | verdict + reason | source |
|---|---|---|---|---|---|---|---|---|---|---|
| X93 | A6 | reviewer | No duplication or coverage finding when the diff adds fewer than 20 lines to cover | Ratio findings on tiny diffs (one uncovered line = 0%) | Sonar ignores coverage and duplication conditions until new code reaches 20 lines | no | testing, readability | S81 | adopt: one-line precision rule with a vendor precedent | https://docs.sonarsource.com/sonarqube-server/latest/quality-standards-administration/managing-quality-gates/introduction-to-quality-gates/ |
| X94 | A9 | reviewer | Formatted and identifiable (layout, casing, affixes) are formatter and linter territory: never model findings. "Conventional" is a finding only with two cited neighbour files that do it the other way | Style nits; "inconsistent with the codebase" asserted without evidence | Cite two existing files using the established pattern, or drop | partly | readability, design (Consistency row) | R#82, S61 | adopt: turns "inconsistent with the codebase" into an evidence rule (two cited neighbours) | https://docs.sonarsource.com/sonarqube-server/latest/core-concepts/clean-code/definition/ |
| X95 | A13, A15 | reviewer | A complexity finding counts by cognitive-complexity rules (+1 per break in linear flow, +1 per nesting level) and reports the delta the diff causes on one function; threshold from repo config; with no named future edit that becomes error-prone it is a NOTE | "Too complex" by impression; findings on functions the diff did not make worse; Complexity score treated as a defect | Show before and after counts; an unchanged or lower count refutes; Empirical validation: cognitive complexity correlates with comprehension time and subjective rating, mixed for comprehension correctness | partly; no | complexity | new; S77 | adopt: makes complexity delta-based; WARNING needs the named hard edit | https://www.sonarsource.com/docs/CognitiveComplexity.pdf https://arxiv.org/abs/2007.12520 |
| X96 | A14 | reviewer | Flat `switch`/`match`/dispatch table is not a complexity finding; cyclomatic count is used only to say how many test cases a function needs | False complexity WARNING on a flat mapping (paper's `getWords`: cyclomatic 4, trivially readable) | Nested loops with the same cyclomatic number score higher; flat cases do not nest | no | complexity, testing | new | adopt: refutation for a flat dispatch; direct twin-killer | https://www.sonarsource.com/docs/CognitiveComplexity.pdf |
| X97 | A19 | reviewer | Any numeric quality threshold cited in a finding (length, parameters, nesting, complexity) must come from the repo's linter config at base; with no config, no threshold finding | Thresholds recalled from memory that the project never adopted (RuboCop defaults: MethodLength 10, CyclomaticComplexity 7, AbcSize 17; Sonar `S107` max 7) | Defaults differ per tool, so there is no universal number | yes | complexity, readability | R#13 | adopt: removes thresholds recalled from memory | https://docs.rubocop.org/rubocop/latest/cops_metrics.html |
| X98 | A20 | reviewer | Script scan over added lines for new suppressions: `# noqa`, `# type: ignore`, `// eslint-disable`, `@SuppressWarnings`, `#pragma warning disable`, `# shellcheck disable=`, `NOSONAR`, `#nosec`. Each needs a reason on the same line; one without is a NOTE, a WARNING when the silenced rule is in a bug class | A defect hidden instead of fixed; rule drift nobody decided | A reason plus the narrowest scope (one line, one rule id). React docs: fighting the linter means the code needs restructuring | no (script) | readability, error handling | F#38, R#48 | adopt: deterministic script, no model call | https://react.dev/reference/eslint-plugin-react-hooks/lints/exhaustive-deps |
| X99 | A57 | reviewer | Naming is a finding only when the name contradicts behaviour after the diff: `validate*` that mutates, `get*` that does I/O, an inverted boolean. Taste in names is dropped | Callers misuse the function because of its name | Fix: Rename, or move the side effect out. A good name is "long enough to fully communicate what the item is or does" | no | readability | A45, R#82 | adopt: replaces "descriptive names" with a failure test | https://google.github.io/eng-practices/review/reviewer/looking-for.html |
| X100 | A60 | reviewer | Row: the diff changes behaviour and leaves a comment or docstring on the same lines that now states the old contract. NOTE; WARNING only for public API documentation | A reader trusts the comment and codes against the old behaviour | Comments should "dispel confusion, not cause it". Refuted when the comment explains why, and the why still holds | no | readability, docs | new | adopt: observable in the hunk; NOTE by default | https://stackoverflow.blog/2021/12/23/best-practices-for-writing-code-comments/ |
| X101 | A61 | reviewer | Refutation: explanatory comments are not a finding when they say why, or explain an algorithm that simpler structure could not | "Remove comments, code should be self-documenting" | When to ignore, from the smell page itself. Otherwise the fix is Extract Method or Extract Variable named after the comment | no | readability | R#82 | adopt: refutation only | https://refactoring.guru/smells/comments |
| X102 | A80, A84, A83 | both | Tool step before the model pass: `shellcheck` on changed `*.sh` (SC2086, SC2155, SC2164, SC2015) and `ruff check` on changed Python with bug-class selectors (`B006`, `B008`, `B012`, `B017`, `B023`, `B904`, `BLE001`, `E722`, `S110`, `S112`, `SIM115`, `RUF006`, `RUF012`, `PLW1510`, `PLW2901`, `PT011`, `PT012`, `ASYNC210`, `ASYNC230`), filtered to changed lines; their rule ids are never model findings | Word splitting, masked exit status, commands run in the wrong directory; Mutable defaults, late-bound loop variables, dangling tasks, unclosed files, unchecked subprocess status; `C` runs although `A` held (ShellCheck's example: a dry-run `echo` fails and the file is removed) | Tool output is the evidence; documented exceptions are the tool's (arrays, intentional splitting); Tool output is the evidence; Fix: `if`/`else`. Refuted when `C` is meant to run on either failure | yes; yes (`SC2015`) | error handling, correctness, error handling, correctness, testing, error handling | R#48, S62; R#48, F#40; A80 | adopt: the repo is shell and Python; both tools run locally with no service | https://github.com/koalaman/shellcheck/wiki/SC2086 https://docs.astral.sh/ruff/rules/ https://www.shellcheck.net/wiki/SC2015 |
| X103 | A85 | reviewer | Move "mutable defaults" out of the S31 model rows: it is linter-owned (`B006`, `RUF012`, `python:S5717`) | A model finding that duplicates a linter | A84 owns it; A18 covers repos without ruff | yes | S31 | S31 | adopt: correction to the prior study: mutable defaults are linter-owned | https://sonarcloud.io/api/rules/show?key=python:S5717&organization=sonarsource |
| X104 | A12, A16 | reviewer | Optional tool steps: `jscpd` for new clones over changed files and their directories; `lizard` for CCN, NLOC and parameter count per changed function | Copy-paste the model does not see because the original is outside the diff; Miscounted complexity | Tool output is the evidence; Type-1 clones only; Tool numbers replace model counting | yes (tool) | design, complexity | R#48 | defer: new dependencies (`jscpd`, `lizard`); run only where the host repo already has them | https://github.com/kucherenko/jscpd https://github.com/terryyin/lizard |
| X105 | A18 | reviewer | When A17 shows no tool owns a rule class, the rows of that class become model rows labelled `tool-missing`, capped at WARNING, each with a scenario | Linter-class bugs (swallowed error, unclosed resource) silently unowned in repos without CI linting | The label tells the author the durable fix is to enable the tool | partly | error handling, correctness | S62 | defer: adds model findings in the direction of the measured weakness; wait for A17 tag precision | https://typescript-eslint.io/rules/no-floating-promises/ |
| X106 | A37 | reviewer | Row: a public function gains a boolean that call sites pass as a literal | Call sites nobody can read (`book(martin, false)`); two behaviours behind one name | Fix: Remove Flag Argument (explicit methods, flag kept private). Not a finding when the boolean comes from data (a checkbox, a config value) or is keyword-only | partly (ruff `FBT001`) | readability | A36 | defer: NOTE-only; ship with the Python profile | https://martinfowler.com/bliki/FlagArgument.html |
| X107 | A77, A78, A79 | reviewer | Ingest CI linter results: triage annotations on changed lines true/false with path evidence instead of new findings; read SARIF and subtract by (path, line, rule); footer `lint_new=N` outside verdict arithmetic | Duplicate findings; tool false alarms forwarded as review findings; Model findings that repeat a tool result; Lint state invisible in the report | Industry study: hybrid LLM plus static analysis removed 94-98% of false alarms with high recall (433 alarms, 328 false); Keyed subtraction is exact; Count only | partly; yes (tool) | correctness, error handling, all, report contract | R#48, S62; R#64; R#48, S6 | defer: needs the tool-first step and annotation ingestion; R#64 is export only | https://arxiv.org/abs/2601.18844 https://github.com/kucherenko/jscpd https://github.com/Bachmann1234/diff_cover |
| X108 | A97, A107, A109 | both | Tool steps per stack profile: `staticcheck` on changed Go packages, `rubocop --only Lint` on changed Ruby, PHPStan level at base decides ownership of PHP type rows | Nil dereference on a failed open, leaks, races; Model findings that duplicate the analyser; or type bugs unowned at a low level; Exception dropped by `ensure`; float equality | Tool output is the evidence; The level table; Tool output; thresholds from `.rubocop.yml` (A19) | yes | error handling, concurrency, correctness, error handling, complexity | S33, R#48; S38, A17; S37, R#48 | defer: each needs its toolchain in the session and its stack profile | https://staticcheck.dev/docs/checks/ https://phpstan.org/user-guide/rule-levels https://docs.rubocop.org/rubocop/latest/cops_lint.html |
| X109 | A111 | reviewer | Row: new use of something marked deprecated at base in this repo | A second migration later | Compiler and linter warnings own library deprecations (`S1874`, `SA1019`) | partly | readability, API/back-compat | new | defer: NOTE-only | https://staticcheck.dev/docs/checks/ |
| X110 | E20 | reviewer | Keep one capped "evolvability" section of NOTEs, each with a concrete edit, instead of default-off for all such remarks; judge by address rate | Losing the class of review output that testing cannot produce | Linter-owned style stays out | partly | readability, complexity | R82, S75; new: tension stated | defer: accepted more often than functional LLM comments, but conflicts with the noise decision until address rate exists (S16) | https://arxiv.org/html/2411.07091v1 |
| X111 | A5, A10, A120 | both | Do not import Sonar server artifacts: the Sonar-way gate (80% new-code coverage, 3% duplication, zero new issues), A-E ratings or debt ratio, or a required SonarQube/SonarCloud analysis | (would create) blockers with no failure scenario | `severity-and-verdict.md`: absence of a test is a risk, not a failure; Fowler: a coverage target gets gamed with assertion-free tests; Needs a whole-codebase Sonar analysis (debt / (30 min x LOC)); Needs a server or cloud account and a token; the skills must run with no provider key and no service in CI | yes | testing | R#82; new; R#48 | reject: needs a Sonar server and contradicts "Where missing tests land"; skills run with no external service | https://docs.sonarsource.com/sonarqube-server/latest/quality-standards-administration/managing-quality-gates/introduction-to-quality-gates/ https://docs.sonarsource.com/sonarqube-server/latest/user-guide/code-metrics/metrics-definition/ https://www.sonarsource.com/products/sonarqube/rules/ |
| X112 | A31, A58, A59, A62, A69, A70, A71, A82, A91, A92, A95, A100, A101, A106, A108, A110, A119 | reviewer | No model rows for linter-owned rule classes: parameter count, naming conventions, function length, commented-out code and TODO tags, `finally` that jumps, lost cause on rethrow, broad catch, `local x=$(cmd)` (SC2155), Java lock rules and serialisation nits, JS array and equality rules, Go style, Kotlin unsafe-access nits, PHP syntax-shaped bugs, float equality, hard-coded credentials | Exception silently dropped; Diagnosis loses the original stack; Failure of `cmd` unnoticed "by conditionals, `set -e` and traps"; Deadlock, lost mutual exclusion | Threshold is tool config (`S107` max 7, RuboCop `ParameterLists` 5, ruff `PLR0913`); and "don't get rid of parameters if doing so would cause unwanted dependency"; Formatter and linter territory (Sonar attribute "identifiable"); Fowler's criterion is the separation of intention and implementation, not a number; thresholds belong to tool config (A19); Linter-owned (`ERA001`, `S125`; `S1135` is INFO); Linter-owned everywhere (`S1143`, `S1163`, ruff `B012`, RuboCop `Lint/EnsureReturn`, detekt `ReturnFromFinally`); Python 3.14 emits a SyntaxWarning; Linter-owned (`B904`, `S1166`, `CA2200`, `S3445`, detekt `SwallowedException`). `from None` is the stated way to suppress chaining on purpose; Linter-owned (`BLE001`, `S1181`, `S112`, detekt `TooGenericExceptionCaught`, `csharpsquid:S2139`); the semantic cases are A65 and A68; Fix: declare, then assign. Linter-owned (`SC2155`); `local -r` needs the optional `check-extra-masked-returns`; Tool-owned where a symbolic analyser runs (`S2222`, `S2445`, `S2168`, `S2276`); otherwise the concurrency dimension already asks these questions; Taste or compiler-owned; `S1192` is rated a CRITICAL smell by the tool and is still only repetition; Linter or type-checker owned (`S2871`, `S6959`, `S1440`, `S930`); Style; `ST1005` and friends own the checkable part; The rule set seen is generic (complexity, duplicate literals, identical branches); the Go-specific defects are in staticcheck; Linter-owned (`S6611`, `S6619`, `S6518`); Tool-owned (`S2014`, `S836`, `S2681`; PHPStan levels 0-1); Linter-owned (`S1244`, `S2111`, `Lint/FloatComparison`); the money case is S46; Secret scan and the dependencies dimension own the first two (`S2068` is a VULNERABILITY in Sonar); the third has no failure | yes; partly | concurrency | A19; A9; A17; A17, A18; A65, A68; A80; S34; A2; A97; A107; S46; security-checklist | reject: linter-owned or compiler-owned; a tool step, never a model row | https://refactoring.guru/smells/long-parameter-list https://docs.sonarsource.com/sonarqube-server/latest/core-concepts/clean-code/definition/ https://martinfowler.com/bliki/FunctionLength.html https://docs.astral.sh/ruff/rules/ https://docs.python.org/3/tutorial/errors.html https://learn.microsoft.com/en-us/dotnet/fundamentals/code-analysis/quality-rules/ca2200 https://detekt.dev/docs/rules/exceptions/ https://www.shellcheck.net/wiki/SC2155 https://sonarcloud.io/api/rules/show?key=java:S2222&organization=sonarsource https://sonarcloud.io/api/rules/show?key=java:S1192&organization=sonarsource https://sonarcloud.io/api/rules/show?key=javascript:S2871&organization=sonarsource https://go.dev/wiki/CodeReviewComments https://sonarcloud.io/api/rules/show?key=go:S3776&organization=sonarsource https://sonarcloud.io/api/rules/show?key=kotlin:S6611&organization=sonarsource https://sonarcloud.io/api/rules/show?key=php:S2681&organization=sonarsource https://sonarcloud.io/api/rules/show?key=java:S2111&organization=sonarsource https://sonarcloud.io/api/rules/show?key=java:S2068&organization=sonarsource |
| X113 | D49, D50, D69, D94, D133 | reviewer | No model rows for floating image tags, pod-security baseline fields, Dockerfile hygiene, Rules of Hooks and exhaustive deps, or general C/C++ memory-safety review | Rollback and re-deploy are not reproducible; Container escape to the node; Stale packages, larger attack surface; Stale closures, conditional hooks; Memory corruption | Fixed tag or SHA; Unset or false | yes (kube-linter, hadolint DL3007); yes (checkov, kube-linter); yes (hadolint); yes (eslint-plugin-react-hooks); yes (sanitizers, static analysers) | Operability / deployability, Security | SEC "Unpinned actions" (digest note); R#48; SEC stack list K01; R#48; S62, R#48 | reject: tool-owned (kube-linter, hadolint, checkov, eslint-plugin-react-hooks, sanitizers); covered by the tool-first step | https://helm.sh/docs/chart_best_practices/pods/ https://kubernetes.io/docs/concepts/security/pod-security-standards/ https://docs.docker.com/build/building/best-practices/ https://react.dev/learn/synchronizing-with-effects https://en.cppreference.com/w/cpp/language/ub |

## P4 security-appsec

- Trigger (paths and manifests at base, never PR text): existing security floor paths; `openapi*.{yaml,json}`; UI templates; CLI entry points (`bin/**`, `cmd/**`).
- Enriches: security.
- Work product the reader must build: a trust-boundary path per finding: source, each call, sink, one quoted line per hop.
- Known-fix refutations: interpolation and attribute binding escaped by default; intended public endpoint with its own check; override behind an admin check; secret read from file, stdin or a secret store.

| id | src | skill | change | failure it catches | known fix / refutation | linter-owned | enriches | overlaps | verdict + reason | source |
|---|---|---|---|---|---|---|---|---|---|---|
| X114 | C44 | reviewer | Row: an operation that gains `security: []` removes the top-level requirement; `{}` makes it optional | An endpoint silently made public in the contract | Intended public endpoint (health, login, signed webhook) and the handler shows its own check or needs none | no | Security | S21 | adopt: greppable and concrete, with the standard refutation named | https://spec.openapis.org/oas/v3.1.0.html |
| X115 | C53 | reviewer | Row: a new flag or env var that takes a secret value (`--password`, `--token`) | Secret leaks into process lists, shell history and logs | Secret read from a file, stdin or a secret store | no | Security | security-checklist | adopt: one row, known fix | https://clig.dev/ |
| X116 | D59 | reviewer | Row "flag overridable per request by the caller" (header, query or cookie read without an auth check) | Any user turns on an unreleased or privileged feature | Restrict overrides to tests and authenticated operators. Refuted when the override sits behind an admin check or a non-production build | no | Security | SEC A01; OPS "Rollout" | adopt: concrete access-control failure the flag row does not name | https://martinfowler.com/articles/feature-toggles.html |
| X117 | D102 | reviewer | Stack rows for security: user content compiled as a template (code execution, server-side under SSR); raw HTML sinks (`v-html`, `innerHTML`); user-controlled `href` allowing `javascript:`; user strings bound to event attributes | Script execution in the victim's session or on the server | Interpolation and attribute bindings are escaped by default: refuted when the value goes through them, or the HTML is sanitised and the URL scheme is allowlisted | partly (`vue/no-v-html`) | Security | SEC A05 (output encoding); S43, S55 ("unsafe HTML") | adopt: the "escaped by default" list is the refutation that prevents false XSS findings on interpolation | https://vuejs.org/guide/best-practices/security.html |
| X118 | D103 | reviewer | Row "user-controlled style binding" | Clickjacking through CSS | Object syntax with allowlisted properties | no | Security | new | defer: niche | https://vuejs.org/guide/best-practices/security.html |
| X119 | E17 | reviewer | Order the security checklist by measured miss rate of each class in review, language-specific memory and domain-specific classes first for C and C++ diffs | Security classes that human and model reviewers skip | Classes owned by a sanitizer or CodeQL are subtracted | partly | security | S21, S79; new: order by miss rate | defer: evidence is Chromium (C++); no case in the lens set | https://arxiv.org/abs/2102.06909v1 |
| X120 | A7 | reviewer | Model a "hotspot" state (sensitive API, no demonstrated path) as `question:` with a recorded "Safe: other protection exists" refutation | False security WARNINGs | Sonar's Safe status | no | security | S79 | reject: `severity-and-verdict.md` already lets the security checklist grade "a hit with no demonstrable path" as WARNING; Sonar itself is phasing hotspots out | https://docs.sonarsource.com/sonarqube-server/latest/user-guide/security-hotspots/ |

## P5 supply-chain and CI

- Trigger (paths and manifests at base, never PR text): `.github/workflows/**`, `Dockerfile*`, manifests and lockfiles, `CODEOWNERS`, release scripts.
- Enriches: dependencies, security.
- Work product the reader must build: a table per changed workflow job: trigger, token permissions, secrets in reach, third-party code it runs, artifacts it consumes.
- Known-fix refutations: full-length SHA with a version comment; job-level `write` that a step uses; tag on an immutable release or a local stage name; no lockfile committed (library); specific CODEOWNERS pattern kept after the broad one.

| id | src | skill | change | failure it catches | known fix / refutation | linter-owned | enriches | overlaps | verdict + reason | source |
|---|---|---|---|---|---|---|---|---|---|---|
| X121 | C70 | reviewer | Row for workflow and release-script changes: forced tag moves, overwriting a published release asset or republishing an existing version number | The contents of a released version change under users | New version number; pre-release tags the host declares movable | no | Dependencies | R#58 | adopt: greppable in workflows; already a security-floor path | https://semver.org/ |
| X122 | C107 | reviewer | Rows for CODEOWNERS edits: the last matching pattern wins, so a broad pattern added at the end removes specific owners; lines with invalid syntax or owners without write access are skipped silently; `!` negation and `[ ]` ranges do not work | Required owner review silently disabled for a sensitive path | Pattern order preserves the specific owner; owner exists with write access (cannot be verified offline: say so) | no | Security | S60, R#52 | adopt: concrete facts for a path the floor already treats as security | https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/about-code-owners |
| X123 | D68 | reviewer | Row "base image by mutable tag in a release Dockerfile", with the refutations Scorecard itself applies | Build content changes without a diff | Fix: `FROM image:tag@sha256:...` plus an update bot. Refuted for tags on immutable releases and for local stage names | partly (hadolint for missing tag; Scorecard Pinned-Dependencies) | Dependencies | SEC "Unpinned actions" (digest allowed for `docker://`); SEC A03 | adopt: extends the pinned-actions rule to `FROM` with its exemptions | https://github.com/ossf/scorecard/blob/main/docs/checks.md |
| X124 | D70 | both | Row "`npm install` in CI or a Dockerfile where a lockfile exists" | Lockfile silently rewritten at build time; shipped tree differs from the reviewed one | Fix: `npm ci` (fails when lock and manifest disagree). Refuted when no lockfile is committed (a library) | partly (Scorecard) | Dependencies | SEC A03 ("lockfile changes with the manifest") | adopt: one-token fix, clear failure, clear refutation | https://docs.npmjs.com/cli/v11/commands/npm-ci |
| X125 | D73 | reviewer | Extend the unpinned-actions bullet: the pinned SHA must belong to the action's own repository, not a fork; reusable workflows (`uses: org/repo/.github/workflows/x.yml@ref`) follow the same rule | A SHA pin that points at attacker-controlled fork code; an unpinned reusable workflow | Refutation kept: full-length SHA with a version comment is the fix, not a finding | partly (zizmor, pinning tools) | Security | SEC "Unpinned actions" | adopt: closes two gaps in a bullet the project already grades | https://docs.github.com/en/actions/reference/security/secure-use |
| X126 | D74 | reviewer | Extend the `workflow_run` bullet: a privileged workflow that downloads an artifact produced by the untrusted run and executes it or interpolates its content | Code or data from a fork PR runs with the write token and secrets | Treat the artifact as untrusted input: validate, never execute. Refuted when the artifact is only uploaded or displayed | partly (zizmor) | Security | SEC "`pull_request_target` and `workflow_run`" (checkout only) | adopt: same class as the pwn request, different carrier | https://docs.github.com/en/actions/reference/security/secure-use |
| X127 | D75 | reviewer | Row "`runs-on: self-hosted` on a workflow that fork or outside PRs can trigger" | Persistent runner compromise; secrets of later jobs exposed | Ephemeral just-in-time runners, runner groups, or GitHub-hosted. Refuted when the repo is private with no outside contributors and runners are ephemeral | partly (zizmor) | Security | SEC stack list CICD-SEC-7 (name only) | adopt: CRITICAL-capable and absent from the CI section | https://docs.github.com/en/actions/reference/security/secure-use |
| X128 | D76 | reviewer | Row "secret stored as a JSON/YAML blob, or a derived form (Base64, JWT) printed" | Log masking is exact-match and misses the parts | One secret per value; `::add-mask::` for derived values | no | Security | F#66 (fixer redacts logs); SEC "Secrets and tokens" | adopt: reviewer-side counterpart of F#66 | https://docs.github.com/en/actions/reference/security/secure-use |
| X129 | D77 | reviewer | Known-fix entries for the permissions bullet: top-level read with a job-level write the job uses; secrets behind an environment with required reviewers; Scorecard's own exemptions | False WARNING on least-privilege workflows | A job-level `write` is a finding only when no step in that job needs it | partly (Scorecard Token-Permissions) | Security | SEC "`permissions`" | adopt: precision row for the most frequently touched CI rule | https://github.com/ossf/scorecard/blob/main/docs/checks.md |
| X130 | D83 | reviewer | Script item: list added executables and compiled blobs (jar, so, dll, pyc, wasm) in the depth map as `not inspected`, with Scorecard's exemptions (generated source, docs) | Unreviewable code enters the repo | Build from source in CI. Refuted for generated-source files with their generator in the repo | yes (Scorecard Binary-Artifacts) | Dependencies | R#56 (non-text artifacts listed) | adopt: extends the R#56 list by file type; no model judgement | https://github.com/ossf/scorecard/blob/main/docs/checks.md |
| X131 | D71 | reviewer | Row "pip requirements partly hashed, or release install without `--require-hashes`" | Unhashed transitive dependency can be swapped; partial hashes give little protection | Fix: every requirement pinned `==` and hashed. Refuted when a hash-carrying lockfile tool drives the install | partly (Scorecard) | Dependencies | SEC A03 | defer: asking for `--require-hashes` everywhere is hardening the change did not set out to do; no case | https://pip.pypa.io/en/stable/topics/secure-installs/ |
| X132 | D72 | reviewer | Row "`python setup.py install` or `easy_install` in a build path" | Bypasses hash checking | `python -m pip install --no-deps` | no | Dependencies | new | defer: rare in current code | https://pip.pypa.io/en/stable/topics/secure-installs/ |
| X133 | D78, D79, D81 | reviewer | Rows: long-lived cloud key where OIDC federation is available; signing or publishing secret reachable by user-defined build steps; release workflow that publishes with no provenance | Standing credential to leak; Tampering during the build; SLSA Build L3 not met; SLSA Build L1 absent | OIDC with short-lived tokens; Isolate signing in a reusable workflow or use keyless signing. Refuted when the job runs no third-party code; Generate and distribute provenance | no | Security | SEC "`permissions`" (`id-token: write`); SEC "Secrets and tokens"; CICD-SEC-9 (name only); SEV "What a WARNING has to show" | defer: hardening the change did not set out to do; NOTE at most | https://docs.github.com/en/actions/reference/security/secure-use https://slsa.dev/spec/v1.0/levels |
| X134 | D80 | reviewer | Row "attestation produced but never verified", plus the note that attestations alone reach Build L2, and L3 needs an isolated reusable workflow | False assurance; PR text claims "SLSA 3" | `gh attestation verify` with a stated policy at the consumer | no | Security | new | defer: a claim-check on PR and docs text; rare | https://docs.github.com/en/actions/concepts/security/artifact-attestations |
| X135 | D82 | reviewer | Row "cosign keyless verify without `--certificate-identity` and `--certificate-oidc-issuer`, or with `--check-claims=false`" | Verification accepts a signature from any identity, or skips the digest claim | Exact identity and issuer; claims checked | no | Security | SEC A08 ("updates and plugins are verified before they run") | defer: greppable misuse, but cosign verification is rare in diffs and no case exists | https://docs.sigstore.dev/cosign/verifying/verify/ |

## P6 dba and migrations

- Trigger (paths and manifests at base, never PR text): `db/migrations/**`, `alembic/versions/**`, `*.sql`, `prisma/schema.prisma`, ORM or driver in manifests at base, `dbt_project.yml`.
- Enriches: data integrity / migrations, scalability, concurrency.
- Work product the reader must build: a table per migration statement: lock taken, table rewrite yes or no, deploy order (before or after the code), down path.
- Known-fix refutations: constant default on `ADD COLUMN`; `NOT VALID` then `VALIDATE`; `CONCURRENTLY` with the framework transaction off; ignored-columns step in an earlier release; binary-coercible type change; `ON CONFLICT` with a matching unique index; constraint, `FOR UPDATE` or Serializable with retry.

| id | src | skill | change | failure it catches | known fix / refutation | linter-owned | enriches | overlaps | verdict + reason | source |
|---|---|---|---|---|---|---|---|---|---|---|
| X136 | B1 | reviewer | Row: `ADD COLUMN` rewrites the table only with a volatile default, a stored generated column, an identity column or a constrained domain | Table rewrite under `ACCESS EXCLUSIVE` on a large table: writes and reads stall | Refutation: a constant (non-volatile) default is metadata-only, so `ADD COLUMN x int DEFAULT 0` is not a finding | partly (squawk `adding-field-with-default`, strong_migrations) | Data integrity (Locking) | Data Locking row; S49 | adopt: removes a common false WARNING on a safe pattern | https://www.postgresql.org/docs/current/sql-altertable.html |
| X137 | B2, B3 | reviewer | Known fixes for Postgres constraint adds: `SET NOT NULL` after `ADD CONSTRAINT ... CHECK (col IS NOT NULL) NOT VALID` plus `VALIDATE CONSTRAINT`; foreign key added `NOT VALID` then validated (weaker lock) | Long exclusive lock on a populated table; Writes blocked on the child and the referenced table during validation | Known fix: `ADD CONSTRAINT ... CHECK (col IS NOT NULL) NOT VALID`, then `VALIDATE CONSTRAINT`, then `SET NOT NULL` (scan skipped); Known fix: `ADD CONSTRAINT ... NOT VALID` then `VALIDATE CONSTRAINT` (`SHARE UPDATE EXCLUSIVE`, plus `ROW SHARE` on the referenced table) | yes (squawk `adding-not-nullable-field`, strong_migrations); yes (squawk `adding-foreign-key-constraint`, `constraint-missing-not-valid`) | Data integrity (Locking) | Data Destructive change row (NOT NULL with no default); S49; Data Locking row; S49 | adopt: known_fix only: the `NOT VALID` then `VALIDATE` forms must never be flagged; the findings are linter-owned | https://www.postgresql.org/docs/current/sql-altertable.html |
| X138 | B4 | both | Row: `CREATE INDEX CONCURRENTLY` cannot run in a transaction block; check the migration framework's per-migration transaction switch | The migration fails at deploy (or the tool silently drops CONCURRENTLY) because the framework wraps it in a transaction | Refutation: `disable_ddl_transaction!`, `atomic = False`, autocommit block or the tool's equivalent is present | partly (squawk `ban-concurrent-index-creation-in-transaction`) | Data integrity (Locking) | Data Locking row ("online option"); S49 | adopt: the defect the online option itself introduces; the lens set has two `CONCURRENTLY` pairs | https://www.postgresql.org/docs/current/sql-createindex.html |
| X139 | B5 | reviewer | Row: a failed concurrent build leaves an `INVALID` index; a retry written as `CREATE INDEX CONCURRENTLY IF NOT EXISTS` keeps it | Queries never use the index while every write still pays for it; an invalid unique index still enforces uniqueness | Known fix: `DROP INDEX CONCURRENTLY IF EXISTS` before the create, or `REINDEX INDEX CONCURRENTLY` | no | Data integrity (Rollback) | new | adopt: visible in the migration text; no tool owns it | https://www.postgresql.org/docs/current/sql-createindex.html |
| X140 | B9 | reviewer | Row: a column drop is safe only after the ORM stopped selecting it in an earlier release (ignored-columns step) | Old instances still running during the deploy issue queries naming the dropped column and fail | Refutation: the model already ignores the column from a previous release (`ignore_column`, `ignored_columns`), or the code reference was removed in an earlier merged PR | partly (strong_migrations "Removing a column") | Data integrity (Destructive change) | Data Destructive change row (same-deploy drop) | adopt: known_fix: gives the existing destructive-change row its refutation | https://docs.gitlab.com/development/database/avoiding_downtime_in_migrations/ |
| X141 | B10 | reviewer | Row: renaming a column or table in place | Old code reads or writes the old name during the deploy; a rename is a drop plus an add for running code | Known fix: add new, write both (trigger or dual write), backfill, switch reads, drop later; an unused table may be renamed | yes (squawk `renaming-column`, `renaming-table`; strong_migrations) | Data integrity (Destructive change) | Data Destructive change row does not list renames; S49 | adopt: rename is missing from the existing row; linter-owned where configured | https://docs.gitlab.com/development/database/avoiding_downtime_in_migrations/ |
| X142 | B11 | reviewer | Refutation row for type changes: binary-coercible changes (`varchar` to `text`, unconstrained widening) do not rewrite the table | False WARNING "ALTER TYPE rewrites the table" on a change that does not | Refutation as stated; a rewrite also needs up to double the disk space, which is the real finding when it does rewrite | partly (squawk `changing-column-type`) | Data integrity (Locking) | Data Locking row (`ALTER TYPE`) | adopt: known_fix: pure precision gain on an existing row | https://www.postgresql.org/docs/current/sql-altertable.html |
| X143 | B15 | reviewer | Row: a `UNIQUE` constraint that includes a nullable column | NULLs are distinct by default, so rows the code believes unique are duplicated | Known fix: `NULLS NOT DISTINCT`, `NOT NULL`, or a partial unique index; refutation: the column is `NOT NULL` | no | Data integrity (Constraints) | Data Constraints row | adopt: silent duplicate, checkable in the DDL | https://www.postgresql.org/docs/current/ddl-constraints.html |
| X144 | B16 | reviewer | Row: a new query on a table with `deleted_at` that omits the `deleted_at IS NULL` predicate the neighbouring queries use | Deleted rows returned or counted; foreign keys still treat soft-deleted parents as live | Refutation: a default scope or view applies the predicate; the query is an admin or restore path | no | Correctness; Data integrity | new | adopt: anchored on sibling queries in the repo | https://brandur.org/soft-deletion |
| X145 | B17 | both | Row: `INSERT ... ON CONFLICT` needs a unique index or non-deferrable constraint as arbiter | Without it the statement errors at run time; with it the insert-or-update is atomic under concurrency | Refutation for the race finding: `ON CONFLICT (cols)` with a matching unique index is the known fix for select-then-insert | no | Data integrity (Transactions) | Data Transactions row; S37 (`find_or_create_by!` with unique index) | adopt: generalises the S37 known fix beyond Rails; gives the fixer the canonical fix | https://www.postgresql.org/docs/current/sql-insert.html |
| X146 | B18 | reviewer | Row: `ON CONFLICT DO NOTHING ... RETURNING` followed by code that uses the returned row | On conflict nothing is returned: null id, missing row, or a skipped follow-up write | Known fix: `DO UPDATE` no-op, `DO SELECT` where available, or a follow-up `SELECT` | no | Correctness | new | adopt: concrete, appears in diffs, no tool finds it | https://www.postgresql.org/docs/current/sql-insert.html |
| X147 | B19 | reviewer | Row: an invariant across rows checked by read-then-write under the default Read Committed | Two concurrent transactions both pass the check and both write (write skew, lost update) | Refutation: a unique, exclusion or foreign-key constraint enforces it; `SELECT ... FOR UPDATE` on the checked rows; Serializable with retry | no | Data integrity (Transactions); Concurrency | Data Transactions row (read-modify-write) | adopt: known_fix list for the existing read-modify-write row | https://www.postgresql.org/docs/current/transaction-iso.html |
| X148 | B33 | reviewer | Row: `NOT IN (subquery)` where the subquery column is nullable | One NULL makes the predicate never true: the query silently returns no rows | Known fix: `NOT EXISTS`; refutation: the column is `NOT NULL` | partly (sqlfluff has no default rule; some linters do) | Correctness | S42 (NULL in aggregates) | adopt: silent wrong result, checkable against the schema | https://wiki.postgresql.org/wiki/Don%27t_Do_This |
| X149 | B34 | reviewer | Row: `BETWEEN` on timestamps for adjacent ranges | Both endpoints are included: boundary rows are counted in two periods | Known fix: `>= start AND < end` | no | Correctness | S42 (time zone of date truncation) | adopt: concrete; common in reports and billing periods | https://wiki.postgresql.org/wiki/Don%27t_Do_This |
| X150 | B37 | both | Row: a migration imports application models or services | A later model change breaks the old migration, or callbacks and validations run during it; a new app version deploys mid-migration | Known fix: an inline model or plain SQL inside the migration | partly (project cops) | Data integrity (Rollback) | new | adopt: visible in imports | https://docs.gitlab.com/development/migration_style_guide/ |
| X151 | B38 | reviewer | Row: classify each migration as "must run before the new code" or "must run after it" and check the PR's order: add `NOT NULL` after the code writes values; drop `NOT NULL` before code inserts NULLs; remove a default only after the code sets the value | Inserts fail during the rolling deploy window | Refutation: the framework's pre/post-deploy split is used correctly, or the writing code shipped in an earlier release | no | Data integrity (Rollback) | Data Rollback row (old and new schema); Rel Startup row | adopt: turns the "both schemas" sentence into three checkable orderings | https://docs.gitlab.com/development/database/avoiding_downtime_in_migrations/ |
| X152 | B39 | both | Row: code reads a backfilled column, or drops the old one, before the backfill is finalised; the batch query has no supporting index | Readers see NULLs for unmigrated rows; each batch scans the table | Known fix: a finalisation gate in a later release; an index for the batch key created first; the job is idempotent on retry | no | Data integrity (Backfill) | Data Backfill row (batching, resume, order) | adopt: adds the "finalise before depend" gate the backfill row lacks | https://docs.gitlab.com/development/database/batched_background_migrations/ |
| X153 | B42 | both | Row: an expand or dual-write step lands with no owner for the contract step | Two versions linger; the supplier maintains both and later readers cannot tell which is live | Known fix: a debt entry with an owner naming the removal; refutation: the contract step is a tracked issue linked in the PR | no | Design (Reversibility); Docs | F#49 (debt table); R#30 | adopt: NOTE only; maps onto the declared-debt mechanism | https://martinfowler.com/bliki/ParallelChange.html |
| X154 | B118 | both | Row: wall-clock `now()` or `current_date` in transformation logic instead of the run's logical date or data interval | A rerun or backfill writes different data or the wrong partition | Known fix: the scheduler's data-interval variable; refutation: used only for audit columns or logs | partly (greppable; B98) | Correctness; Data integrity (Backfill) | S42 | adopt: greppable; high consequence for backfills; refutation for audit columns | https://airflow.apache.org/docs/apache-airflow/stable/best-practices.html |
| X155 | E53 | reviewer | Two rows for data integrity: raw SQL in a migration is outside migration linters and gets a line review; a suppression marker added by the PR (for example `safety_assured`) is itself reviewed | Unsafe operation waved through by a suppression; linter blind spot | Operation covered by the project's migration linter is not re-reported | partly | data integrity / migrations | S49, R48; new: suppression and raw SQL rows | adopt: the migration linter's own README says it cannot check raw SQL | https://raw.githubusercontent.com/ankane/strong_migrations/master/README.md |
| X156 | B6 | reviewer | Row: a unique index or constraint added to a populated table needs a dedupe step or evidence that no duplicates exist | The build fails mid-deploy on existing duplicates (and leaves B5's invalid index) | Refutation: a prior migration or backfill in the diff removes duplicates; the column is new | no | Data integrity (Constraints) | Data Constraints row | defer: depends on data the reviewer cannot see; publish only as `question:` | https://www.postgresql.org/docs/current/sql-createindex.html |
| X157 | B7, B96 | reviewer | Policy key `large_tables: [...]` (optional `hot_paths`) read from base; locking, index and backfill rows grade WARNING only for listed tables, else NOTE or `question:`; DDL on a listed table with no `lock_timeout` and retry is the finding, `SET lock_timeout` plus bounded retries the known fix | Lock waits are indefinite; once granted, `ACCESS EXCLUSIVE` blocks even plain `SELECT`; WARNINGs about table size the reviewer cannot know | Known fix: `SET lock_timeout` plus bounded retries (GitLab `with_lock_retries`); The project's own list, as GitLab keeps a high-traffic table list for its migration cops | yes (squawk `require-lock-timeout`, `require-timeout-settings`) | Data integrity (Locking), Data integrity; Scalability | Data Locking row; S49; S22, S24 | defer: new policy surface (`large_tables`); in the lens set no policy exists, so it would demote every locking finding; wait for S22/S24 | https://www.postgresql.org/docs/current/explicit-locking.html https://docs.gitlab.com/development/migration_style_guide/ |
| X158 | B8 | reviewer | Row: `CREATE INDEX CONCURRENTLY` is unsupported on a partitioned parent | The migration errors, or the author falls back to a blocking build on every partition | Known fix: build concurrently per partition, then create the parent index (metadata-only) | no | Data integrity (Locking) | S49 | defer: rare; no partitioned-table case in the lens set | https://www.postgresql.org/docs/current/sql-createindex.html |
| X159 | B12, B13 | both | MySQL rows: `ALTER TABLE` on a declared-large table states `ALGORITHM=INSTANT` or `INPLACE` and `LOCK=NONE` (else silent `COPY`); adding a foreign key with `foreign_key_checks` enabled supports only `ALGORITHM=COPY` | Without the clause an unsupported change silently uses `COPY` and blocks DML: data type change is COPY-only; VARCHAR growth across the 255-byte boundary is not in-place; Table copy and blocked writes on a large table | Known fix: the clause makes the statement fail instead of falling back; or an online schema tool the repo already uses; Known fix: add it with `foreign_key_checks=0` in-place, after validating data separately | no | Data integrity (Locking) | Data Locking row; S49; S49 | defer: no MySQL case in the lens set to gate it | https://dev.mysql.com/doc/refman/8.4/en/innodb-online-ddl-operations.html |
| X160 | B14 | reviewer | Row: a new foreign key whose referencing column has no index | Deleting or updating a parent row scans the whole child table | Refutation: an index with the referencing column leading exists; the parent is never deleted (append-only) | partly | Scalability (Missing indexes) | Scal Missing indexes row covers query filters, not parent deletes | defer: cost depends on child-table size the reviewer cannot see; `question:` only until a case exists | https://www.postgresql.org/docs/current/ddl-constraints.html |
| X161 | B20 | both | Row: a transaction raised to Repeatable Read or Serializable with no retry on SQLSTATE `40001` | Serialization failures surface as user-facing errors under ordinary concurrency | Known fix: retry the whole transaction; refutation: a retry wrapper or framework retry exists | no | Reliability (Retries); Data integrity | new | defer: raised isolation levels are rare in diffs and no lens case covers it | https://www.postgresql.org/docs/current/transaction-iso.html |
| X162 | B21, B23 | reviewer | Rows: two code paths lock the same rows in different orders (deadlock); session-level `pg_advisory_lock` behind a connection pool | Deadlock; one transaction aborted; The lock survives rollback and the checkout; it leaks to the next borrower | Known fix: consistent lock order (`ORDER BY` key before locking); refutation: deadlock retry exists; Known fix: `pg_advisory_xact_lock` | no | Concurrency | Dim Concurrency (lock ordering); new | defer: needs both lock paths in view, or rests on an inference the source does not state | https://www.postgresql.org/docs/current/explicit-locking.html |
| X163 | B30, B36, B41 | reviewer | Rows: multicolumn index whose leading column is not the equality predicate; random UUIDv4 as clustered key of a write-heavy table; an index dropped in the PR that may still serve a query | The index is scanned widely or not chosen; Inserts land at random index positions; poor locality; Slow queries after deploy | Refutation: planner skip scan with few distinct leading values; another index covers it; Known fix: UUIDv7; caveat: time-ordered ids reveal creation time, keep v4 for security tokens; Usage statistics | no; partly | Scalability (Missing indexes), Scalability (Hot-path cost), Scalability | Scal Missing indexes row; new | defer: needs `EXPLAIN` or production statistics; as a model guess it adds false WARNINGs | https://www.postgresql.org/docs/current/indexes-multicolumn.html https://www.rfc-editor.org/rfc/rfc9562.html https://docs.gitlab.com/development/migration_style_guide/ |
| X164 | B40 | reviewer | Row: renaming or removing a database enum value | Old code still writes the old label during deploy | Add the new value, migrate, stop using the old | partly (strong_migrations "Renaming an enum value", squawk `ban-add-enum-value` variants) | Data integrity (Destructive change) | Data Destructive change row | defer: low prevalence; linter covers the common case | https://github.com/ankane/strong_migrations |
| X165 | B119, B120, B121 | both | Pipeline rows: retried task appends instead of upsert or partition overwrite; dbt incremental model with no `unique_key`, strict `>` high-water filter or NULL keys; incremental logic changed with no full-refresh plan, `on_schema_change` at `ignore` | Duplicate rows on retry; Duplicates on reload; late-arriving rows never loaded; unmatched merges; History keeps the old logic; new columns are silently dropped from the target | Known fix: upsert or partition overwrite; Known fix: `unique_key` plus `>=` with a lookback window; Known fix: a stated full refresh, or `append_new_columns` / `fail` | no | Data integrity (Backfill), Data integrity; Correctness | Rel Idempotency row; S42 (late data); new | defer: no dbt or pipeline case in the lens set | https://airflow.apache.org/docs/apache-airflow/stable/best-practices.html https://docs.getdbt.com/docs/build/incremental-models |
| X166 | B123, B124 | reviewer | Rows: windows on processing time where results must be reproducible, late elements unhandled; database or network calls at DAG top level, data passed between tasks through local files | Results change on replay or lag; late events are lost; Parse-loop load on the scheduler; tasks fail on another worker | Event time with watermarks and an explicit lateness policy; Calls inside tasks; remote storage or XCom | no; partly | Correctness, Scalability; Reliability | S42 (late data); new | defer: no streaming or Airflow case; source coverage partial | https://nightlies.apache.org/flink/flink-docs-stable/docs/concepts/time/ https://airflow.apache.org/docs/apache-airflow/stable/best-practices.html |
| X167 | C96 | reviewer | Row: a non-UTF-8 charset declared in new HTML, API or storage configuration | Mojibake or rejected input for non-Latin text | UTF-8 declared end to end | no | Data integrity / migrations | S49 | defer: rare; belongs with DBA rows | https://www.w3.org/International/quicktips/ |
| X168 | B32, B35 | reviewer | No model rows for column-type conventions (`timestamp` without zone, `money`, `char(n)`, `serial`, `varchar(n)`) or 32-bit primary keys | Lost zone context, padding, awkward sequences; Sequence exhaustion stops inserts | Use `timestamptz`, `numeric`, `text`, identity; `bigint` | yes (squawk `prefer-timestamptz`, `ban-char-field`, `prefer-text-field`, `prefer-identity`); yes (squawk `prefer-bigint-over-int`) | Data integrity (Data correctness), Scalability | Data correctness row; S46; new | reject: linter-owned conventions (squawk); list only as delegated to the tool | https://wiki.postgresql.org/wiki/Don%27t_Do_This https://squawkhq.com/docs/rules |

## P7 api-contract

- Trigger (paths and manifests at base, never PR text): `openapi*.{yaml,json}`, `*.proto`, `buf.yaml`, `*.graphql`, exported symbols of a published package, CLI entry points (`bin/**`, `cmd/**`).
- Enriches: API / backward-compat, error handling.
- Work product the reader must build: a base-versus-head contract table per changed function, endpoint or command: inputs, return, errors, side effects, nullability, defaults, exit codes.
- Known-fix refutations: added optional field; message-only change with a stable code; hidden alias with a deprecation warning; all callers in the repo updated; version 0.y.z; default implementation on a grown interface; spec generated from code.

| id | src | skill | change | failure it catches | known fix / refutation | linter-owned | enriches | overlaps | verdict + reason | source |
|---|---|---|---|---|---|---|---|---|---|---|
| X169 | A47 | reviewer | Row: an override added by the diff throws "not supported", requires more than the base method (stronger precondition), guarantees less, or throws a new exception type. Finding names one caller that holds the base type | Code written against the base type fails at run time for the new subtype | Fix: Replace Inheritance with Delegation, Extract Superclass. Refuted when no code uses the base type polymorphically | partly (`python:S2638`) | correctness, API/back-compat | new | adopt: contract rules are checkable; caller evidence keeps it precise | https://en.wikipedia.org/wiki/Liskov_substitution_principle |
| X170 | A48 | reviewer | Row: the diff adds an abstract method to a published interface or base class that has implementers outside the diff | Compile or load failure for every other implementer; no-op stubs that later misbehave (interface segregation) | Fix: a default implementation, or a new narrower interface. Refuted when all implementers are in the repo and updated in the diff | no | API/back-compat | S44, S34 | adopt: concrete break with a standard fix | https://en.wikipedia.org/wiki/SOLID |
| X171 | A49 | reviewer | Row: the diff changes observable but undocumented behaviour of a published function (error text, ordering, defaults, timing). Evidence: a grep hit of a dependent, or a test that asserts on it | Dependents that relied on the old behaviour break though the contract "did not change" | Refuted when grep finds no dependent and the function is internal | no | API/back-compat | S44 | adopt: asks for grep evidence of a dependent instead of speculation | https://www.hyrumslaw.com/ |
| X172 | B43 | reviewer | Row: the shape of a cached or serialised object changes while the cache key stays the same | During a mixed deploy old code reads new entries (or the reverse): deserialisation errors or mass discards that stampede the origin | Known fix: version in the key or in the payload; tolerant deserialisation | no | API / backward-compat; Reliability | new | adopt: a back-compat surface the API dimension does not name | https://builder.aws.com/content/3K9TeXp6strMiJ4vhakpRD7BQWO/caching-challenges-and-strategies |
| X173 | B77 | reviewer | Row: a stored or replayed event type changes shape with no upcaster or version | Old events can no longer be read on replay; event-carried state consumers break | Additive change, or a new event version with conversion | partly (schema registry) | API / backward-compat | S44; Dim API / backward-compat | adopt: persisted events are a compat surface the dimension text does not name | https://martinfowler.com/articles/201701-event-driven.html |
| X174 | B80 | both | Row: a consumer that fails on unknown fields or throws on an unknown enum value | A compatible provider extension (new field, new enum value) breaks the consumer | Known fix: ignore unknown fields; an explicit unknown branch | partly | API / backward-compat | S44 | adopt: consumer side, where the repo has the evidence | https://martinfowler.com/bliki/TolerantReader.html |
| X175 | B93 | reviewer | Row: a changed default (page size, sort order, flag default, presence of default-valued fields in output) on an existing public interface | Clients relying on the old default behave differently with no signature change | Known fix: keep the default within the major version; refutation: internal-only interface with all callers in the repo updated | no | API / backward-compat | Dim API / backward-compat (safe defaults) | adopt: breaking change with an unchanged signature | https://google.aip.dev/180 |
| X176 | B94 | both | Row: pagination added to an existing list endpoint with a default page size; fixer rule: never close an unbounded-read finding on a public endpoint this way without escalation | Old clients read the first page and believe they have everything: silent partial data | Known fix: opt-in pagination that keeps the old default, with a cap; or a versioned endpoint; refutation: all callers are in the repo and are updated | no | API / backward-compat; Scalability (Unbounded reads) | Scal Unbounded reads row (pulls the other way) | adopt: two existing rows conflict here and the fixer can cause the break | https://google.aip.dev/158 |
| X177 | B99 | both | Row: a full-replace update handler that maps a partial request onto the entity and saves every field | Fields the client did not send (or does not know) are overwritten with null or defaults: data loss | Known fix: PATCH with a field mask or merge of present fields only | no | Data integrity; API / backward-compat | new | adopt: data-loss path in ordinary CRUD diffs | https://google.aip.dev/134 |
| X178 | B101, B102, C46 | reviewer | Error-model rows: machine-readable code or reason of an existing error changes, or dynamic data moves into the message; problem-details `status` differs from the HTTP status; `type` URI of an existing problem changes | Clients key on `type`; intermediaries and clients disagree on the status; Client branches on the code stop matching; clients start parsing messages; Clients and support tooling parse human message text and break when wording changes | Known fix: same status in both; a new `type` for a new problem only; Stable (reason, domain) pairs; data in metadata; Stable code present; message-only change (this refutes a false "breaking change" finding) | no | API / backward-compat; Error handling, API / backward-compat | Dim Error handling; new; S71 | adopt: error codes are contract and the dimension text does not say so | https://www.rfc-editor.org/rfc/rfc9457.html https://google.aip.dev/193 |
| X179 | B104, C42, D30 | both | When an OpenAPI file changes and oasdiff (or a peer) is configured at base, run `oasdiff breaking` base vs head in the sandbox: ERR results go to the API agent as facts, WARN as `question:`; the model checks only drift between handler and spec | Duplicate, lower-precision findings on what the tool gates; spec and handler diverging; A removed property or a new required parameter that breaks existing clients; Breaking provider change merged with green unit tests | Refutation: the spec is generated from the code; oasdiff reports no ERR; endpoint is below the stability level the host declares (draft, alpha, beta); Run the tool; a passing verification refutes the finding | yes for spec diff; no for drift; yes; yes (the broker or diff tool decides) | API / backward-compat | S44, R#48; R#48, S21; S44; R#48 | adopt: tool verdict replaces model guesses on spec diffs; the lens set has one OpenAPI pair | https://github.com/oasdiff/oasdiff https://github.com/oasdiff/oasdiff/blob/main/docs/BREAKING-CHANGES.md https://docs.pact.io/consumer |
| X180 | B108 | reviewer | Row: a persistence entity returned directly as the API response | A new column is exposed on the wire without a decision; schema and contract change together | Known fix: a response DTO; refutation: an explicit serializer allowlist | no | API / backward-compat; Privacy | Arch Contracts row | adopt: concrete exposure path with a clear refutation | https://blog.cleancoder.com/uncle-bob/2012/08/13/the-clean-architecture.html |
| X181 | C45, C65 | both | Deprecation rows: `deprecated: true` or a new deprecation needs a named replacement, a start version or date, and a runtime warning; when Deprecation and Sunset headers are set, Sunset is not earlier than Deprecation | Clients learn of a removal only when calls fail; A deprecation nobody sees until removal | Replacement and date documented; headers consistent; Warning present and replacement named | partly; no | API / backward-compat | C42; C45 | adopt: NOTE with a known fix; small and checkable | https://www.rfc-editor.org/rfc/rfc9745.html https://kubernetes.io/docs/reference/using-api/deprecation-policy/ |
| X182 | C49 | reviewer | Known-fix rows for API compat: breaking = remove or rename, change a field type, change a default, add a required request field, change the format of an existing value; not breaking = add an optional field, add a value to a request-only enum | Missed breaks (changed default) and false breaks (added optional field) | The "not breaking" half of the table is the refutation | no | API / backward-compat | S64, S77 | adopt: one table serves recall (changed default) and precision (added optional field) | https://google.aip.dev/180 |
| X183 | C52 | reviewer | `cli` rows: (a) a failure path that exits 0; (b) errors written to stdout or data written to stderr; (c) a flag removed or renamed with no alias and warning; (d) changed default output that scripts parse | Automation that depends on exit codes or output breaks silently after upgrade | Flag kept as hidden alias with a deprecation warning; stable output offered behind `--json` or `--plain` and unchanged | no | API / backward-compat | S77 | adopt: applies to shell-script repos, this one included | https://clig.dev/ |
| X184 | E24 | reviewer | Per changed function, a base-versus-head contract table (accepted inputs, return, errors, side effects, nullability); a correctness WARNING or CRITICAL cites the row that changed | Findings about behaviour that did not change; missed silent contract change | Row identical at base and head means `pre-existing` | no | correctness, API and back-compat | personas.md trap breaker 2, R24; new: base/head table | adopt: the base-versus-head contract table is the work product for the correctness and api packs | https://arxiv.org/abs/2408.02232v4 |
| X185 | A98 | reviewer | Row: the diff changes `%w` to `%v` or the reverse, or returns a bare sentinel, on an exported function. Check callers for `errors.Is`/`errors.As` or `==` | Callers matching the wrapped error stop matching; or an implementation type leaks into the API | "Wrapping an error makes that error part of your API." Fix: wrap what callers may test, hide the rest; compare with `errors.Is` | no | API/back-compat, error handling | S33, S44 | defer: with the Go profile; good candidate row | https://go.dev/blog/go1.13-errors |
| X186 | B78 | both | Row: the schema change and the deploy order must match the compatibility mode: BACKWARD means consumers upgrade first, FORWARD means producers first; only optional fields may be added or removed under FULL | Deserialisation failures during rollout | Refutation: the registry compatibility check runs in CI or at publish | yes (schema registry check) | API / backward-compat | S44 | defer: schema-registry deploy order; no registry case in the lens set | https://docs.confluent.io/platform/current/schema-registry/fundamentals/schema-evolution.html |
| X187 | B89, B90 | both | Protobuf: deleted field numbers and enum values must be `reserved`; type change, repeated to scalar, move into `oneof`, default change, added required field; finding only when no `buf.yaml` breaking config is at base | A reused tag decodes old data as the new field: silent corruption; Wire or generated-code breakage | Known fix: `reserved`; refutation: buf breaking is configured; Add a new field | yes (buf `FIELD_NO_DELETE_UNLESS_NUMBER_RESERVED`); yes (buf `FIELD_SAME_TYPE` and peers) | API / backward-compat | S44 | defer: S44 already names protobuf field numbers; fully buf-owned where configured; no proto case | https://buf.build/docs/breaking/rules/ https://protobuf.dev/best-practices/dos-donts/ |
| X188 | B91, B92 | reviewer | Rows: enum zero value with business meaning; one message for RPC and storage; new enum value added to a response or event (`question:` only) | An absent field decodes as a real state; storage format frozen by API needs; Clients with closed enums fail | `*_UNSPECIFIED = 0`; separate messages; Open-ended value lists; unknown branch | partly (buf lint covers the enum suffix); no | API / backward-compat; Design, API / backward-compat | S44; S44; B80 | defer: half lint-owned; the breaking consumer is usually outside the repo | https://protobuf.dev/best-practices/dos-donts/ https://opensource.zalando.com/restful-api-guidelines/ |
| X189 | B100, B103 | reviewer | Rows: update endpoint with no version or etag check; state change behind `GET`, or retried `POST`/`PATCH` with no idempotency key | A later writer overwrites an earlier one; Prefetchers, caches and retries repeat the write | Etag or version column; mismatch is refused; Non-idempotent methods carry the key; reads stay safe | no; partly | Concurrency, Reliability (Idempotency) | Data Transactions row; Rel Idempotency row | defer: hardening the PR did not set out to do; source supports half | https://google.aip.dev/154 https://datatracker.ietf.org/doc/html/draft-ietf-httpapi-idempotency-key-header |
| X190 | B105, B129 | reviewer | GraphQL rows: nullable field made non-null in a resolver that can fail; list resolver with per-item fetch and no batching; list field with no pagination; no depth or complexity limit on a public schema | A failure nulls the nearest nullable parent: a larger part of the response disappears; One query fans out to N+1 fetches or unbounded work | Keep it nullable unless null is never valid; DataLoader; paginated list fields; demand control | partly (schema diff tools); no | API / backward-compat, Scalability (N+1, Fan-out) | S44 (GraphQL nullability); Scal N+1 row; S44 | defer: no GraphQL case in the lens set | https://graphql.org/learn/schema-design/ https://graphql.org/learn/performance/ |
| X191 | B122 | reviewer | Row plus routing: a column removed, renamed or retyped in a model that others reference; with an enforced contract, delegate to the build | Downstream models and dashboards break or misread | Refutation: contract enforced (the build fails by itself); no downstream reference in the repo | yes when contracts are enforced | API / backward-compat | S44 | defer: treats a table as an API, but no dbt contract case exists | https://docs.getdbt.com/docs/mesh/govern/model-contracts |
| X192 | C43 | reviewer | Deterministic co-change `question:`: a route added or changed in code while the OpenAPI file is untouched, or the reverse | Published contract and implementation diverge | Spec is generated from code at build time (generator config at base) | no | API / backward-compat | S17, C9 | defer: needs per-framework route detection first | https://spec.openapis.org/oas/v3.1.0.html |
| X193 | B142, B143 | reviewer | No rows for "all observable behaviour is depended on" as a general lens, or REST conventions (date-time format, money object shape, media-type versioning) | Any behaviour change; Convention drift | Guideline text | no; partly (API linters) | API / backward-compat | Dim API / backward-compat; S46 (money) | reject: unfalsifiable as a row, or one organisation's style conventions | https://www.hyrumslaw.com/ https://opensource.zalando.com/restful-api-guidelines/ |

## P8 messaging and jobs

- Trigger (paths and manifests at base, never PR text): broker, queue or job client in manifests at base (Sidekiq, Celery, BullMQ, Kafka or SQS clients); `jobs/**`, `workers/**`, `consumers/**`.
- Enriches: reliability / resilience, concurrency.
- Work product the reader must build: a delivery table per handler: effect when it runs twice, runs concurrently, crashes before the ack, crashes after the effect.
- Known-fix refutations: handler whose effect is a keyed overwrite or upsert; unique constraint that absorbs the duplicate; `FOR UPDATE SKIP LOCKED` claim; outbox in the same transaction; same-database transactional queue.

| id | src | skill | change | failure it catches | known fix / refutation | linter-owned | enriches | overlaps | verdict + reason | source |
|---|---|---|---|---|---|---|---|---|---|---|
| X194 | B22 | both | Row: workers poll a jobs table with `SELECT ... LIMIT n` and then update, with no `FOR UPDATE SKIP LOCKED` | Two workers claim the same job, or block each other | Known fix: `FOR UPDATE SKIP LOCKED` in the claiming query; counter-row: `SKIP LOCKED` in a non-queue read is a finding (inconsistent view) | no | Concurrency; Reliability (Idempotency) | S53 (background jobs) | adopt: both directions are concrete and documented | https://www.postgresql.org/docs/current/sql-select.html |
| X195 | B24, B66 | both | Row: an HTTP call, email, job enqueue, message publish or second-connection statement inside a database transaction block, or a publish after commit with no outbox. Known fix: after-commit hook or outbox table written in the same transaction; refuted by a same-database transactional queue | Locks and a pooled connection held for the call's duration; the side effect is not rolled back; a job runs before the commit and misses the row; Consumers act on a row that rolls back or is not yet visible; or the event is lost on a crash after commit | Known fix: after-commit hook or outbox; refutation: the call is on the same connection and transactional (same-database queue); Known fix: write to an outbox table in the same transaction and relay it; refutation: a same-database transactional queue | partly (GitLab cop, isolator-style checks); no | Reliability (Partial failure); Scalability (Hot-path cost), Reliability (Partial failure) | Rel Partial failure row; Rel Partial failure row names outbox; this adds the publish-before-commit form | adopt: frequent and concrete; adds the publish-before-commit form to the existing partial-failure row | https://docs.gitlab.com/development/database/transaction_guidelines/ https://microservices.io/patterns/data/transactional-outbox.html |
| X196 | B67 | reviewer | Refutation row: operations that are idempotent by nature (set to a value, upsert by key, delete by id) need no dedupe store | False WARNING "handler not idempotent" on a handler that is | The handler's effect is a keyed overwrite; a unique constraint absorbs the duplicate | no | Reliability (Idempotency) | Rel Idempotency row; S53 | adopt: known_fix: direct answer to the reliability-07-twin false blocker | https://microservices.io/patterns/data/transactional-outbox.html |
| X197 | B68 | both | Row: dedupe done as "check seen, process, mark seen" in separate steps or stores | Concurrent redeliveries both pass the check; a crash between effect and mark replays it | Known fix: insert the message id under a unique constraint in the same transaction as the effect | no | Reliability (Idempotency) | Rel Idempotency row | adopt: the defect inside the fix the idempotency row asks for | https://aws.amazon.com/builders-library/making-retries-safe-with-idempotent-APIs/ |
| X198 | B69 | reviewer | Row: offset committed or message acknowledged before processing completes (auto-commit, auto-ack) | A crash after the ack loses the message | Known fix: ack after processing; refutation: loss is acceptable and stated (metrics sampling) | no | Reliability (Recovery) | S53 (at-least-once) | adopt: one flag or call order; trigger is a restart | https://www.rabbitmq.com/docs/confirms |
| X199 | B85, B86 | both | Idempotency-key rows: key recorded in a different transaction from the mutation; reused key with different parameters accepted; two concurrent requests with one key both run. Known fix: record atomically, store a request fingerprint (reject mismatch 422), lock the key (409 while in flight) | A crash between them yields a key with no effect, or an effect with no key: the retry duplicates or is refused; A second, different operation is silently dropped or the same one runs twice | Known fix: record the key and the mutation atomically; Known fix: store a request fingerprint and reject a mismatch (422); lock the key and answer 409 while in flight | no | Reliability (Idempotency) | Rel Idempotency row (key missing); Rel Idempotency row | adopt: correctness of the idempotency key the existing row asks for | https://aws.amazon.com/builders-library/making-retries-safe-with-idempotent-APIs/ https://datatracker.ietf.org/doc/html/draft-ietf-httpapi-idempotency-key-header |
| X200 | B63 | reviewer | Row: a TTL lock (Redis `SET NX PX`, Redlock) guards correctness, and the protected write carries no fencing token | A pause past the TTL lets two holders write; checking expiry before the write does not help | Known fix: a monotonically increasing token the store rejects when stale, a database constraint, or a versioned conditional write; refutation: the lock only avoids duplicate work (efficiency) | no | Concurrency | new | defer: no distributed-lock case in the lens set; keep the efficiency/correctness refutation for when one exists | https://martin.kleppmann.com/2016/02/08/how-to-do-distributed-locking.html |
| X201 | B70, B71, B72, B73 | reviewer | Broker rows: exactly-once claimed while the handler writes to an external system; events published with no entity key and applied without a version check; partition count or key scheme changed on a keyed topic; offsets committed before a thread pool finishes | Exactly-once covers Kafka-to-Kafka; external writes still duplicate; Ordering holds only within a partition: updates for one entity arrive out of order and an older state overwrites a newer one; Per-key order breaks across the change; Out-of-order effects and loss of in-flight work on a crash | Known fix: idempotent sink, or offsets stored atomically with the output; Known fix: key by aggregate id; consumer ignores versions older than stored; New topic and migration; Commit after completion; per-key serial execution | no | Reliability (Idempotency), Correctness; Reliability, Reliability, Concurrency; Reliability | Rel Idempotency row; new; S53 | defer: broker-specific; the lens set has no Kafka or broker case (S14) | https://docs.confluent.io/kafka/design/delivery-semantics.html |
| X202 | B75 | reviewer | Row: queue visibility timeout (or its equivalent) shorter than the handler's processing time, with no extension | The message becomes visible mid-processing and a second consumer runs it concurrently | Known fix: timeout above expected processing time, heartbeat extension; DLQ for persistent failures | no | Reliability (Idempotency) | S53 | defer: needs the IaC timeout and the handler in one repo; no case | https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/sqs-visibility-timeout.html |
| X203 | B81, B82, B84 | reviewer | Saga and event-sourcing rows: irreversible step before steps that can still fail with no compensation; saga isolation anomalies; replay re-triggering external interactions | The saga cannot be undone; inconsistent state nothing repairs; Another flow acts on state later compensated; Emails or calls repeated on a rebuild | Known fix: order compensable steps first, the pivot next, retryable (idempotent) steps last; Semantic lock (pending flag), reread values; Gateways disabled during replay | no | Reliability (Partial failure), Data integrity, Reliability | Rel Partial failure row (compensation); new | defer: design-level; rarely decidable from one diff; no saga or event-sourced case | https://learn.microsoft.com/en-us/azure/architecture/patterns/saga https://martinfowler.com/articles/201701-event-driven.html |
| X204 | B87, B88 | reviewer | Rows: key retention shorter than the clients' retry window; foreign state mutation between local transactions with no recovery point | Late retries duplicate; A retry cannot tell whether the external call happened | Retention policy published and above the retry horizon; Recovery points stored on the key; a completer job | no | Reliability, Reliability (Partial failure) | new; Rel Partial failure row | defer: needs client behaviour the diff does not show; overlaps the partial-failure row | https://brandur.org/idempotency-keys |

## P9 reliability and SRE

- Trigger (paths and manifests at base, never PR text): `*.tf`, Kubernetes YAML (kind/apiVersion), `Chart.yaml`, `Dockerfile*` and entrypoint scripts, alert rule files, `runbooks/**`, HTTP or gRPC client construction in changed files.
- Enriches: reliability / resilience, operability / deployability.
- Work product the reader must build: a failure table per new external call or infra resource: where the timeout comes from, which layer retries, what happens on a dependency outage, a restart and a deploy; for IaC the plan effect per resource (create, update, replace, destroy).
- Known-fix refutations: timeout set on the client or session; retry budget instead of a breaker; limit present so the request is implied; no liveness probe on a process that exits on failure; `moved` block; `unhealthyPodEvictionPolicy: AlwaysAllow`; static config for a release toggle; fail fast instead of a fallback.

| id | src | skill | change | failure it catches | known fix / refutation | linter-owned | enriches | overlaps | verdict + reason | source |
|---|---|---|---|---|---|---|---|---|---|---|
| X205 | B51 | reviewer | Row: a retry wrapper added around a client or SDK that already retries, or retries at two layers of the same call chain | Retries multiply across layers (3 retries at 5 layers = 243x load on the failing dependency) | Known fix: retry at one layer, with a budget; refutation: the inner client's retries are disabled in config | no | Reliability (Retries) | Rel Retries row (limit, backoff, jitter, idempotency) | adopt: layering is the amplification mechanism and is absent from the retries row | https://builder.aws.com/content/3EumjoZascWd1oZiEgL8ORlv3qE/timeouts-retries-and-backoff-with-jitter |
| X206 | B52 | both | Row: a retry policy that retries client errors (4xx, validation) or every exception type | Pointless load and delayed failure; a non-idempotent call repeated | Known fix: retry only transient classes | no | Reliability (Retries) | Rel Retries row | adopt: visible in the retry predicate | https://builder.aws.com/content/3EumjoZascWd1oZiEgL8ORlv3qE/timeouts-retries-and-backoff-with-jitter |
| X207 | B53 | reviewer | Refutation row: a retry budget or token bucket is a valid alternative to a circuit breaker | False finding "no circuit breaker" where a budget exists | Token bucket or per-process retry budget present | no | Reliability (Degradation) | Rel Degradation row | adopt: known_fix: stops a hardening demand | https://sre.google/sre-book/addressing-cascading-failures/ |
| X208 | B54 | reviewer | Row: an outgoing gRPC or HTTP call made from a request handler without the incoming deadline or context | gRPC sets no default deadline; the callee works on after the caller gave up; work piles up | Known fix: propagate the context or remaining budget; long handlers check cancellation; refutation: Java and Go propagate by default when the context is passed | no | Reliability (Timeouts) | Rel Timeouts row; S33 (Go ctx) | adopt: protocol fact plus a language refutation | https://grpc.io/docs/guides/deadlines/ |
| X209 | B55 | reviewer | Refutation row: a timeout set once on the client, session or SDK config covers every call; only a connect timeout without a request timeout does not | False "call with no timeout" on a call whose client is configured elsewhere; real miss when only one of the two is set | Client-level connect and request timeouts present | partly (some linters flag per-call omissions) | Reliability (Timeouts) | Rel Timeouts row | adopt: known_fix: read the client construction before raising "no timeout" | https://docs.aws.amazon.com/wellarchitected/latest/reliability-pillar/rel_mitigate_interaction_failure_client_timeouts.html |
| X210 | B58 | both | Row: a new fallback path that is more complex than the primary and has no test; and its mirror: the absence of a fallback is never a finding by itself | The fallback runs only in an outage, fails there, and can widen it (a database fallback turned a partial outage into a full one) | Refutation: fail fast and let the caller retry; a fallback exercised continuously (failover) or covered by a test | no | Reliability (Degradation) | Rel Degradation row (asks for a fallback only when the PR says the dependency is flaky) | adopt: counters the pull of the degradation row toward "add a fallback" | https://builder.aws.com/content/3EuS9Sakq7L3VLQIF3qzfMfke1Y/avoiding-fallback-in-distributed-systems |
| X211 | B60, D32 | reviewer | Row: a liveness probe (restart trigger) that calls a shared dependency | A dependency blip restarts or removes the whole fleet; Dependency outage restarts every pod; cascading failure under load | Known fix: liveness is local only; dependency checks belong to readiness, with care; Fix: liveness reports the process only; readiness may check required back-ends. Refuted when the dependency check is on the readiness endpoint only | no | Operability; Reliability (Startup and shutdown), Operability / deployability | Rel Startup row (readiness before dependencies ready); S50; OPS "Health" (asks the opposite direction: healthy while dependency is down) | adopt: stops the readiness row being read as "probe dependencies everywhere" | https://builder.aws.com/content/3Ev53O39izHCtWLzp4XU6t8PC1O/implementing-health-checks https://kubernetes.io/docs/concepts/configuration/liveness-readiness-startup-probes/ |
| X212 | B61 | reviewer | Row: local state (config, flags, cached lookups) cleared or replaced with empty when a refresh fails | A dependency blip becomes an outage | Known fix: keep the last known good value | no | Reliability (Degradation) | Rel Degradation row | adopt: visible in the refresh error path | https://docs.aws.amazon.com/wellarchitected/latest/reliability-pillar/rel_mitigate_interaction_failure_graceful_degradation.html |
| X213 | C34 | reviewer | Script: each new alert rule (Prometheus rule files, `alerts/**`) carries a runbook link, and a repo-relative link target exists | A page fires with no playbook entry | Annotation present and target exists; host stores runbooks outside the repo (declared at base) | no | Operability / deployability | operability "Alerting" row | adopt: makes the existing Alerting prose row deterministic; host-artifact bound | https://sre.google/workbook/on-call/ |
| X214 | C36 | both | Pattern list over changed runbooks and migration guides: `kubectl delete`, `DROP`, `TRUNCATE`, `terraform destroy`, `rm -rf`, force-push; each needs a stated precondition and an explicit environment or namespace | Copy-paste of a destructive command into production during an incident | Command scoped by placeholder or explicit namespace, with a dry-run or confirmation step before it | no | Operability / deployability | F#84 | adopt: greppable; concrete failure; clear fix | https://sre.google/workbook/on-call/ |
| X215 | C54 | reviewer | Row: a new prompt (read, input, confirm) with no TTY check and no `--no-input` or `--yes` path | A CI job or an agent run hangs waiting for input | Prompt guarded by an isatty check, or a flag supplies the answer and the missing-input case fails with a message | no | Reliability / resilience | S77 | adopt: concrete; relevant to agent-driven harness scripts | https://clig.dev/ |
| X216 | C124 | reviewer | Extend the Cost row for IaC with scenarios: new bucket or log group with no lifecycle or retention; cross-region or cross-zone data path added; storage or instance class jump | Spend that grows without bound and shows up only on the bill | Lifecycle or retention defined in a separate resource or module default (search before raising); change is a deliberate, stated capacity decision | no | Operability / deployability | operability "Cost" row, S50 | adopt: each row names the growth and the refutation that most often makes it false | https://docs.aws.amazon.com/wellarchitected/latest/cost-optimization-pillar/welcome.html |
| X217 | C126, D38, D39 | reviewer | Refine the existing row: a missing request is refuted when a limit is set (the limit becomes the request); a missing memory limit is the finding; a missing CPU limit means no throttling, not an outage | False "no resource requests" findings; missed unbounded memory; False finding from OPS "no resource requests and limits"; Vague "limits too low" WARNING with no scenario | Limit present, so request is implied; namespace defaults at base; Finding stands only when neither is set and no LimitRange supplies a default; Scenario names the load and the mechanism, or it is a NOTE | no; partly (kube-linter, checkov) | Operability / deployability | operability "Infrastructure as code" row; OPS "Infrastructure as code"; DIM (WARNING needs its scenario) | adopt: corrects an existing row with platform facts; precision gain | https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/ |
| X218 | D34 | reviewer | Known-fix entry: a missing liveness probe is not a finding when the process exits on failure (kubelet restarts per `restartPolicy`); a missing readiness probe is not needed for draining on deletion | False WARNING "no liveness/readiness probe" on a correct manifest | The docs state both; the finding stands only for a deadlock-capable process or a pod that receives traffic before it can serve | no | Operability / deployability | OPS "Health"; S64 | adopt: pure precision row | https://kubernetes.io/docs/concepts/configuration/liveness-readiness-startup-probes/ |
| X219 | D37 | reviewer | Known-fix entry: `unhealthyPodEvictionPolicy: AlwaysAllow` is the standard remedy for a crash-looping pod blocking a drain | Reviewer flags it as weakening availability | The docs: it does not weaken protection for healthy pods | no | Operability / deployability | S64 | adopt: refutation text only | https://kubernetes.io/docs/tasks/run-application/configure-pdb/ |
| X220 | D40 | reviewer | Row "entrypoint wrapper without `exec`" (shell script or shell-form ENTRYPOINT starts the app as a child) | App is not PID 1, never receives SIGTERM, is killed after the grace period with in-flight work dropped | Fix: `exec "$@"` in the script, exec-form instructions. Refuted when the script ends in `exec` or an init process forwards signals | partly (hadolint DL3025 covers CMD form only) | Reliability / resilience | REL "Startup and shutdown" | adopt: gives the startup/shutdown row a container-level cause; visible in the entrypoint script | https://docs.docker.com/build/building/best-practices/ |
| X221 | D42, D43 | both | Terraform rows: resource or module renamed with no `moved` block; `count` changed to `for_each` (or the reverse) with no `moved` mapping. Plan destroys and recreates; refuted by `moved` blocks in the diff or a stateless resource | Plan destroys the object and creates a new one; data loss for a stateful resource; Every instance is destroyed and recreated | Fix: `moved { from, to }`. Refuted when a `moved` block is in the diff or the resource is stateless; Fix: one `moved` block per index-to-key mapping | no | Operability / deployability | OPS "Infrastructure as code" (replacement of a stateful resource); S50; OPS; S50 | adopt: names the mechanism behind the existing stateful-replacement row; fix is one block | https://developer.hashicorp.com/terraform/language/modules/develop/refactoring |
| X222 | D44 | reviewer | Row "`prevent_destroy` is not protection when the block itself is removed" | Reviewer or author trusts `prevent_destroy`; deleting the resource block still destroys the object | Fix: remove from state first. Refutes a false "safe because prevent_destroy" claim and a false "must add prevent_destroy" as sufficient | no | Operability / deployability | OPS "Infrastructure as code" (`prevent_destroy` removed) | adopt: corrects the mental model behind the existing `prevent_destroy` row | https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle |
| X223 | D61 | reviewer | Row "ops kill switch needs a release to change" (hard-coded constant presented as a kill switch) | Cannot turn the feature off during an incident | Dynamic configuration for ops toggles. Refuted for release toggles, where static config in source control is the preferred form | no | Operability / deployability | OPS "Rollout" | adopt: carries the refutation that stops a false "flag should be dynamic" | https://martinfowler.com/articles/feature-toggles.html |
| X224 | B56, B57 | reviewer | Circuit-breaker rows: one breaker shared across independent shards or tenants; retries that continue while the breaker is open | One failing shard opens the breaker for all; Retries defeat the breaker | Breaker keyed per resource; Retry treats breaker-open as non-transient | no | Reliability (Degradation), Reliability (Retries) | new; Rel Retries row | defer: low prevalence; needs both policies in view | https://learn.microsoft.com/en-us/azure/architecture/patterns/circuit-breaker |
| X225 | B59, B62 | reviewer | Rows: blocking call to a new dependency on a pool shared with unrelated work; periodic work on every instance at the same wall-clock time | A slow dependency exhausts the shared pool and fails unrelated requests; Synchronised spikes | Dedicated pool or semaphore per dependency; Jitter on timers | no | Reliability (Resource exhaustion), Scalability | Rel Resource exhaustion row; S31, S32, S35; Rel Retries row (jitter) | defer: per-runtime forms sit in stack rows; NOTE-level without load evidence | https://learn.microsoft.com/en-us/azure/architecture/patterns/bulkhead https://builder.aws.com/content/3EumjoZascWd1oZiEgL8ORlv3qE/timeouts-retries-and-backoff-with-jitter |
| X226 | B64, B114 | reviewer | Multi-instance rows: an in-process mutex protecting an invariant; an in-process scheduler or timer doing work that must happen once. Known fix: database constraint, leader lock or external scheduler; refuted by single instance in manifests | No mutual exclusion across instances; The job runs once per instance: duplicate emails, charges or writes | Database constraint, row lock, or B63's fenced lock; refutation: single-instance by declaration; Known fix: a leader lock or an external scheduler; idempotent job; refutation: single instance by manifest | no | Concurrency, Reliability (Idempotency) | Dim Concurrency; S53 | defer: both need a replica-count fact that S17 does not print; `question:` only until it does | https://12factor.net/ |
| X227 | C123, C125, C127 | reviewer | FinOps rows: infracost delta on Terraform diffs; owner and cost tags on new resources when a tag policy exists at base; metered third-party call per request or in a loop with no cache, batch or cap | Unnoticed cost jumps; Spend nobody can attribute; Cost scales with traffic or with an attacker's requests | Provider-level default tags; module applies tags; Cache, batching, quota or budget guard on the path | yes; no | Operability / deployability, Scalability / capacity | R#48; S50; scalability "hot-path cost" | defer: needs an API key and network, a host tag policy, or a case set | https://www.infracost.io/docs/ https://docs.aws.amazon.com/wellarchitected/latest/cost-optimization-pillar/welcome.html |
| X228 | D33, D35, D45 | reviewer | Rows: slow start handled by stretching `initialDelaySeconds` with no `startupProbe`; PDB that blocks every eviction (`maxUnavailable: 0`, `minAvailable` equal to replicas); `ignore_changes = all` or on an attribute this PR manages (refuted when another controller owns the attribute) | Restart loop on slow start, or slow deadlock detection afterwards; `kubectl drain` hangs; node upgrades stall; Terraform never plans updates; the change in the PR has no effect | Fix: `startupProbe` on the liveness endpoint with a higher `failureThreshold`. Refuted when start time is under `initialDelaySeconds + failureThreshold x periodSeconds`; Fix: at least 2 replicas with `maxUnavailable: 1`. Refuted when the single instance is deliberate and documented; Refuted when the ignored attribute is owned by another controller (autoscaler-set capacity): that is the standard fix | partly (kube-linter); partly (tflint rules vary) | Operability / deployability | S50 (probes named, no content); S50 (PDB named, no content); new | defer: new Kubernetes and Terraform finding types; the lens set has one pair each for Terraform and k8s, so they wait for S14 seeds | https://kubernetes.io/docs/concepts/configuration/liveness-readiness-startup-probes/ https://kubernetes.io/docs/tasks/run-application/configure-pdb/ https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle |
| X229 | D36 | reviewer | Row "PDB selector errors": empty selector `{}` (matches every pod in the namespace) or a pod matched by two PDBs | Evictions rejected by the API; drain blocked | Fix: same selector as the controller, one PDB per pod set | no | Operability / deployability | new | defer: rare; no PDB selector case | https://kubernetes.io/docs/tasks/run-application/configure-pdb/ |
| X230 | D41 | reviewer | Row "no preStop delay or drain while endpoints are still being removed" | Requests routed to a terminating pod | n/a | no | Reliability / resilience | REL "Startup and shutdown" | defer: the fetched page was truncated before its termination section, so the claim is not source-verified here | https://kubernetes.io/docs/concepts/workloads/pods/pod-lifecycle/ |
| X231 | D46, D47 | reviewer | Terraform rows: `create_before_destroy` on a resource with a unique-name constraint; published module removes a `moved` block | Apply fails because two objects cannot coexist; Consumers on the old address plan delete and recreate | Fix: name prefix or generated suffix; Keep the block or chain moves | no | Operability / deployability, API / backward-compat | new | defer: provider-specific or module-publisher only | https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle https://developer.hashicorp.com/terraform/language/modules/develop/refactoring |
| X232 | D48 | reviewer | Row "Deployment selector carries a mutable label" (version, chart revision) or no explicit selector | Selector changes on upgrade; the upgrade fails or orphans pods | Fix: explicit selector on stable labels only | partly | Operability / deployability | new | defer: no Helm case in the lens set | https://helm.sh/docs/chart_best_practices/pods/ |
| X233 | D51, D52 | reviewer | Alert rows: page on raw error rate over one short window or filtered by `for:`; known fix is multiwindow multi-burn-rate, refuted for low-traffic services and extreme targets | Short window: pages while the SLO is met (low precision). `for:`: intermittent spikes never alert (low recall); False "should use burn rate" finding on a low-traffic service | Fix: multiwindow multi-burn-rate (page at 14.4 over 1h and 5m, 6 over 6h and 30m; ticket at 1 over 3d and 6h, for 99.9%). Refuted for low-traffic services, where the chapter gives other options; Accept synthetic traffic, combined services or a longer window as the fix | no | Operability / deployability | OPS "Alerting"; S64 | defer: "use burn-rate alerting" is hardening the PR did not set out to do; no alert-rule case | https://sre.google/workbook/alerting-on-slos/ |
| X234 | D53, D54 | reviewer | Alert rows: page-severity alert on a cause, not a symptom; new alert duplicates an existing page | Unactionable pages; alert fatigue; Double pages for one incident | Page on user-visible symptoms; keep cause signals for debugging; Suppress or merge | no | Operability / deployability | OPS "Alerting"; new | defer: needs judgement about user-visible symptoms or a read of all rule files | https://sre.google/sre-book/monitoring-distributed-systems/ |
| X235 | D57, D58 | reviewer | Canary rows: judged before/after instead of against a simultaneous control, or on an aggregate metric; metric interval longer than the canary, or CPU as the pass metric | Time-of-day noise passes a bad release; aggregate hides canary errors; Canary passes with no usable signal | Simultaneous control; metrics broken down canary vs control; SLIs (failures, latency); interval no longer than the canary; exclude 4xx | no | Operability / deployability | OPS "Rollout" | defer: no rollout-template case in the lens set | https://sre.google/workbook/canarying-releases/ |

## P10 observability

- Trigger (paths and manifests at base, never PR text): metrics or tracing SDK in manifests at base (OpenTelemetry, Prometheus client); logging or metric calls on changed lines.
- Enriches: observability, privacy / data protection.
- Work product the reader must build: a signal list per changed operation: each metric with the value set of every attribute (bounded or not) and what on-call sees when it fails.
- Known-fix refutations: attribute with a fixed enum value set; collector redaction processor in the repo; duration recorded for all outcomes.

| id | src | skill | change | failure it catches | known fix / refutation | linter-owned | enriches | overlaps | verdict + reason | source |
|---|---|---|---|---|---|---|---|---|---|---|
| X236 | D55 | reviewer | Row "latency recorded on the success path only" | Slow errors are invisible; latency looks healthy during an outage | Record duration for all outcomes with the outcome as an attribute | no | Observability | new | adopt: NOTE; concrete, cheap, refuted by one line of code | https://sre.google/sre-book/monitoring-distributed-systems/ |
| X237 | D63 | reviewer | Row "unbounded value as a metric attribute" (user id, request id, raw URL path, error message) | Cardinality explosion: SDK memory growth, dropped series, backend cost | Fix: bounded attribute (route template, enum); ids go on spans or logs. Refuted when the attribute's value set is a fixed enum | no | Observability | OPS "Cost"; S58 | adopt: names growth and fix; one of the clearest non-linter rows | https://opentelemetry.io/docs/specs/otel/metrics/supplementary-guidelines/ |
| X238 | D64 | reviewer | Row "personal data or credentials in span attributes or baggage" (`user.email`, `user.full_name`, `client.address`, tokens) | Baggage and context are forwarded to downstream and external services and logged | Drop, truncate or allowlist; hashing small id spaces is reversible. Refuted when a collector redaction processor in the repo covers the attribute | no | Privacy / data protection | privacy-checklist (logs); SEC A09 | adopt: extends "kept out of logs" to traces and baggage | https://opentelemetry.io/docs/security/handling-sensitive-data/ |
| X239 | D65, D66, D67 | reviewer | OTel rows: context not propagated across a manual boundary; handled or retried error recorded as span Error or recorded twice; internal trace context and baggage sent to third-party endpoints | Trace breaks; a failure cannot be followed across services; Inflated error rate; alerts on errors that users never saw; Leaks internal ids and business data | Inject on send, extract on receive; Record once, only for the failing operation; leave status unset on success; Withhold propagation on external calls | no | Observability, Privacy / data protection | OPS "Diagnosis"; new | defer: diagnosis cost only, or needs to know which host is external | https://opentelemetry.io/docs/concepts/context-propagation/ https://opentelemetry.io/docs/specs/semconv/general/recording-errors/ |

## P11 performance and scalability

- Trigger (paths and manifests at base, never PR text): ORM, cache or HTTP client in manifests at base; a query, loop or fan-out on changed lines of a request or batch path.
- Enriches: performance, scalability / capacity.
- Work product the reader must build: a growth table: each new query, loop or fan-out with the variable that grows and the bound that limits it, or `unbounded`.
- Known-fix refutations: eager loading, `IN (...)` batch or DataLoader; loop bounded by a small constant or a page size; factory that pools internally; bounded admin list; immutable or config data in a per-process cache; value identical for all callers.

| id | src | skill | change | failure it catches | known fix / refutation | linter-owned | enriches | overlaps | verdict + reason | source |
|---|---|---|---|---|---|---|---|---|---|---|
| X240 | B28 | reviewer | Row: `OFFSET` paging used by an export, sync or batch job that walks a whole growing table | Rows skipped or repeated when rows are inserted between pages; cost grows with the offset | Known fix: keyset paging on a deterministic order; refutation: a bounded admin list or a small table (NOTE at most) | no | Scalability (Unbounded reads); Correctness | Scal Unbounded reads row | adopt: WARNING only for full-table walks, where a skipped row is data loss; the lens set has paging cases | https://use-the-index-luke.com/no-offset |
| X241 | B44 | both | Row: cache invalidated before the data-store write | A reader misses, reloads the old value and re-caches it: stale until TTL | Known fix: write the store first, then invalidate | no | Correctness; Data integrity | Arch Data ownership row (cache with no owner) | adopt: ordering defect with a one-line fix | https://learn.microsoft.com/en-us/azure/architecture/patterns/cache-aside |
| X242 | B47 | reviewer | Row: a cache key omits a dimension the value depends on (tenant, user, locale, permission scope, flag) | One tenant or user is served another's data | Known fix: the dimension in the key; refutation: the value is the same for all callers | no | Security; Privacy; Correctness | new (security checklist not read for this row) | adopt: highest-consequence cache defect; tied to tenant-isolation invariants | https://learn.microsoft.com/en-us/azure/architecture/patterns/cache-aside |
| X243 | B48 | reviewer | Row: a per-process in-memory cache of mutable data in a service that runs several instances | Instances disagree after a write; no instance can invalidate the others | Known fix: shared cache, short TTL, or broadcast invalidation; refutation: immutable or config data | no | Design (Data ownership) | Arch Data ownership row | adopt: gives the data-ownership row its concrete form and refutation | https://learn.microsoft.com/en-us/azure/architecture/patterns/cache-aside |
| X244 | B97 | both | Row: `page_size` or `limit` accepted from the client with no maximum | One request loads the whole table | Known fix: coerce above-maximum values down to the cap | no | Scalability (Unbounded reads) | Scal Unbounded reads row | adopt: residual hole after pagination exists | https://google.aip.dev/158 |
| X245 | B125 | reviewer | Row: rows fetched and then filtered, counted or aggregated in application memory where the store could do it | Work and memory grow with table size | Known fix: predicate, `COUNT` or aggregate in the query; refutation: bounded set | no | Scalability (Unbounded reads) | Scal Unbounded reads row | adopt: common shape of an unbounded read | https://learn.microsoft.com/en-us/azure/architecture/antipatterns/ |
| X246 | B126 | reviewer | Row: a client meant to be shared (HTTP client, connection multiplexer, SDK client) built per request | Socket or connection exhaustion under load | Known fix: one shared instance; refutation: the factory pools internally | partly | Scalability (Hot-path cost) | Rel Resource exhaustion row | adopt: refutation needs one look at the factory | https://learn.microsoft.com/en-us/azure/architecture/antipatterns/ |
| X247 | B128 | reviewer | Known-fix list for N+1: eager loading (`includes`, `select_related`, `prefetch_related`, `JOIN FETCH`), an `IN (...)` batch, DataLoader batching, or a loop bounded by a small constant | False N+1 WARNING on code that already batches | As listed | no | Scalability (N+1) | Scal N+1 row; S37 | adopt: known_fix: the N+1 row has no refutations today | https://graphql.org/learn/performance/ |
| X248 | B131 | both | Row: fan-out over an input-sized list with no concurrency limit (`Promise.all(items.map(...))`, `gather` over all items) | Connection and rate-limit exhaustion on a large input | Known fix: a bounded pool or semaphore; refutation: the list is bounded by a constant or a page size | no | Reliability (Resource exhaustion) | Rel Resource exhaustion row; Scal Fan-out row | adopt: names the idiom the generic rows miss | https://learn.microsoft.com/en-us/azure/architecture/patterns/bulkhead |
| X249 | B25 | reviewer | Row: lazy associations loaded in the view or serializer layer (Open Session in View left on) | Hidden N+1 queries and a connection held through rendering | Known fix: DTO projection or `JOIN FETCH` in the service layer | no | Scalability (N+1) | Scal N+1 row; S34 | defer: belongs in the Java profile once a case exists | https://vladmihalcea.com/the-open-session-in-view-anti-pattern/ |
| X250 | B26 | reviewer | Row: a code path takes a second pooled connection while holding one (nested `REQUIRES_NEW`, a second handle inside a transaction) | Pool-locking deadlock once concurrent threads reach the pool size | Known fix: one connection per unit of work, or pool size >= Tn x (Cm - 1) + 1 | no | Scalability (Capacity limits) | Scal Capacity limits row (fixed pool size) | defer: pool-locking needs both checkouts in view; no lens case | https://github.com/brettwooldridge/HikariCP/wiki/About-Pool-Sizing |
| X251 | B45, B46, B49 | reviewer | Cache rows: expensive recompute behind a hot key with plain TTL and no coalescing; errors cached with the success TTL or hot misses never cached; service that cannot serve without a warm cache | Many requests recompute at once when the key expires and overload the dependency; A transient failure is served for the full TTL; or a missing key hits the origin on every request; Cold start or cache outage floods the origin | Known fix: request coalescing (one pending load per key), soft TTL with stale serve, jittered TTL; refutation: cheap load or low-traffic key; Known fix: negative caching with a separate short TTL; Load shedding, slow ramp, test with the cache off | no | Scalability (Hot-path cost), Reliability (Degradation) | new; Rel Degradation row; Rel Timeouts row | defer: needs hot-path or capacity facts a diff does not show | https://builder.aws.com/content/3K9TeXp6strMiJ4vhakpRD7BQWO/caching-challenges-and-strategies https://sre.google/sre-book/addressing-cascading-failures/ |
| X252 | B31, B127, B132 | reviewer | No rows for "index added but unused", "busy database", "monolithic persistence", "no caching", or quadratic patterns without size evidence | Write overhead; Architectural smell; Slow at size | None reliable from a diff; Set or builder | no; partly (performance lint rules) | Scalability, Design, Performance | new; Dim Performance | reject: micro-optimisation or architectural smell with no failure in a diff; the scalability preamble forbids it | https://www.postgresql.org/docs/current/indexes-multicolumn.html https://learn.microsoft.com/en-us/azure/architecture/antipatterns/ |

## P12 test and QA

- Trigger (paths and manifests at base, never PR text): test path class: `test_*.py`, `*_test.go`, `*.spec.*`, `*.test.*`, `src/test/**`, `__snapshots__/**`, `*.feature`.
- Enriches: testing / coverage.
- Work product the reader must build: the named mutant per changed behaviour: "undo hunk X; which test fails?" with the test name or `none`; changed tests are read before production code.
- Known-fix refutations: assertion in a called helper, mock verification or snapshot call; frozen or injected clock; fake timers; per-test fixture or unique path; skip that names its owner and issue; guard assertion before a loop.

| id | src | skill | change | failure it catches | known fix / refutation | linter-owned | enriches | overlaps | verdict + reason | source |
|---|---|---|---|---|---|---|---|---|---|---|
| X253 | A66 | reviewer | The single "missing test" NOTE names the specific new error branch that changes state or aborts and that no test reaches | Handler code that runs for the first time in production | Same study: over 30% of the catastrophic failures would have been caught by a simple static check on handlers | no | testing, error handling | severity "Where missing tests land" | adopt: sharpens the single "missing test" NOTE without changing severity | https://www.usenix.org/conference/osdi14/technical-sessions/presentation/yuan |
| X254 | A87, A88, D1 | both | Testing rows for tests that cannot fail: a new or changed test with no assertion reached and no expected-exception construct (refuted by an assertion in a helper, a mock verification or a snapshot call). Python: `assert` on a tuple literal, an assertion after the raising call inside `pytest.raises`, `pytest.raises(Exception)` with no `match`. Java: no assertion, `assertThat(x)` with no verb, an object compared with itself, several calls inside one `assertThrows`, an assertion inside a `try` that catches `Error` | A test that passes whatever the code does; severity file: "a test that exists but cannot fail is a defect of its own"; Coverage without verification; Fowler names assertion-free tests as the extreme of coverage gaming; Test stays green when the code under test breaks | Linter-owned where enabled (`python:S5905`, `python:S5915`, `PT011`, `PT012`, `B017`); the fixer runs them on its own new test; Sonar ids `S2699`, `S2970`, `S5863`, `S5778`/`S5783`, `S5779`; refuted when the framework asserts implicitly (a mock verify, a declared expected exception); Refuted when an assertion lives in a called helper or custom matcher, in `pytest.raises`/`assertThrows`, in a mock verification, or in a snapshot call | partly; partly (Sonar only in most CI); partly (eslint `jest/expect-expect`, Sonar) | testing, Testing / coverage | F#38; F#38, S34; SEV ("a test that exists but cannot fail is a defect of its own"); F#38 | adopt: proof rests on tests that can fail; severity already defined | https://sonarcloud.io/api/rules/show?key=python:S5915&organization=sonarsource https://martinfowler.com/bliki/TestCoverage.html https://testsmells.org/pages/testsmells.html |
| X255 | D2 | reviewer | Row "tautological assertion" (Redundant Assertion): expected and actual are the same expression, or actual is the value the test itself stubbed | Assertion always passes; verifies the stub, not the code | Refuted when the asserted value passes through the code under test (transform, branch, persistence) | partly | Testing / coverage | SEV; new | adopt: one-line check; the refutation is visible in the test body | https://testsmells.org/pages/testsmells.html |
| X256 | D3 | reviewer | Row "assertion behind a condition or loop" (Conditional Test Logic): assertion inside `if` or a loop over a collection that may be empty | Zero assertions execute and the test passes | Fix: assert the collection size or the branch precondition first. Refuted when such a guard assertion precedes the loop | partly | Testing / coverage | new | adopt: names the trigger (empty collection), so it can meet "What a WARNING has to show" | https://testsmells.org/pages/testsmells.html |
| X257 | D4 | reviewer | Row "exception swallowed in test" (Exception Handling smell): `try { call } catch { assert }` with no failure when nothing is thrown | Test passes when the expected exception is never raised | Fix: framework construct (`assertThrows`, `pytest.raises`). Refuted when a `fail()` follows the call inside `try` | partly (ruff PT, errorprone) | Testing / coverage | new | adopt: concrete defect of the "cannot fail" class | https://testsmells.org/pages/testsmells.html |
| X258 | D5 | both | Row "Sleepy Test": a fixed sleep followed by an assertion on asynchronous work | Timing-dependent failure on a slow CI runner | Fix: poll with a timeout, or a callback. Refuted when the sleep runs under fake timers or no assertion depends on it | partly | Testing / coverage | F#37 (fixer flake check); DIM "deterministic (no flakiness)" | adopt: gives the word "deterministic" a cause and a fix | https://martinfowler.com/articles/nonDeterminism.html |
| X259 | D6, D7 | both | Clock rows: a test reads system time, today's date or local time zone; a fixture holds an absolute date compared with now (time bomb). Fix: stubbed or injected clock, dates relative to it. Refuted when the clock is frozen or the literal is never compared with current time | Fails at midnight, at DST change, or in a CI time zone; Test turns red on a calendar date with no code change | Fix: wrap the clock and substitute a stubbed one. Refuted when the clock is frozen or injected in the test; Fix: compute the date relative to a stubbed clock. Refuted when the code under test never compares the literal with the current time | no | Testing / coverage | F#37; new | adopt: failure and fix are nameable from the diff | https://martinfowler.com/articles/nonDeterminism.html |
| X260 | D8 | both | Row "shared state between tests" (lack of isolation, Dependent Test): module global, fixed temp path or shared DB row written by one test and read by another | Order-dependent or parallel-run failure | Fix: rebuild state per test, clean up, or roll back a transaction. Refuted when the fixture is per-test or the path is unique per run | no | Testing / coverage | F#37 (random order, isolated run) | adopt: reviewer counterpart of the fixer's flake check (F#37) | https://martinfowler.com/articles/nonDeterminism.html |
| X261 | D9 | reviewer | Row "Mystery Guest / Resource Optimism": test needs a file, database or network endpoint that the test or repo does not create | Passes on the author's machine, fails in CI | Fix: build the fixture in the test or use a test double. Refuted when the resource is committed in the repo and addressed relative to the test file | no | Testing / coverage | new | adopt: refutation is a file-existence check the agent can run | https://testsmells.org/pages/testsmells.html |
| X262 | D10 | reviewer | Row "test resource never released": test starts a server, thread or connection with no teardown | Later tests fail from an exhausted pool or a held port | Fix: teardown in a fixture; Fowler's pool of size 1 that throws exposes the leaking test. Refuted when a teardown or context manager closes it | no | Testing / coverage | REL "Resource exhaustion" (production code only) | adopt: extends the resource-exhaustion row to test code | https://martinfowler.com/articles/nonDeterminism.html |
| X263 | D12 | reviewer | Row "assertion verifies the mock": the unit under test or every collaborator is mocked, so the asserted value originates from a stub set in the same test | Test passes with the real code broken | Fix: real dependency when fast and local, or an in-memory fake; mock only at the process boundary. Refuted when the asserted value is computed by non-mocked code | no | Testing / coverage | new | adopt: narrow wording avoids the generic "too many mocks" opinion | https://kentcdodds.com/blog/the-testing-trophy-and-testing-classifications |
| X264 | D15 | reviewer | Row "snapshot update rides along": snapshot files rewritten in a PR whose stated change does not explain the diff | Regression approved as a snapshot refresh | Treat snapshots as code: the agent names which source hunk explains each snapshot change. Refuted when every changed snapshot maps to a changed component | no | Testing / coverage | SEV ("change removes or weakens a test") | adopt: ties to the existing "removes or weakens a test" WARNING condition | https://jestjs.io/docs/snapshot-testing |
| X265 | D18, D19 | reviewer | Script screen over test and CI files in the diff: added `@Ignore`, `skip`, `xfail`, `.only`, `fdescribe`; added retry or rerun annotations and config (`@flaky`, `retries:`, `rerunFailingTestsCount`, `continue-on-error`); handed to the review like the credential screen | A focused test silently disables the rest of the suite; an ignored test hides a failure; Nondeterminism masked instead of fixed | Refuted when the PR text or a linked issue names the skip and its owner; Fowler: quarantine is an interim step with a fast fix. Refuted when the retry wraps a documented external dependency and an issue is linked | yes (`jest/no-focused-tests`, `no-disabled-tests`); partly | Testing / coverage | F#38 (fixer side only); SEV "removes or weakens a test"; F#69 (fixer never suppresses); F#61, F#62 | adopt: deterministic script; mirrors F#38 and F#69 on the reviewer side | https://testsmells.org/pages/testsmells.html https://martinfowler.com/articles/nonDeterminism.html |
| X266 | D21 | reviewer | For a bug-fix PR, phrase the missing-test WARNING as a named mutant: "undo hunk X; which test fails?" and require the agent to name the test or state none | Fix with no regression test (existing WARNING condition) reported vaguely or falsely | Refuted by naming one existing or added test whose assertion depends on the changed line | no | Testing / coverage | SEV (first WARNING condition); R#23 | adopt: a missing-regression-test finding carries its own falsification step | https://arxiv.org/abs/2102.11378 |
| X267 | D60, C68 | reviewer | Feature-flag row: only the flag-on path is tested; test the configuration that ships plus all-off. A release toggle carries a removal task or expiry | The fallback (flag off) breaks unnoticed, and it is the rollback path; Toggle debt; the off path rots and fails when used as a kill switch | Test the configuration that ships plus all-off; Expiry or removal issue linked; off state tested | no | Testing / coverage, Operability / deployability | SEV (missing tests are a NOTE); operability "Rollout" row | adopt: NOTE only; names why the off path matters (it is the rollback path) | https://martinfowler.com/articles/feature-toggles.html |
| X268 | D136 | both | Test path class for `path-floor.sh --context` (`test_*.py`, `*_test.go`, `*.spec.*`, `*.test.*`, `src/test/**`, `__snapshots__/**`) that loads rows D1 to D15 only for the testing dimension | Test rows loaded on every PR (context cost, alarm) or never | Deterministic path match; row-only loading | no | Testing / coverage | S17, S19, S20, S57 | adopt: needed before any test row can load row-only | https://testsmells.org/pages/testsmells.html |
| X269 | E8 | reviewer | Testing-dimension agent reads the changed tests before the production code; other dimensions keep their order | Test defects (assertion on the wrong thing, missing error path) missed when tests are read last | In a 93-developer experiment, test-first review found more test-code defects, the same share of production defects, fewer maintainability issues | no | testing | personas.md trap breaker 1; new | adopt: for the testing dimension only; the gain is in test code | https://repository.tudelft.nl/record/uuid:b275d9ed-47b7-432a-8d22-4e1456a9ff7c |
| X270 | E27, E30 | reviewer | Coverage figures alone never produce a finding; do-not-report list for test gaps: logging, generated code, configuration constants, lines without statement coverage semantics | Coverage-percentage nagging; Test-gap remarks nobody acts on | Showing coverage in review cut review time but gave no extra coverage gain in a 30k-review field experiment; Project rule can re-enable a class | yes (coverage gate); partly | testing | severity-and-verdict "Where missing tests land"; new evidence; R82; new: test-gap scope | adopt: keeps test-gap output from becoming noise | https://homes.cs.washington.edu/~rjust/publ/productive_coverage_icse_2024.pdf https://web.eecs.umich.edu/~weimerw/2022-481W/readings/mutation-google.pdf |
| X271 | A4, A118, E26 | both | Where a coverage report or the repo's coverage tool is available, compute changed-line coverage (`diff-cover --compare-branch <base>`): the reviewer's single "missing test" NOTE cites the uncovered changed lines, else states `coverage: not run`; the fixer labels uncovered fix lines `unexercised` | "Tests exist" accepted while no test executes the changed lines; Fix lines no test executes; Missing-test claims with no evidence; tests that do not execute the change | Coverage shows where to look, it does not grade tests (Fowler); so the number is evidence, not a gate; `--fail-under` is not used; uncovered fix lines are labelled `unexercised`; Covered line refutes the claim | yes (tool); partly (coverage tool) | testing, fixer proof | F#26, R#48; F#26, A4; F26 (fixer side), R48; new on reviewer side | defer: `diff-cover` is not shipped; needs the tool-first step (R#48), toolchain discovery (S88) and a host coverage report | https://github.com/Bachmann1234/diff_cover https://research.google/pubs/code-coverage-at-google/ |
| X272 | C20 | both | When `*.feature` files change, run the host's BDD runner in dry-run mode (if configured in CI at base) and report undefined or ambiguous steps as facts | A scenario that reads as covered but binds to no step definition, so it never runs | Dry run reports every step defined | yes | Testing / coverage | R#48, S88 | defer: needs the host's BDD runner in the session; no `.feature` case | https://cucumber.io/docs/bdd/better-gherkin/ |
| X273 | D11 | reviewer | Row "unseeded randomness in a test": random inputs with no fixed or printed seed | A failure cannot be reproduced | Fix: one seeded generator, seed printed. Refuted when a property-based framework owns generation and replay | no | Testing / coverage | new | defer: NOTE-only reproducibility cost; a low-value category under S75 | https://scikit-learn.org/stable/common_pitfalls.html |
| X274 | D13, D16 | reviewer | Rows: test double for a remote service with no contract check; Sensitive Equality (assertion on `toString()` or whole serialised output) | Double drifts from the real service; tests stay green while integration breaks; Breaks on harmless refactor; maintenance cost | Fix: contract tests that verify the double periodically; Fix: assert on fields. Refuted when the string format is the contract (CLI output, wire format) | no; partly (tsDetect) | Testing / coverage | S44 (api-compat by protocol); new | defer: hardening or maintenance-cost findings, where the sample lost precision | https://martinfowler.com/articles/nonDeterminism.html https://testsmells.org/pages/testsmells.html |
| X275 | D14 | reviewer | Row "snapshot holds generated values": Date, id or random value serialised into a snapshot | Fails every run, or gets updated blindly and hides a regression | Fix: property matchers (`expect.any(Date)`), mocked `Date.now`. Refuted when matchers or a frozen clock are present | no | Testing / coverage | new | defer: no snapshot case in the lens set | https://jestjs.io/docs/snapshot-testing |
| X276 | D26, D27 | both | Property-test rows: pin a failing generated input with `@example`, never a `@reproduce_failure` blob or the local example database; a committed `@reproduce_failure` is a NOTE | Regression test that silently stops covering the input after a library upgrade or on a clean CI checkout; Decorator breaks on the next Hypothesis upgrade | Hypothesis docs: `@example` runs every time; the blob is version-tied; database entries can be invalidated; Fix: replace with `@example` | no | Testing / coverage | F#24, F#31; new | defer: Hypothesis-specific and rare; no measured need | https://hypothesis.readthedocs.io/en/latest/tutorial/replaying-failures.html |
| X277 | D28, D29 | reviewer | Contract-test rows: consumer contract over-constrains fields the consumer never reads; contract test bypasses the real client class | Provider cannot change unrelated fields; false contract breaks; Contract verified against code the app does not run | Fix: matchers, only the data the consumer uses. Refuted when consumer code reads the field; Fix: exercise the real API client. Refuted when the test imports the production client | no | API / backward-compat, Testing / coverage | S44 | defer: no Pact case in the lens set; low prevalence | https://docs.pact.io/consumer |
| X278 | E28, E29, E55 | reviewer | Reviewer-side mutation: mutate only changed lines on deep units and report a surviving mutant as a test gap; extreme mutation (replace a changed body with a default return); a test gap reported as an optional item with the mutant attached | Tests that execute a line but would not notice it break; Pseudo-tested methods; Missing-test WARNINGs with no proof | Killed mutant refutes; equivalent mutant is dropped | partly (mutation tool); partly | testing | R23, R94; new; F27 (same idea for the fixer's own test); new on reviewer side; severity "Where missing tests land", E28 | defer: per-language mutation tooling and runtime; start with the fixer side, which exists | https://arxiv.org/pdf/2102.11378 https://arxiv.org/pdf/1807.05030 https://homes.cs.washington.edu/~rjust/publ/mutation_testing_resolution_icse_2023.pdf |
| X279 | D17 | reviewer | Rows for Assertion Roulette, Eager Test, Lazy Test, Magic Number Test, Verbose Test, General Fixture, Duplicate Assert, Redundant Print, Constructor Initialization, Default Test | Readability only | n/a | yes (tsDetect and test lint plugins) | Readability / maintainability | S61, S75 (demote low-value categories) | reject: no failure scenario; would add twin WARNINGs | https://testsmells.org/pages/testsmells.html |
| X280 | D20, D23, D24 | both | Not adopted: fixer moves a flaky test to quarantine; mutation testing inside the review; judging the test layer mix (pyramid or trophy) | Slow, flaky suite over time | n/a | no; yes | Testing / coverage | F#69; R#23, R#54; new | reject: contradicts F#69, executes PR code for minutes, or has no failure in one diff | https://martinfowler.com/articles/nonDeterminism.html https://arxiv.org/abs/2102.11378 https://testing.googleblog.com/2015/04/just-say-no-to-more-end-to-end-tests.html |

## P13 frontend, accessibility and i18n

- Trigger (paths and manifests at base, never PR text): UI path class (S57): `*.tsx`, `*.jsx`, `*.vue`, `*.svelte`, `*.css`; `locales/**`, `*.po`, `*.xliff`, `*.arb`; framework in `package.json` at base.
- Enriches: correctness, security; a new accessibility and i18n row set (S56) once cases exist.
- Work product the reader must build: a state table per changed component (each effect with its setup, cleanup and dependencies) and the keyboard path for each new interactive element.
- Known-fix refutations: effect cleanup function; native element instead of a bare `role`; `alt=""` on a decorative image; `:focus-visible` rule for the selector; machine formats (ISO 8601 in APIs and logs); no RTL locale shipped.

| id | src | skill | change | failure it catches | known fix / refutation | linter-owned | enriches | overlaps | verdict + reason | source |
|---|---|---|---|---|---|---|---|---|---|---|
| X281 | A96 | reviewer | Rows: array index as list key, component defined inside a component, unstable context value, non-boolean left side of `&&` in JSX; hook dependency rules stay with `eslint-plugin-react-hooks` | State attached to the wrong row after reorder; remount and state loss on every render; stray `0` rendered | Fix: stable ids, hoist the component, `useMemo` the value. The exhaustive-deps case is covered by A20 when the diff disables it | partly | correctness, performance | S55 | defer: no web UI case exists in the lens set (S14) | https://sonarcloud.io/api/rules/show?key=javascript:S6479&organization=sonarsource |
| X282 | C71, C72 | both | `ui` tag: run eslint-plugin-jsx-a11y or an axe job when configured at base, its rules never model findings; depth-map line `not inspected: rendered accessibility` for contrast, focus order, reflow and target size; contrast computed by script only when both colours are literals in the diff | Duplicate or wrong a11y findings on things a linter decides; False contrast and focus-order WARNINGs guessed from source | Linter output is the finding; "linter not configured" once as NOTE; Ratio computed and above the threshold; otherwise no finding, only the disclosure | yes; no | new unit | S56, S57, R#48; R#56, S56 | defer: UI has no path class (S57) and no eval case; the tool lane and the `not inspected` line ship with the first UI cases | https://github.com/jsx-eslint/eslint-plugin-jsx-a11y https://github.com/dequelabs/axe-core |
| X283 | C73 | reviewer | Row for non-JSX templates (Vue, Svelte, server templates) or hosts with no a11y linter: a click handler on a non-interactive element with no role, tabindex and key handler | A control keyboard users cannot reach or operate | Native button or link used; handler is a redundant convenience on a wrapper whose inner control is native | partly | new unit | S56 | defer: no UI eval cases; cannot pass the precision gate yet | https://www.w3.org/TR/using-aria/ |
| X284 | C74 | reviewer | Row: `outline: none` or `outline: 0` added on a focusable selector with no replacement focus style in the same change | Keyboard users lose the focus indicator (2.4.7) | A `:focus-visible` rule (outline, box-shadow or border) exists for the selector | partly | new unit | S56 | defer: greppable, but no UI case exists to gate it (S14) | https://www.w3.org/TR/WCAG22/ |
| X285 | C75 | reviewer | Row: content inserted after an async action (toast, inline success or error) with no `role="status"`, `role="alert"` or `aria-live` | Screen-reader users never hear that the action succeeded or failed (4.1.3) | Component library sets the live region; focus is moved to the message | no | new unit | S56 | defer: needs component-library knowledge and eval cases | https://www.w3.org/WAI/tutorials/forms/notifications/ |
| X286 | C76 | reviewer | Row: a validation error shown only by colour, or not associated with its input (`aria-describedby`) | Users cannot tell which field failed or why (1.4.1, 3.3.1) | Error text present and associated; error summary with links to fields | partly | new unit | S56 | defer: same gate as C75 | https://www.w3.org/WAI/tutorials/forms/notifications/ |
| X287 | C77 | reviewer | Row: paste blocked on password or one-time-code inputs (`onPaste` with preventDefault), or a code split across boxes where paste fills only the first | Users who rely on password managers cannot log in (3.3.8) | Paste allowed; single field with `autocomplete="one-time-code"`; `autocomplete="off"` alone is a NOTE because most browsers ignore it for credentials | no | new unit | S56 | defer: greppable, but no UI case exists to gate it (S14) | https://www.w3.org/WAI/WCAG22/Understanding/accessible-authentication-minimum.html |
| X288 | C78 | reviewer | Row: an interactive element with literal width or height under 24 CSS px in the diff | Pointer targets too small (2.5.8) | Inline link in text; spacing leaves a 24 px circle free; unstyled native control; an equivalent larger control exists | no | new unit | S56 | defer: four exceptions make source-only judgement unreliable | https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html |
| X289 | C80 | reviewer | Row: a new drag-only interaction with no single-pointer or keyboard alternative (2.5.7) | Users who cannot drag are locked out of a function | Buttons or a menu perform the same move | no | new unit | S56 | defer: needs UI eval cases | https://www.w3.org/WAI/standards-guidelines/wcag/new-in-22/ |
| X290 | C82 | reviewer | Known-fix row: `alt=""` is the correct markup for a decorative or redundant image; an image inside a link or button needs text that names the action | False "missing alt text" on correct decorative images; missed unnamed icon buttons | Empty alt on decorative image is the fix, not the defect | no | new unit | S64, S77 | defer: refutation row for a finding no unit raises yet; ships with the a11y rows | https://www.w3.org/WAI/tutorials/images/decision-tree/ |
| X291 | C83 | reviewer | Row: `aria-label` text that does not contain the visible label text (2.5.3) | Voice-control users cannot activate the control by its visible name | Accessible name contains the visible text | partly | new unit | S56 | defer: needs eval cases | https://www.w3.org/TR/WCAG22/ |
| X292 | C84 | reviewer | Row: a new session timeout or auto-logout with no warning or extension (2.2.1) | Users who need more time lose their work | Limit can be extended or turned off; limit over 20 hours; essential or real-time | no | new unit | S56 | defer: spans UI and backend; no cases | https://www.w3.org/TR/WCAG22/ |
| X293 | C85 | both | Suggested-fix rule for reviewer and fixer: fix an inaccessible custom control with the native element; never propose or add a bare `role` without the keyboard behaviour it promises | A "fix" that adds `role="button"` to a div and leaves it unusable by keyboard | Native element used; if a role is unavoidable, focus and key handling are added and tested | no | new unit | S92, F#39 | defer: guards the fixer against a bad a11y repair; no UI fixer case exists | https://www.w3.org/WAI/ARIA/apg/practices/read-me-first/ |
| X294 | C86 | reviewer | Row: a user-facing sentence built from translated fragments and variables in code | Word order and agreement cannot be translated | One message with named placeholders; refuted for non-linguistic joins (URLs, ids, CSS classes) and for logs | partly | new unit | S56 | defer: no i18n eval cases | https://www.w3.org/International/articles/composite-messages/ |
| X295 | C87, C88, C89 | both | Locale-file scripts: each plural message has the CLDR categories its locale needs; placeholder sets agree across locales for a changed key and missing keys are listed; changed ICU messages parse with the host's message tooling | Wrong plural forms in languages where 21 behaves like 1 or that have few and many; Runtime interpolation error or raw key shown to users in one language; A message that throws at render time in one locale | Message uses the i18n library's plural syntax with the locale's categories; missing category falls back to other by design (NOTE); Host syncs translations through a TMS (config at base) so missing keys are expected; placeholder mismatch is never excused; Tool parses every changed message | partly; no; yes | new unit | S56; S56, S88; R#48 | defer: scripts are deterministic, but no i18n case or fixture exists; first candidates once S14 seeds them | https://cldr.unicode.org/index/cldr-spec/plural-rules https://unicode-org.github.io/icu/userguide/format_parse/messages/ |
| X296 | C91 | reviewer | Row: dates, numbers, currency, lists and sorting formatted by hand in user-facing output | Wrong separators, date order and sort order for the user's locale | Intl formatters with an explicit locale; refuted for machine formats (ISO 8601 in APIs, logs, CSV for systems) | no | new unit | S56 | defer: needs eval cases; refutation is clear, so a good early candidate | https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/Intl |
| X297 | C93 | reviewer | Row, triggered only when an RTL locale (ar, he, fa, ur) exists in the repo: physical `left` and `right` properties in new styles | Mirrored layouts break in RTL | Logical properties (`margin-inline-start`, `text-align: start`); no RTL locale shipped means no finding | partly | new unit | S56 | defer: deterministic trigger, but no eval cases yet | https://developer.mozilla.org/en-US/docs/Web/CSS/CSS_logical_properties_and_values |
| X298 | C134 | reviewer | Row: a form error path that clears what the user typed | Users retype everything after one mistake | State kept on error | no | new unit | S56 | defer: UI behaviour, no eval cases | https://www.nngroup.com/articles/error-message-guidelines/ |
| X299 | D87, D88 | both | React rows: fetch in an Effect with no cleanup (stale response overwrites a newer one); subscription, listener, timer or connection opened in an Effect with no cleanup | A slow earlier response overwrites a newer one (race); Leak and duplicate handlers on remount or navigation | Fix: `ignore` flag in cleanup, or a data library. Refuted when cleanup exists or a framework loader does the fetch; Return a cleanup that undoes the setup | no | Correctness / functionality | S55 ("effect dependencies"); S55; REL "Resource exhaustion" | defer: clear failure and fix, but no web UI case exists (S14) | https://react.dev/learn/you-might-not-need-an-effect https://react.dev/learn/synchronizing-with-effects |
| X300 | D90 | reviewer | Row "event-specific side effect in an Effect" (POST or notification triggered by state) | Side effect repeats on reload or remount: duplicate submission | Move it to the event handler. Refuted for mount-time analytics | no | Correctness / functionality | S55 | defer: no web UI case exists (S14) | https://react.dev/learn/you-might-not-need-an-effect |
| X301 | D91, D92 | reviewer | React rows: state reset on prop change through an Effect; derived state or effect chains | One render shows the previous entity's state (another user's draft); Extra renders; brittle flow | `key` on the component, or derive during render; Compute during render; `useMemo` when measured slow | no | Correctness / functionality, Performance | S55 | defer: one stale frame, or a performance opinion without evidence | https://react.dev/learn/you-might-not-need-an-effect |
| X302 | D93 | reviewer | Row "state set in an Effect with no dependency array" | Infinite render loop; the page hangs | Dependencies, or no Effect | partly (newer react-hooks lint rules) | Correctness / functionality | S55 | defer: no web UI case exists (S14) | https://react.dev/learn/synchronizing-with-effects |
| X303 | D95 | reviewer | Row "render output differs between server and client" (`typeof window` branch, `window.matchMedia`, date or random in render) in a server-rendered component | Event handlers attached to the wrong elements; text not patched | Two-pass render, or `suppressHydrationWarning` on one element (one level deep). Refuted when the component never renders on the server | no | Correctness / functionality | S55 ("hydration mismatch") | defer: no web UI case exists (S14) | https://react.dev/reference/react-dom/client/hydrateRoot |
| X304 | D96, D97, D98 | reviewer | Web-vitals rows: image or late block with no reserved space (CLS); `loading="lazy"` or wrong `fetchpriority` on the LCP image; layout read after style write in a loop, long work in an input handler (INP) | Layout shift above 0.1; LCP above 2.5 s; Interaction above 200 ms | `width`/`height` or `aspect-ratio`; reserved `min-height`; Eager load, one high-priority image, URL in the initial HTML; Separate reads from writes; update UI first, defer the rest, yield | partly (Lighthouse, framework lint); partly (Lighthouse); no | Performance | S55; S55; S32 | defer: a Lighthouse run decides better than a model; the LCP element is not visible in source | https://web.dev/articles/optimize-cls https://web.dev/articles/optimize-lcp https://web.dev/articles/optimize-inp |
| X305 | D99, D101 | both | Vue rows: `reactive()` object destructured or reassigned; DOM read right after a state change without `nextTick` | Values are disconnected copies; the UI stops updating; Stale measurement | Use `ref()`, or pass the whole object. Refuted when the destructured values are refs; `await nextTick()` | partly (eslint-plugin-vue); no | Correctness / functionality | S55 | defer: no Vue case exists (S14) | https://vuejs.org/guide/essentials/reactivity-fundamentals.html |
| X306 | C79, C81, C90, C95 | reviewer | No model rows for reduced motion (AAA), Consistent Help and Redundant Entry, hardcoded strings in an i18n codebase, or text expansion in fixed-width UI | Motion sensitivity; Cross-page flow defects; Untranslatable UI text; Truncation in longer languages | 2.3.3 is Level AAA; not an AA failure; Not observable in one diff; Linter rule decides; the model cannot tell UI text from identifiers reliably; Not visible without rendering | no; yes | new unit | S56; new; S62 | reject: AAA criterion, cross-page flow, linter-owned, or not visible without rendering | https://www.w3.org/WAI/WCAG22/Techniques/css/C39 https://www.w3.org/WAI/standards-guidelines/wcag/new-in-22/ https://www.w3.org/International/quicktips/ |

## P14 mobile

- Trigger (paths and manifests at base, never PR text): `AndroidManifest.xml`, Android Gradle plugin, `*.xcodeproj`, `Podfile`, React Native or Flutter manifests at base.
- Enriches: correctness, reliability / resilience, security (Mobile list).
- Work product the reader must build: a lifecycle table: for each new piece of state or background work, what survives rotation, process death and backgrounding.
- Known-fix refutations: `SavedStateHandle` or `rememberSaveable`; WorkManager for must-finish work; state reloadable from a saved id; permission check on the call path.

| id | src | skill | change | failure it catches | known fix / refutation | linter-owned | enriches | overlaps | verdict + reason | source |
|---|---|---|---|---|---|---|---|---|---|---|
| X307 | D104 | reviewer | Row "user input or navigation state held only in a ViewModel or `remember`" | Lost after system-initiated process death; the screen returns empty | `SavedStateHandle` / `rememberSaveable` for small transient state; disk for app data. Refuted when the state is reloadable from a saved id or from persistent storage | no | Correctness / functionality | S54 ("lifecycle") | defer: no Android case exists (S14) | https://developer.android.com/topic/libraries/architecture/saving-states |
| X308 | D105, D107, D109 | reviewer | Android rows: large object written to saved state; periodic background polling or a foreground service where a purpose-built API exists; sorting, mapping or I/O in a composable body | Serialisation on the main thread at configuration change: dropped frames; Battery drain; Play listing risk; Runs on every recomposition | Save an id; keep the object in local storage; Push message plus on-demand WorkManager; geofence, user-initiated data transfer; Compute in the ViewModel; render state only | no | Performance | S54 | defer: performance or product judgement without evidence | https://developer.android.com/topic/libraries/architecture/saving-states https://developer.android.com/develop/background-work/background-tasks https://developer.android.com/topic/performance/vitals/anr |
| X309 | D106 | reviewer | Row "must-finish work (upload, sync, payment confirmation) run as a coroutine or thread tied to the foreground" | Work is dropped when the user leaves the app | WorkManager. Refuted when abandoning the work is acceptable (a feed refresh) | no | Reliability / resilience | S54 ("offline retry") | defer: no Android case exists (S14) | https://developer.android.com/develop/background-work/background-tasks |
| X310 | D108 | reviewer | Rows with the documented limits: long work in `BroadcastReceiver.onReceive`; `goAsync` with no `finish`; `startForegroundService` with no `startForeground` within 5 s; I/O or a blocking lock on the main thread | ANR dialog; the user force-quits | Hand off to a coroutine scope or WorkManager; `withContext(Dispatchers.IO)` | partly (Android Lint; StrictMode at run time) | Reliability / resilience | S54 ("main-thread I/O") | defer: no Android case exists (S14) | https://developer.android.com/topic/performance/vitals/anr |
| X311 | D110, D111 | reviewer | Permission rows: protected API called with no permission check on that path; permission requested at launch, or denial blocks the whole UI | Crash or silent failure after revocation, one-time expiry or auto-reset; Second denial is permanent; feature lost | `checkSelfPermission` before every use; degrade on denial. Refuted when the check is on the call path; Request in context; keep the app usable | partly (Android Lint MissingPermission); no | Error handling, Design / architecture | S54; SEC Mobile list M8 (name only); new | defer: no Android case; the launch-time request half is UX judgement | https://developer.android.com/training/permissions/requesting |
| X312 | D112 | reviewer | Content rows under the Mobile stack list for MASVS-STORAGE: sensitive data stored unencrypted, keys outside the platform keystore, sensitive data in logs or backups (MASWE-0001 to 0006) | Data readable from the device, a backup or logcat | Platform keystore-backed storage. Refuted when the value is not sensitive or the store is keystore-encrypted | partly (semgrep rules, MobSF) | Security | SEC Mobile Top 10 list (M9, names only); S21 | defer: MASVS control statements were not fetched and no mobile case exists | https://mas.owasp.org/MASVS/05-MASVS-STORAGE/ |
| X313 | D113, D115 | reviewer | MASVS rows: traffic not encrypted, certificate validation disabled, pinning misused; screenshots, screen recording and overlay attacks | Interception of traffic; Sensitive screen captured | Platform default validation left on; Secure-window flags | partly; no | Security, Privacy / data protection | SEC A04 ("TLS verification stays on"); Mobile list M5; new | defer: largely covered by A04, or applies to few screens | https://mas.owasp.org/MASVS/08-MASVS-NETWORK/ https://mas.owasp.org/MASVS/09-MASVS-PLATFORM/ |
| X314 | D114 | reviewer | Content rows for MASVS-PLATFORM: exported component or deep link that trusts its intent data (MASWE-0029, 0032); WebView exposing native functions or local files to untrusted content (MASWE-0033 to 0035) | Another app or a web page drives privileged app behaviour | Validate intent and link data; restrict the bridge to trusted origins | partly (Android Lint exported checks) | Security | SEC Mobile list M4, M8 (names only) | defer: no Android case exists (S14) | https://mas.owasp.org/MASVS/09-MASVS-PLATFORM/ |
| X315 | D116 | reviewer | Cite MASVS control ids (`MASVS-STORAGE-1` and so on) in the `owasp:` tag for mobile findings | Mobile findings carry no reference | n/a | no | Security | SEC "Tags in the Findings Block" | defer: free-text tag already allows it; wait for the first mobile rows | https://mas.owasp.org/MASVS/ |

## P15 ML and LLM applications

- Trigger (paths and manifests at base, never PR text): ML library or LLM SDK in manifests at base; prompt template or model-id files; an eval directory at base.
- Enriches: security, correctness, testing / coverage.
- Work product the reader must build: a data-flow table: untrusted content, prompt, model output, sink, with the tools and credentials in reach; for training code the order of split and fit calls.
- Known-fix refutations: `weights_only=True` or torch 2.6 and later declared at base; output validated against a strict schema before the sink; no tools and escaped display; fit inside a `Pipeline`; linked eval result.

| id | src | skill | change | failure it catches | known fix / refutation | linter-owned | enriches | overlaps | verdict + reason | source |
|---|---|---|---|---|---|---|---|---|---|---|
| X316 | D117 | both | Row "model file loaded through pickle from a source the service does not control", with the version gate: `torch.load` defaults to `weights_only=True` since 2.6 unless `pickle_module` is passed | Arbitrary code execution on load. And the inverse: a false CRITICAL on a plain `torch.load` under torch 2.6 or later | Fix: `weights_only=True`, safetensors, allowlisted `safe_globals`. Refuted by the declared torch version at base, or by a file produced inside the same pipeline | partly (bandit, semgrep) | Security | SEC A05 (pickle named); S59; S31 (version-gated rule pattern) | adopt: as a known_fix only: the torch 2.6 version gate refutes a false CRITICAL on plain `torch.load`; pickle is already in the security checklist | https://docs.pytorch.org/docs/2.15/notes/serialization.html |
| X317 | D128 | reviewer | Script item: the diff changes a prompt template or a model id, an eval directory exists at base, and no eval file or result changed: one NOTE, WARNING only when the host project's rules require an eval | Behaviour regression with no measurement | Run the project's eval; a linked result refutes it | no | Testing / coverage | SEV (third WARNING condition); R#94 (this repo's own practice) | adopt: deterministic path rule; this repo's own practice (R#94) | https://genai.owasp.org/llmrisk/llm01-prompt-injection/ |
| X318 | D118 | reviewer | Row "pickle model downloaded from a hub with no pinned revision or trusted publisher" | Upstream file replaced with a malicious one | Pin a revision; prefer non-pickle formats. The hub's import scan is "not 100% foolproof" | no | Dependencies | SEC stack list LLM03 (name only); S59 | defer: the fetched page supports the risk but not a pinning rule | https://huggingface.co/docs/hub/security-pickle |
| X319 | D119 | both | Row "preprocessing or feature selection fitted before the train/test split, or on the full data" | Inflated evaluation (the docs' example: 0.76 accuracy on random labels) | Split first; fit on train only; a `Pipeline` inside cross-validation. Refuted when the fit call sits inside a `Pipeline` | no | Correctness / functionality | S59 ("data leakage") | defer: no ML case exists (S14) | https://scikit-learn.org/stable/common_pitfalls.html |
| X320 | D120 | reviewer | Row "feature transform implemented separately in training and serving code" | Skew: the model sees different features in production | Shared code or one `Pipeline` artefact (Rule 32); log serving features (Rule 29). Refuted when both import the same function | no | Correctness / functionality | S59 ("train/serve skew") | defer: no ML case exists (S14) | https://developers.google.com/machine-learning/guides/rules-of-ml |
| X321 | D121, D122, D123 | reviewer | ML rows: random split on time-ordered data; copied pipeline drops rows silently, no sanity check before export; estimators compared on different CV splits | Optimistic metrics; Silent data loss; a bad model exported; Invalid comparison | Temporal split; Row-count assertion; evaluation gate before export; Integer seed for splitters | no | Correctness / functionality, Data integrity / migrations | S42 (late data), S59; new | defer: needs data or schema knowledge the diff does not show | https://developers.google.com/machine-learning/guides/rules-of-ml https://scikit-learn.org/stable/common_pitfalls.html |
| X322 | D124, D125 | both | LLM rows: untrusted content (web page, file, tool result, retrieved document) placed in the prompt with no separation while the model holds tools or credentials (NOTE with no tools and escaped display); model output reaching a shell, `eval`, SQL string, HTML renderer, file path or email template without schema validation | Indirect injection drives a tool call; RCE, SQL injection, XSS, path traversal through the model | Segregate and mark external content; app-held tokens; human approval for high-risk actions. Severity gate: with no tools and escaped display it is a NOTE; Treat the model as an untrusted user: parameterise, encode for the context. Refuted when output is validated against a strict schema or enum before the sink | no; partly (semgrep taint rules) | Security | SEC stack list LLM01 (name only); SEC "Hidden Content" (the PR itself, not the app); S21; SEC A05; stack list LLM05 (name only) | defer: no LLM-app case in the lens set (0 of 180), so neither row can pass the precision gate; first ML/LLM rows once S14 seeds them | https://genai.owasp.org/llmrisk/llm01-prompt-injection/ https://genai.owasp.org/llmrisk/llm052025-improper-output-handling/ |
| X323 | D126, D127 | reviewer | LLM rows: tool functions run with ambient credentials instead of the end user's scope; user-reachable model call with no input cap, timeout or quota, agent loop with no step cap | Injected instruction acts with more privilege than the user has; Denial of wallet; exhausted quota for all users | Least privilege; functions enforce authorisation in code, not in the prompt; Limits and quotas. Refuted when a gateway or middleware in the repo enforces them | no | Security, Reliability / resilience | SEC A01; stack list LLM06 (name only); REL "Timeouts"; SEC A06 (rate limits); stack list LLM10 (name only) | defer: no LLM-app case in the lens set; ship after the injection and output-handling rows are measured | https://genai.owasp.org/llmrisk/llm01-prompt-injection/ https://genai.owasp.org/llmrisk/llm102025-unbounded-consumption/ |
| X324 | D129 | reviewer | Row "model output parsed with no deterministic format check" | Malformed output crashes or is acted on | Validate the expected format in code | no | Error handling | DIM "Error handling" | defer: overlaps generic input validation; add only if D125 leaves misses | https://genai.owasp.org/llmrisk/llm01-prompt-injection/ |

## P16 docs and technical writing

- Trigger (paths and manifests at base, never PR text): `doc:` tags: `doc:readme`, `doc:adr`, `doc:runbook`, `doc:api`, `doc:migration`, docs/**; prose linter configs at base.
- Enriches: docs.
- Work product the reader must build: a doc-facts list: every path, flag, command, default and link named on changed doc lines, each marked found or missing at head.
- Known-fix refutations: token found at head; placeholder or external block; history entry that names the old form on purpose; doc generated from code; ADR change limited to the status line; host has no template.

| id | src | skill | change | failure it catches | known fix / refutation | linter-owned | enriches | overlaps | verdict + reason | source |
|---|---|---|---|---|---|---|---|---|---|---|
| X325 | B117, C31 | reviewer | Script trigger for "needs an ADR": only when an ADR directory exists at base and the manifest or diff adds a dependency in a significant class (database driver, broker client, web framework, RPC stack, datastore, service, public protocol) and the diff has no ADR; refuted by an ADR in the PR or an existing ADR that covers the choice | A one-way decision lands undocumented; False "this needs an ADR" on ordinary changes | Refutation: an ADR in the diff or linked; the dependency class already exists in the repo; An ADR in the PR, or an existing ADR covers the choice (cite it) | yes (script); no | Docs; Design (Reversibility), Docs | R#20 (ADRs read as context); Arch Reversibility row; R#20, S61 | adopt: NOTE only; deterministic trigger for a row that today depends on the model noticing; tightens "ADR for significant decisions" | https://docs.aws.amazon.com/prescriptive-guidance/latest/architectural-decision-records/adr-process.html https://adr.github.io/ |
| X326 | C1 | both | Add document path classes to `path-floor.sh --context` (the tag list above), printed as `doc:` tags; never read from PR text | A docs-only PR runs at `quick` with the generic Docs pattern check, so a runbook, ADR or changelog gets the same rows as a typo fix | n/a | no | Docs | S17, S57, R#12 | adopt: every document row depends on the `doc:` tag; cost is a script | https://www.writethedocs.org/guide/docs-as-code/ |
| X327 | C2 | reviewer | Severity cap for document findings: prose is NOTE; WARNING only when the document is executable or contractual (runbook command, install step, migration step, API contract, changelog breaking entry, license text) and the diff plus reachable code show the contradiction | False WARNINGs on wording, structure or "could be clearer" | Refuted when the statement matches code at head, or the doc is explanation, not instruction or reference | no | Docs | S77, S71, severity "What a WARNING has to show" | adopt: keeps document review from adding false WARNINGs | https://diataxis.fr/reference/ |
| X328 | C3, C33 | both | Script `doc-facts`: from changed doc hunks, extract inline-code tokens that look like paths, flags, env vars, script names, make targets (for runbooks also alert names, dashboards, resource names); check each exists at head (`git ls-files`, grep) and pass misses to the Docs agent as facts | README or guide names a file, flag or command that does not exist (renamed in the same PR, or never existed); On-call follows a runbook that names a removed alert, script or resource | Token found at head; or token sits in a block marked as external or as a placeholder (UPPER_SNAKE); Token found at head; token refers to an external system and is marked so | no | Docs, Operability / deployability | R#22, R#48; C3, R#22 | adopt: deterministic, no model; evidence is mechanical; runbook token classes are an extension | https://developers.google.com/style/code-samples https://sre.google/workbook/on-call/ |
| X329 | C4 | both | Reverse drift: when the diff renames or removes a flag, env var, endpoint, config key or script, grep README and docs/** at head for the old name; each hit is a finding with path:line | Stale documentation after a rename; a user follows the old name and fails | Old name kept in code as a deprecated alias; hit is inside a changelog history entry or a migration guide that names the old form on purpose | no | Docs | R#16, R#29 | adopt: turns "docs updated when behaviour changes" into a grep with a named refutation | https://diataxis.fr/reference/ |
| X330 | C5, C6, C47 | reviewer | Prose and spec lane is run-the-tool: if `.vale.ini`, `.markdownlint*`, `.alexrc`, a lychee config or an OpenAPI linter config exists at base, run it on changed files and pass results as facts; with no config emit no prose-style or spec-structure finding. Never-report list: MD001, MD024, MD034, MD040, MD045, MD051, MD056, MD059 and OpenAPI structural rules | Model-authored style nits (voice, tense, capitalisation) that a linter owns; NOTE noise on formatting; Model-reported spec nits, some wrong | n/a; the tool result is the finding; Not a finding at all; at most "markdownlint not configured" once as NOTE; Validator output is the finding | yes | Docs, API / backward-compat | R#48, S62; R#82, S75; R#48, C5 | adopt: tool lane first; a never-report list cuts NOTE noise | https://docs.vale.sh/topics/styles https://github.com/DavidAnson/markdownlint/blob/main/README.md https://spec.openapis.org/oas/v3.1.0.html |
| X331 | C7 | both | Relative link and anchor check on changed Markdown: `lychee --offline --include-fragments` when installed, else a script that resolves relative targets and heading anchors at head | Link to a file or heading the PR renamed; reader lands on 404 | Target exists at head; external links are not checked (no network in review) | partly | Docs | R#48 | adopt: deterministic; common after file moves; this repo's docs link heavily | https://github.com/lycheeverse/lychee |
| X332 | C9 | reviewer | Reference-table check: when a reference doc lists defaults, types or allowed values and the diff changes the code constant (or the table), compare the two and cite both lines | Documented default or type differs from the code default | Doc is generated from code (generated header) and regenerated in the PR; value is environment-specific and documented as such | no | Docs | R#16, R#83 | adopt: reference docs must match code; comparison cites both lines | https://diataxis.fr/reference/ |
| X333 | C22, C29, C35 | reviewer | Required-sections check for RFC, design doc, ADR, runbook and postmortem: compare the new file's headings with the host template at base (docs/**/template*.md, .github/*TEMPLATE*, MADR or Nygard form); no template means no check | A design doc with no "Alternatives considered" or "Non-goals" when the host template requires them; An ADR that records a choice with no alternatives or consequences; A runbook that says what the alert is but not what to do | Section present under a renamed heading (list the mapping); host has no template (then no check); Host template at base defines a different set; then the template wins; Sections present; no host template means NOTE at most | partly | Docs, Operability / deployability | R#11, R#12; C22, R#20; C22 | adopt: fires only on a host template read from base; headings only | https://www.industrialempathy.com/posts/design-docs-at-google/ https://adr.github.io/madr/ https://sre.google/workbook/on-call/ |
| X334 | C26, C27, C28, B145 | both | ADR script: an ADR accepted at base may change only its status line; a new ADR that supersedes NNNN requires NNNN marked "superseded by" in the same PR, and the reverse; file name matches the host numbering scheme, next in sequence, not reused (NOTE) | A recorded decision rewritten after the fact; history and rationale lost; Two accepted ADRs that contradict each other; reviewer agents then cite the dead one as a rule; Duplicate ADR numbers from parallel branches; broken references; Decision history rewritten | Change is the status line to "superseded by NNNN"; typo-only hunk (list it as NOTE); Both sides updated; old ADR already marked at base; Host uses another scheme (dates, categories) visible at base; New ADR that supersedes | no; yes (script) | Docs | R#20; new | adopt: deterministic from base status plus hunk position; protects the reviewer's own `rule:` citations | https://www.cognitect.com/blog/2011/11/15/documenting-architecture-decisions https://adr.github.io/madr/ https://cognitect.com/blog/2011/11/15/documenting-architecture-decisions |
| X335 | C48 | reviewer | Signature and doc-comment agreement (parameter names, missing `@throws`) is linter-owned; the model reports only semantic contradictions (doc says returns null, code throws; documented default differs) | Reference docs generated from wrong comments | Comment matches behaviour at head; deprecation note names the replacement | partly | Docs | C9 | adopt: draws the linter and model boundary for doc comments | https://developers.google.com/style/api-reference-comments |
| X336 | C50 | both | Script: runtime versions stated in README or docs ("Requires Node 18", "Python 3.9+") are compared with manifests at head (`engines`, `requires-python`, `go` directive, toolchain files) | README promises a runtime the manifest no longer supports | Values agree; README states a range that includes the manifest value | no | Docs | S17, C3 | adopt: deterministic compare over data S17 already extracts | https://www.makeareadme.com/ |
| X337 | C133 | both | Co-change check when an error-code reference file exists at base: a new error code or enum value must be added to it | Support cannot look up a code a customer reports | Catalogue updated or generated from code | no | Docs | C4 | adopt: host-artifact bound and deterministic | https://developers.google.com/tech-writing/error-messages/error-handling |
| X338 | C10, C56 | both | Run the numbered commands of a changed quickstart in `repro-sandbox.sh` and report the first failing step; run the host's doc-test job on changed docs, else list changed code blocks as `not exercised` | A quickstart that fails at step N for a new user; A code sample that does not run | Step exits 0 in the sandbox; steps that need network or credentials are listed `not exercised`; Doc-test passes | no; yes | Docs | R#23, R#54; R#48, R#56 | defer: needs a sandbox extension, a rule for network-bound steps, and the host's doc-test toolchain | https://diataxis.fr/tutorials/ https://www.writethedocs.org/guide/docs-as-code/ |
| X339 | C24 | reviewer | In a spec that declares BCP 14, list lowercase must/should/may in normative sections | Ambiguity about whether a statement binds | RFC 8174: only uppercase carries the defined meaning; lowercase is plain English and may be intended | partly | Docs | new | defer: rare in host repos; only meaningful where the boilerplate exists | https://www.rfc-editor.org/rfc/rfc8174.html |
| X340 | C30 | reviewer | One `question:` when a new ADR lists no negative consequence, or its only alternative is one that cannot work in context | "Fairy tale" and "dummy alternative" ADRs that justify a decision already taken | At least one cost or risk named; alternatives are real options | no | Design / architecture | new | defer: judgement; question-only, and no eval cases | https://www.ozimmer.ch/practices/2023/04/03/ADRCreation.html |
| X341 | C37, C38, C39, C40 | reviewer | Postmortem rows: every action item has an owner and a tracking issue; no person names in Root cause or Trigger; timeline states one time zone; impact quantified and one action item preventive | Action items nobody owns, so the incident repeats; A postmortem that pins the trigger on one person; Ambiguous timeline; responders in other zones misread the order of events; A postmortem that cannot prevent recurrence | Owner and bug cells filled; Names appear only as authors, owners or responders; Zone stated once in the section heading or per entry; Numbers and at least one prevention item present | no | Docs | R#66; new | defer: postmortems are rare in PRs and the lens set has none; content rows are judgement | https://sre.google/sre-book/example-postmortem/ https://sre.google/sre-book/postmortem-culture/ https://sre.google/workbook/postmortem-culture/ |
| X342 | C55 | reviewer | Compare parsed flags with the usage text and README flag table | A documented flag that does not parse, or the reverse | Both lists agree | no | Docs | C3, C4 | defer: parser extraction differs per language; C3 and C4 cover most of it | https://clig.dev/ |
| X343 | C8, C11, C14, C19, C21, C51, C57, C135, C136, C137, C138 | reviewer | No model findings for mixed Diataxis types, "currently/new/soon", compound requirements, imperative Gherkin, INVEST scoring, README completeness, onboarding friction, tone of messages, translatable prose, procedure style, link text or voice | "Mixed documentation types" as a finding; Docs that age badly; Two obligations in one statement; Brittle scenarios; "Story is not independent / small"; "README lacks sections"; "Too many steps"; Tone problems; Hard-to-translate docs; Procedure style; Style-guide deviations | No failure scenario follows from the diff; structure is the author's choice unless the host declares Diataxis in its contributing rules; Release notes and changelogs are exempt by the guide itself; Conjunctions are usually legitimate; no failure follows; Style choice; behaviour is still specified; Not observable in a diff; planning concern; Section choice depends on the project; Not measurable from a diff; Wording taste; Style; Style, unless a command is wrong (then C3 or C33); Linter | no; yes; partly | Docs, Testing / coverage, new unit, Error handling | new; R#82; R#87; C5; C6 | reject: prose taste, planning review or a Vale/markdownlint rule; no failure follows from the diff | https://diataxis.fr/how-to-guides/ https://developers.google.com/style/timeless-documentation https://www.nasa.gov/reference/appendix-c-how-to-write-a-good-requirement/ https://cucumber.io/docs/bdd/better-gherkin/ https://xp123.com/invest-in-good-stories-and-smart-tasks/ https://www.makeareadme.com/ https://diataxis.fr/tutorials/ https://learn.microsoft.com/en-us/style-guide/top-10-tips-style-voice https://learn.microsoft.com/en-us/style-guide/global-communications/writing-tips https://developers.google.com/style/procedures https://developers.google.com/style/link-text |

## P17 product and requirements

- Trigger (paths and manifests at base, never PR text): `doc:spec` (specs/**, docs/rfcs/**, docs/designs/**, `*.feature`); acceptance criteria from the linked issue only after the metadata-blind pass; tracking-plan file at base.
- Enriches: correctness, testing / coverage, docs.
- Work product the reader must build: a requirement-to-test table: each acceptance criterion or numbered requirement with the test that exercises it, or `untraced`.
- Known-fix refutations: criterion covered by an existing test outside the diff; open marker with owner and issue; criterion delta that tightens or clarifies; recorded product decision.

| id | src | skill | change | failure it catches | known fix / refutation | linter-owned | enriches | overlaps | verdict + reason | source |
|---|---|---|---|---|---|---|---|---|---|---|
| X344 | C15 | reviewer | Grep changed spec, RFC and ADR lines for TBD, TBR, TODO, "???"; each needs an owner and a date or issue link on the same line or the next | An open decision merged as if settled; implementers guess | Marker carries owner and due date or links a tracked issue | no | Docs | R#30 | adopt: deterministic; maps to "debt has an owner" | https://www.nasa.gov/reference/appendix-c-how-to-write-a-good-requirement/ |
| X345 | C16 | reviewer | Extend R#15: print a requirement-to-test table (each acceptance criterion or numbered requirement, the test that exercises it by id or name, or `untraced`) in the coverage note | A stated acceptance criterion with no test; the PR claims done without proof | Criterion is covered by an existing test outside the diff (cite it); criterion is non-functional and verified elsewhere (say where) | no | Testing / coverage | R#15, F#10 | adopt: stays inside "Where missing tests land"; it is the product pack's work product | https://www.nasa.gov/reference/appendix-c-how-to-write-a-good-requirement/ |
| X346 | C23 | reviewer | When one PR edits acceptance criteria (or a spec contract) and the code they govern, list each criterion delta; a loosened criterion (threshold raised, case removed) is treated like a weakened test | Code misses the requirement, so the requirement is quietly edited to match | Delta tightens or clarifies; a linked issue or approver comment records the product decision | no | Testing / coverage | R#15, R#52, F#38 | adopt: same logic the skill applies to removed tests and rule files edited by the PR | https://scrumguides.org/scrum-guide.html |
| X347 | C13 | reviewer | Word list over changed requirement lines in `doc:spec` files: fast, easy, user-friendly, robust, sufficient, adequate, appropriate, flexible, quickly, "as appropriate", "etc.", "and/or", "but not limited to"; reported once per file as NOTE with the lines | A requirement nobody can verify, so no test can be written for it | A number, tolerance or acceptance test stated in the same requirement or its acceptance criteria | partly | Docs | R#15 | defer: NOTE-only word list on spec files; no spec-target case to show it is not noise | https://www.nasa.gov/reference/appendix-c-how-to-write-a-good-requirement/ |
| X348 | C17, E11 | reviewer | Reverse trace: during the metadata-blind pass the agent writes one paragraph "what this diff does"; after reconciliation a difference from the PR description, or behaviour no acceptance criterion names, is an `intent-mismatch` `question:` | Unrequested behaviour shipped under an unrelated ticket; Description says refactor, diff changes behaviour; unstated side change | Change is a refactor needed by the requested change; linked issue is absent (then no check); Difference explained by a linked issue is dropped | no | Correctness / functionality, correctness, docs | R#15, R#29, S78; R57, R15; new: derived-intent comparison | defer: adds a finding class on unrequested behaviour; proximity false positives are the measured problem, so it needs twins first | https://scrumguides.org/scrum-guide.html https://web.eecs.umich.edu/~weimerw/2018-481/readings/codereview.pdf |
| X349 | C18, C25 | reviewer | In a changed spec: each "When ..." requirement whose code path can fail has an "If ..., then ..." requirement; a performance or capacity requirement states value, unit, tolerance and condition | Spec defines only the happy path; error behaviour is left to the implementer; "Responds in under 200" with no unit or load; test cannot be written | Error behaviour defined in a shared section or a parent spec; Value, unit and condition stated in the requirement or in a linked SLO | no | Error handling, Scalability / capacity | R#15 | defer: judgement-heavy; no eval cases for spec targets | https://alistairmavin.com/ears/ https://www.nasa.gov/reference/appendix-c-how-to-write-a-good-requirement/ |
| X350 | C128, C129, C131 | both | Analytics rows: new event name follows the casing and noun-verb pattern of the tracking plan; variants belong in one event with a property; renaming or removing an event or shared property is a breaking change for dashboards | "Song Played" and "song played" become two events and split every funnel; Funnels and charts need rework for each new variant; Reports silently drop to zero after release | Name follows the pattern of the existing set; Variants are distinct user actions; Old and new emitted for a transition period; tracking plan and consumers updated in the PR | partly; no | new unit, API / backward-compat | S17; new; C49 | defer: needs a tracking plan at base and has no eval case | https://amplitude.com/docs/data/data-planning-playbook |
| X351 | C132 | reviewer | NOTE-only row with a deny-list ("An error occurred", "Something went wrong", "Invalid input", "Server error") for new user-facing errors where the code has the specific cause in hand | Users and support cannot tell what failed or what to do | Message names the problem and a remedy, or carries a documented code | partly | Error handling | R#82 | defer: NOTE-only deny-list; a low-value category under S75 | https://www.nngroup.com/articles/error-message-guidelines/ |
| X352 | C139, C141 | reviewer | Rows: one `question:` when no requirement source exists and the description is empty; closing keyword in a PR that does not target the default branch | Reviewer and future readers cannot tell the intent; Issue stays open after merge; tracking drifts | Description states what changed and why; a linked issue does; PR targets the default branch | no | Correctness / functionality, Docs | R#15, R#57; R#15 | defer: PR description stays context, not a target; low value | https://google.github.io/eng-practices/review/developer/cl-descriptions.html https://docs.github.com/en/issues/tracking-your-work-with-issues/using-issues/linking-a-pull-request-to-an-issue |

## P18 legal, licensing, privacy and compliance

- Trigger (paths and manifests at base, never PR text): `LICENSE*`, `COPYING`, `NOTICE`, `LICENSES/**`, `REUSE.toml`, manifest licence fields, `vendor/**`, `third_party/**`; data inventory or privacy notice at base; new outbound SDK in manifests.
- Enriches: dependencies, privacy / data protection.
- Work product the reader must build: an evidence list: each new dependency or vendored file with its licence source (tool output or manifest quote, else `not inspected`); each new personal-data field with purpose and recipient.
- Known-fix refutations: dev-only dependency that is not distributed; `OR` expression with a permissive choice; value in a reserved example range; call behind the host's consent check; protective default; recipient already listed.

| id | src | skill | change | failure it catches | known fix / refutation | linter-owned | enriches | overlaps | verdict + reason | source |
|---|---|---|---|---|---|---|---|---|---|---|
| X353 | C12 | both | Script check on changed docs and fixtures: domains, emails, phone numbers and IPs outside the reserved example ranges (example.com/.org/.net, 192.0.2.0/24, 198.51.100.0/24, 203.0.113.0/24, 2001:db8::/32, 800-555-0100..0199) are listed for the privacy agent | A real person's email, a live customer domain or a production IP pasted into docs or tests | Value is in a reserved range; value is the project's own public domain or support address | partly | Privacy / data protection | F#86, R#55 | adopt: deterministic list with a clear refutation; feeds the privacy unit | https://developers.google.com/style/examples |
| X354 | C41, C130 | reviewer | Route `doc:postmortem`, `doc:runbook` and `analytics` paths to the privacy unit with the log-exclusion list (tokens, session ids, connection strings, PII, card data, emails and full URLs as event properties) | Customer data or a credential pasted into a postmortem in the repo; Email, free text or full URLs with query strings sent as event properties | Excerpt redacted; identifiers are synthetic; Property is a pseudonymous id; value is hashed or dropped | partly; no | Privacy / data protection | F#66, F#86, R#55; privacy "Minimisation" row, S17 | adopt: routing only; reuses the privacy unit and its exclusion list | https://cheatsheetseries.owasp.org/cheatsheets/Logging_Cheat_Sheet.html |
| X355 | C97 | reviewer | New-dependency licences come only from a tool the host configured at base (licence checker in CI, REUSE, SBOM) or from manifest metadata in the diff; otherwise the depth map says `not inspected: licences of N new dependencies` and lists them. The model never states a licence from memory | A false "GPL dependency" WARNING from a guessed licence; a real one missed | Tool output or metadata quoted as evidence | partly | Dependencies | R#22, R#56, security A03 | adopt: evidence rule; stops the model stating a licence from memory | https://reuse.software/spec-3.3/ |
| X356 | C98 | reviewer | Known rows for a confirmed licence: copyleft and source-available classes (GPL, AGPL, SSPL, BSL, Commons Clause, non-commercial CC) in a distributed or network-served product; finding is capped at WARNING and tagged as depending on a legal reading | A licence whose obligations the product cannot meet | Dev-only or test-only dependency that is not distributed; `OR` expression offering a permissive choice; GPL with Classpath exception; LGPL library dynamically linked and not redistributed; host policy at base allows it | no | Dependencies | S64, C97 | adopt: the refutation list is the value; capped at WARNING and routed to a person | https://www.apache.org/legal/resolved.html |
| X357 | C100 | both | Any hunk in LICENSE*, COPYING, NOTICE or LICENSES/** gets `needs-human: legal` and is listed in the summary; the reviewer gives no verdict on the legal effect; the fixer never edits these paths | A relicensing or a removed notice merged on an automated PASSED | A person with authority approves in the thread | no | Dependencies | F#84, S60, R#52 | adopt: escalate-only, same pattern as workflow and rule files | https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/licensing-a-repository |
| X358 | C101, C102 | both | Script: a new `vendor/` or `third_party/` directory, or files whose copyright or SPDX header differs from the repository's, must come with licence text and retained notices; a deleted copyright or `SPDX-License-Identifier` line in a file that stays is a finding | Third-party code copied in with no licence or attribution; Attribution notices stripped from third-party source | Licence file beside the code; REUSE.toml annotation or `.license` sidecar covers it; dependency manager vendoring with a licence manifest; Notice moved to REUSE.toml or a sidecar in the same PR; file is the project's own and the header policy changed at base | no | Dependencies | R#55, C97; C101 | adopt: header scan and deletion regex are deterministic | https://www.apache.org/licenses/LICENSE-2.0 |
| X359 | C105 | both | When REUSE.toml or LICENSES/ exists at base, run the REUSE tool and pass failures as facts | A new file with no licensing information in a REUSE-compliant repo | Tool passes | yes | Dependencies | R#48 | adopt: tool lane; fires only where REUSE is set up at base | https://reuse.software/spec-3.3/ |
| X360 | C108 | reviewer | Privacy row "Consent": a new non-essential tracker, cookie or SDK call that runs before the consent state is read | Processing with no valid consent | Call sits behind the host's consent check (cite the call path); purpose is strictly necessary for the service the user asked for | no | Privacy / data protection | privacy "Purpose" row | adopt: adds the consent mechanism with a refutation to the privacy checklist | https://gdpr-info.eu/art-7-gdpr/ |
| X361 | C110, C115 | reviewer | Co-change `question:` only when a data inventory file (ROPA, data map) or a privacy notice exists at base: the diff adds a personal-data field, purpose, recipient or retention period and the file is untouched | The record of processing goes stale: new category, recipient or retention not recorded; Notice no longer matches what is collected | Inventory updated in the PR; the field is not personal data (say why); Notice updated; change is internal and not a new category | no | Privacy / data protection | S17; C110 | adopt: fires only on a host artifact, so it cannot invent an obligation; the privacy-notice form ships second | https://gdpr-info.eu/art-30-gdpr/ https://gdpr-info.eu/art-13-gdpr/ |
| X362 | C112 | reviewer | Refine the Transfers row with a deterministic trigger: a new outbound SDK or host for analytics, advertising, messaging or model APIs in manifests or config, plus a co-change question on the sub-processor list when one exists at base | Personal data sent to a new processor with no contract or notice | Recipient already listed; payload shown to carry no personal data | no | Privacy / data protection | privacy "Transfers" row, S17 | adopt: deterministic trigger for the existing Transfers row | https://gdpr-info.eu/art-28-gdpr/ |
| X363 | C113 | reviewer | Privacy row: a new sharing, visibility or marketing setting whose default exposes personal data or opts the user in | Data public or shared without the user acting | Default is the protective value; the setting governs non-personal content | no | Privacy / data protection | new | adopt: default values are greppable and the rule is explicit | https://gdpr-info.eu/art-25-gdpr/ |
| X364 | C122 | reviewer | Grep changed docs for new claims ("GDPR compliant", "HIPAA compliant", "SOC 2 certified", "bank-grade") and tag `needs-human: compliance` as NOTE | A public claim nobody with authority approved | Claim already present at base; approver named in the thread | no | Docs | S60 | adopt: one word list; escalation only, never a verdict input | https://owasp.org/www-project-top-10-privacy-risks/ |
| X365 | C144 | both | Tag `needs-human: <legal, privacy, compliance, design>` on findings that rest on a reading the reviewer cannot make, and name the CODEOWNERS owner of the path; such findings never set the verdict alone | A legal or compliance question decided by a model, or buried as a NOTE nobody owns | Owner named; person answers in the thread | no | Dependencies | S60, R#90, privacy "send it to a person" | adopt: gives C100 and C122 one shared `needs-human:` mechanism; never sets the verdict alone | https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/about-code-owners |
| X366 | C32 | reviewer | When a design doc under `doc:spec` proposes storing or sending personal data, check it has a privacy and security section and route it to the privacy unit | A design approved with no privacy or security consideration, found only at implementation | Section exists, or the doc declares the concern not applicable with a reason | no | Privacy / data protection | S17 | defer: needs keyword detection on prose, which the study warns is imprecise | https://www.industrialempathy.com/posts/design-docs-at-google/ |
| X367 | C99 | both | Script: manifest `license` fields changed in the diff parse as SPDX expressions (operators uppercase, `+` with no space, WITH for exceptions); npm `UNLICENSED` (no rights granted) is distinguished from the `Unlicense` identifier | A package published with an invalid or unintended licence statement | Expression parses; `SEE LICENSE IN <file>` with the file present | partly | Dependencies | new | defer: rare in diffs and needs an SPDX parser the repo does not ship | https://spdx.github.io/spdx-spec/v2.3.1/SPDX-license-expressions/ |
| X368 | C103, C106 | reviewer | Rows: a cited source URL for copied code needs its licence; new fonts, images and datasets with no licence note listed as a licence question | Code copied from a repository with no licence (all rights reserved by default); Non-commercial or restricted assets shipped | Source licence stated and compatible; `.license` sidecar or an attribution file names the licence | no | Dependencies | new; R#56 | defer: provenance is mostly invisible in a diff; noisy on ordinary assets | https://choosealicense.com/no-permission/ https://opensource.google/documentation/reference/thirdparty/licenses |
| X369 | C109 | reviewer | Privacy row: a new opt-in with no stored proof (who, when, which text version) or no withdrawal path as easy as the grant; a pre-ticked or generic "I agree to everything" grant | Consent the controller cannot demonstrate or the user cannot revoke | Record written at grant; revocation endpoint or setting exists; purposes listed separately | no | Privacy / data protection | new | defer: consent proof and withdrawal are rarely all in one diff; legal reading goes to a person | https://www.planalto.gov.br/ccivil_03/_ato2015-2018/2018/lei/l13709.htm |
| X370 | C111, C114 | reviewer | `needs-human: privacy` NOTE when the diff introduces profiling with significant effects, solely automated decisions with no human review path, large-scale special-category data or systematic monitoring | High-risk processing shipped with no assessment and no human-intervention safeguard; No way to contest an automated decision | A linked assessment or an explicit human-review step in the flow; Human review, a way to state a view and to challenge the outcome | no | Privacy / data protection | privacy "Sensitive data" row, S60; C111 | defer: trigger is a prose judgement ("significant effects"), which the prior study warns is imprecise | https://gdpr-info.eu/art-35-gdpr/ https://gdpr-info.eu/art-22-gdpr/ |
| X371 | C117, C118 | reviewer | HIPAA overlay: the 18 Safe Harbor identifiers as the list of what makes health data identifiable; access to health records through a shared account or with no audit record | An export or analytics event called "de-identified" that still carries an identifier; Access to health data that cannot be attributed or audited | All 18 removed, or the host uses expert determination (say so); Per-user identity and an audit event on read and write | no | Privacy / data protection, Security | S22, S24; S22 | defer: host-declared overlay (`overlays: ["hipaa"]`) that needs S22 and has no eval case | https://www.law.cornell.edu/cfr/text/45/164.514 https://www.law.cornell.edu/cfr/text/45/164.312 |
| X372 | C119, C120 | reviewer | PCI overlay: card verification code persisted after authorisation, full PAN logged or stored readable, Luhn-valid PANs in fixtures; new third-party script on a payment page with no integrity attribute and no inventory entry | Card data exposure; live PANs in pre-production; Card skimming through an unapproved or altered script | Tokenised or truncated values; documented test PANs; masking at display; Integrity attribute present and script listed as approved | partly; no | Privacy / data protection, Security | S46, S47, F#86; S46, security-checklist | defer: overlay behind `domain: money` (S47, unbuilt); source is a paraphrase, cite the official text first | https://opensecurityarchitecture.org/frameworks/pci-dss-v4 |
| X373 | C104, C116, C121 | reviewer | No rows for export-control notification of cryptography, 72-hour breach readiness, or SOC 2 / ISO 27001 change-management attestation | Missing crypto notice; Late breach notification; "No linked ticket" as a finding | Jurisdiction- and organisation-specific; digests are not in scope; publicly available source has an exemption path; Organisational process, not in a diff; Branch protection and CI own this control; points of focus are not mandatory controls | no | new unit | new; derived: docs/ISO-27001-AND-42001.md | reject: legal or organisational judgement the reviewer cannot make or attest from a diff | https://infra.apache.org/crypto.html https://gdpr-info.eu/art-33-gdpr/ https://opensecurityarchitecture.org/frameworks/soc2-tsc |

## P19 release and changelog

- Trigger (paths and manifests at base, never PR text): `CHANGELOG*`, `.changeset/**`, `newsfragments/**`, `VERSION` and manifest version fields, `.github/release.yml`, release automation config.
- Enriches: docs, API / backward-compat.
- Work product the reader must build: a release table: change class from tool facts (break, feature, fix), bump class, changelog section, agreement of every version-bearing file.
- Known-fix refutations: fragment file or release label is the entry; version 0.y.z; typo fix or `[YANKED]` in a released section; release PR that renames Unreleased; internal symbol; deprecation shipped in an earlier tag.

| id | src | skill | change | failure it catches | known fix / refutation | linter-owned | enriches | overlaps | verdict + reason | source |
|---|---|---|---|---|---|---|---|---|---|---|
| X374 | C58 | both | Decide "changelog required" by script: only when a host rule at base requires it; detect the mechanism first (CHANGELOG.md, `.changeset/`, `newsfragments/`, `.github/release.yml` label categories) and accept the mechanism's own artifact | False "missing changelog entry" on repos that use fragments or label-generated notes | A fragment file or a matching release label is the entry | no | Docs | severity `chore:` label, R#11 | adopt: removes a recurring false "missing changelog entry" | https://docs.github.com/en/repositories/releasing-projects-on-github/automatically-generated-release-notes |
| X375 | C59 | both | Script: a hunk inside a dated version section of CHANGELOG.md whose tag exists is a finding; new entries belong under Unreleased or the version being cut | History of a shipped release rewritten; users who read it at release time are misinformed | Typo fix; adding `[YANKED]`; the PR is the release PR that renames Unreleased | no | Docs | new | adopt: deterministic with three named refutations | https://keepachangelog.com/en/1.1.0/ |
| X376 | C60 | reviewer | When tool facts show a removal or break (C42 ERR, removed flag or export), the changelog entry must sit under Removed or Changed and say it breaks; deprecations are listed under Deprecated | A breaking change filed under Fixed; users upgrade without warning | Entry names the break and the migration; host does not follow Keep a Changelog (no check) | no | Docs | C42, C52 | adopt: bound to tool facts, so it cannot fire on opinion | https://keepachangelog.com/en/1.1.0/ |
| X377 | C61 | reviewer | When the PR bumps the version, compare bump class with the change class from facts: a break under a patch or minor bump is a finding | A breaking release published as a patch; dependants auto-upgrade and fail | Version is 0.y.z (anything may change); the changed surface is not public API (host declares its public API) | no | API / backward-compat | C42, C49 | adopt: SemVer 0.y.z refutation is explicit | https://semver.org/ |
| X378 | C62 | both | Script: when any version-bearing file changes (VERSION, package.json, pyproject.toml, skill `metadata.version`, top CHANGELOG heading, docs badge), all must agree at head | A release where the tag, the manifest and the changelog disagree | All equal; a file is intentionally independent (declared at base) | no | Docs | derived: this repo's release tests | adopt: this repository already needs it for VERSION, SKILL.md and docs/index.html | https://semver.org/ |
| X379 | C64 | reviewer | Removing a public symbol, flag or endpoint that was not marked deprecated at base is an API compat finding with the upgrade scenario | Callers break on a minor upgrade with no transition release | Symbol is internal (not exported, underscore, `internal/`); version is 0.y.z; deprecation shipped in an earlier tagged release (cite the tag) | no | API / backward-compat | C61 | adopt: three checkable refutations keep it precise | https://semver.org/ |
| X380 | C66 | both | A major bump or a BREAKING entry needs an upgrade section; its commands and file names pass `doc-facts` (C3) | A breaking release with no upgrade path, or a guide whose command does not exist | Guide present and grounded; break needs no user action (say so in the entry) | no | Docs | C3, C60 | adopt: NOTE for absence; WARNING only for a grounded mismatch in a runnable step | https://keepachangelog.com/en/1.1.0/ |
| X381 | C63 | reviewer | Dates are ISO 8601, newest first, one section per version | Ambiguous regional dates; unordered history | n/a | partly | Docs | C6 | defer: marginal value; fold into C59's script later | https://keepachangelog.com/en/1.1.0/ |
| X382 | C67, C69 | reviewer | Rows: breaking diff under `fix:` or `feat:` without `!` or a BREAKING CHANGE footer when release automation exists at base; a PR described as a vulnerability fix needs a Security changelog entry with the advisory id | Automation publishes a break as patch or minor; Users cannot tell that an upgrade is security-relevant | `!` or footer present; host squash-merges and the PR title carries it; Entry under Security with the id; no public id yet (entry still states the class of fix) | no | API / backward-compat, Docs | C61; C58 | reject: both trigger on PR title, label or description; triggers never read PR text (R#57). Changed from defer by the person on 2026-12-16 | https://www.conventionalcommits.org/en/v1.0.0/ https://www.bestpractices.dev/en/criteria/0 |

## P20 fixer-proof

- Trigger (paths and manifests at base, never PR text): the finding's class and the reviewer's `context:` tags passed to the fix lane (S92); never PR text.
- Enriches: fixer proof conventions: falsify-and-prove, lanes, closure report, escalate-only paths.
- Work product the reader must build: the fix ledger: reproduction red for the right reason, at least two candidate fault locations, the patch, green for the right reason, sibling sites.
- Known-fix refutations: known-bad fixes that refute a closure: suppression or widened ignore; weakened or edited pre-existing test; retry around a non-idempotent call; untested fallback; bigger pool; documentation edited to match the bug; blocking index build; edit to a legal, ADR or released-changelog path.

| id | src | skill | change | failure it catches | known fix / refutation | linter-owned | enriches | overlaps | verdict + reason | source |
|---|---|---|---|---|---|---|---|---|---|---|
| X383 | A21 | fixer | The fixer never closes a finding by adding a suppression, widening an ignore file or lowering a threshold; such a hunk needs its own finding that names it | A "fixed" finding whose defect is still there | ShellCheck: suppress only when the handling exists in a form the tool cannot see, and say so | no (script) | fixer proof | F#38, F#40 | adopt: extends the F#38 lint to lint config and inline directives | https://www.shellcheck.net/wiki/SC2164 |
| X384 | A67 | fixer | Proof convention for error-handling findings: the red test injects the fault (stub raises, command exits non-zero, read returns short) and asserts what the caller observes; a happy-path test is not proof | A fix "proved" by a test that never enters the handler | Red for the right reason = the assertion on the error outcome fails, not a setup error | no | fixer proof | F#23, S89 | adopt: fault-injection form of the red test is not stated today | https://www.usenix.org/conference/osdi14/technical-sessions/presentation/yuan |
| X385 | A112, E75 | fixer | Proof convention `proof: characterization` for maintainability findings (complexity, duplication, feature envy, naming): a test that pins current behaviour is green before and after; no public signature changes unless the finding asks; no red-first, since a refactoring by definition does not change observable behaviour | A "refactor" fix that changes behaviour; or a fixer that fakes a red test for a finding with no failing behaviour; Either skipping proof for refactors or faking a failing-first test | Definition: restructure "without changing its observable behavior"; Finding with a behaviour change still needs red first | no | fixer proof, readability, complexity | F#23, F#26; F32 (characterization for shared code); new: as the proof form for refactor findings | adopt: failing-first has no form for behaviour-preserving fixes today | https://martinfowler.com/bliki/DefinitionOfRefactoring.html https://en.wikipedia.org/wiki/Characterization_test |
| X386 | A117, D31 | fixer | The fixer lints every test it writes before the red run: an assertion is reached (the cannot-fail checks of the test pack), no fixed sleep, no real clock, no network, no shared path | Proof resting on a vacuous test; A proof test that is red or green for the wrong reason, or flakes later | Same rule ids as A87; Each item has the fix named in its row | yes; partly | fixer proof, Testing / coverage | F#38, F#40; F#23, F#37, F#38 | adopt: extends F#38 from "do not weaken tests" to "the new test can fail" | https://sonarcloud.io/api/rules/show?key=python:S5905&organization=sonarsource https://martinfowler.com/articles/nonDeterminism.html |
| X387 | B130 | fixer | Proof convention: a performance or N+1 fix is proven by a query-count or call-count assertion, or a recorded plan, never by wall-clock timing | Flaky timing tests; a "fix" with no evidence | The repo's own query-count helper | no | new unit (fixer proof) | F#24, F#37 (flake checks), S89 | adopt: makes failing-first workable for performance findings | https://learn.microsoft.com/en-us/azure/architecture/antipatterns/ |
| X388 | B133, E79 | fixer | Proof for a migration fix: up, down, up on a throwaway database seeded with rows that violate the new rule (NULLs, duplicates, over-length values), schema dump equal after down; no database available means `unexercised` and escalation | A migration that passes on empty tables and fails on production data; Down path that was never run | No database available means `unexercised` and escalation | no | new unit (fixer proof), data integrity / migrations | S92, S95 (profile `fixer` field); design study profile `fixer` field example; S96 (same rule for mobile) | adopt: already the prior study's own example for the profile `fixer` field; `unexercised` plus escalation when no database is available | https://docs.gitlab.com/development/migration_style_guide/ https://edgeapi.rubyonrails.org/classes/ActiveRecord/IrreversibleMigration.html |
| X389 | B134 | fixer | Fix rule: when the fix adds an index or constraint, it uses the engine's online form and the framework's non-transactional switch (B3, B4) | The fix introduces the locking defect it was not asked about | n/a | partly | new unit (fixer proof) | F#39 | adopt: a fix that adds a blocking index build fails the next pass | https://www.postgresql.org/docs/current/sql-createindex.html |
| X390 | B135, E77 | fixer | Fix rule: a destructive-migration finding is closed by splitting: keep the expand step, move the contract step out, and declare it as debt with an owner | The fixer deletes the migration or keeps the unsafe drop; "Fix" that swaps one unsafe migration for another | A project that deploys with downtime windows can state so in policy | no | new unit (fixer proof), data integrity / migrations | F#49 (debt table), B42; S49 (reviewer rows), profile `fixer` field; new: fix shape | adopt: gives the fixer the standard shape of the fix | https://martinfowler.com/bliki/ParallelChange.html https://www.martinfowler.com/bliki/ParallelChange.html |
| X391 | B136 | fixer | Proof convention: an idempotency fix is proven by delivering the same message or request twice, once in sequence and once concurrently, and asserting one effect | A fix that dedupes sequential replays but not concurrent ones (B68) | n/a | no | new unit (fixer proof) | F#20, S89 | adopt: the red test the finding's scenario already describes | https://stripe.com/blog/idempotency |
| X392 | B137, E62 | fixer | A race, isolation or concurrency-class fix is proven with two connections interleaved by explicit barriers, a repeated or stress run of the threat test, or the language race detector; otherwise it is labelled `unexercised` and escalated | Sleep-based race tests that pass by luck; Race "fixed" by a test that passes by timing | n/a | no; partly (race detector) | new unit (fixer proof), concurrency | F#37, S96; S91 (money, migration, auth), F24, F37; new: concurrency class | adopt: concurrency fixes were the worst class measured (39% incorrect); the rule only labels and escalates | https://www.postgresql.org/docs/current/transaction-iso.html https://www.eecg.utoronto.ca/~yuan/papers/incorrect_fix_abstract.html |
| X393 | B138 | fixer | Proof convention: an API-compat fix shows the repo's own breaking-change tool (buf, oasdiff) green against base; the fixer never installs one | A fix declared compatible by the model alone | n/a | yes (the tool is the proof) | new unit (fixer proof) | F#36, S88 | adopt: deterministic evidence where the repo already has the tool | https://buf.build/docs/breaking/rules/ |
| X394 | B139 | fixer | Fix rule: never close a reliability finding by adding a retry around a non-idempotent call, or a fallback with no test | The fix creates a duplicate-effect or an untested second mode | n/a | no | new unit (fixer proof) | F#69 (no suppression as a fix), B52, B58 | adopt: reliability analogue of F#69 | https://builder.aws.com/content/3EuS9Sakq7L3VLQIF3qzfMfke1Y/avoiding-fallback-in-distributed-systems |
| X395 | C145 | fixer | For a document finding, the failing-first proof is the deterministic check (doc-facts, link check, changelog script, catalogue parity) run red before and green after, recorded like a test | A doc "fix" with no proof, or a pointless unit test written to satisfy the rule | Check output red then green at the proven tree | no | Docs | F#20, F#21, F#34, S88 | adopt: keeps failing-first meaningful for non-code targets | https://www.writethedocs.org/guide/docs-as-code/ |
| X396 | C146 | fixer | Add LICENSE*, COPYING, NOTICE, LICENSES/**, privacy notices, terms and consent copy to the escalate-only path list | An agent edits legal text to close a finding | Person makes the edit | no | Dependencies | F#84 | adopt: one list entry; high consequence | https://www.apache.org/licenses/LICENSE-2.0 |
| X397 | C147 | fixer | The fixer writes changelog entries only under Unreleased (or as the host's fragment file), with the right type, and never edits a released section | A fix cycle rewrites release history or adds an entry the host's tooling ignores | Entry in the mechanism C58 detected | no | Docs | F#44, C58, C59 | adopt: pairs with the reviewer check so the loop converges | https://keepachangelog.com/en/1.1.0/ |
| X398 | C148 | fixer | The fixer never rewrites an accepted ADR and never authors a superseding decision on its own; it escalates with the conflict stated | A decision record changed by an agent to match the code | Person decides; fixer applies the status line only | no | Docs | F#84, C26 | adopt: decisions belong to a person; mechanical guard | https://www.cognitect.com/blog/2011/11/15/documenting-architecture-decisions |
| X399 | C150 | fixer | When a document and the code disagree, the fixer picks the direction by evidence: if a spec or acceptance criterion states the documented behaviour, the code is wrong and the finding is a code fix or an escalation, never a doc edit | A bug "fixed" by rewriting the documentation to describe the bug | Spec or criterion cited for the chosen direction; no spec means ask | no | Correctness / functionality | F#39, F#75, C23 | adopt: closes a suppression route the fixer rules do not name | https://diataxis.fr/reference/ |
| X400 | C151 | fixer | A fixer edit to a runbook or migration command is exercised in dry-run form or marked `unexercised` and escalated | An untested command written into an incident document | Dry run recorded; or explicit `unexercised` mark | no | Operability / deployability | S95, S96 | adopt: same principle as S96 | https://sre.google/workbook/on-call/ |
| X401 | D25 | fixer | Fixer writes the red test at the lowest layer that reproduces the finding, and at the boundary-mocked integration layer only when the defect is in the wiring | Slow or flaky proof test added by the fixer | Trophy guidance: unit for isolated logic, integration with mocks at the boundary only | no | Testing / coverage | F#36 (follow neighbouring tests), F#37 | adopt: one sentence in the proof conventions | https://kentcdodds.com/blog/the-testing-trophy-and-testing-classifications |
| X402 | D86 | fixer | For an unpinned-action finding the fixer does not edit the workflow (escalate-only path); the escalation text carries the resolved full-length SHA from the action's own repository and the version comment | Human gets "pin it" with no value, or a SHA from the wrong repository | Resolve the tag with the GitHub API and paste the line | no | Security | F#84 (escalate-only), SEC "Unpinned actions" | adopt: makes the escalation actionable without widening the fixer's write scope | https://docs.github.com/en/actions/reference/security/secure-use |
| X403 | D138 | fixer | The fix lane receives the matching profile's known-fix entries as the preferred patch shape (`moved` block, effect cleanup, `npm ci`, `weights_only=True`, `exec "$@"`) and its known-bad fixes (ref guard, quarantine, retries) | A fix that closes the finding with a pattern the next review flags | Each entry is the documented fix from its row | no | new unit (fix brief) | S92; F#39, F#69 | adopt: one shared data source of known fixes and known-bad fixes for both skills | https://developer.hashicorp.com/terraform/language/modules/develop/refactoring |
| X404 | E56, E58 | fixer | Fix lane as fixed phases (understand, reproduce, localize, fix, prove); no source edit before `reproduce` is recorded; the fix ledger records `edits_before_first_red` and closure fails when it is not 0 | Patch written before the defect was reproduced; Premature fix attempts | Item with reproduction ladder exit `unreproduced` never reaches edit | no | new unit (fix ledger), new unit (lane procedure) | F20, F21, F25; new: ordered ledger check; F90 (hook guard), lanes.md; new: phase list | adopt: prose plus a ledger check; a hook is a later step | https://arxiv.org/pdf/2604.02547 https://arxiv.org/html/2403.17134v2 |
| X405 | E57 | fixer | Before the first edit the ledger holds at least two candidate fault locations (`file:function`) with the evidence for each and the reason one was discarded | Fix applied at the symptom site; first plausible location taken | Single candidate allowed when the red test's stack names one frame | no | new unit (fix ledger) | F91, S92; new: hypothesis record | adopt: localization is the dominant failure mode of repair agents | https://arxiv.org/abs/2403.17134v2 |
| X406 | E59 | fixer | The fix brief states symptom and root cause as two lines, and the threat test includes one input that reaches the root cause by a path other than the reported one | Fix that silences the reported crash and leaves the cause | Reviewer-supplied root cause is checked, not trusted | no | new unit (falsify-and-prove) | F30 (two probes for a refusal), S92; new: for fixes | adopt: stops a fix that silences the symptom | https://arxiv.org/abs/2511.17799v1 |
| X407 | E60 | fixer | After the fix, search for sibling sites of the same pattern (same call, same condition, ports); closure report lists each as fixed, declared debt with owner, or not applicable | Supplementary fix needed later | Sites outside the PR diff become debt (F44), not edits | no | new unit (closure report) | F44, E52; new | adopt: with the caveat that text similarity misses most siblings | https://bibtex.github.io/MSR-2012-ParkKRB.html |
| X408 | E61 | fixer | A finding that reopens on lines the fixer already changed moves diagnosis to the stronger tier and requires a new hypothesis (E57) before any edit | Patch-on-patch loops on the same lines | n/a | no | new unit (cycles) | R74, F77, F72; new: same-line signal | adopt: a reopen on the same lines is a cheap, strong signal | https://www.doi.org/10.1007/s10664-016-9432-x |
| X409 | E65 | fixer | The threat test carries at least two inputs from the scenario's class, written before the fix, not only the literal reported value | Fix special-cased to the one tested value | Scenario with a single possible input is stated as such | no | new unit (falsify-and-prove) | F25, F30; new: two-input rule | adopt: test overfitting is measurable for LLM repair | https://arxiv.org/html/2511.16858v2 |
| X410 | E66 | fixer | Two rules: the brief says "if a test and the finding's specification conflict, stop and report; never change a test to make it pass", and a script refuses a fix commit that edits assertions in a pre-existing test file unless the finding names that test | Fix that passes by weakening the oracle | Test that encodes the defect is changed in its own commit with the finding id | no | new unit (falsify-and-prove) | F38, F69; new: conflict-stop wording and pre-existing-file guard | adopt: prompt rule plus script guard; both layers are needed | https://arxiv.org/abs/2510.20270v1 |
| X411 | E67 | fixer | Lint the fix diff for test-detection in source: test-runner environment checks, expected literals copied from the test into production code, operator overloads on comparison added by the fix | Special-casing and operator-overload cheats that leave tests untouched | Legitimate constant shared by code and test is declared in the commit message | no | new unit (proof-check) | F38, F39; new patterns | adopt: script; covers cheats that leave tests untouched | https://arxiv.org/html/2510.20270v1 |
| X412 | E69 | fixer | Green for the right reason: `proof-check` confirms the original failure signature is absent from the output, the threat test ran (collected count above 0, not skipped), and exit code is 0 | Declaring success while the warning persists or the test was skipped | n/a | no | new unit (proof block) | F23 (red for the right reason), F34; new: green side | adopt: script; the green side of "red for the right reason" | https://arxiv.org/pdf/2507.21017 |
| X413 | E72 | fixer | For a check that is red at head and green at merge-base on a PR with several commits, run `git bisect run` with the failing command to name the introducing commit, then fix or revert that commit's change | Guessing which of many commits broke a check | Flaky check is excluded first (F61, F62); exit 125 skips unbuildable commits | no | new unit (check lane) | F22, F61; new: bisect inside the PR | adopt: mechanical; needs only an automated test | https://git-scm.com/docs/git-bisect/2.56.0 |
| X414 | E78 | fixer | Never edit a migration that exists on the base branch; add a new one. Every new migration has a working down path or raises the framework's irreversible error on purpose | Checksum drift on applied migrations; rollback that fails at 3 a.m. | Unmerged migration added by this PR may be edited | partly (migration tool checksum) | data integrity / migrations | S49, F84; new | adopt: framework convention, cheap rule | https://api.rubyonrails.org/v7.1/classes/ActiveRecord/Migration.html |
| X415 | E80 | fixer | The fix for an API-compat finding keeps the old signature or field delegating to the new one (expand) instead of reverting the author's change; removal is declared debt | Fix that discards the author's intent, or breaks callers a second way | Internal symbol with all callers in the diff can change in place | no | API and back-compat | S44 (reviewer rows); new: fix shape | adopt: parallel change is the documented safe form | https://www.thoughtworks.com/en-au/radar/techniques/api-expand-contract |
| X416 | E81 | fixer | Lockfile conflict or drift: resolve the manifest by hand, regenerate with the ecosystem command (`npm install --package-lock-only` for npm), then compare package versions before and after and flag any change outside the packages the manifest diff names | Hand-merged lockfile; regenerated lock that silently bumps unrelated packages | Start from one side's lockfile when drift appears | partly (package manager) | dependencies | S90, F84; new: unrelated-drift check | adopt: official regeneration plus a drift check for its known weakness | https://docs.npmjs.com/cli/v6/configuring-npm/package-locks |
| X417 | E84 | fixer | Plan files and plan JSON are never committed or pasted into comments | Secrets in plan output published on the PR | n/a | partly (secret scan) | operability, security | F86, F87; new: plan-specific row | adopt: plan files can hold sensitive values | https://spacelift.io/blog/terraform-plan |
| X418 | E85 | fixer | Lint the fix diff for new public surface not named by the finding: exported symbols, config keys, flags, endpoints | Scope creep presented as a fix | Finding that asks for new surface names it | no | new unit (proof-check) | F43, F44, F39; new: surface check | adopt: script; scope creep is a leading reason agent PRs are rejected | https://arxiv.org/html/2601.15195v1 |
| X419 | A113 | fixer | A fix that needs Pull Up Method, Extract Superclass or Replace Inheritance with Delegation is not applied for a NOTE or a non-blocking WARNING: declare debt. For a blocking finding it runs at the deep tier and needs a test per affected subclass | A fix that introduces a fault | Study on 3 systems (15,008 refactorings): hierarchy refactorings induce faults most often; a replication on 103 systems confirms the numbers, with manual inspection only partly supporting the causal role | no | fixer tiering | S91, F#91 | defer: evidence partly contested and hierarchy refactorings by the fixer are rare | https://arxiv.org/abs/2009.11685 |
| X420 | A114, A115 | fixer | Closure for a smell fix names the catalog refactoring applied; for a complexity fix report the count before and after on the function and any helper, and extraction alone does not close it | Fix that the reviewer cannot verify mechanically; Complexity moved, not reduced: the metric ignores method extraction | The catalog gives each a mechanical recipe; Guard clauses and early returns lower nesting; extraction alone lowers only the count of the original | no; partly | fixer report, fixer proof | F#23; A13 | defer: smell and complexity findings are NOTEs by default, so the fixer rarely acts on them | https://refactoring.com/catalog/ https://www.sonarsource.com/docs/CognitiveComplexity.pdf |
| X421 | A116, D22 | fixer | After green, flip the boundary on the fixed line (`<` to `<=`) and confirm a test fails; where Stryker, PIT or mutmut is configured at base, run it on changed lines only and record surviving mutants as `unexercised` | A red-then-green test that pins only one side of the boundary; Red-first test that covers the bug but not the boundary of the fix | PIT's default mutators (conditionals boundary, negate conditionals) are exactly this check; Google's practice: mutate only changed code, cap mutants per line and per review | partly (tool exists for JVM); yes (the tool decides) | fixer proof, Testing / coverage | F#23, F#26; F#26 (changed-line coverage), F#31 (differentiating inputs) | defer: one extra run per fix, or only where a mutation tool is configured at base; measure F#26 first | https://pitest.org/quickstart/mutators/ https://arxiv.org/abs/2102.11378 |
| X422 | B113 | fixer | Fixer rule: a fix that needs a database or network to test first looks for the port the repo already has and tests through it | Fixer adds a slow or flaky integration test, or a new mocking framework | Existing port or fake used | no | new unit (fixer proof) | F#36 (never introduce a framework) | defer: sound, but no measured fixer failure outside Python | https://alistair.cockburn.us/hexagonal-architecture |
| X423 | C149 | fixer | When a fix adds or changes a user-facing string, the fixer adds the key to the source locale, keeps placeholder names identical, and leaves other locales to the host's translation mechanism; it never invents translations silently | A fix that breaks interpolation in other locales or ships unreviewed machine translation | Parity script (C88) green; untranslated keys follow the host's fallback | no | new unit | C88, S92 | defer: i18n has no fixer-eval case | https://www.w3.org/International/articles/composite-messages/ |
| X424 | D89 | fixer | Known-bad fix: a ref guard (or removing Strict Mode) to stop the development double invocation | Hides the missing cleanup; connections still pile up in production | The fix is the cleanup function | no | Correctness / functionality | F#39 (no fix by removing a guard); S92 | defer: no web fixer-eval case; ships with the React rows | https://react.dev/learn/synchronizing-with-effects |
| X425 | E54 | both | On the second pass, fixer commits for CRITICAL findings get correctness at deep tier whatever their size | Incorrect fix passing a light re-review | n/a | no | correctness, concurrency | S100, S91; new: floor for fix commits | defer: 14.8-24.4% of sampled OS fixes were incorrect, but cost needs S7/S10 | https://www.eecg.utoronto.ca/~yuan/papers/incorrect_fix_abstract.html |
| X426 | E63 | fixer | Before editing a file, read `git log -L` or blame for the lines and the callers of the function being changed | Fix that undoes an earlier workaround or breaks a caller | n/a | no | new unit (falsify-and-prove) | R17 (reviewer side), F32; new on fixer side | defer: one more read per fix with no fixer-eval case that needs it | https://www.eecg.utoronto.ca/~yuan/papers/incorrect_fix_abstract.html |
| X427 | E64, E71 | fixer | Closure vocabulary: status `plausible` (red to green only) versus `proven`; one line per closed finding with the function's contract before and after | Reading "tests pass" as "correct"; Fix accepted without a statement of what behaviour changed | n/a | no | new unit (closure report) | F31, F99; falsify-and-prove closure report, E24; new line | defer: the checks exist (F#31); new closure words add little until fixer-eval has hidden tests in more languages (S15) | https://arxiv.org/abs/2503.15223 https://arxiv.org/abs/2408.02232v4 |
| X428 | E68 | fixer | Run the tests that passed before the fix and touch the edited files first, then the whole required set | Slow feedback on a regression the fix caused | Whole suite still decides | no | new unit (falsify-and-prove) | F33; new: ordering | defer: an optimisation; the whole-suite rule already covers correctness | https://arxiv.org/abs/2407.01489 |
| X429 | E70, E73 | fixer | Diagnosis aids: spectrum-based localization from coverage; delta-debugging the failing input to a minimal reproduction | Search over too many files; Diagnosis drowned in a large failing case | n/a | partly; no | new unit | F91, S88; F65 (log slicing) | defer: per-language coverage plumbing; no fixer-eval case needs it | https://arxiv.org/html/2404.05427v3 https://www.st.cs.uni-saarland.de/publications/files/zeller-esec-1999.pdf |
| X430 | E76, E86 | fixer | Proof forms: golden-master snapshot of script or CLI output as characterization; the threat written as a property | Unnoticed change in rendered output; Example test that misses the input class | Needs stable output; differences are reviewed, never auto-approved; Never add the library (F36) | no | readability, new unit (falsify-and-prove) | F32, F36; F36, E65 | defer: only where the repo already has snapshot or property-based tests (F#36) | https://stackoverflow.blog/2026/10/22/the-regression-tests-nobody-writes-capturing-how-software-actually-behaves/ https://arxiv.org/html/2605.15229v3 |
| X431 | E83 | both | When a plan can run, save it, read `terraform show -json`, and list resources whose actions include delete or replace in the finding or closure; `-detailed-exitcode` separates no change from change | Destructive replace hidden in a long plan | Plan needs state and credentials; without them the item is escalated | partly (policy tools) | operability / deployability | S95, S50; new: action filter | defer: the harness usually has no state access; keep as S95 detail | https://developer.hashicorp.com/terraform/tutorials/cli/plan |
| X432 | E87 | fixer | Lockfile regeneration, formatter on changed hunks and generated-file refresh run as a fixed script sequence with no model step | Model cost and variance on mechanical work | Script failure escalates | yes | dependencies | F91, F92, S90 | defer: fits the "no model where a script does it" stance, but overlaps planned F91/F92 work | https://arxiv.org/abs/2407.01489 |
| X433 | B27 | fixer | Fixer rule: never close a pool-exhaustion finding by raising the pool size alone | The fix moves the contention to the database; more connections can be slower | Refutation of the fix: bigger pool without removing the hold (B24, B26) | no | new unit (fixer proof) | F#39 (no fix by removing a guard), F#69 | reject: no measured fixer failure of this kind; covered by "fix the named cause" | https://github.com/brettwooldridge/HikariCP/wiki/About-Pool-Sizing |
| X434 | E74, E82 | fixer | Not adopted: "5 whys" as the diagnosis method; installing a lockfile merge driver | Recurring lockfile conflicts | The method forces one causal path and one root cause; a different analyst gets a different chain; Changes repository git configuration | no; yes | new unit, dependencies | F91; F84, F85 | reject: forces one causal chain, or edits repository git configuration the fixer must not touch | https://qualitysafety.bmj.com/content/early/2016/09/02/bmjqs-2016-005849.full https://npmjs.com/package/npm-merge-driver |

## Appendix: Merged or dropped

### Dropped raw rows

Rows that only restate an existing item. Their source URL is kept here.

| raw id | duplicates | what it restated | source |
|---|---|---|---|
| A3 | S78 | pre-existing smell rule is S78 bound to changed lines | https://docs.sonarsource.com/sonarqube-server/latest/user-guide/about-new-code/ |
| A23 | S19, S20 | row-only loading restated | https://refactoring.guru/refactoring/smells |
| B74 | S53 | poison-message row already in S53 | https://builder.aws.com/content/3EuRcgkTP1MI0c7zM8W6HL3WIqA/avoiding-insurmountable-queue-backlogs |
| B76 | Rel Resource exhaustion row | unlimited prefetch is the unbounded-buffer row | https://www.rabbitmq.com/docs/confirms |
| B115 | Rel Recovery row | in-memory request state is the existing recovery row | https://12factor.net/ |
| B116 | operability-checklist configuration row | environment branches in code | https://12factor.net/ |
| B146 | Rel Resource exhaustion row | unbounded work queue is the existing row | https://sre.google/sre-book/addressing-cascading-failures/ |
| C140 | R#89 | split refactor from behaviour change | https://google.github.io/eng-practices/review/developer/small-cls.html |
| C142 | S12, S63 | role-label preambles | https://www.w3.org/WAI/ARIA/apg/practices/read-me-first/ |
| C143 | R#32, S27, rule 6 | one agent per role | https://github.com/dequelabs/axe-core |
| E15 | R#62 | more schema fields (IEEE 1044) with no measured use | https://standards.ieee.org/ieee/1044/4607 |
| E35 | R#27, S71 | self-rated 0-10 score filter | https://qodo-merge-docs.qodo.ai/core-abilities/self_reflection |
| E45 | R#48, S62 | model triage of linter hits | https://coderabbit.ai/blog/how-coderabbits-agentic-code-validation-helps-with-code-reviews |
| E89 | S13 | role line in the fix brief | https://arxiv.org/pdf/2401.16310 |

### Raw rows merged into another row

| catalog id | raw ids merged |
|---|---|
| X1 | A1, A2 |
| X2 | A17, B95, D100 |
| X4 | A24, B141 |
| X5 | B50, B98 |
| X6 | B140, D137 |
| X7 | C152, C153 |
| X9 | E2, E5 |
| X10 | E6, E39 |
| X30 | E22, E48, E49 |
| X31 | E38, E46 |
| X37 | D56, D62, D84, D85 |
| X38 | E4, E10 |
| X39 | E33, E34, E44 |
| X62 | A89, A90 |
| X63 | A93, A94 |
| X65 | A103, A104 |
| X70 | D134, D135 |
| X72 | A11, A38 |
| X86 | A27, A53 |
| X91 | A46, A50, A51, A52, A56, A63, A64, A72 |
| X92 | B79, B110, B111, B112 |
| X95 | A13, A15 |
| X102 | A80, A84, A83 |
| X104 | A12, A16 |
| X107 | A77, A78, A79 |
| X108 | A97, A107, A109 |
| X111 | A5, A10, A120 |
| X112 | A31, A58, A59, A62, A69, A70, A71, A82, A91, A92, A95, A100, A101, A106, A108, A110, A119 |
| X113 | D49, D50, D69, D94, D133 |
| X133 | D78, D79, D81 |
| X137 | B2, B3 |
| X157 | B7, B96 |
| X159 | B12, B13 |
| X162 | B21, B23 |
| X163 | B30, B36, B41 |
| X165 | B119, B120, B121 |
| X166 | B123, B124 |
| X168 | B32, B35 |
| X178 | B101, B102, C46 |
| X179 | B104, C42, D30 |
| X181 | C45, C65 |
| X187 | B89, B90 |
| X188 | B91, B92 |
| X189 | B100, B103 |
| X190 | B105, B129 |
| X193 | B142, B143 |
| X195 | B24, B66 |
| X199 | B85, B86 |
| X201 | B70, B71, B72, B73 |
| X203 | B81, B82, B84 |
| X204 | B87, B88 |
| X211 | B60, D32 |
| X217 | C126, D38, D39 |
| X221 | D42, D43 |
| X224 | B56, B57 |
| X225 | B59, B62 |
| X226 | B64, B114 |
| X227 | C123, C125, C127 |
| X228 | D33, D35, D45 |
| X231 | D46, D47 |
| X233 | D51, D52 |
| X234 | D53, D54 |
| X235 | D57, D58 |
| X239 | D65, D66, D67 |
| X251 | B45, B46, B49 |
| X252 | B31, B127, B132 |
| X254 | A87, A88, D1 |
| X259 | D6, D7 |
| X265 | D18, D19 |
| X267 | D60, C68 |
| X270 | E27, E30 |
| X271 | A4, A118, E26 |
| X274 | D13, D16 |
| X276 | D26, D27 |
| X277 | D28, D29 |
| X278 | E28, E29, E55 |
| X280 | D20, D23, D24 |
| X282 | C71, C72 |
| X295 | C87, C88, C89 |
| X299 | D87, D88 |
| X301 | D91, D92 |
| X304 | D96, D97, D98 |
| X305 | D99, D101 |
| X306 | C79, C81, C90, C95 |
| X308 | D105, D107, D109 |
| X311 | D110, D111 |
| X313 | D113, D115 |
| X321 | D121, D122, D123 |
| X322 | D124, D125 |
| X323 | D126, D127 |
| X325 | B117, C31 |
| X328 | C3, C33 |
| X330 | C5, C6, C47 |
| X333 | C22, C29, C35 |
| X334 | C26, C27, C28, B145 |
| X338 | C10, C56 |
| X341 | C37, C38, C39, C40 |
| X343 | C8, C11, C14, C19, C21, C51, C57, C135, C136, C137, C138 |
| X348 | C17, E11 |
| X349 | C18, C25 |
| X350 | C128, C129, C131 |
| X352 | C139, C141 |
| X354 | C41, C130 |
| X358 | C101, C102 |
| X361 | C110, C115 |
| X368 | C103, C106 |
| X370 | C111, C114 |
| X371 | C117, C118 |
| X372 | C119, C120 |
| X373 | C104, C116, C121 |
| X382 | C67, C69 |
| X385 | A112, E75 |
| X386 | A117, D31 |
| X388 | B133, E79 |
| X390 | B135, E77 |
| X392 | B137, E62 |
| X404 | E56, E58 |
| X420 | A114, A115 |
| X421 | A116, D22 |
| X427 | E64, E71 |
| X429 | E70, E73 |
| X430 | E76, E86 |
| X434 | E74, E82 |

### Raw id to catalog id

| raw id | catalog id |
|---|---|
| A1 | X1 |
| A2 | X1 |
| A3 | dropped |
| A4 | X271 |
| A5 | X111 |
| A6 | X93 |
| A7 | X120 |
| A8 | X36 |
| A9 | X94 |
| A10 | X111 |
| A11 | X72 |
| A12 | X104 |
| A13 | X95 |
| A14 | X96 |
| A15 | X95 |
| A16 | X104 |
| A17 | X2 |
| A18 | X105 |
| A19 | X97 |
| A20 | X98 |
| A21 | X383 |
| A22 | X3 |
| A23 | dropped |
| A24 | X4 |
| A25 | X73 |
| A26 | X74 |
| A27 | X86 |
| A28 | X75 |
| A29 | X40 |
| A30 | X87 |
| A31 | X112 |
| A32 | X76 |
| A33 | X88 |
| A34 | X77 |
| A35 | X78 |
| A36 | X79 |
| A37 | X106 |
| A38 | X72 |
| A39 | X26 |
| A40 | X41 |
| A41 | X42 |
| A42 | X43 |
| A43 | X89 |
| A44 | X90 |
| A45 | X44 |
| A46 | X91 |
| A47 | X169 |
| A48 | X170 |
| A49 | X171 |
| A50 | X91 |
| A51 | X91 |
| A52 | X91 |
| A53 | X86 |
| A54 | X80 |
| A55 | X81 |
| A56 | X91 |
| A57 | X99 |
| A58 | X112 |
| A59 | X112 |
| A60 | X100 |
| A61 | X101 |
| A62 | X112 |
| A63 | X91 |
| A64 | X91 |
| A65 | X45 |
| A66 | X253 |
| A67 | X384 |
| A68 | X46 |
| A69 | X112 |
| A70 | X112 |
| A71 | X112 |
| A72 | X91 |
| A73 | X60 |
| A74 | X47 |
| A75 | X48 |
| A76 | X49 |
| A77 | X107 |
| A78 | X107 |
| A79 | X107 |
| A80 | X102 |
| A81 | X50 |
| A82 | X112 |
| A83 | X102 |
| A84 | X102 |
| A85 | X103 |
| A86 | X61 |
| A87 | X254 |
| A88 | X254 |
| A89 | X62 |
| A90 | X62 |
| A91 | X112 |
| A92 | X112 |
| A93 | X63 |
| A94 | X63 |
| A95 | X112 |
| A96 | X281 |
| A97 | X108 |
| A98 | X185 |
| A99 | X64 |
| A100 | X112 |
| A101 | X112 |
| A102 | X51 |
| A103 | X65 |
| A104 | X65 |
| A105 | X66 |
| A106 | X112 |
| A107 | X108 |
| A108 | X112 |
| A109 | X108 |
| A110 | X112 |
| A111 | X109 |
| A112 | X385 |
| A113 | X419 |
| A114 | X420 |
| A115 | X420 |
| A116 | X421 |
| A117 | X386 |
| A118 | X271 |
| A119 | X112 |
| A120 | X111 |
| B1 | X136 |
| B2 | X137 |
| B3 | X137 |
| B4 | X138 |
| B5 | X139 |
| B6 | X156 |
| B7 | X157 |
| B8 | X158 |
| B9 | X140 |
| B10 | X141 |
| B11 | X142 |
| B12 | X159 |
| B13 | X159 |
| B14 | X160 |
| B15 | X143 |
| B16 | X144 |
| B17 | X145 |
| B18 | X146 |
| B19 | X147 |
| B20 | X161 |
| B21 | X162 |
| B22 | X194 |
| B23 | X162 |
| B24 | X195 |
| B25 | X249 |
| B26 | X250 |
| B27 | X433 |
| B28 | X240 |
| B29 | X52 |
| B30 | X163 |
| B31 | X252 |
| B32 | X168 |
| B33 | X148 |
| B34 | X149 |
| B35 | X168 |
| B36 | X163 |
| B37 | X150 |
| B38 | X151 |
| B39 | X152 |
| B40 | X164 |
| B41 | X163 |
| B42 | X153 |
| B43 | X172 |
| B44 | X241 |
| B45 | X251 |
| B46 | X251 |
| B47 | X242 |
| B48 | X243 |
| B49 | X251 |
| B50 | X5 |
| B51 | X205 |
| B52 | X206 |
| B53 | X207 |
| B54 | X208 |
| B55 | X209 |
| B56 | X224 |
| B57 | X224 |
| B58 | X210 |
| B59 | X225 |
| B60 | X211 |
| B61 | X212 |
| B62 | X225 |
| B63 | X200 |
| B64 | X226 |
| B65 | X67 |
| B66 | X195 |
| B67 | X196 |
| B68 | X197 |
| B69 | X198 |
| B70 | X201 |
| B71 | X201 |
| B72 | X201 |
| B73 | X201 |
| B74 | dropped |
| B75 | X202 |
| B76 | dropped |
| B77 | X173 |
| B78 | X186 |
| B79 | X92 |
| B80 | X174 |
| B81 | X203 |
| B82 | X203 |
| B83 | X53 |
| B84 | X203 |
| B85 | X199 |
| B86 | X199 |
| B87 | X204 |
| B88 | X204 |
| B89 | X187 |
| B90 | X187 |
| B91 | X188 |
| B92 | X188 |
| B93 | X175 |
| B94 | X176 |
| B95 | X2 |
| B96 | X157 |
| B97 | X244 |
| B98 | X5 |
| B99 | X177 |
| B100 | X189 |
| B101 | X178 |
| B102 | X178 |
| B103 | X189 |
| B104 | X179 |
| B105 | X190 |
| B106 | X82 |
| B107 | X83 |
| B108 | X180 |
| B109 | X84 |
| B110 | X92 |
| B111 | X92 |
| B112 | X92 |
| B113 | X422 |
| B114 | X226 |
| B115 | dropped |
| B116 | dropped |
| B117 | X325 |
| B118 | X154 |
| B119 | X165 |
| B120 | X165 |
| B121 | X165 |
| B122 | X191 |
| B123 | X166 |
| B124 | X166 |
| B125 | X245 |
| B126 | X246 |
| B127 | X252 |
| B128 | X247 |
| B129 | X190 |
| B130 | X387 |
| B131 | X248 |
| B132 | X252 |
| B133 | X388 |
| B134 | X389 |
| B135 | X390 |
| B136 | X391 |
| B137 | X392 |
| B138 | X393 |
| B139 | X394 |
| B140 | X6 |
| B141 | X4 |
| B142 | X193 |
| B143 | X193 |
| B144 | X85 |
| B145 | X334 |
| B146 | dropped |
| C1 | X326 |
| C2 | X327 |
| C3 | X328 |
| C4 | X329 |
| C5 | X330 |
| C6 | X330 |
| C7 | X331 |
| C8 | X343 |
| C9 | X332 |
| C10 | X338 |
| C11 | X343 |
| C12 | X353 |
| C13 | X347 |
| C14 | X343 |
| C15 | X344 |
| C16 | X345 |
| C17 | X348 |
| C18 | X349 |
| C19 | X343 |
| C20 | X272 |
| C21 | X343 |
| C22 | X333 |
| C23 | X346 |
| C24 | X339 |
| C25 | X349 |
| C26 | X334 |
| C27 | X334 |
| C28 | X334 |
| C29 | X333 |
| C30 | X340 |
| C31 | X325 |
| C32 | X366 |
| C33 | X328 |
| C34 | X213 |
| C35 | X333 |
| C36 | X214 |
| C37 | X341 |
| C38 | X341 |
| C39 | X341 |
| C40 | X341 |
| C41 | X354 |
| C42 | X179 |
| C43 | X192 |
| C44 | X114 |
| C45 | X181 |
| C46 | X178 |
| C47 | X330 |
| C48 | X335 |
| C49 | X182 |
| C50 | X336 |
| C51 | X343 |
| C52 | X183 |
| C53 | X115 |
| C54 | X215 |
| C55 | X342 |
| C56 | X338 |
| C57 | X343 |
| C58 | X374 |
| C59 | X375 |
| C60 | X376 |
| C61 | X377 |
| C62 | X378 |
| C63 | X381 |
| C64 | X379 |
| C65 | X181 |
| C66 | X380 |
| C67 | X382 |
| C68 | X267 |
| C69 | X382 |
| C70 | X121 |
| C71 | X282 |
| C72 | X282 |
| C73 | X283 |
| C74 | X284 |
| C75 | X285 |
| C76 | X286 |
| C77 | X287 |
| C78 | X288 |
| C79 | X306 |
| C80 | X289 |
| C81 | X306 |
| C82 | X290 |
| C83 | X291 |
| C84 | X292 |
| C85 | X293 |
| C86 | X294 |
| C87 | X295 |
| C88 | X295 |
| C89 | X295 |
| C90 | X306 |
| C91 | X296 |
| C92 | X54 |
| C93 | X297 |
| C94 | X55 |
| C95 | X306 |
| C96 | X167 |
| C97 | X355 |
| C98 | X356 |
| C99 | X367 |
| C100 | X357 |
| C101 | X358 |
| C102 | X358 |
| C103 | X368 |
| C104 | X373 |
| C105 | X359 |
| C106 | X368 |
| C107 | X122 |
| C108 | X360 |
| C109 | X369 |
| C110 | X361 |
| C111 | X370 |
| C112 | X362 |
| C113 | X363 |
| C114 | X370 |
| C115 | X361 |
| C116 | X373 |
| C117 | X371 |
| C118 | X371 |
| C119 | X372 |
| C120 | X372 |
| C121 | X373 |
| C122 | X364 |
| C123 | X227 |
| C124 | X216 |
| C125 | X227 |
| C126 | X217 |
| C127 | X227 |
| C128 | X350 |
| C129 | X350 |
| C130 | X354 |
| C131 | X350 |
| C132 | X351 |
| C133 | X337 |
| C134 | X298 |
| C135 | X343 |
| C136 | X343 |
| C137 | X343 |
| C138 | X343 |
| C139 | X352 |
| C140 | dropped |
| C141 | X352 |
| C142 | dropped |
| C143 | dropped |
| C144 | X365 |
| C145 | X395 |
| C146 | X396 |
| C147 | X397 |
| C148 | X398 |
| C149 | X423 |
| C150 | X399 |
| C151 | X400 |
| C152 | X7 |
| C153 | X7 |
| D1 | X254 |
| D2 | X255 |
| D3 | X256 |
| D4 | X257 |
| D5 | X258 |
| D6 | X259 |
| D7 | X259 |
| D8 | X260 |
| D9 | X261 |
| D10 | X262 |
| D11 | X273 |
| D12 | X263 |
| D13 | X274 |
| D14 | X275 |
| D15 | X264 |
| D16 | X274 |
| D17 | X279 |
| D18 | X265 |
| D19 | X265 |
| D20 | X280 |
| D21 | X266 |
| D22 | X421 |
| D23 | X280 |
| D24 | X280 |
| D25 | X401 |
| D26 | X276 |
| D27 | X276 |
| D28 | X277 |
| D29 | X277 |
| D30 | X179 |
| D31 | X386 |
| D32 | X211 |
| D33 | X228 |
| D34 | X218 |
| D35 | X228 |
| D36 | X229 |
| D37 | X219 |
| D38 | X217 |
| D39 | X217 |
| D40 | X220 |
| D41 | X230 |
| D42 | X221 |
| D43 | X221 |
| D44 | X222 |
| D45 | X228 |
| D46 | X231 |
| D47 | X231 |
| D48 | X232 |
| D49 | X113 |
| D50 | X113 |
| D51 | X233 |
| D52 | X233 |
| D53 | X234 |
| D54 | X234 |
| D55 | X236 |
| D56 | X37 |
| D57 | X235 |
| D58 | X235 |
| D59 | X116 |
| D60 | X267 |
| D61 | X223 |
| D62 | X37 |
| D63 | X237 |
| D64 | X238 |
| D65 | X239 |
| D66 | X239 |
| D67 | X239 |
| D68 | X123 |
| D69 | X113 |
| D70 | X124 |
| D71 | X131 |
| D72 | X132 |
| D73 | X125 |
| D74 | X126 |
| D75 | X127 |
| D76 | X128 |
| D77 | X129 |
| D78 | X133 |
| D79 | X133 |
| D80 | X134 |
| D81 | X133 |
| D82 | X135 |
| D83 | X130 |
| D84 | X37 |
| D85 | X37 |
| D86 | X402 |
| D87 | X299 |
| D88 | X299 |
| D89 | X424 |
| D90 | X300 |
| D91 | X301 |
| D92 | X301 |
| D93 | X302 |
| D94 | X113 |
| D95 | X303 |
| D96 | X304 |
| D97 | X304 |
| D98 | X304 |
| D99 | X305 |
| D100 | X2 |
| D101 | X305 |
| D102 | X117 |
| D103 | X118 |
| D104 | X307 |
| D105 | X308 |
| D106 | X309 |
| D107 | X308 |
| D108 | X310 |
| D109 | X308 |
| D110 | X311 |
| D111 | X311 |
| D112 | X312 |
| D113 | X313 |
| D114 | X314 |
| D115 | X313 |
| D116 | X315 |
| D117 | X316 |
| D118 | X318 |
| D119 | X319 |
| D120 | X320 |
| D121 | X321 |
| D122 | X321 |
| D123 | X321 |
| D124 | X322 |
| D125 | X322 |
| D126 | X323 |
| D127 | X323 |
| D128 | X317 |
| D129 | X324 |
| D130 | X56 |
| D131 | X68 |
| D132 | X69 |
| D133 | X113 |
| D134 | X70 |
| D135 | X70 |
| D136 | X268 |
| D137 | X6 |
| D138 | X403 |
| E1 | X8 |
| E2 | X9 |
| E3 | X27 |
| E4 | X38 |
| E5 | X9 |
| E6 | X10 |
| E7 | X11 |
| E8 | X269 |
| E9 | X12 |
| E10 | X38 |
| E11 | X348 |
| E12 | X13 |
| E13 | X14 |
| E14 | X28 |
| E15 | dropped |
| E16 | X15 |
| E17 | X119 |
| E18 | X29 |
| E19 | X16 |
| E20 | X110 |
| E21 | X57 |
| E22 | X30 |
| E23 | X58 |
| E24 | X184 |
| E25 | X71 |
| E26 | X271 |
| E27 | X270 |
| E28 | X278 |
| E29 | X278 |
| E30 | X270 |
| E31 | X17 |
| E32 | X18 |
| E33 | X39 |
| E34 | X39 |
| E35 | dropped |
| E36 | X19 |
| E37 | X20 |
| E38 | X31 |
| E39 | X10 |
| E40 | X32 |
| E41 | X21 |
| E42 | X22 |
| E43 | X33 |
| E44 | X39 |
| E45 | dropped |
| E46 | X31 |
| E47 | X23 |
| E48 | X30 |
| E49 | X30 |
| E50 | X34 |
| E51 | X24 |
| E52 | X59 |
| E53 | X155 |
| E54 | X425 |
| E55 | X278 |
| E56 | X404 |
| E57 | X405 |
| E58 | X404 |
| E59 | X406 |
| E60 | X407 |
| E61 | X408 |
| E62 | X392 |
| E63 | X426 |
| E64 | X427 |
| E65 | X409 |
| E66 | X410 |
| E67 | X411 |
| E68 | X428 |
| E69 | X412 |
| E70 | X429 |
| E71 | X427 |
| E72 | X413 |
| E73 | X429 |
| E74 | X434 |
| E75 | X385 |
| E76 | X430 |
| E77 | X390 |
| E78 | X414 |
| E79 | X388 |
| E80 | X415 |
| E81 | X416 |
| E82 | X434 |
| E83 | X431 |
| E84 | X417 |
| E85 | X418 |
| E86 | X430 |
| E87 | X432 |
| E88 | X25 |
| E89 | dropped |
| E90 | X35 |

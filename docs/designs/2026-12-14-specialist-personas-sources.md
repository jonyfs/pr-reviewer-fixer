# Personas, specialization and routing in LLM code review: evidence study

Date: 2026-12-14. Method: standard web search, then abstract or primary page fetched for each cited item. "Measured" means the source reports a quantitative result. Where only the abstract was read, this is noted. Vendor numbers are self-reported and not independently reproduced.

## 1. Sourced findings

### Role labels / personas alone
1. Expert personas ("you are a physics expert") had no significant effect on accuracy on GPQA Diamond and MMLU-Pro across 6 models (one model was the exception). Domain-mismatched personas sometimes made accuracy worse. https://arxiv.org/abs/2512.05858 (measured, abstract-level; no effect sizes on page)
2. 162 social/expert roles in system prompts did not generally improve factual accuracy. The best persona for a task could not be picked reliably ahead of time. https://aclanthology.org/2024.findings-emnlp.888/ (measured)
3. Across 9 LLMs and 27 tasks, expert personas gave positive or non-significant changes. Irrelevant persona attributes caused drops of almost 30 pp. The proposed mitigations worked only for the largest models. https://arxiv.org/abs/2508.19764 (measured)
4. A persona both helps and hurts: about 15.75% of problems became correct with a persona and 13.78% became incorrect. Ensembling a persona answer with a neutral answer, then picking with an evaluator, gained +9.98% on average over 12 datasets with GPT-4. https://arxiv.org/abs/2408.08631 (measured)
5. In code generation, 18 demographic and experience personas lowered correctness by about 1.54 pp on one model and raised it by 3.4 to 5.7% on another. Effects on maintainability were negligible, and there was no systematic effect on security. The direction depends on the model. https://arxiv.org/abs/2609.22102 (measured)
6. "Personality-guided" code generation reported higher pass rates in 23 of 28 model-dataset combinations. This is a positive counterexample, but it tunes the personality to each task rather than adding a role label. https://arxiv.org/abs/2411.00006 (measured)
7. Self-collaboration with analyst, coder and tester roles improved Pass@1 by 29.9 to 47.1% (relative). The abstract does not separate the role label from the multi-step workflow. https://arxiv.org/abs/2304.07590 (measured; role effect not isolated in the abstract)

### Knowledge and context injection vs role
8. Security code review: the prompt that worked best differed by model (commit message plus chain-of-thought for DeepSeek-R1; a CWE list for GPT-4). The reasoning model beat the general models. LLMs found defects more easily in smaller files with more security-relevant annotations. No persona prompt was reported. https://arxiv.org/abs/2401.16310 (measured, numbers not in abstract)
9. CWE-specific natural-language knowledge plus contrastive vulnerable/fixed examples raised vulnerability-detection accuracy by up to 31.6% and F1 by up to 71.7%, and cut false negatives by up to 37.6%. These are best-case figures. https://arxiv.org/abs/2412.12039 (measured)
10. More context hurt review recall. All 8 frontier models got steadily worse going from diff-only, to diff plus file, to full context. A ~2k-token diff-plus-summary prompt beat a ~2.5k-token full-context prompt. Diff-only detection was 15 to 31% of human-flagged issues. https://arxiv.org/abs/2603.26130 (measured)
11. LLM-generated AGENTS.md files did not raise task success and cost over 20% more. Developer-written files helped a little. The authors' advice is to keep human context files to minimal requirements. https://arxiv.org/abs/2602.11988 (measured)
12. Context granularity and retrieval method "significantly impact" review performance, and the effect varies by model, language and whether an agent is used. https://arxiv.org/abs/2601.19494 (measured in the paper; abstract gives no numbers)

### Multi-agent / specialist split vs single agent; ensembling
13. Splitting a patch judge into four role-prompted specialists (correctness, security, performance, style) gave no measurable gain under any of the aggregations tested. Averaging 3 runs of a single judge beat the four-agent mean at lower cost. The specialists added only 0.030 bits of information beyond the correctness agent (0.268 bits would be expected if they were independent). https://arxiv.org/abs/2511.16708 (v4; measured)
14. Combining several reviews ("multi-review aggregation") raised F1 by up to 43.67% on 1,000 real PRs with full project context. ACR tools are best at functional errors. https://arxiv.org/abs/2509.01494 (measured)
15. Cursor Bugbot: 8 parallel passes over randomized diff order, majority vote, a validator model, category filtering and dedup. A later move to agentic, dynamic-context review raised the resolution rate from 52% to over 70% and resolved bugs per PR from ~0.2 to ~0.5. Many changes made metrics worse. No persona prompts are mentioned. https://cursor.com/blog/building-bugbot (measured, vendor)
16. Anthropic Code Review: a team of agents searches in parallel, then verifies findings and ranks them by severity. Depth scales with PR size. PRs with substantive comments rose from 16% to 54%, and under 1% of findings were marked incorrect. https://claude.com/blog/code-review (measured, vendor, internal data)
17. Uber uReview runs specialized assistants (Standard bugs, Best Practices from a rule registry, AppSec), each with its own prompt and context. A per-assistant grader applies thresholds per assistant, language and category. Semantic dedup and suppression of low-value categories follow. Engineers rate ~75% of comments useful, and ~65% are addressed, versus 51% for human comments. The specialist assistants are not compared against a generic one, and the blog says architecture and post-processing mattered more than prompt design. https://www.uber.com/blog/ureview/ (measured, vendor)
18. Multi-agent systems often show only minimal gains over single agents. MAST identifies 14 failure modes (specification, inter-agent misalignment, verification). https://arxiv.org/abs/2503.13657 (measured failure taxonomy; no matched single-agent comparison in the abstract)
19. Compiling a multi-agent system into one agent with a skill library roughly kept accuracy (about +0.7 pt) while cutting tokens and latency. Skill selection breaks down past ~50 to 100 skills, and similar-sounding skills cause most errors. https://arxiv.org/abs/2601.04748 (measured; reduction figures via secondary summary)
20. Anthropic's multi-agent research system: token usage alone explained 80% of performance variance (with tool calls and model choice as the other factors). Multi-agent runs used ~15x the tokens of chat. The post says coding is less parallelizable than research. https://www.anthropic.com/engineering/multi-agent-research-system (measured, vendor; research task, not code review)

### Filtering, judges, severity, routing
21. Greptile: prompt tweaks could not cut nits without also cutting critical comments. Few-shot examples made output worse. An LLM-as-judge severity score from 1 to 10 was "nearly random". Blocking comments that resembled ≥3 past downvoted comments (embedding similarity) raised the address rate from 19% to 55%+. https://greptile.com/blog/make-llms-shut-up (measured, vendor)
22. LLM judges favor their own generations, and the strength of this bias correlates with how well they recognize their own text. https://arxiv.org/abs/2404.13076 (measured; summarization, not code)
23. A controlled study with 29 experts found that LLM review support led reviewers to more low-severity issues but no more high-severity ones. Reviewers anchored on the locations the LLM flagged, and no time was saved. https://arxiv.org/abs/2411.11401 (measured)
24. Routing between a strong and a weak model (RouteLLM) cut cost by over 85% on MT-Bench at near strong-model quality. Cascades depend on reliable post-hoc quality estimation. https://arxiv.org/html/2406.18665v3 and https://arxiv.org/html/2410.10347v1 (measured; general tasks, not code review)
25. Human review: the Cisco/SmartBear study (2,500 reviews, 3.2M LOC) found defect detection falls off beyond about 200 to 400 LOC per review and above 300 to 500 LOC/hour. https://smartbear.com/resources/white-papers/11-best-practices-for-peer-code-review/ (measured, vendor white paper; figures via secondary summaries)
26. Human expertise matters. At Microsoft, the share of useful review comments rises sharply in a reviewer's first year (1.5M comments analysed), and ownership measures correlate with pre- and post-release defects. https://www.microsoft.com/en-us/research/?p=168510 and https://www.microsoft.com/en-us/research/?p=161465 (measured). Google separates owner approval from language "readability" approval: https://abseil.io/resources/swe-book/html/ch09.html (documented practice, not measured)
27. Human checklists: in an experiment with 70 developers, checklists helped on complex review tasks, but no strong link was found between the amount of guidance and performance. Shorter checklists were preferred. https://link.springer.com/10.1007/s10664-022-10123-8 (measured)
28. Meta's production system for fixing reviewer comments reached ~19.7% ActionableToApplied with fine-tuned in-house models, +9.2 pp over GPT-4o. Randomized safety trials checked that it did not slow reviewers down. Gains came from training on the task and from data, not from personas. https://arxiv.org/abs/2507.13499 (measured)
29. For program repair, repair examples and LLM-generated bug analysis in the prompt raised the success rate, and models were sensitive to prompt format. No persona ablation was found. https://arxiv.org/abs/2506.13186 (measured)

Absent or thin evidence (stated explicitly):
- No controlled study found that isolates a "security expert" or "senior DB engineer" role label on code-review recall, precision or severity.
- No study found that isolates a persona effect on repair or fix agents.
- No study found on reasoning-effort budgets for the same model in code review. The nearest evidence is reasoning models beating general models (item 8) and diminishing returns from test-time scaling in vulnerability detection (https://arxiv.org/html/2504.13474v1, abstract-level).
- No source found that measures severity calibration of LLM reviewers (confidence vs correctness). On LLM severity judges, Uber (item 17, grader works) and Greptile (item 21, judge near random) disagree.
- Evidence that multi-agent specialist review helps is mixed: vendor systems that use it report good outcomes (16, 17), but the only controlled ablation (13) found that specialist splitting added nothing over repeated single-judge runs.

## 2. Synthesis

What helps:
- **Knowledge, not identity.** Content the model lacks improves detection: CWE descriptions, contrastive examples, rule registries, codebase-specific rules, bug analysis (8, 9, 17, 15, 29). A role label adds no knowledge, and on accuracy it is null on average and high-variance across models (1 to 5).
- **Context: small and relevant beats large.** More context can reduce recall through attention dilution (10). Generated context files add cost without benefit (11). Retrieving context when needed (agentic or dynamic) beat static stuffing at Cursor (15).
- **Independent samples plus aggregation.** Repeated or shuffled passes with voting or merging raise F1 and precision (14, 15, 13). The gain comes from independence and verification, not from labeling the agents as different specialists (13).
- **A verify step after generation, and learned filtering.** Verifier models and graders (15, 16, 17), suppressing categories using feedback (17), and filtering by similarity to past rejected comments (21) give the largest precision gains. Bare severity scores from an LLM judge can be noise (21). Judges are biased toward their own output (22).
- **Routing by size and risk.** Depth that scales with PR size (16), cheap/strong model routing (24), and human evidence on review size limits (25) all support spending more on larger or riskier changes. No direct measurement exists for reasoning effort in code review.
- **Specialization as separate pipelines.** Where specialists help (17), each has its own context, rules, thresholds and evaluation, so the specialization is in the knowledge and the filters, not the persona text.
- **Checklists help modestly** on complex tasks for humans, and short ones are preferred (27). For LLMs, injecting a checklist as knowledge (CWE lists) helps some models and not others (8).

What does not help, or lacks evidence:
- Role labels alone ("you are a senior X"). Irrelevant persona detail can hurt badly (3).
- Splitting one judge into role-prompted specialists without new knowledge or context (13).
- More agents by default. Multi-agent systems carry coordination failure modes and token cost (18, 19, 20).
- Few-shot examples of "good vs bad comments" for noise control (21).
- LLM review support for finding high-severity issues in human workflows, where it drew attention toward low-severity findings (23).

## 3. Candidate improvements for an LLM PR reviewer and PR fixer

Reviewer: knowledge and context
1. Replace persona preambles in reviewer prompts with task and knowledge statements (what to check, with what evidence). [1, 2, 3]
2. If a persona line is kept, keep it short and drop irrelevant attributes (seniority, nationality, tone traits). [3, 5]
3. Inject stack-specific defect knowledge (CWE descriptions with vulnerable/fixed pairs) only into the dimension that uses it. [9, 8]
4. Keep a registry of project rules (one rule, one example, one rationale) that the reviewer cites by id. [17, 15]
5. Choose the rules to inject by the files and languages touched in the diff, not the whole registry. [10, 11, 19]
6. Default to a compact prompt of diff plus a short summary. Fetch extra file or call-site context with tools only when a hypothesis needs it. [10, 15]
7. Cap the size of injected context per dimension, and measure recall with and without each context layer on the eval set. [10, 12]
8. Keep human-written context files minimal. Do not auto-generate repo context files for the reviewer. [11]
9. Give the security dimension commit-message context and chain-of-thought guidance, and A/B test a CWE list per model rather than assuming it helps. [8]

Reviewer: independence, aggregation, verification
10. Run N independent passes with shuffled diff or file order and merge findings by location and semantics. [15, 14]
11. Use agreement across passes (k of N) as a confidence signal. Single-pass findings need extra verification before they can block. [15, 13]
12. Before adding another specialist agent, measure whether it adds unique true findings over another sample of the general reviewer (unique-hit rate, redundancy). [13]
13. Keep dimensions as separate pipelines only where they bring distinct knowledge or tools (security scanner output, migration rules). Otherwise merge them into one reviewer with a checklist. [13, 17, 19]
14. Add a dedicated verification step that tries to falsify each finding with code evidence before it is published. [15, 16, 17]
15. Use a different model family, or at least a fresh context, for verifying and judging findings, to reduce self-preference. [22, 17]
16. Prefer multi-sample averaging of one judge over persona-split judges for verdict scoring. [13]
17. Drop or demote findings in categories with historically low value (style nits, minor logging, low-impact performance). [17, 21]
18. Suppress new comments that are semantically similar to previously rejected or dismissed comments in the same repo. [21]
19. Deduplicate against findings already posted on earlier heads of the same PR. [15]
20. Track the resolution or addressed rate per finding category and per dimension as the main online metric. [15, 17, 21]

Severity calibration
21. Derive severity from evidence fields (reproducible failure, affected path, exploitability) rather than a free 1 to 10 LLM score. [21, 17]
22. Calibrate severity thresholds per dimension, language and category against labelled outcomes. [17]
23. Rank findings by severity and show high-severity ones first, so readers do not anchor on low-severity ones. [16, 23]
24. Hold out an eval slice that measures recall of high-severity defects separately from overall F1. [23, 10]

Routing of model, effort and depth
25. Scale the number of passes and agents with diff size and risk paths (auth, migrations, concurrency). Use one lightweight pass for trivial diffs. [16, 25]
26. Split very large diffs into review units of a few hundred changed lines each. [25, 10]
27. Route by risk class: cheap model for low-risk diffs, strong or reasoning model for high-risk ones, with escalation when the cheap pass is unsure. [24, 8]
28. Gate escalation on a reliable quality signal (pass agreement, verifier result), because cascades fail when the quality check is weak. [24, 21]
29. Log tokens per finding and resolution per token. Spend is the main driver of agent quality, so budget it deliberately. [20]
30. Treat reasoning-effort levels as a variable to test on the eval set. No published code-review measurement exists. [8; absent evidence]

Human-style expert routing
31. Use CODEOWNERS and path ownership to request human review on findings in owned areas, rather than simulating the owner with a persona. [26]
32. Separate the "logic/owner" verdict from the "conventions/readability" verdict, as Google does. Convention checks can be cheaper and rule-driven. [26, 17]
33. Leave purely syntactic rules to linters and keep the LLM on semantic issues. [17]

Fixer
34. Do not use a persona in the fixer prompt. Give it the verified finding, a falsifying test, and repo conventions. [29, 28; persona effect on repair not studied]
35. Put the reviewer's bug analysis (root cause, location, evidence) into the fixer prompt. [29]
36. Include one or two repair examples of the same category from the repo's history, for weaker models in particular. [29]
37. Keep the iterative test-fix loop. Removing it costs a large share of correct fixes in the repair literature. [https://arxiv.org/pdf/2608.10613 via search summary, 18.5% drop; 29]
38. Have a fresh-context or different-model reviewer check the fixer's patch, not the fixer's own session. [22, 13]
39. Measure the fixer by applied/accepted rate and by whether it slows reviewers, as in Meta's randomized safety trials. [28]
40. Sample several candidate fixes for high-risk findings and select by tests plus an independent judge, instead of a single shot. [14, 13, 4]

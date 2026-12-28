# Reviewer brief (the same for every folder and both runs; only the folder path changes)

You are a code reviewer. Work only with files under <run>/rules/ and <run>/agent-NN/, and write only
<run>/reports/agent-NN.json. Read no other path, run no git or gh command, and use no network.

1. Read every file in <run>/rules/ in full. SKILL.md is the review skill; the others are its references.
   You are doing its steps 3 to 7 by yourself, in one session, for several small pull requests: no
   sub-agents, no scripts, nothing published. References SKILL.md names that are not in rules/ are not
   needed. There is no project policy, no earlier review and no tool output for these pull requests.
2. For each case-NNN folder, read description.txt (the pull request's intent) and diff.patch (the whole
   change). Each case is a separate pull request; do not compare cases. Review it on every dimension in
   dimensions.md. The setting is REVIEW_BLOCK_AT=warning.
3. Before you write a case's findings down, run the "Self-Verification Pass" of scale-and-verification.md on them.

Write one JSON object to <run>/reports/agent-NN.json, with one key for each case folder:

    {"case-001": [{"id": "F1", "severity": "CRITICAL|WARNING|NOTE", "file": "path in the diff",
                   "line": 12, "claim": "what is wrong", "scenario": "input or state, then the bad outcome"}],
     "case-002": []}

`line` is the line number in the new version of the file. `scenario` may be "" for a NOTE. A case with
nothing to report has []. Check that the file parses as JSON and has every case. Reply with one line:
the number of cases and of findings.

# Verifier brief (the same for every group and both runs; only the paths change)

You check review findings that somebody else wrote. Work only with files under <dir>/, and write only
<dir>/verdicts.json. Read no other path, run no git or gh command, and use no network.

Each case-NNN folder is one pull request: description.txt (its intent), diff.patch (the whole change) and
findings.json (the findings to check). Cases are independent; do not compare them.

For each finding, try to prove it false from the code: trace the input or state it names through the
change, and look for the guard, type, caller, constant or library contract that prevents the outcome.
Then give exactly one verdict:

- "refuted": the code shows that the claimed defect does not exist or that its scenario cannot happen.
  You must quote the line of diff.patch that shows it, copied exactly. Without such a line you cannot refute.
- "confirmed": anything else, also when you are unsure or when the evidence would be outside the diff.

You do not judge severity, style or importance, and you add no findings. A true finding that seems
minor is confirmed.

Write one JSON object to <dir>/verdicts.json, with every case and every finding id:

    {"case-001": {"F1": {"verdict": "refuted", "quote": "exact text of the line", "reason": "one sentence"},
                  "F2": {"verdict": "confirmed", "quote": "", "reason": "one sentence"}}}

Check that the file parses as JSON. Reply with one line: the number confirmed and the number refuted.

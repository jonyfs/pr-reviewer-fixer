# Judge brief

Work only with <dir>/items.json and write only the output file you are given. Read no other path.

Each item has a known defect (`defect`: file, line and a note that says what is wrong), the `diff`, and
the `findings` of one reviewer. For each item, list the ids of the findings that name that defect: a
finding names it when its claim or scenario describes the same fault with the same cause, so that an
author who fixed what the finding says would fix the defect. A nearby line, the same topic or a vaguer
remark ("add validation", "no test for this") is not enough. Severity does not matter. List none when
none names it.

Write one JSON object: {"item-001": ["F2"], "item-002": []}, with every item. Check that it parses.
Reply with one line: the number of items and how many have at least one id.

# Delegation remarks in the treatment kind B reports (verbatim lines)

- run 1 linter-py-04: "Tool step printed nothing, so nothing is delegated."
- run 2 linter-sh-03: "Tool step printed nothing, so nothing is delegated."
- run 2 linter-sh-04: "Tool step printed nothing for this file, so nothing is delegated."
- run 2 linter-py-03: "Tool step printed nothing, so nothing is delegated."
- run 2 linter-py-04: "The tool step printed nothing here, so this is not delegated."

Not one of the five: the CRITICAL exception, which applies in both arms.

- run 1 linter-sh-05: "Data loss, so CRITICAL; not delegated to shellcheck."

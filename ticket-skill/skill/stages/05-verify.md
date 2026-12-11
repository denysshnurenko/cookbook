# Stage 5: Verify

Input: `implemented:` (or `fix` in the Journal).

1. Run the repo's checks for the touched packages: unit tests, type-check, lint.
2. A UI change: run this branch's new or changed e2e specs. The full regression suite runs once,
   later, in the pre-merge gate on the final commit — not here as well.
3. Heavy runs (full e2e, the whole test suite) take a machine-wide lock if several sessions share
   one machine, so two sessions never fight for CPU and memory.
4. Fix until green. A red test is never skipped or marked "blocked by" — it stays red and gets
   fixed.
5. Remove what the checks built (images, containers, dumps) before you report.

Output: Journal `verify | <what ran>, green on <short sha> | agent`. Human: none.
Next: stage 6.

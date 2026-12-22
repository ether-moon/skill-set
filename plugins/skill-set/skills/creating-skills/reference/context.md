# Reducing Skill Context

## Establish the baseline

Before editing, pin the delivered version, host and mode. Match representative tasks, including common paths and rare exceptions. Check the rubric against the baseline, then hold it, the safety invariants and read budgets constant. Specify whether the reduction target applies to each path or the weighted total. Treat it as a goal, not a quota: dense guidance may need to keep most of its text, so miss the target rather than drop a needed rule. If the target changes, report the original target, the result against it and the reason. Apply unrelated upstream changes equally or report their effects separately.

Measure delivered content in consistent units. Use the same tokenizer for token comparisons. Separate discovery metadata, entry, shared dependencies and conditional references. Follow moved guidance and count required rereads. Each fresh context must receive the rules it needs before acting. A broken link or missing instruction invalidates the path.

Report denominators, weights, paths meeting the target and any increases hidden by a lower total. If frequency is unknown, label equal weighting. Distinguish a one-time inventory, modeled task paths, guidance supplied in evaluation prompts and observed traces. These measures can overlap. Line counts cannot establish token savings, and guidance alone cannot establish session usage or cost.

## Edit and verify

Remove duplication on frequent paths first. Route rare detail with an explicit condition before the decision. Preserve who acts and who seeks consent, including when one coordinator must combine requests. Keep side effects, stop conditions, recovery and required evidence visible where they matter. Check surprising behavior in code. Even a preview can overwrite temporary files.

After edits and before any model run, compare the old and new text for conditions, limits, defaults, commands, error codes and stated reasons. Restore every needed rule and justify each remaining removal before the run; scores can pass while a rule is missing.

When recommending a repair, explain how to verify it. After edits, remeasure every affected path with all required reads and recheck its safeguards. Check selection separately from task behavior. Within authorized iterations, prioritize losses and affected consumers of shared guidance, including unchanged skills. For losses found in a model run, inspect outputs and traces before restoring guidance. When losses are scattered, restore the smallest general rule at the decision point. When they cluster in a heavily reduced skill, redo the reduction from the baseline text, keeping intended and upstream changes, instead of patching single rules. Avoid tuning to test wording.

Check final coverage against the request. Distinguish rerun and reused results, missing evidence and untested paths. Report gaps without expanding the evaluation stage. A full model suite requires a separately approved campaign.

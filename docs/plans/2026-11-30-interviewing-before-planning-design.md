# Design: interviewing-before-planning

This document is the final decision record and plan from the interview that shaped the skill. It follows the format the skill itself produces: the four record sections, then the plan. Confirmed entries are the user's decisions; Assumed entries are choices the agent made.

Source skill: [`interview-me` in addyosmani/agent-skills at `e997ac5`](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/interview-me/SKILL.md) (MIT).

## Confirmed

- C1. The boundary between the two skills is whether the user's decisions already exist. A concrete plan or task list that records them goes to `grilling-plans`, which checks it for gaps. Working out what to do, or shaping a plan or design, goes to the interview.
- C2. A rough issue, spec, or task list handed over with a request to implement or improve it has no prior decisions, so the interview comes first.
- C3. The interview produces a decision record. Once every decision is collected, it writes and shows an executable implementation plan without a separate approval step.
- C4. The plan separates what the user decided from what the agent assumed.
- C5. A `grilling-plans` pass after an interview does not review the user's decisions again. A contradiction reopens them.
- C6. Questions are asked one at a time while an answer can still change the hypothesis, and together once the remaining questions are independent.
- C7. The record kept during an interview survives context compaction, can be read by another session, and stays out of commits.
- C8. The skill is named `interviewing-before-planning`.
- C9. The source skill is not imported unchanged; elements that duplicate existing skills are removed.
- C10. The final decisions and their reasons belong in the repository; the questions and answers do not. Only the final record and plan are written as a project document.
- C11. The eval suite must be able to confirm that the interview and the grill behave as intended.

## Assumed

- A1. The working record lives at `.skill-set/interviews/<topic>.md` under the project root. A `.gitignore` containing `*` inside `.skill-set/` makes Git ignore the directory, including that file. Basis: Claude Code refuses writes under `.git/` whatever a permission rule allows (denied in headless runs and in the eval sandbox, a prompt on every write otherwise), while a scoped rule does pre-approve this path.
- A2. The working record is created with its first entry and updated on every change, so a compaction in the middle of an interview loses nothing.
- A3. The final record and plan are saved as one document where the project keeps plan or design documents, named as the documents there are named; the default is `docs/plans/<topic>.md`. The skill does not commit it. The document is written in the project's documentation language.
- A4. The skill pre-approves writes to its working directory only. Writing the document goes through the project's normal permission flow.
- A5. The interview stops after presenting the plan. Implementation starts when the user says so.
- A6. The interview asks only about choices that change requirements or observable behavior. Ordinary implementation details become Assumed entries, and questions the repository can answer are answered from it.
- A7. Every turn that asks a question opens with the hypothesis and what is still unknown, and every question carries the agent's guess, its basis, and what would make it wrong. `grilling-plans` keeps its options-and-recommendation format.
- A8. Kept from the source: stating a hypothesis first, attaching a guess to each question, probing convention answers, and refusing non-interactive runs. Dropped: numeric confidence thresholds, the six-line statement of intent with its explicit-yes gate, the Rationalizations, Red Flags, and Verification sections, references to five skills this plugin does not ship, and saving to `docs/intent/`.
- A9. The record uses the ledger vocabulary of `grilling-plans`: Confirmed, Assumed, Rejected, Unresolved.
- A10. `grilling-plans` carries Confirmed and Rejected entries of a plan document into its ledger without asking again, treats Assumed entries as open, reopens a settled decision only on contradiction, names the interview skill when no plan exists, and stays read-only.
- A11. Qualitative eval rubrics are short numbered statements, and structure is checked with deterministic graders that look for content, not for the template's labels, because other hosts keep the content and reword the layout. Basis: the eval judge rejected paragraph-style rubrics on outputs that satisfied every clause, and graded the same clauses consistently once they were numbered; each rubric was replayed against stored good outputs and tampered ones.
- A12. No legacy command is added.
- A14. When the plan document is saved, the working record is marked finished. A finished record is not resumed without asking, and the ignore file is checked before every write to the working record.
- A13. The description states the rough-input condition first. Basis: Codex showed only about 270 characters of each description when many skills were installed.

## Rejected

- R1. Importing the source skill unchanged. It repeats rules `grilling-plans` already has and refers to skills this plugin does not ship.
- R2. One question at a time throughout (the source), or every question batched from the first turn (`grilling-plans`). In the interview for this change the first answer replaced the framing, so questions batched on the first hypothesis would have been wasted; once the framing settled, the remaining questions were independent.
- R3. Approving the record before the plan is written. Each decision is confirmed when the user answers it.
- R4. Keeping the record only in the conversation. It is lost on compaction and unavailable to other sessions.
- R5. Keeping the name `interview-me`. The repository prefers gerund names, and the chosen name states the boundary with `grilling-plans`.
- R6. Keeping the record under the Git directory, as `shipping-pr` keeps its state. Claude Code blocks the file tools there, so the record was never saved in headless runs and could not be verified by an eval.
- R7. Keeping the record in a per-user state directory. It is outside the repository, and results that belong in the repository would stay invisible to it.
- R8. Keeping every result out of commits. The final decisions and reasons belong in the repository (C10).

## Unresolved

- None.

## Plan

1. Write `plugins/skill-set/skills/interviewing-before-planning/SKILL.md` with the sections Boundary (C1, C2), Start (A6), Ask (C6, A7), Record (C7, A1, A2, A9), Plan (C3, C4, C10, A3, A5), Failure Handling, and Provenance (C9, A8). Check: `tests/test-interviewing-eval.sh` finds each rule and rejects the Git-directory path.
2. Change `plugins/skill-set/skills/grilling-plans/SKILL.md`, its `reference/decision-tree-walk.md`, and `commands/plan/grill.md` to inherit settled decisions (C5, A10). Check: `tests/test-grilling-eval.sh` still finds the batch-question rules.
3. Add the trigger catalog entry for the new skill and generate its sixteen trigger cases (C1, C2). Check: `tests/test-trigger-evals.sh`.
4. Add functional evals: `first-question` and `independent-batch` (C6, A7), `working-record` (C7, A1, A2), and `record-and-plan` (C3, C4, C10, A3) for the interview, and `settled-decisions` (C5, A10) for the grill. File graders read the working record and the document the run produces (C11). Check: `scripts/validate-evals`.
5. Make the existing `grilling-plans` functional evals gradable on the current models (C11, A11): numbered rubrics, regex graders for structure, and a regex that accepts both spellings of "per tenant". Check: each rubric passes stored good outputs and fails tampered ones.
6. Regenerate the inventory in `AGENTS.md` and `README.md`, and credit the source in the README (C9). Check: `tests/test-inventory.sh`.
7. Run `plugins/skill-set/tests/run.sh`, then the functional evals of both skills on the target model (C11).

Outside this change: `managing-git-workflow` pre-approves writes under `.git/skill-set/inputs/`, which Claude Code refuses in the same way as R6. That skill was left as it is.

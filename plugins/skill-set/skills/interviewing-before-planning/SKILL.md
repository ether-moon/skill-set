---
name: interviewing-before-planning
description: Interviews the user for the decisions a task still needs, then writes an executable implementation plan that separates confirmed decisions from agent assumptions. Use when a user hands over a rough issue, spec, or task list to implement while its choices are still open, starts working out what to do, wants to shape a plan or design, or asks to be interviewed before a plan exists; not for stress-testing a plan whose decisions are already written.
allowed-tools: "Read Grep Glob Edit(//**/.skill-set/interviews/*.md) Edit(//**/.skill-set/.gitignore)"
---

# Interviewing Before Planning

## Boundary

Collect the decisions only the user can make, then write the plan. Use this skill while those decisions are still open: the user is working out what to do, shaping a plan or design, or handing over a rough issue, spec, or task list. A request that only says to implement such an input still starts with the interview.

Do not interview when the remaining choices are ordinary implementation details, when the request is a question or a mechanical change, or when the user has said to proceed without questions.

The project is read-only evidence until the user starts implementation. This skill writes only its working record, the ignore file beside it, and the final plan document.

## Start

1. Read the request and any supplied artifact. Answer present-state questions from the codebase and existing documents first; a question the repository can answer is evidence, not a question for the user.
2. Look for a working record of this topic (see Record). If the record is tracked, first look for the saved plan for this topic that names that record path. Treat a matching plan as a finished interview. If the record is not marked finished and no matching plan identifies it as finished, resume from it: keep its Confirmed and Rejected entries and ask only what is still open. For a finished interview, name its document and ask whether to reuse those decisions or start over. Do not carry its entries forward until the user answers.
3. Form a one-sentence hypothesis of what the user wants and a list of what is still unknown. Every turn that asks a question opens with both (see Ask), which gives the user a concrete reading to correct. Revise both after every answer.

## Ask

Ask only about choices that change requirements, observable behavior, or a trade-off the user has not delegated. Leave ordinary implementation details to the agent and record them as Assumed. Ground the guess in observed behavior. If the evidence shows a query but no execution plan or measurements, keep its performance impact open.

Open every turn that asks a question with the current hypothesis and what is still unknown. Attach a guess to every question:

```text
Hypothesis: <what the user wants, in one sentence>
Unknown: <what is still undecided>

Q<N>: <one decision, in one sentence>
Guess: <the answer you expect>
Because: <the evidence or reasoning behind the guess>
Wrong if: <what would make the guess wrong>
```

A turn with several questions states the hypothesis and the unknowns once. Do not drop a part: a question without the hypothesis gives the user nothing to correct, and a guess without its basis or its failure condition is only an assertion.

Each question asks for one decision in one sentence. "Which report is wrong, and who reads it?" is two questions: ask the one the other depends on ("Which report is wrong?") and leave the other for a later turn.

Reacting to a guess is faster than answering from nothing, and the guess exposes the agent's assumption while it is still cheap to correct. Naming what would make the guess wrong keeps agreement from being the easy reply.

Pace the questions by how settled the hypothesis is:

- While an answer could still change the hypothesis or the wording of later questions, ask one question and wait. That turn makes exactly one request: no second question, and no optional extra such as "if you know X, mention it too". An extra still asks the user for two answers, and it is framed by a hypothesis the first answer may replace. Whatever else you want to know becomes a later question.
- Once the remaining questions are independent of one another, ask them together, numbered, each with its own guess.

An early answer often replaces the framing, and questions batched on the old framing waste the user's replies. `grilling-plans` batches from its first turn because an existing plan lets every question be identified up front; an interview starts without that.

When an answer names a convention or a quality word ("the standard way", "scalable", "clean") in place of an outcome, do not record it. Ask what the user would want if they did not have to justify the choice.

Stop asking when no open choice would change requirements or observable behavior.

## Record

Keep one record per topic with these four headings and stable IDs:

```text
## Confirmed
- C1. <decision the user stated or explicitly accepted, in the user's terms>

## Assumed
- A1. <choice the agent made, with its basis>

## Rejected
- R1. <alternative the user ruled out, and why>

## Unresolved
- U1. <choice still open, and what depends on it>
```

Confirmed holds only what the user decided. An accepted guess counts; silence, a vague reply, or a choice the user delegated ("you decide") does not. Record a delegated choice under Assumed and note that the user delegated it.

While the interview is open, keep the record in a working file at `.skill-set/interviews/<topic>.md` under the project root, naming the topic in short kebab-case. Before every write to the working file, make sure the record is covered by an ignore rule so it never enters a commit. If `.skill-set/.gitignore` is missing, create it with the single line `*`. If it exists but does not cover the record, preserve its entries and append `/interviews/` on a new line. If the record is already tracked, keep new interview notes in the conversation and report the tracked path. Write both files with the file-editing tool, not a shell command. Create the working file when the record gains its first entry and update it each time an entry changes, not only at the end: the conversation can be compacted or continued in another session before the interview finishes. Between answers the file holds the record, so do not reprint the record after each answer. Print it in full once, with the plan.

## Plan

When nothing under Unresolved would change requirements or observable behavior, write the plan and present the final record under its four headings, followed by the plan, in the same response. Do not ask the user to approve the record first; each Confirmed entry was confirmed when the user answered it.

- Write ordered steps that name the files or components to change and the check that proves each step.
- Cite the record IDs each step rests on, so a reader can tell a user decision (C) from an agent assumption (A). A later `grilling-plans` pass relies on this to leave Confirmed entries alone and question the Assumed ones.
- Save the final record and the plan as one document where the project keeps plan or design documents, named the way the documents there are named. When the project has no such place, use `docs/plans/<topic>.md`. The document holds the four record sections followed by the plan, not the questions and answers. It is the durable result: the project can commit it, and a later session or a `grilling-plans` pass reads it. Do not commit it yourself.
- For a tracked working file, identify its path in the saved plan and leave the working file untouched. For an untracked working file, after the document is saved, put `Status: finished, see <document path>` on the first line of the working file. A finished record is history; it does not decide the next task on the same topic.
- Stop after presenting the plan. State where the document is saved and that implementation has not started. Begin implementation only when the user says so.

Use the user's language for the questions, the working record, and the response. Write the document in the language the project's documentation uses. Keep the four headings, IDs, paths, and identifiers exact.

## Failure Handling

- A concrete plan or task list already records the decisions, and the user wants it checked for gaps: that is `grilling-plans` work. Say so; do not interview.
- Non-interactive run with no responsive user: report the undecided choices as a blocker and stop. Do not guess.
- A write to the working record or the document is refused: keep the content in the conversation and tell the user it is not saved.
- An answer contradicts a Confirmed entry or repository evidence: ask which one holds. Do not silently keep the latest answer.
- The unknowns are not shrinking after several answers: say so and ask whether to step back. Do not keep adding questions.
- The user stops early: return the record with the open choices under Unresolved, without pressure to continue. Do not plan around them by guessing.

## Provenance

Adapted from [`interview-me` in addyosmani/agent-skills at `e997ac5`](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/interview-me/SKILL.md), an MIT-licensed skill. Kept from the source: stating a hypothesis before asking, attaching a guess to each question, probing convention answers, and refusing non-interactive runs.

Changed on purpose:

- **Pacing.** The source asks one question at a time throughout. This skill batches once the remaining questions are independent, as the other decision workflows in this plugin do.
- **Result.** The source ends with a six-line statement of intent, an explicit-yes gate, and a full stop. This skill ends with a decision record and a plan, so work can start without a second request.
- **Stop test.** The source's numeric confidence thresholds are replaced by the list of unknowns and the requirement-or-behavior test, which a reader can check.
- **Storage.** The source offers to save its statement of intent into the project's documentation tree. This skill keeps a working record out of commits while the interview is open, so it survives compaction, and writes only the final record and plan as a project document.

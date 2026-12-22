---
name: improving-architecture
description: Finds and ranks evidence-backed deep-module and seam refactor candidates in a codebase. Use when a user asks for architecture improvement opportunities, tangled-code analysis, modularity, testability seams, deep or shallow modules, or a ranked refactor shortlist.
allowed-tools: Read, Grep, Glob
---

# Improving Architecture

## Boundary

Return read-only ranked candidates. Do not edit code, design a final interface, write an implementation plan, select a candidate for the user, or invoke another skill.

Read `CONTEXT.md` and relevant ADRs if they exist, using them only as vocabulary and constraint evidence. Never create or update those files.

## Vocabulary

- **Depth** — behavior hidden behind a smaller interface.
- **Shallow module** — callers must understand nearly as much complexity as the implementation.
- **Seam** — a bounded interface where behavior can vary without editing callers.
- **Locality** — related knowledge, change, and failure are concentrated.
- **Leverage** — multiple callers stop repeating knowledge or coordination.

Use the deletion test on a suspected pass-through: if removing the module removes complexity, it is shallow; if an invariant, protocol, or coordination would reappear in its callers, it earns its interface. Caller and adapter counts alone do not establish value; a boundary with one caller or one adapter can still own a safety condition.

## Evidence and Ranking

Look for one concept spread across many files, callers that repeat ordering or invariants, interfaces that leak implementation knowledge, and tests that need internal coupling. Support every claim with path-and-line evidence, and drop a candidate that has none or that stays ambiguous after the deletion test.

Rank by combined locality gain, leverage gain, risk, and ability to complete as a bounded refactor. Return only the candidate report and stop after presenting candidates.

## Candidate Format

```text
## 1. <candidate in domain vocabulary>

- Files: <exact paths>
- Evidence: <observed duplication, ordering, leakage, or test friction with locations>
- Problem: <why the current boundary creates maintenance or caller complexity>
- Proposed seam: <plain-language boundary, not a designed API>
- Locality gain: <knowledge/change concentrated>
- Leverage gain: <what callers no longer coordinate>
- Test impact: <tests preserved, added, or moved to an observable boundary>
- Risks: <migration, compatibility, performance, ownership, or uncertainty>
```

Every item must contain Files, Evidence, Problem, Proposed seam, Locality gain, Leverage gain, Test impact, and Risks. Omit any candidate that cannot support all eight fields. Keep the shortlist ranked and bounded; five strong candidates are preferable to a comprehensive catalog.

## Failure Handling

- Existing ADR conflicts: cite the ADR in Evidence and state the conflict in Risks; do not relitigate it silently.
- Missing callers or tests: record the evidence gap in Risks and lower the rank.
- Candidate requires a ground-up rewrite: split it into a bounded seam or omit it.
- Interface shape is uncertain: describe only the capability boundary in Proposed seam.

Use the user's language for the report. Keep paths, identifiers, and canonical architecture terms exact.

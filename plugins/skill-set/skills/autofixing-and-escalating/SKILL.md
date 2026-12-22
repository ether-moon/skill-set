---
name: autofixing-and-escalating
description: Classifies actionable findings from linters, tests, security scans, audits, and PR reviews, automatically applies unambiguous fixes, and pauses only for decisions required by ambiguous findings before applying the complete chosen resolution. Use when processing one or more externally produced findings with the intent to resolve them; not for analysis-only reports or collaborative planning without authorized fixes.
---

# Autofixing and Escalating

## Purpose

Turn external findings into verified fixes and a complete decision record. Editing within the bounded finding scope is the skill's default behavior. Commit, push, and public comment remain separately authorized capabilities.

Do not use the classification ceremony for suggestions produced by the current analysis; present those normally.

## Invocation Contract

Start every invocation with this contract:

```text
mode: resolve-authorized
capabilities:
  edit: true
  commit: true | false
  push: true | false
  comment: true | false
scope: explicit paths, PR, finding set, or targets identified by the findings
source: reviewer, tool, scan, or audit
```

The only supported mode is `resolve-authorized`. Default to `edit: true` and every publication capability `false`. A direct invocation with actionable findings authorizes edits only to the bounded targets identified by those findings.

An orchestrating workflow may pass the same mode and explicit capabilities. Do not accept `edit: false` as a reporting mode; route analysis-only requests to an ordinary report without invoking this skill.

A capability authorizes only itself. `edit` does not authorize commit; `commit` does not authorize push; `push` does not authorize force; `comment` does not authorize code changes. If the findings do not identify a bounded target, treat the missing scope as an AMBIGUOUS decision and do not mutate until it is resolved.

## Classify Every Finding

### OBVIOUS

All conditions must hold:

1. The source identifies a specific issue.
2. Correctness is objectively verifiable.
3. Exactly one fix is valid in the stated scope.
4. A reasonable maintainer would not disagree.

Examples include an unused import with no dynamic use, a literal typo, a broken local reference, or a missing keyword required by the documented API.

### AMBIGUOUS

Use AMBIGUOUS when any trade-off, policy choice, hidden side effect, or competing implementation exists. Always classify these as AMBIGUOUS:

- hedged requests such as “might,” “could,” “consider,” or “maybe”;
- multiple valid approaches or architectural/design choices;
- public API or external contract changes;
- data or schema changes, migrations, or serialization changes;
- new, removed, or materially changed dependencies;
- authentication, authorization, privacy, or security policy decisions;
- destructive or difficult-to-recover changes;
- behavior whose correctness depends on missing product or operational context.

Do not use changed-line counts as a correctness proxy. When uncertain, choose AMBIGUOUS.

### SKIP

Skip resolved findings, duplicates, and observations that propose no action. Classify a proposed change by its effect even when the source labels it informational. Renaming an exported method requires a decision about its callers. Preserve source attribution so a skipped result remains auditable.

### Borderline Findings

- Verify the finding against the target first. A failing check identifies a symptom, not necessarily the fix: a failed assertion with no established expected behavior is AMBIGUOUS, and rewriting the assertion just to pass is not a fix.
- A fix with side effects beyond the immediate change is AMBIGUOUS, such as removing an "unused" name reached through reflection or renaming a serialized field.
- When one finding mixes an obvious fix with an open choice, split it and note the relationship. Both parts wait for the decision.

## Severity

Assign severity only to AMBIGUOUS findings:

- **CRITICAL** — security exposure, data loss, destructive behavior, or production-breaking risk.
- **MAJOR** — significant correctness, concurrency, performance, or resource risk.
- **MINOR** — maintainability, naming, organization, documentation, or speculative improvement.

Severity affects ordering, never mutation authority.

## Workflow

1. **Normalize** — deduplicate findings and record source, target, and scope. Preserve differing source positions, supporting evidence, and conditions when merging related findings; agreement alone does not verify correctness or settle a user decision.
2. **Classify** — mark every finding OBVIOUS, AMBIGUOUS, or SKIP before mutation.
3. **Decide** — if any item is AMBIGUOUS, pause before any mutation. Present every unresolved AMBIGUOUS item in one escalation batch, using the format below, then wait once for the user's answers. If some decisions remain unresolved, retain the settled answers, make no edits, and present all remaining items together in the next batch. A skipped choice counts as a completed decision. Do not ask for approval of OBVIOUS fixes or for a generic proceed confirmation.
4. **Resolve** — when no AMBIGUOUS item exists, apply all OBVIOUS fixes immediately. Otherwise, after every required decision is complete, automatically apply all queued OBVIOUS fixes and every selected AMBIGUOUS resolution in one bounded pass without another confirmation.
5. **Verify** — run the checks needed to verify every applied fix. Keep failures bounded to the original scope.
6. **Return** — report applied, failed, and skipped items, verification evidence, and which capabilities were used or left unused. For a failure, include the stale state or missing evidence and a recovery action inside the original scope.

## Escalation Question Format

```text
Question <ID> — <decision>

Severity: CRITICAL | MAJOR | MINOR
Evidence: <finding and verified context>
Why this matters: <consequence, downstream choice, or failure mode>
Why ambiguous: <trade-off or missing policy decision>
Source positions: <attributed options, reasons, and conditions when multiple sources differ>
Options:
1. <option>
2. <option>
3. <option, when materially distinct>
Recommendation: <one option and concrete reason>
```

Use the finding's stable identifier as `<ID>` so the user can answer the whole batch concisely. Include 2–3 concrete options for every question, including explicit skip when it is a valid resolution. Do not impose a per-batch item limit.

## Ownership Boundaries

This skill does not decide:

- whether work runs sequentially or concurrently;
- whether a commit, push, or public comment should occur;
- how partial results from multiple workers are combined; or
- when a PR/release workflow advances state.

The caller owns orchestration and publication. This skill may perform a separately authorized capability, but it never grants that capability to itself. Perform an authorized commit, push, or comment only after successful edits are known.

## Failure Handling

- If evidence is incomplete, return AMBIGUOUS with the missing evidence.
- If a target changed after classification, stop that item and return a stale-target failure.
- If one authorized fix fails, continue only when the caller's execution policy permits it; never expand scope to recover.
- Never convert an AMBIGUOUS item to OBVIOUS merely to keep an automated workflow moving.

Use the user's language for runtime reports. Keep code, paths, commands, and repository documentation in English.

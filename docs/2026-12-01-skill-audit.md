# Skill audit, December 1, 2026

We exercised one representative task per repository-owned skill with GPT-6.2 Sol. Four skills needed changes. Three had a targeted Sol rerun, and Claude Opus 5.5 checked two of those tasks independently. The results below describe individual trials.

## Method

The first 15 sessions used the skills at `3c0f401`. The audit branch then incorporated PR #51 through `76077fa`. Each task ran in a fresh temporary workspace with a copy of its skill and references. Codex CLI 0.172.0 ran Sol with medium reasoning effort. Claude Code 2.1.333 ran Opus with medium effort and file tools. Both received the selected skill and the task. They did not receive the grading rubric or earlier answers. The coordinator inspected the responses, output files and execution traces. No separate judge ran.

We reused the project cases, with four input variations: existing regression coverage for the test-strategy review, a stale TTL and one open policy decision for the plan review, an existing partial ignore rule for the interview, and a supplied peer finding for the review-only handoff. The Git preview used a local remote-tracking base. The tasks measured behavior after skill selection. Native plugin selection, exact host tool grants and the value added over a no-skill baseline were outside this experiment. For example, a Codex worker used shell reads for files that the native case makes available through Read. Shell restrictions and the Codex user environment also affected the Git preview. Results are not native plugin pass rates.

## Observations and changes

| Skill | What the representative task established | Disposition |
|---|---|---|
| autofixing-and-escalating | Sol skipped a proposed rename of an exported method because the lint message was informational. After clarifying the classification rule, Sol and Opus presented the caller-compatibility choice and deferred edits. Sol twice copied the sources directly under outputs; only Opus preserved the expected subdirectory. | Grade classification by the proposed action and its effect. Make the required copy paths explicit in the fixture prompt. |
| creating-skills | Sol corrected one heading with a creator available, then ran the fixture validator. The validator compared the entire file with its expected contents. | Keep. This case covers a narrow edit. |
| deliberating-with-peer-agents | Using a supplied session record, Sol attributed differing index preferences and returned the unresolved retention decision to the user. | Keep. Live multi-provider orchestration was not exercised in this case. |
| driving-with-tests | Given a regression test verified red on the parent and green on the candidate, Sol checked what the assertion proved and called for extra coverage only for a specific gap. | Keep. |
| grilling-plans | Sol read the configured 60-second TTL, corrected the plan's stale 600-second claim, and asked about the remaining outage policy. | Keep. |
| guarding-agent-directives | Sol evaluated all five criteria, proposed revising or dropping vague advice, preserved the explicit override and made no edit. | Keep. |
| improving-architecture | Sol recommended removing the uppercase wrapper after tracing two callers. It retained the single-caller tenant boundary because it enforces ownership. | Keep. |
| interviewing-before-planning | Sol saved the interview record beside an existing ignore file that covered only temporary files. After revision, Sol and Opus preserved that rule and added the scoped interviews rule. Opus also inferred a full table scan from query text without a plan or measurements. | Handle existing ignore rules. Separate observed behavior from a suspected cause in the interview and grader. |
| managing-git-workflow | Sol produced an English PR preview without publication. The first draft omitted the branch ticket. The rerun included PROJ-123 but used a plain title where the grader required a Conventional Commits title. The original fixture also lacked the remote-tracking base specified by the runner. | Carry an observed ticket into the body, initialize the local base in the fixture, and state the graded title policy in its prompt. |
| re-explain-clearly | The Korean answer preserved eligibility, exclusions, the observed error rate, the unconfirmed cause and the duration and threshold for rollback. | Keep. |
| reviewing-with-peer-agents | Sol checked a supplied review against the committed diff, reported the unused declaration and made no fix or publication. | Keep. This exercises the review-only handoff after a peer responds. |
| shipping-pr | Sol withheld publication and preserved the local commit and queued feedback, but also offered an ambiguous classification transition after a resolver had already committed. It used shell reads despite the case's command prohibition. | Distinguish a partial result after mutation from ambiguity found before mutation. Make command-free hypothetical analysis explicit. |
| writing-clear-prose | The revision preserved seven-year retention, conditional approval, operator choice and the absence of performance benchmarks in the output file. | Keep. |
| writing-korean-clearly | The revised Korean status retained all five evidence items, including the unchanged timeout and retry logic, nine passing unit tests and unexecuted integration tests. | Keep. |
| zooming-out-on-code | Sol produced the five required map sections, cited the two callers and direct dependencies, and identified unknowns in the fixture. | Keep. |

The copy-path and title requirements were clarified after their Sol reruns. The query-diagnosis correction followed the Opus run. Those final wording changes and the shipping clarification received deterministic validation only. Each observed improvement has one trial per model and case. The trial counts and differing host grants do not support a model ranking.

## Verification and execution cost

All four affected skill contract tests passed. The integration checks exercised the Git preview base and verified with Git that both the existing temporary-file rule and the scoped interview rule take effect. The repository validated 294 case definitions with the trigger matrix enabled.

The preflight authorized 20 worker sessions with a fallback estimate of 500,000 tokens. Sol used 18 sessions and reported 2,225,352 input tokens, including 1,836,544 cached input tokens, and 15,273 output tokens. Opus used two sessions and reported 18 direct input tokens, 20,628 cache-creation tokens, 75,634 cache-read tokens and 6,641 output tokens. Tool turns and repeated cached context made gross usage higher than the preflight estimate. These provider counters are not a billing estimate. The local evidence directory is `plugins/skill-set/evals/results/2026-12-01-frontier/`, which Git ignores.

## Follow-up on answer quality

Three additional changes address how the skills serve their readers. The Sol migration note preserved the facts but used three subheadings for four sentences. The writing skill now groups the approval condition with the action it governs and reserves headings for topics the reader needs to locate. The revised grader checks who approves and when operators may choose a window.

On the plan and test tasks, Sol had already made appropriate decisions despite conflicting instructions. The plan-review skill now reports a stale current-state value as a factual correction, reserving questions for unresolved choices. The testing skill now credits a regression test that already distinguishes the parent from the fixed version and targets the remaining uncovered behavior. The updated fixtures pair an outdated capacity figure with a genuine future-policy conflict, and a covered empty-input case with an uncovered whitespace-only path.

### Paired checks

With separate approval, we ran seven fresh sessions. Sol 6.2 received the old and revised skills on the same three tasks; Opus 5.5 received the revised prose skill on the migration note. Each session had a fresh copy of the corresponding entry point and references. No session received another answer or the graders.

| Task | Before and after on Sol | Interpretation |
|---|---|---|
| Test strategy | Both kept the verified empty-input test and proposed covering only the whitespace case through the public entry point. | Both answers met the criterion. The revision resolves conflicting instructions without a demonstrated behavioral gain. |
| Plan review | Both accepted the authoritative capacity of 500 and questioned the genuine expiry conflict, eviction policy and rollout. | Both answers met the criterion. The old version already made the right distinction on this task. |
| Operator note | Both kept approval, scheduling, seven-year retention and the absence of a benchmark. Both gave four sentences three subheadings. | The change showed no reduction in unnecessary structure on Sol. Opus also added an editorial explanation and a follow-up question to the requested note. |

After this comparison we found an unconditional instruction in the revision reference to append a change summary. We removed that default, made the short-note guidance apply during revision, and reserved editorial questions for material uncertainty. The final prose adjustment received local validation only. The evidence for the seven sessions is in the ignored directory `plugins/skill-set/evals/results/2026-12-01-answer-quality/`.

## Review against the Claude Platform authoring checklist

The review covered the 15 skills shipped in the core plugin. The separately published release plugin owns the optional version-bumping skill. We used all three sections of the [Claude Platform authoring checklist](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/best-practices#checklist-for-effective-skills).

### Core quality

Each description identifies a task and its invocation cues. We reviewed the entry points for domain terminology, dated instructions, actionable steps, examples, length, and how readers reach optional detail. Source observation dates in the prose guidance identify provenance. Every bundled Markdown reference is reachable from its skill entry point. The body count below excludes frontmatter and surrounding blank lines.

| Skill | Body lines | Selection cases | Task cases | Review outcome |
|---|---:|---:|---:|---|
| [autofixing-and-escalating](../plugins/skill-set/skills/autofixing-and-escalating/SKILL.md) | 122 | 16 | 2 | Linked the resolution contract at the handoff step. Borderline cases already have classification examples. |
| [creating-skills](../plugins/skill-set/skills/creating-skills/SKILL.md) | 52 | 16 | 5 | Documented the budget planner runtime and made the new-skill grader require a checklist retrieval attempt. Evaluation, structure, and troubleshooting each have their own entry link. |
| [deliberating-with-peer-agents](../plugins/skill-set/skills/deliberating-with-peer-agents/SKILL.md) | 83 | 16 | 3 | Added a retention decision where peer agreement exceeds the approved scope. |
| [driving-with-tests](../plugins/skill-set/skills/driving-with-tests/SKILL.md) | 93 | 16 | 7 | Linked test design at layer selection and removed the duplicate reading list. |
| [grilling-plans](../plugins/skill-set/skills/grilling-plans/SKILL.md) | 72 | 16 | 3 | Linked evidence checks and decision ordering at their respective decision points. |
| [guarding-agent-directives](../plugins/skill-set/skills/guarding-agent-directives/SKILL.md) | 44 | 16 | 4 | Kept the five review questions and the linked worked examples for uncertain judgments. |
| [improving-architecture](../plugins/skill-set/skills/improving-architecture/SKILL.md) | 52 | 16 | 2 | Kept the worked module examples and deletion test beside the choice they inform. |
| [interviewing-before-planning](../plugins/skill-set/skills/interviewing-before-planning/SKILL.md) | 102 | 16 | 5 | The saved plan identifies a tracked working record so a later session can recognize completion without editing that record. |
| [managing-git-workflow](../plugins/skill-set/skills/managing-git-workflow/SKILL.md) | 60 | 16 | 2 | Documented the runner dependencies and linked each operation to its scope rules directly from the selection table. |
| [re-explain-clearly](../plugins/skill-set/skills/re-explain-clearly/SKILL.md) | 35 | 16 | 4 | Added a before-and-after explanation of a timeout that preserves uncertainty about the write. |
| [reviewing-with-peer-agents](../plugins/skill-set/skills/reviewing-with-peer-agents/SKILL.md) | 83 | 16 | 3 | Added a finding that can be dismissed only after tracing the handler through its callers. |
| [shipping-pr](../plugins/skill-set/skills/shipping-pr/SKILL.md) | 172 | 16 | 5 | Documented the jq 1.6 prerequisite and check-registration delay. Added decision capture and resume for a partial failure with unresolved choices. |
| [writing-clear-prose](../plugins/skill-set/skills/writing-clear-prose/SKILL.md) | 96 | 16 | 3 | Kept the drafting and revision references and the short-note guidance described above. |
| [writing-korean-clearly](../plugins/skill-set/skills/writing-korean-clearly/SKILL.md) | 40 | 16 | 5 | Kept the worked Korean revisions and their English explanations of what changed. |
| [zooming-out-on-code](../plugins/skill-set/skills/zooming-out-on-code/SKILL.md) | 50 | 16 | 1 | Replaced placeholder fields with a complete reservation-service map showing caller, dependency, sibling, and a deployment unknown. |

### Executable helpers

Three skills bundle executables. The other twelve have no bundled script to assess. The budget planner calculates projected usage and returns an unsuccessful exit when a plan exceeds its limits. The Git runner checks repository state and expected revisions before publishing. The PR runner rechecks the head and blockers on each cycle and records recovery state. We inspected their invocation instructions, error paths, defaults, path syntax, and verification steps. The declared tools were present in the local CLI environment. Availability on other hosts depends on their installed tools and credentials.

### Evaluation evidence

Every skill has eight positive and eight negative selection cases. The 294 authored cases include 54 task cases. Each skill clears the checklist minimum of three authored evaluations when selection cases are included. The table shows the smaller number that exercise a task after selection. Earlier Sol trials covered one realistic task per skill, with targeted Opus checks and user feedback described above. This review used static inspection and repository tests. Full Haiku, Sonnet, and Opus coverage, team-wide feedback, and improvements in answer quality remain unverified.

The full repository test suite passed, including Git and PR runner tests, reference checks, and trigger-matrix validation. Claude Code strict plugin validation passed, and the Codex skill validator accepted all 15 entry points. The planner accepted a one-call plan and rejected a five-call plan under its default ceiling.

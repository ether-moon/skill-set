# Changelog

All notable changes to plugins in the skill-set marketplace will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.21.0] - 2026-12-22

### Added

- feat: guide context reduction and evaluate skills on agent default models (#65)
- feat: add sending-slack-messages skill (#62)

### Improved

- docs: guard context reduction against hidden rule loss (#69)
- test: run PR runner cases in parallel with fewer processes (#68)
- refactor: remove two writing skills and refocus re-explain-clearly (#67)
- refactor: remove redundant checklists and step-by-step guides from skills (#64)
- docs: align authoring guidance and publish inputs with current skill behavior (#63)

### Fixed

- fix: repair eval graders that never load or cannot match (#66)

## [1.20.5] - 2026-12-18

### Fixed

- fix: let idle audit sessions sleep and keep uneventful wakes to one line (#61)

## [1.20.4] - 2026-12-16

### Added

- feat: allow bounded model evals without separate approval (#59)

### Fixed

- fix: stop idle and expected events from re-waking audit sessions (#60)

## [1.20.3] - 2026-12-15

### Fixed

- fix: prefer idle turns and external watchers for message-waking audit sessions (#58)
- fix: refine audit session refresh efficiency and standing policy continuity (#57)

## [1.20.2] - 2026-12-14

### Added

- feat: tighten when the peer agent skills trigger (#56)

## [1.20.1] - 2026-12-14

### Fixed

- fix: keep notices from narrowing what audit sessions check (#55)

## [1.20.0] - 2026-12-12

### Added

- feat: add auditing-with-peer-agents skill (#54)

## [1.19.2] - 2026-12-04

### Added

- feat: include Antigravity in peer-agent default rosters (#53)

## [1.19.1] - 2026-12-01

### Improved

- refactor: refine workflow skills from the authoring audit (#52)
- Use current authoring guidance and narrow skill-creator delegation (#51)

## [1.19.0] - 2026-11-30

### Added

- feat: add interviewing-before-planning skill (#50)

## [1.18.3] - 2026-10-19

### Fixed

- fix: reconcile superseded commit status history during PR shipping (#49)

## [1.18.2] - 2026-10-01

### Fixed

- fix: wait for all PR checks before declaring shipping clean (#48)

## [1.18.1] - 2026-10-01

### Added

- feat: add multi-agent deliberation workflow (#47)

### Improved

- chore: remove Knowledge Distillery integration (#46)

## [1.18.0] - 2026-09-16

### Improved

- refactor: align skill workflows and directive reviews (#45)

## [1.17.1] - 2026-09-14

### Fixed

- fix: reduce PR shipping polling interval to 10 seconds

## [1.17.0] - 2026-09-07

### Added

- feat: batch decision questions across skills

### Improved

- Merge pull request #43 from ether-moon/ether/explain-grilling-plans-skill

### Fixed

- fix: inspect review bodies before completing PR shipping (#44)
- fix: scope escalation contract checks

## [1.16.0] - 2026-08-31

### Added

- feat: add re-explanation and Korean writing skills

### Improved

- Merge pull request #42 from ether-moon/re-explain-clearly-skill

### Fixed

- fix: support Ruby 2.6 in shipping authorization test
- fix: strengthen Korean writing guidance and evals

## [1.15.0] - 2026-08-25

### Added

- feat: restore peer-agent review skill

### Improved

- Merge pull request #41 from ether-moon/ether/restore-agent-review-skill

### Fixed

- fix: satisfy ShellCheck in peer review test
- fix: harden peer review eval safety

## [1.14.7] - 2026-08-06

### Fixed

- fix(shipping-pr): resolve SSH host aliases before remote binding check (#40)

## [1.14.6] - 2026-08-05

### Fixed

- fix(shipping-pr): wait for missing required checks (#39)
- fix: increase shipping PR resolver cycle default (#38)

## [1.14.5] - 2026-08-04

### Improved

- chore: add project-scoped bumping-version skill (#37)
- refactor: extract release workflow plugin (#36)

## [1.14.4] - 2026-07-31

### Improved

- Enable automatic finding resolution (#34)
- test(shipping-pr): cover signal-gated review workflows

### Fixed

- fix(shipping-pr): tolerate reviewer telemetry failures (#35)
- fix(shipping-pr): stop waiting for optional reviewers

## [1.14.3] - 2026-07-24

### Improved

- Gate skill evals with staged budgets (#32)

## [1.14.2] - 2026-07-23

### Improved

- Resolve PR blockers in the current worktree (#31)
- Restore creating-skills content policies (#30)

## [1.14.1] - 2026-07-22

### Improved

- Refactor creating-skills as skill-creator orchestrator (#29)
- refactor: make skill execution host-neutral (#28)
- Auto-detect PR reviewers and publish resolution feedback (#27)

## [1.14.0] - 2026-07-20

### Improved

- Rebuild skill-set workflows and evaluation infrastructure (#26)

## [Unreleased]

### Added

- **release-workflow plugin**: List the separately versioned `ether-moon/release-workflow` repository as an installable external marketplace plugin.

### Fixed

- **shipping-pr**: Restore unattended initial commits and pushes. Invoking the shipping workflow now authorizes committing the complete inspected working-tree scope, publishing the branch, and publishing successful resolver commits without a redundant confirmation prompt.
- **portable runners**: Bundle Git, PR, and release executors inside their owning skill directories and resolve them relative to `SKILL.md`, removing the runtime dependency on Claude's `CLAUDE_PLUGIN_ROOT`. Legacy plugin `bin/` paths remain as compatibility wrappers.
- **host-neutral skills**: Make `creating-skills` use validator/evaluation adapters instead of requiring the Claude CLI or Claude-specific discovery paths, and make release policy discovery use the standard `AGENTS.md` contract instead of preferring `CLAUDE.md`.
- **shipping-pr**: Honor `--required-only=false` when snapshotting checks so failed advisory workflows are included instead of being silently treated as clean.

### Improved

- **shipping-pr**: Always auto-detect CodeRabbit, Claude, and Codex reviewers, track their current-HEAD completion signals without reviewer-specific flags, and publish idempotent per-thread resolution feedback after the publication gate. Resolved CodeRabbit feedback emits the official `@coderabbitai resolve` command; Claude and Codex feedback never triggers a new review or delegates edits.

### Removed

- Removed `bumping-version` and its release runner from the core `skill-set` plugin. Install `release-workflow` to retain version-bump automation.
- Removed the `applying-coding-baseline`, `building-shared-vocabulary`, `consulting-peer-llms`, `ralph`, `understanding-code-context`, and `using-skill-set` skills.
- Removed the peer-review and Ralph slash commands that depended on the deleted skills.
- Removed the broken `using-skill-set` SessionStart hook and its static skill registry.
- Removed the Context7 MCP server because no remaining skill consumes it.

## [1.13.2] - 2026-05-20

### Fixed

- **pr-review-feedback**: PR summary comment is now posted whenever Phase 1 collected ≥1 review comment, independent of fix outcome and reviewer type (human / Codex / Claude / CodeRabbit / other). Previously Phase 5.2 was implicitly gated on having items to commit, so PRs reviewed by anyone produced no acknowledgement when every collected comment was non-actionable or skipped. The `@coderabbitai resolve` header is now reframed as an additive injection — detected from the PR's actual reviewer/commenter set via `gh pr view --json reviews,comments,reviewThreads`, not the post-filter collected items — so it appears whenever CodeRabbit was a reviewer, regardless of whether its comments survived filtering.
- **pr-review-feedback**: Step 5.3 verification now programmatically enforces the resolve header instead of just printing the comment. When `HAS_CR > 0` it extracts the first line, checks for `@coderabbitai resolve`, re-posts once if absent, re-verifies after retry, and exits non-zero if still missing — surfacing enforcement failures to the orchestrator instead of leaving them invisible.

## [1.13.1] - 2026-05-19

### Fixed

- **shipping-pr**: No longer declares a PR clean before CodeRabbit finishes reviewing a pushed fix. Step 4 previously used a fixed 10-minute review timeout — shorter than CodeRabbit's real latency (~15 min observed) — and on timeout Step 7 treated the absent review as "nothing to fix" and exited clean. Step 4 now polls the `CodeRabbit` commit status until it leaves `pending` (a real per-commit completion signal), chunked under the Bash 10-minute limit; Step 7 refuses a clean verdict unless that review completed, exiting "not verified" otherwise. `--review-timeout` default raised 10 → 30 min as a safety cap.

## [1.13.0] - 2026-05-06

### Added

- **applying-coding-baseline**: New skill that applies a curated, pre-vetted set of 6 baseline behavioral discipline rules (Think Before Coding, Simplicity First, Surgical Changes, Goal-Driven Execution, Fail Fast vs Graceful Handling, Documentation Priority) to coding agent directive files (`CLAUDE.md`, `AGENTS.md`, referenced documents). Replaces semantically similar existing content with canonical wording so coverage stays complete and consistent across projects. Skips the `guarding-agent-directives` verification because the rule set is pre-vetted.
- **/skill-set:baseline:apply**: Slash command for `applying-coding-baseline`.
- **Functional eval suite**: Added `evals/evals.json` + input fixtures under `plugins/skill-set/skills/<name>/evals/` for 7 phase-1 skills — `applying-coding-baseline`, `autofixing-and-escalating`, `bumping-version`, `building-shared-vocabulary`, `guarding-agent-directives`, `managing-git-workflow`, `improving-architecture`. Each skill has 2 test prompts with structural assertions plus `DISCRIMINATING:` assertions targeting canonical wording, fixed Q1–Q5 labels, OBVIOUS/AMBIGUOUS severity classes, deletion-test framing, and other artifacts only the skill is known to produce consistently.
- **`plugins/skill-set/skills/EVALS.md`**: Canonical eval schema documentation covering the `DISCRIMINATING:` prefix, files-path resolution, and `outputs/` directory convention.

## [1.12.0] - 2026-05-04

### Added

- **grilling-plans**: New skill for adversarial pre-implementation interrogation of an existing plan or design — walks the decision tree one question at a time with recommended answers, prefers codebase exploration over questions, and surfaces contradictions between stated intent and actual code. Inspired by [mattpocock/skills](https://github.com/mattpocock/skills) `grill-me` / `grill-with-docs`.
- **building-shared-vocabulary**: New skill that maintains a project's domain glossary in `CONTEXT.md` and architecture decisions in `docs/adr/` as living artifacts — files are created lazily, updated inline as terms resolve and decisions crystallize. ADR creation is gated on three criteria (hard-to-reverse, surprising-without-context, real trade-off). Inspired by [mattpocock/skills](https://github.com/mattpocock/skills) `grill-with-docs` (CONTEXT.md / ADR pattern).
- **zooming-out-on-code**: New skill that draws a higher-level system map of unfamiliar code in the project's domain vocabulary — describes responsibility, callers, dependencies, and sibling modules without diving into implementation. Inspired by [mattpocock/skills](https://github.com/mattpocock/skills) `zoom-out`.
- **improving-architecture**: New skill that surfaces deep-module refactor candidates across a codebase using Ousterhout's depth/seam framing — applies the deletion test, presents candidates with locality and leverage justifications, and hands off to `grilling-plans` for the chosen candidate's design. Inspired by [mattpocock/skills](https://github.com/mattpocock/skills) `improve-codebase-architecture`.
- **/skill-set:plan:grill**: Slash command for `grilling-plans`.
- **/skill-set:code:zoom-out**: Slash command for `zooming-out-on-code`.

### Improved

- **developing-test-first**: Added "Anti-Pattern: Horizontal Slicing" section after the Iron Law to forbid the bulk RED→RED→RED→...→GREEN→GREEN→GREEN pattern that produces tests of imagined rather than actual behavior. Inspired by [mattpocock/skills](https://github.com/mattpocock/skills) `tdd`.

## [1.11.1] - 2026-05-04

### Fixed

- **consulting-peer-llms**: Switch peer LLM CLI invocations to file-based output so long reviews are not truncated by inline command substitution buffer limits, and apply CodeRabbit lang tags while trimming SKILL.md.

## [1.11.0] - 2026-04-27

### Added

- **bumping-version**: New generalized skill that auto-detects version files (`plugin.json`, `package.json`, `pyproject.toml`, `Cargo.toml`, gemspecs, `VERSION`, etc.), reads per-repo policy (base branch, commit message template, extra files, changelog categories) from `CLAUDE.md`/`AGENTS.md`, isolates the bump in a temporary worktree, and pushes directly or falls back to a PR when the base branch is protected.

## [1.10.0] - 2026-04-20

### Added

- **shipping-pr**: New skill that drives a PR end-to-end — creates the PR if missing (delegates to `managing-git-workflow`), polls CI checks and CodeRabbit reviews on each new HEAD SHA, dispatches `resolving-pr-blockers` when blockers appear, and re-polls after each fix-push cycle until clean, max-cycles reached, or convergence fails. Adds the `/skill-set:pr:ship` command.

## [1.9.1] - 2026-04-16

### Changed

- **autofixing-and-escalating**: Rework the resolution flow from 4 phases to 5 phases so agents classify and queue all actionable items before editing anything, then batch-execute approved tasks and report applied, failed, and skipped results separately

### Fixed

- **creating-skills**: Make the `skill-creator` handoff explicit by instructing agents to invoke `skill-creator:skill-creator` via the Skill tool before doing any other skill creation work when it is available

### Removed

- **codex-plugin**: Remove `.codex-plugin/plugin.json` because the current Codex marketplace and plugin system cannot use it yet; plan to add it back after that support is fully available

## [1.9.0] - 2026-04-01

### Added

- **developing-test-first**: New skill enforcing strict Red/Green/Refactor TDD discipline with Iron Law, rationalization table, and anti-pattern reference
- **driving-with-tests**: New skill for test strategy — Orient (run suite first), Probe (manual exploration), Guard (test governance), and multi-layer test architecture

## [1.8.1] - 2026-03-30

### Added

- **codex**: Add `.codex-plugin/plugin.json` for OpenAI Codex compatibility (skills and MCP servers)

### Fixed

- **consulting-peer-llms**: Restrict review command `allowed-tools` from `Bash(command:*)` to `Bash(command:bash *peer-review.sh*)` to structurally prevent agents from bypassing the bundled script and calling `codex -p` directly
- **consulting-peer-llms**: Use codex `--output-last-message` (`-o`) flag for reliable output capture instead of stdout redirection

## [1.8.0] - 2026-03-27

### Added

- **resolving-pr-blockers**: New orchestrator agent that scans PRs for all blockers (CI failures, merge conflicts, review comments) and dispatches specialized sub-agents to resolve them
- **consulting-peer-llms**: Integrate autofixing-and-escalating skill into peer review workflow

### Changed

- **creating-skills**: Refactor with skill-creator integration and Anthropic best practices

### Fixed

- **consulting-peer-llms**: Narrow allowed-tools scope to prevent tool leakage
- **plugin.json**: Register new agents (resolving-pr-blockers, merge-conflict-resolver, ci-failure-resolver) and update session-start plugins list
- **creating-skills**: Update structure.md TOC to reflect new best practices subsections

## [1.7.4] - 2026-03-26

### Added

- **consulting-peer-llms**: Add Claude Code CLI support for three-way peer review (Gemini, Codex, Claude)

## [1.7.3] - 2026-03-23

### Fixed

- **managing-git-workflow**: Remove `model: sonnet` override from git command files to prevent rate limit errors

## [1.7.1] - 2026-03-19

### Improved

- **pr-review-feedback**: Replace severity-based classification with obvious/ambiguous model — obvious items auto-fixed immediately, ambiguous items discussed with rationale and recommendations
- **pr-review-feedback**: Fix GraphQL query to collect inline review threads and correct REST API endpoint for pull request review comments

## [1.7.0] - 2026-03-16

### Changed

- **coderabbit-feedback** renamed to **pr-review-feedback**: Generalized from CodeRabbit-specific to handling all PR review sources (human reviewers, CodeRabbit, Codex, Claude, other bots)
  - Comment collection no longer filters by author — processes ALL review comments
  - `@coderabbitai resolve` tag included only when CodeRabbit is detected among reviewers
  - Slash command changed: `/skill-set:coderabbit:fix` → `/skill-set:pr-review:fix`
  - Agent file slimmed from 743 to ~290 lines by removing verbose example templates

## [1.6.7] - 2026-03-13

### Fixed

- **consulting-peer-llms**: Remove direct CLI permissions from slash command file (`commands/consulting/review.md`) that still granted `Bash(codex:*)`, allowing agents to bypass the bundled script

## [1.6.6] - 2026-03-11

### Fixed

- **consulting-peer-llms**: Remove direct CLI permissions (Bash(gemini:*), Bash(codex:*)) from allowed-tools to structurally prevent agents from bypassing the bundled script

## [1.6.5] - 2026-03-11

### Fixed

- **consulting-peer-llms**: Remove inline CLI commands from Step 2 that led agents to bypass bundled script and construct wrong flags (e.g., `codex -q -a full-auto`)

## [1.6.4] - 2026-03-11

### Fixed

- **ralph**: Prohibit fabricated quantitative targets in planning mode unless user-stated or evidence-backed
- **writing-clear-prose**: Add "Fabricated Precision" anti-pattern and guardrails against invented metrics in concreteness principle

## [1.6.3] - 2026-03-10

### Fixed

- **consulting-peer-llms**: Inline CLI commands and script-first workflow in Step 2 to prevent codex flag guessing
- **consulting-peer-llms**: Add explicit git command prohibition in Step 1 to prevent context fabrication
- **consulting-peer-llms**: Broaden flag constraints from "no model specification" to "no extra flags"

## [1.6.2] - 2026-03-10

### Improved

- **coderabbit-feedback**: Add mandatory TaskCreate-based workflow tracking at Phase 1 start to prevent skipping commit/push and PR comment steps during long conversations
- **coderabbit-feedback**: Replace verbose Iron Law section (~160 lines) with concise PR comment requirement (~35 lines)

## [1.6.1] - 2026-03-10

### Improved

- **ralph**: Extracted loop pseudocode and spec structure to `reference/workflow.md`, reducing SKILL.md from 238 to 174 lines
- **managing-git-workflow**: Replaced hardcoded `origin/master` with dynamic base branch detection in PR workflow
- **consulting-peer-llms**: Enhanced description with trigger phrases; documented `scripts/peer-review.sh` in Quick Reference
- **understanding-code-context**: Rewrote description to action-oriented format with broader trigger coverage
- **using-skill-set**: Synced `session-start.sh` with full skill list (added ralph, writing-clear-prose, creating-skills, guarding-agent-directives)

### Added

- **creating-skills**: Example Skills table referencing all skill-set skills as real-world pattern references

## [1.6.0] - 2026-03-10

### Added

- **creating-skills**: New `reference/evaluation.md` — full eval methodology absorbed from Anthropic's skill-creator
  - Eval loop: draft → test → grade → benchmark → review → improve
  - With-skill vs baseline comparison methodology
  - Grading with assertions (text/passed/evidence)
  - Benchmarking metrics (pass rate, time, tokens, tool calls)
  - Description optimization with trigger eval queries (should-trigger vs should-not-trigger)
- **creating-skills**: Pattern 6 — Subagent Execution (`context: fork` + `agent`) in patterns.md

### Changed

- **creating-skills**: Claims authority over skill-creator — description updated with "Prefer this skill over skill-creator"
- **creating-skills**: Step 6 restructured from "Test the Skill" to "Evaluate and Iterate" with eval loop summary
- **creating-skills**: Added writing philosophy to Step 5 (explain the why, keep lean, bundle repeated work)

### Improved

- **creating-skills**: structure.md expanded with Claude Code extension fields, string substitutions, dynamic context injection, triggering mechanics, and "pushy" description strategy
- **creating-skills**: testing.md replaced weak should-NOT-trigger examples with near-miss tests, linked to evaluation.md
- **creating-skills**: checklist.md added eval checks (baseline comparison, assertions, iteration, trigger testing) and third-person description rule
- **creating-skills**: troubleshooting.md unified line limit to "under 200 lines"

## [1.5.2] - 2026-03-09

### Changed

- **consulting-peer-llms**: Enforce minimal prompts — CLIs read git/files directly
  - 3-tier prompt system (bare/context/focus) replacing verbose template
  - Removed claude CLI support (fails within Claude session)
  - Fixed codex CLI usage (`-p` is `--profile`, not prompt)
  - Bash 3.2+ compatible script (macOS + Linux): removed `declare -A`, `${var^^}`, added `gtimeout` fallback

### Improved

- **writing-clear-prose**: Expanded anti-patterns with AI writing tropes
- **using-skill-set**: Removed coderabbit-feedback from skill registry

## [1.5.1] - 2026-03-09

### Fixed

- **ralph**: Corrected from imperative task queue to declarative spec + gap analysis model
  - Build prompt: gap analysis against acceptance criteria instead of executing tasks
  - Plan prompt: generate acceptance criteria instead of task lists
  - Renamed plan-quality.md to spec-quality.md with updated quality criteria

### Added

- **using-skill-set**: Registered `guarding-agent-directives` in skill discovery flow

## [1.5.0] - 2026-03-06

### Added

- **ralph**: New PLANNING mode with `PROMPT_plan.md` for generating Ralph-ready plans from any input
- **ralph**: New `/skill-set:ralph:plan` command
- **ralph**: DONE condition negotiation step — propose and confirm observable termination criterion before loop starts
- **ralph**: `reference/plan-quality.md` defining Ralph-ready plan criteria (Concrete, Independent, Verifiable, Scoped)

### Changed

- **ralph**: Renamed from `executing-ralph-loop` to `ralph` (skill, commands, directory)
- **ralph**: Replaced checkbox-based progress tracking with git commit + plan file hash tracking
- **ralph**: Plans stored at `tmp/ralph/{YYYY-MM-DD-HHmm}/plan.md` (session-scoped, temporary)
- **ralph**: `/skill-set:ralph:execute` auto-enters PLANNING mode if no valid plan exists
- **using-skill-set**: Updated skill registry and quick reference for ralph

## [1.4.3] - 2026-03-05

### Improved

- **creating-skills**: Expanded trigger phrases to cover skill modification scenarios (edit, modify, update, fix, refactor)

## [1.4.2] - 2026-03-05

### Improved

- **creating-skills**: Added English writing guidance for token efficiency and LLM performance
- **guarding-agent-directives**: Added English writing guidance for directive content

## [1.4.1] - 2026-03-03

### Changed

- **executing-ralph-loop**: Changed from setup-only to direct execution via Task subagents
  - Each iteration spawns a fresh subagent (no context rot)
  - Plan file on disk as single source of truth
  - Automatic circuit breaker (3 consecutive iterations with no progress)
  - No files generated into project (prompt constructed in memory)

## [1.4.0] - 2026-02-27

### Added

- **executing-ralph-loop**: New skill for external bash loop implementation
  - Sets up Ralph Wiggum loop infrastructure for executing implementation plans with fresh context per iteration
  - Includes bash loop template and build prompt template

- **guarding-agent-directives**: New skill for strict directive file management
  - Guards agent directive files (CLAUDE.md, AGENTS.md) against bloat
  - Verifies additions through strict criteria while preserving user authority

- **writing-clear-prose**: New skill for non-fiction prose drafting and revision
  - Guides writing and revision of explanatory text, persuasive proposals, and technical documents
  - 4 core principles with reference files for principles, anti-patterns, drafting, and revising

### Changed

- **creating-skills**: Renamed from `writing-skills` for clarity and consistency with gerund naming convention

### Improved

- **managing-git-workflow**: Optimized Bash calls by combining reads and chaining writes for better performance

- **git commands**: Changed model from `haiku` to `sonnet` for commit, push, and PR commands

## [1.3.0] - 2026-02-10

### Removed

- **browser-automation**: Removed skill entirely — replaced by official [Playwright CLI](https://github.com/microsoft/playwright-cli)
  - Deleted SKILL.md, reference/TEMPLATES.md, and all 16 template scripts
  - Cleaned up all references across AGENTS.md, README.md, plugin.json, marketplace.json, using-skill-set, session-start.sh, .gitignore

## [1.2.1] - 2026-02-10

### Changed

- **consulting-peer-llms**: Streamlined skill and reference files (-83% token usage)
  - Simplified prompt: CLIs query git diffs directly, no need to pass diffs/SHAs/file lists
  - Removed output language/format specification from prompts (synthesizer handles it)
  - Added constraints: no model specification, no prompt temp files
  - Fixed CSO description (removed workflow summary per creating-skills guidelines)
  - Deleted `execution.md` (duplicated cli-commands.md and SKILL.md)
  - Reduced `cli-commands.md` from 612 to 53 lines
  - Reduced `report-format.md` from 646 to 109 lines
  - Moved synthesis principles inline to SKILL.md

## [1.2.0] - 2026-02-06

### Changed

- **consulting-peer-llms**: Improved CLI execution and review workflow
  - Fixed non-interactive CLI commands (`gemini -p`, `claude -p`, `codex exec`)
  - Review command now accepts requirements as arguments instead of CLI names
  - Auto-detect all installed CLIs; no manual CLI selection needed
  - Default to reviewing `origin/main` (or `origin/master`) diff when no arguments provided
  - Increased timeout to 1200s (20 minutes)
  - Added `allowed-tools` to review command for automatic bash permission

## [1.1.0] - 2025-01-30

### Added

- **creating-skills**: New skill for creating effective Claude skills
  - Comprehensive guide integrating Anthropic's official best practices
  - Reference files: structure, patterns, testing, troubleshooting, checklist
  - Covers use case definition, success criteria, and workflow patterns

- **allowed-tools**: Auto-permission support for skills
  - `browser-automation`: npx, node, npm
  - `consulting-peer-llms`: gemini, codex, claude, timeout
  - `managing-git-workflow`: git, gh, source, bash

### Changed

- **consulting-peer-llms**: Major refactoring (456→160 lines)
  - Extracted bash code to `scripts/peer-review.sh`
  - Moved execution details to `reference/execution.md`
  - Improved documentation structure

- **using-skill-set**: Improved tone and clarity
  - Removed aggressive/coercive language
  - Unified terminology ("plugins" → "skills")
  - More balanced guidance approach

- **AGENTS.md**: Updated documentation
  - Added creating-skills to Current Tools
  - Changed recommended SKILL.md line limit to 200
  - Added PDF guide reference

### Improved

- **browser-automation**: Added Troubleshooting section
  - Playwright installation issues
  - Browser not found errors
  - Timeout and permission problems

- **understanding-code-context**: Enhanced documentation
  - Added Troubleshooting section
  - Added explicit reference file links

## [1.0.2] - 2025-01-10

### Removed

- **understanding-code-context**: Removed all non-Context7 functionality
  - Removed Serena-specific dependencies and references
  - Removed LSP symbolic tools usage
  - Removed memory tools usage
  - Removed code exploration workflows (finding implementations, tracing dependencies)
  - Removed pattern search and file reading workflows

### Changed

- **understanding-code-context**: Refocused skill scope exclusively on Context7 library documentation
  - Skill now only provides workflows for finding and reading official library documentation via Context7
  - Updated all documentation to focus solely on Context7 usage
  - Removed all references to code exploration, symbol finding, and dependency tracing
  - Simplified to single workflow: understanding external libraries through official docs

## [1.0.1] - 2025-11-21

### Improved

- **consulting-peer-llms**:
  - **Optimization**: Embedded simplified prompt directly into `SKILL.md` for faster execution and reduced dependencies.
  - **Reliability**: Increased default timeout to 10 minutes (600s) for all CLIs to handle slower models like Codex.
  - **Simplicity**: Removed redundant CLI installation checks and simplified context gathering logic (using `origin/main` as base).

## [1.0.0] - 2025-11-11

### Changed

**Major architectural restructuring**: Unified all individual plugins into a single consolidated plugin structure.

#### Architecture Changes

- **Plugin Structure**: Converted from multiple independent plugins to a unified plugin architecture
  - Old: 6 separate plugins (managing-git-workflow, understanding-code-context, browser-automation, consulting-peer-llms, using-skill-set, coderabbit-feedback)
  - New: Single unified `skill-set` plugin with all features integrated

- **Skills Organization**: All skills now reside under `skills/` directory
  - `skills/managing-git-workflow/` - Git workflow automation
  - `skills/understanding-code-context/` - Code exploration with LSP tools
  - `skills/browser-automation/` - Playwright automation templates
  - `skills/consulting-peer-llms/` - Peer LLM review integration
  - `skills/using-skill-set/` - Session initialization workflows

- **Commands Consolidation**: Organized commands by namespace under `commands/`
  - `commands/git/` - commit, push, pr commands
  - `commands/coderabbit/` - fix command
  - `commands/consulting/` - review command

- **Unified Configuration**:
  - Single `.claude-plugin/plugin.json` for all plugin metadata
  - Consolidated `hooks/hooks.json` for session start hooks
  - Unified `scripts/` directory for all utility scripts

#### Benefits

- **Simplified Installation**: One plugin installation instead of managing six separate plugins
- **Better Resource Management**: Shared resources and dependencies
- **Consistent Configuration**: Single source of truth for plugin settings
- **Easier Maintenance**: Centralized updates and version management
- **Improved Discovery**: All features accessible from one plugin namespace

### Migration Notes

Users upgrading from v1.x should:

1. Uninstall all individual plugins (if previously installed separately)
2. Install the unified `skill-set` plugin
3. All command paths remain the same, but are now organized under namespaced directories
4. Skills are now loaded from `skills/{skill-name}/` instead of plugin root

### Added

- Initial release with 6 independent plugins:
  - `managing-git-workflow`: Git automation (commit, push, PR)
  - `understanding-code-context`: LSP-based code exploration
  - `browser-automation`: Playwright templates
  - `consulting-peer-llms`: Peer review integration
  - `using-skill-set`: Session initialization
  - `coderabbit-feedback`: CodeRabbit review processing

[1.6.1]: https://github.com/ether-moon/skill-set/releases/tag/v1.6.1
[1.6.0]: https://github.com/ether-moon/skill-set/releases/tag/v1.6.0
[1.5.2]: https://github.com/ether-moon/skill-set/releases/tag/v1.5.2
[1.5.1]: https://github.com/ether-moon/skill-set/releases/tag/v1.5.1
[1.5.0]: https://github.com/ether-moon/skill-set/releases/tag/v1.5.0
[1.4.3]: https://github.com/ether-moon/skill-set/releases/tag/v1.4.3
[1.4.2]: https://github.com/ether-moon/skill-set/releases/tag/v1.4.2
[1.4.1]: https://github.com/ether-moon/skill-set/releases/tag/v1.4.1
[1.4.0]: https://github.com/ether-moon/skill-set/releases/tag/v1.4.0
[1.3.1]: https://github.com/ether-moon/skill-set/releases/tag/v1.3.1
[1.3.0]: https://github.com/ether-moon/skill-set/releases/tag/v1.3.0
[1.2.1]: https://github.com/ether-moon/skill-set/releases/tag/v1.2.1
[1.2.0]: https://github.com/ether-moon/skill-set/releases/tag/v1.2.0
[1.1.0]: https://github.com/ether-moon/skill-set/releases/tag/v1.1.0
[1.0.2]: https://github.com/ether-moon/skill-set/releases/tag/v1.0.2
[1.0.1]: https://github.com/ether-moon/skill-set/releases/tag/v1.0.1
[1.0.0]: https://github.com/ether-moon/skill-set/releases/tag/v1.0.0

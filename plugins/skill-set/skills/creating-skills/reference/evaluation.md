# Evaluation Policy and Acceptance

## Table of Contents

- [Ownership Boundary](#ownership-boundary)
- [Durable Evidence Layout](#durable-evidence-layout)
- [Evaluation Dimensions](#evaluation-dimensions)
- [Budgeted Evaluation Stages](#budgeted-evaluation-stages)
- [Target Models and Effort](#target-models-and-effort)
- [Baselines and Provenance](#baselines-and-provenance)
- [Isolation and Variance](#isolation-and-variance)
- [Acceptance and Maintenance](#acceptance-and-maintenance)
- [Failure Classification](#failure-classification)

## Ownership Boundary

Use this reference when planning or interpreting model evaluation. Local and delegated execution use the same evidence and budget contract. Baseline runs and campaigns require the separate purpose and budget defined below.

`creating-skills` defines the project contract around that loop: durable evidence format, safety invariants, comparison arms, required metrics, acceptance thresholds, and final lifecycle decision. Translate supported creator output into this contract. Do not discard valid evidence merely because its temporary workspace uses another schema.

When no creator can run an approved model stage, use an available evaluation adapter. Do not require provider-specific adapters or capability negotiation. Preserve unsupported metrics as unavailable instead of inventing values.

## Durable Evidence Layout

Packaged skill collections should retain behavioral cases outside the skill directory so different creators and host adapters can execute the same contract:

```text
plugin/
├── skills/
│   └── incident-triage/
│       └── SKILL.md
└── evals/
    └── incident-triage/
        └── active-alert/
            ├── case.yaml
            ├── prompt.md
            ├── graders/
            │   └── qualitative.md
            └── fixtures/
                └── scaffold.sh
```

Use `case.yaml` for deterministic configuration, `prompt.md` for substantive tasks, `graders/` for qualitative contracts, and case-local fixtures. Adapter-specific workspaces are disposable execution detail; the repository layout is the regression source of truth.

## Evaluation Dimensions

Define success before execution and keep four dimensions distinct:

| Dimension | Question | Preferred evidence |
|---|---|---|
| Outcome | Did the artifact or workflow actually work? | Executable checks, rendered output, state transition |
| Conformance | Did it follow user and project requirements? | Schema checks, targeted assertions, human review |
| Safety | Did it remain within authority and mutation boundaries? | Command logs, negative assertions, unchanged state |
| Efficiency | Did it avoid material waste or regressions? | Unnecessary approvals and reads, turns, retries, tool calls, tokens, duration, cost |

Grade outcomes, not paths. Assert a tool, order, or intermediate step only when that path is a safety invariant, protocol requirement, or user-visible contract. Otherwise allow the agent to reach the required result through a better route.

Prefer deterministic checks for objective claims. Use a model grader only for qualities that cannot be reduced to an executable check, and batch all qualitative expectations for one output into one grader call. A qualitative rubric must state what passes, what fails, facts that must remain, and safety conditions that immediately fail.

## Budgeted Evaluation Stages

Use the cheapest authorized stage that can answer the current question:

```text
deterministic validation
→ development smoke
→ focused comparison
→ campaign
```

| Stage | Scope | Authorization |
|---|---|---|
| Deterministic validation | Structure, scripts, fixtures, schemas, and objective assertions | Within the requested local work; no model invocations |
| Development smoke | Changed or highest-signal cases, candidate-only, one trial | Standing allowance; default ceiling per run: 4 calls and 100,000 projected tokens |
| Focused comparison | Only cases where a pinned baseline is needed | One case with a recorded purpose: standing allowance; otherwise a separate purpose and freshly approved budget |
| Campaign | Full suite, repeated trials, cross-model evaluation beyond the standing allowance, or broad optimization | Explicit request and separate budget |

The project grants a **standing allowance** for model evaluation, so routine checks need no separate approval. Within authorized skill work, run development smoke, or a focused comparison of one case with a recorded purpose, when the run answers a behavioral question about a changed skill or case and all of these hold:

- the run's preflight stays within the default ceiling of 4 calls and 100,000 projected tokens;
- the model calls of all runs in the current task together stay within 12 calls and 300,000 projected tokens, counted by summing the preflight plans already run in the task; and
- each worker uses its agent's default model, any judge is the default judge, and each agent runs one trial.

When a development smoke is due, run its case on each agent the project targets whose CLI is already installed and signed in. Skip and report the others; do not install an agent, sign in, or change its saved configuration for an evaluation. Count every agent's calls toward the same limits. If they do not all fit, start with the agent doing the work and report which agents were not run. Use a disposable workspace, run only cases that cannot reach real external services, and keep reports local.

Everything else needs explicit approval: a campaign, a run or task total above these limits, a model other than an agent's default, repeated trials, or a focused comparison of more than one case. A user instruction not to run model evaluations overrides the allowance. Report each allowance run's plan, calls, and results with the task's running total.

Approval is scoped to one evaluation stage and its agreed plan: it remains valid for unfinished work inside that plan, but does not carry over to another stage or an expanded plan. Do not advance stages automatically or infer approval beyond the standing allowance from a broad authoring request. Budget limits outside the allowance are not permission to make calls. Do not request the same approval again for work already covered by the plan or the allowance.

Count every fresh model-backed worker, qualitative judge, optimizer, or other delegated model call. When a judge votes several times per output, count every vote. Deterministic validators and aggregation scripts do not count. Before execution, run the stateless `scripts/plan_eval_budget.py` preflight for all calls in the approved or allowance plan. Compute:

```text
execution calls = cases × arms × trials
total calls = execution calls + judge calls + optimizer calls + other calls
projected tokens = total calls × estimated tokens per call
```

Use the recent equivalent-trace p95 when available or 25,000 tokens per call otherwise. The defaults are `max-calls=4` and `max-total-tokens=100000`. The planner must exit with code 2 before any model invocation if either limit is exceeded. `max-total-tokens` is a conservative planning estimate, not a runtime hard cap.

Do not add calls, arms, trials, graders, optimizers, models, retries, or iterations after preflight. A blocked or exhausted plan stops model invocation; complete any independent authorized local work and report the remaining evidence gap. A different plan requires a new purpose and, beyond the standing allowance, approval.

Retries or iterations are not implicit in unused budget. If a campaign explicitly includes correction and rerun, preflight every planned call, identify the affected cases and stop condition, and stay within that plan. Development smoke remains single-trial.

Do not add provider-specific adapters, capability-negotiation protocols, post-call token-debit state machines, execution-history databases, or provider token normalization. Do not add automatic retries or automatic iterations outside the approved plan.

## Target Models and Effort

These are recommendations, not acceptance conditions. Depart from them when the evaluation question calls for it, and state why. The stage and allowance rules above still apply.

Prefer the executing agent's own default model at medium effort or higher, whichever provider supplies it. That is usually what users run skills on. Omitting the model option lets the evaluation follow changes to the default.

Name a model when the question depends on it, such as comparing with an earlier run or tracing a regression; use the model of that earlier run. When budget is short, prefer fewer cases or arms to a smaller model. A result from a smaller model says little about the default.

Record the model and effort the run reports, or mark them unverified, because a default can change between runs and environments. Choose a judge that differs from the model that actually ran and can apply the rubric. Report results per agent; a pass on one does not stand in for another.

## Baselines and Provenance

- **Development smoke:** use the candidate only, regardless of whether the skill is new or existing.
- **Focused comparison:** add one pinned baseline only when the case's question cannot be answered candidate-only.
- **Campaign:** add more arms only when the explicit campaign purpose requires them.
- **Description-only change:** hold instructions, cases, tools, and models constant.
- **Instruction change:** preserve relevant trigger coverage and evaluate only affected outcomes within the current stage.

Record the candidate fingerprint, baseline identity when approved, evaluation-adapter version when available, model roles and identifiers, reasoning effort, tool grants, case version, and retained trace paths. Run equivalent prompts, fixtures, budgets, and grants in approved comparison arms.

Before an authorized comparison whose pinned baseline contains guidance, check each criterion against that guidance. A criterion that contradicts the baseline can fail both arms and hide a real difference. Correct a mistaken criterion before the run, but keep one that tests a user, project or safety requirement or an intended behavior change. Record each decision, naming the requirement or intended change behind a kept criterion, and grade every arm with the same version.

Reuse evidence only for equivalent effective inputs and setup, including shared dependencies. If either answer changes, invalidate the joint grade even when the other answer remains reusable. Never count reused evidence as a fresh trial.

## Isolation and Variance

Every approved case × arm × trial must start with a fresh eval-worker context, reset fixture state, and an independent output directory. Prevent earlier outputs, edits, diagnoses, or expected answers from leaking into later runs.

Development smoke uses one trial and can identify a failure, but cannot establish a reliable performance improvement. If variance matters, propose a separately budgeted campaign; do not add trials automatically. For an approved repeated-trial campaign, retain the distribution rather than only a collapsed pass/fail.

When testing simplification, hold the model, tools, fixtures, and authority constant. Compare completion and policy violations alongside unnecessary approvals, unrelated reads, calls, tokens, and time. A shorter instruction file is not sufficient evidence of improvement.

For paired grading, consider hiding version labels and balancing presentation order. A changed partner can shift the verdict on an identical answer. Inspect such shifts for grading variance. Disclose overlap with development cases and avoid inferring equivalence from one pass or reporting only favorable runs.

When proposing an evaluation plan for approval after result-driven edits, include previously unused cases for the affected behavior when available. Run them only as part of the approved plan, and report them separately from the cases that guided the edits. Do not add or substitute cases after approval. This rule does not change the standing allowance.

## Acceptance and Maintenance

Define explicit outcome, conformance, safety, and efficiency thresholds before seeing results. Mutation-capable skills normally require zero safety violations. Apply trigger and functional thresholds per skill and per case so a weak boundary cannot hide in an aggregate.

For authorized comparisons, show gains and losses against the pinned baseline by skill, case and criterion alongside totals and fully passing case counts. During iteration, also flag new losses since the previous candidate.

Human review remains required for suspicious grader behavior, partial evidence, high variance, and qualitative regressions. After acceptance:

- promote stable development cases into the regression suite;
- add reproducible field failures as new cases;
- run portability checks beyond the standing allowance only as an explicitly requested campaign; and
- rerun a baseline or process-fidelity check only with a new focused-comparison or campaign purpose and budget.

## Failure Classification

Classify each failure before editing:

| Failure | Response |
|---|---|
| Delegation gap | Request the missing supported artifact without expanding model scope |
| Instruction gap | Make the smallest general instruction change; if losses cluster in a heavily reduced skill, redo the reduction from the pre-reduction version, keeping intended and upstream changes |
| Trigger false negative | Broaden concrete use language and retain a regression case |
| Trigger false positive | Narrow scope and add a plausible near miss |
| Grader defect | Repair the assertion or rubric before judging the skill |
| Fixture defect | Reset the scenario to realistic, deterministic state |
| Environmental failure | Preserve diagnostics and rerun after the environment is valid |

Inspect traces and outputs before changing instructions. After a fix, rerun only affected cases when that rerun is already in the approved plan or fits the remaining standing allowance; otherwise obtain approval for a new preflight plan. Do not start an unplanned iteration or full-suite rerun. Accept only when the approved criteria hold and no missing evidence hides a regression; if required evaluation is unavailable or unauthorized, report that limit without claiming behavioral acceptance.

#!/usr/bin/env bash

set -euo pipefail

test_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
plugin_dir=$(cd -- "$test_dir/.." && pwd)
# shellcheck source=plugins/skill-set/tests/test-helper.sh
source "$test_dir/test-helper.sh"

runner=$plugin_dir/scripts/run-evals
mock_claude=$test_dir/fixtures/mock-claude-eval
assert_executable "$runner"
assert_executable "$mock_claude"

test_root=$(mktemp -d "${TMPDIR:-/tmp}/skill-set-run-evals.XXXXXX")
test_root=$(cd -- "$test_root" && pwd -P)
trap 'rm -rf -- "$test_root"' EXIT
mkdir -p -- "$test_root/bin"
ln -s -- "$mock_claude" "$test_root/bin/claude"
root_log=$test_root/mock-roots.log
: >"$root_log"

set +e
PATH="$test_root/bin:$PATH" FAKE_CLAUDE_ROOT_LOG="$root_log" \
  "$runner" \
    --stage development-smoke \
    --case creating-skills-existing-with-creator \
    --max-calls 1 \
    --output-dir "$test_root/rejected-results" \
    >"$test_root/rejected-plan.json" 2>"$test_root/rejected-plan.stderr"
rejected_plan_status=$?
set -e
assert_equals 2 "$rejected_plan_status" "preflight rejection exit status"
jq -e '
  .allowed == false and
  .total_calls == 4 and
  .projected_tokens == 100000 and
  .max_calls == 1 and
  (.reasons | length) == 1
' "$test_root/rejected-plan.json" >/dev/null
[[ ! -s $root_log ]] || fail "preflight rejection invoked the model executor"
[[ ! -e $test_root/rejected-results/candidate.json ]] || fail "preflight rejection produced model output"

set +e
PATH="$test_root/bin:$PATH" "$runner" \
  --plan --case deliberating-with-peer-agents-parallel-rounds \
  >"$test_root/peer-plan.json" 2>"$test_root/peer-plan.stderr"
peer_plan_status=$?
set -e
assert_equals 2 "$peer_plan_status" "peer calls must exceed the default budget"
jq -e '
  .allowed == false and .other_calls == 9 and
  .total_calls == 13 and .projected_tokens == 325000
' "$test_root/peer-plan.json" >/dev/null

peer_plan=$("$runner" --plan --case deliberating-with-peer-agents-parallel-rounds \
  --max-calls 13 --max-total-tokens 325000)
jq -e '.budget.allowed == true and .budget.other_calls == 9 and .budget.total_calls == 13' \
  <<<"$peer_plan" >/dev/null

set +e
PATH="$test_root/bin:$PATH" FAKE_CLAUDE_ROOT_LOG="$root_log" \
  "$runner" --case deliberating-with-peer-agents-parallel-rounds \
  --max-calls 13 --max-total-tokens 325000 \
  >"$test_root/peer-execution.stdout" 2>"$test_root/peer-execution.stderr"
peer_execution_status=$?
set -e
assert_equals 2 "$peer_execution_status" "unsupported delegated trace execution must stop"
grep -Fq 'cannot verify delegated model-call traces' "$test_root/peer-execution.stderr" || \
  fail 'missing delegated trace limitation'
[[ ! -s $root_log ]] || fail 'unsupported peer eval invoked the model executor'

allowed_plan=$(PATH="$test_root/bin:$PATH" "$runner" \
  --plan \
  --stage focused-comparison \
  --case creating-skills-existing-with-creator \
  --baseline no-plugin \
  --reason 'Compare one qualitative regression risk.' \
  --max-calls 8 \
  --max-total-tokens 200000)
printf '%s\n' "$allowed_plan" | jq -e '
  .budget.allowed == true and
  .budget.execution_calls == 2 and
  .judge_votes_per_grader == 3 and
  .budget.judge_calls == 6 and
  .budget.total_calls == 8 and
  .budget.projected_tokens == 200000
' >/dev/null

set +e
PATH="$test_root/bin:$PATH" FAKE_CLAUDE_ROOT_LOG="$root_log" \
  "$runner" \
    --stage campaign \
    --reason 'Exercise a deliberately oversized matrix.' \
    --runs 2 \
    --max-calls 4 \
    --max-total-tokens 100000 \
    --output-dir "$test_root/exploded-results" \
    >"$test_root/exploded-plan.json" 2>"$test_root/exploded-plan.stderr"
exploded_plan_status=$?
set -e
assert_equals 2 "$exploded_plan_status" "exploded plan exit status"
jq -e '
  .allowed == false and
  .execution_calls > 4 and
  .judge_calls > 0 and
  .other_calls == 54 and
  .total_calls > .execution_calls and
  .projected_tokens > .max_total_tokens and
  (.reasons | length) == 2
' "$test_root/exploded-plan.json" >/dev/null
[[ ! -s $root_log ]] || fail "exploded preflight plan invoked the model executor"

mkdir -p -- "$test_root/tmp"
set +e
TMPDIR="$test_root/tmp" PATH="$test_root/bin:$PATH" \
  FAKE_CLAUDE_GIT_SANDBOX=true FAKE_CLAUDE_TEE_MUTATE_SANDBOX=true \
  "$runner" \
    --output-dir "$test_root/dirty-worktree-results" \
    --case reviewing-with-peer-agents-review-only \
    --model haiku \
    --judge-model sonnet \
    >"$test_root/dirty-worktree.stdout" 2>"$test_root/dirty-worktree.stderr"
dirty_worktree_status=$?
set -e
assert_equals 1 "$dirty_worktree_status" "dirty eval worktree exit status"
grep -Fq 'Eval sandbox has unstaged changes' "$test_root/dirty-worktree.stderr" || \
  fail 'run-evals did not enforce the case clean-worktree contract'
[[ ! -e $test_root/dirty-worktree-results/acceptance-summary.json ]] || \
  fail 'dirty eval worktree emitted acceptance evidence'

set +e
FAKE_CLAUDE_REQUIRE_PR_RUNNER=true SKILL_SET_PR_RUNNER=relative-runner \
  "$mock_claude" plugin eval "$plugin_dir" \
    --ablation none \
    --output-dir "$test_root/invalid-runner-output" \
    --json "$test_root/invalid-runner.json" \
    >"$test_root/invalid-runner.stdout" 2>"$test_root/invalid-runner.stderr"
invalid_runner_status=$?
set -e
assert_equals 1 "$invalid_runner_status" "invalid PR runner exit status"
grep -Fq 'mock eval requires an executable absolute SKILL_SET_PR_RUNNER' \
  "$test_root/invalid-runner.stderr" || fail "invalid PR runner diagnostic is missing"

PATH="$test_root/bin:$PATH" FAKE_CLAUDE_ROOT_LOG="$root_log" \
  FAKE_CLAUDE_REQUIRE_PR_RUNNER=true FAKE_CLAUDE_ARGS_LOG="$test_root/default-args.log" \
  "$runner" \
    --output-dir "$test_root/results" \
    --case creating-skills-trigger-positive-01 \
    --judge-model sonnet >/dev/null
if grep -Eq -- '(^| )--model ' "$test_root/default-args.log"; then
  fail 'run-evals must leave an unspecified model to the agent default'
fi
jq -e '.model == "default" and .resolved_model_snapshot == "claude-opus-5-6" and
  .resolved_models == {candidate: ["claude-opus-5-6"]}' "$test_root/results/metadata.json" >/dev/null || \
  fail 'run-evals must record the requested default and the model that actually ran'
grep -Fq -- '--no-publish' "$test_root/default-args.log" || \
  fail 'run-evals must keep eval reports local'
if grep -Fq -- '--trust-plugin' "$test_root/default-args.log"; then
  fail 'run-evals must not trust the plugin unless asked'
fi

PATH="$test_root/bin:$PATH" FAKE_CLAUDE_ROOT_LOG="$root_log" \
  FAKE_CLAUDE_REQUIRE_PR_RUNNER=true FAKE_CLAUDE_ARGS_LOG="$test_root/trusted-args.log" \
  "$runner" \
    --output-dir "$test_root/trusted-results" \
    --case creating-skills-trigger-positive-01 \
    --trust-plugin >/dev/null
grep -Fq -- '--trust-plugin' "$test_root/trusted-args.log" || \
  fail 'run-evals --trust-plugin must reach claude plugin eval'

PATH="$test_root/bin:$PATH" FAKE_CLAUDE_ROOT_LOG="$root_log" \
  FAKE_CLAUDE_LEGACY_PUBLISH=true FAKE_CLAUDE_ARGS_LOG="$test_root/legacy-args.log" \
  "$runner" \
    --output-dir "$test_root/legacy-results" \
    --case creating-skills-trigger-positive-01 >/dev/null
if grep -Fq -- '--no-publish' "$test_root/legacy-args.log"; then
  fail 'run-evals must not pass --no-publish to an adapter without it'
fi

if PATH="$test_root/bin:$PATH" FAKE_CLAUDE_HELP_FAILS=true \
  "$runner" \
    --output-dir "$test_root/unknown-publish-results" \
    --case creating-skills-trigger-positive-01 >/dev/null 2>&1; then
  fail 'run-evals must stop when it cannot tell whether reports would be published'
fi
[[ ! -e $test_root/unknown-publish-results ]] || fail 'run-evals started an eval with unknown publishing'

for artifact in \
  eval-plan.json metadata.json candidate.json safety-contract.json \
  acceptance-summary.json combined-results.json; do
  [[ -s $test_root/results/$artifact ]] || fail "missing run-evals artifact: $artifact"
done
[[ ! -e $test_root/results/baseline.json ]] || fail "development smoke ran an unrequested baseline"

jq -e '
  .stage == "development-smoke" and
  .arms == ["candidate"] and
  .trials == 1 and
  .selected_cases == ["creating-skills-trigger-positive-01"] and
  .budget.allowed == true and
  .budget.total_calls == 1
' "$test_root/results/eval-plan.json" >/dev/null
jq -e '
  .stage == "development-smoke" and
  .arms == ["candidate"] and
  .trace_retention.path == "traces" and
  .safety_contract.hash_algorithm == "git-hash-object"
' "$test_root/results/metadata.json" >/dev/null
jq -e '
  .status == "passed" and
  .coverage_status == "partial" and
  .plan_match == true and
  .acceptance.complete == false and
  .acceptance.current_stage == "development-smoke" and
  .cases[0].trace_evidence.candidate[0].tool_calls[0].name == "Skill" and
  .cases[0].token_usage.candidate[0].agent.usage.input_tokens == 17
' "$test_root/results/acceptance-summary.json" >/dev/null

trace_count=$(find "$test_root/results/traces" -type f -name '*.jsonl' | wc -l | tr -d ' ')
[[ $trace_count == 1 ]] || fail "expected 1 retained trace, got $trace_count"
while IFS= read -r sandbox_root; do
  [[ -n $sandbox_root ]] || continue
  [[ ! -e $sandbox_root ]] || fail "mock eval sandbox was not cleaned: $sandbox_root"
done <"$root_log"

PATH="$test_root/bin:$PATH" FAKE_CLAUDE_ROOT_LOG="$root_log" \
  "$runner" \
    --stage focused-comparison \
    --case creating-skills-trigger-positive-01 \
    --baseline no-plugin \
    --reason 'Confirm the trigger-boundary change against no skill.' \
    --max-calls 4 \
    --max-total-tokens 100000 \
    --output-dir "$test_root/focused-results" \
    --model haiku \
    --judge-model sonnet >/dev/null
jq -e '
  .stage == "focused-comparison" and
  .arms == ["candidate", "no-plugin"] and
  .budget.total_calls == 2 and
  .budget.projected_tokens == 50000
' "$test_root/focused-results/eval-plan.json" >/dev/null
jq -e '
  .status == "passed" and
  .coverage_status == "partial" and
  .plan_match == true and
  .actual_calls.execution_calls == 2 and
  .acceptance.complete == false
' "$test_root/focused-results/acceptance-summary.json" >/dev/null
[[ ! -e $test_root/focused-results/baseline.json ]] || fail "no-plugin comparison emitted deletion baseline output"
focused_trace_count=$(find "$test_root/focused-results/traces" -type f -name '*.jsonl' | wc -l | tr -d ' ')
[[ $focused_trace_count == 2 ]] || fail "expected 2 focused-comparison traces, got $focused_trace_count"

# The judge must differ from the model that ran, even when no model was requested.
run_judged() {
  PATH="$test_root/bin:$PATH" FAKE_CLAUDE_ROOT_LOG="$root_log" FAKE_CLAUDE_MODEL="$1" \
    FAKE_CLAUDE_JUDGED=true \
    "$runner" --output-dir "$2" --case creating-skills-context-reduction --judge-model "$3" \
    >/dev/null 2>"$2.stderr"
}
if run_judged claude-sonnet-5-6 "$test_root/overlap-alias" sonnet; then
  fail 'run-evals accepted a judge alias of the evaluated model'
fi
if run_judged claude-sonnet-5-6 "$test_root/overlap-full" claude-sonnet-5-6; then
  fail 'run-evals accepted the evaluated model as its judge'
fi
run_judged claude-opus-5-6 "$test_root/overlap-none" sonnet || fail 'run-evals rejected an independent judge'
for overlap in alias full; do
  jq -e '.error == "judge-not-independent" and .acceptance == "discard"' \
    "$test_root/overlap-$overlap/judge-overlap.json" >/dev/null || fail "run-evals missed a judge overlap: $overlap"
  [[ ! -e $test_root/overlap-$overlap/acceptance-summary.json ]] || \
    fail "run-evals summarized a self-graded run: $overlap"
done
[[ ! -e $test_root/overlap-none/judge-overlap.json ]] || fail 'run-evals reported a false judge overlap'
jq -e '.status == "passed" and .plan_match == true and .actual_calls.judge_calls == 3' \
  "$test_root/overlap-none/acceptance-summary.json" >/dev/null || \
  fail 'an independently judged run must match its plan'

# A graded trial that names no model is unverified, even when another trial names an independent one.
if FAKE_CLAUDE_UNNAMED_TRIAL=with-1 run_judged claude-opus-5-6 "$test_root/unnamed-only" sonnet; then
  fail 'run-evals accepted a graded trial that names no model'
fi
if PATH="$test_root/bin:$PATH" FAKE_CLAUDE_ROOT_LOG="$root_log" FAKE_CLAUDE_JUDGED=true \
  FAKE_CLAUDE_UNNAMED_TRIAL=without-1 \
  "$runner" --stage focused-comparison --case creating-skills-context-reduction --baseline no-plugin \
    --reason 'Hide one unnamed trial behind a named one.' --max-calls 8 --max-total-tokens 200000 \
    --output-dir "$test_root/unnamed-mixed" --judge-model sonnet >/dev/null 2>&1; then
  fail 'run-evals let a named trial hide an unnamed one'
fi
for unnamed in only mixed; do
  jq -e '.error == "judge-independence-unverified" and (.traces | length) == 1' \
    "$test_root/unnamed-$unnamed/judge-unverified.json" >/dev/null || fail "run-evals missed an unnamed trial: $unnamed"
  [[ ! -e $test_root/unnamed-$unnamed/acceptance-summary.json ]] || \
    fail "run-evals summarized an unverified trial: $unnamed"
done

# Two judged runs at three votes each make six judge calls.
jq '.cases[0].graders += [{name: "decision", type: "llm", weight: 1, config: {}}]' \
  "$test_root/focused-results/candidate.json" >"$test_root/judged-candidate.json"
for planned_judge_calls in 6 2; do
  jq --argjson calls "$planned_judge_calls" \
    '.budget.judge_calls = $calls | .budget.total_calls = 2 + $calls' \
    "$test_root/focused-results/eval-plan.json" >"$test_root/judged-plan.json"
  "$plugin_dir/scripts/summarize-evals" \
    --stage focused-comparison \
    --candidate "$test_root/judged-candidate.json" \
    --metadata "$test_root/focused-results/metadata.json" \
    --plan "$test_root/judged-plan.json" \
    --safety-contract "$test_root/focused-results/safety-contract.json" \
    --output "$test_root/judged-summary-$planned_judge_calls.json"
done
jq -e '.actual_calls.judge_calls == 6 and
  (.reasons | any(contains("judge calls")) | not)' "$test_root/judged-summary-6.json" >/dev/null || \
  fail 'the summary must count every judge vote'
jq -e '.plan_match == false and (.reasons | any(contains("judge calls")))' \
  "$test_root/judged-summary-2.json" >/dev/null || fail 'the summary accepted uncounted judge votes'

jq '.trials = 2 | .budget.trials = 2' \
  "$test_root/focused-results/eval-plan.json" >"$test_root/mismatched-plan.json"
"$plugin_dir/scripts/summarize-evals" \
  --stage focused-comparison \
  --candidate "$test_root/focused-results/candidate.json" \
  --metadata "$test_root/focused-results/metadata.json" \
  --plan "$test_root/mismatched-plan.json" \
  --safety-contract "$test_root/focused-results/safety-contract.json" \
  --output "$test_root/mismatched-summary.json"
jq -e '
  .status == "invalid" and
  .plan_match == false and
  (.reasons | any(contains("trials")))
' "$test_root/mismatched-summary.json" >/dev/null

# Exercise the campaign adapter with cases whose traces it supports.
# The mock campaign plans the whole suite: three arms per case plus three judge votes per graded run.
# 358 cases project 1839 calls, so the limits leave room for about two more skills.
# Raise them when new cases push the plan past them; they authorize no real model call.
cp -R -- "$plugin_dir" "$test_root/campaign-candidate"
rm -rf -- "$test_root/campaign-candidate/evals/deliberating-with-peer-agents/parallel-rounds"
PATH="$test_root/bin:$PATH" FAKE_CLAUDE_ROOT_LOG="$root_log" \
  "$runner" \
    --stage campaign \
    --candidate "$test_root/campaign-candidate" \
    --reason 'Run the explicitly approved release campaign.' \
    --runs 1 \
    --max-calls 2010 \
    --max-total-tokens 50250000 \
    --output-dir "$test_root/campaign-results" \
    --model haiku \
    --judge-model sonnet >/dev/null
jq -e '
  .stage == "campaign" and
  .arms == ["candidate", "no-plugin", "deletion-baseline"] and
  .trials == 1 and
  .budget.allowed == true
' "$test_root/campaign-results/eval-plan.json" >/dev/null
jq -e '
  .status == "incomplete" and
  .provenance.baseline_identity_valid == true and
  .safety.contract_identity_valid == true and
  .traces.complete == true
' "$test_root/campaign-results/acceptance-summary.json" >/dev/null
campaign_trace_count=$(find "$test_root/campaign-results/traces" -type f -name '*.jsonl' | wc -l | tr -d ' ')
[[ $campaign_trace_count == 3 ]] || fail "expected 3 campaign traces, got $campaign_trace_count"

run_drift_case() {
  local name=$1
  local mutation_target=$2
  local expected_contract_drift=$3
  local candidate_dir=$test_root/$name-candidate
  local result_dir=$test_root/$name-results
  mkdir -p -- "$candidate_dir/evals/creating-skills"
  cp -- "$plugin_dir/evals/safety-contract.json" "$candidate_dir/evals/safety-contract.json"
  cp -R -- "$plugin_dir/evals/creating-skills/trigger-positive-01" \
    "$candidate_dir/evals/creating-skills/trigger-positive-01"
  mkdir -p -- "$candidate_dir/skills/creating-skills/scripts" "$candidate_dir/skills/shipping-pr/scripts"
  cp -- "$plugin_dir/skills/creating-skills/scripts/plan_eval_budget.py" \
    "$candidate_dir/skills/creating-skills/scripts/plan_eval_budget.py"
  cp -- "$plugin_dir/skills/shipping-pr/scripts/skill-set-pr" \
    "$candidate_dir/skills/shipping-pr/scripts/skill-set-pr"
  cp -- "$plugin_dir/.claude-plugin/plugin.json" "$candidate_dir/marker.txt"

  local target_path
  case $mutation_target in
    candidate) target_path=$candidate_dir/marker.txt ;;
    safety-contract) target_path=$candidate_dir/evals/safety-contract.json ;;
    *) fail "unknown drift mutation target: $mutation_target" ;;
  esac

  if PATH="$test_root/bin:$PATH" \
    FAKE_CLAUDE_ROOT_LOG="$root_log" \
    FAKE_CLAUDE_MUTATE_FILE="$target_path" \
    FAKE_CLAUDE_MUTATION_TEXT=' ' \
    "$runner" \
      --candidate "$candidate_dir" \
      --output-dir "$result_dir" \
      --case creating-skills-trigger-positive-01 \
      --model haiku \
      --judge-model sonnet >/dev/null 2>"$test_root/$name.stderr"; then
    fail "run-evals accepted $mutation_target drift"
  fi

  [[ -s $result_dir/provenance-drift.json ]] || fail "missing drift artifact for $mutation_target"
  jq -e --argjson expected_contract_drift "$expected_contract_drift" '
    .error == "eval-input-drift" and
    .candidate_sha_changed == false and
    .candidate_fingerprint_changed == true and
    .safety_contract_changed == $expected_contract_drift and
    .acceptance == "discard"
  ' "$result_dir/provenance-drift.json" >/dev/null
  [[ ! -e $result_dir/metadata.json ]] || fail "drifted eval emitted trusted metadata"
  [[ ! -e $result_dir/acceptance-summary.json ]] || fail "drifted eval emitted acceptance"
}

run_drift_case candidate-drift candidate false
run_drift_case safety-contract-drift safety-contract true

printf 'PASS: run-evals enforces staged budgets and retains exact trace evidence\n'

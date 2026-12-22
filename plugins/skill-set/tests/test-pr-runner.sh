#!/usr/bin/env bash

# Usage: test-pr-runner.sh [case-name]
#
# Every case builds its own repository and mock GitHub state, so cases run in
# parallel, each in its own process. Without an argument this script lists the
# cases, runs them all, and then checks the related contracts. With a case name
# it runs only that case. TEST_JOBS overrides the number of parallel cases.

set -euo pipefail

test_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
plugin_dir=$(cd -- "$test_dir/.." && pwd)
runner=$plugin_dir/bin/skill-set-pr
bash_bin=/bin/bash
# shellcheck source=plugins/skill-set/tests/test-helper.sh
source "$test_dir/test-helper.sh"

tmp_root=$(mktemp -d "${TMPDIR:-/tmp}/skill-set-pr-test.XXXXXX")
trap 'rm -rf "$tmp_root"' EXIT
trap 'printf "FAIL: unexpected command failure at test-pr-runner.sh:%s (case: %s)\n" "$LINENO" "${case_name:-none}" >&2' ERR

selected_case=${1:-}
case_name=
case_names=()

assert_executable "$runner"

# Guards every case block: true only for the selected case. When no case is
# selected, it records the name for the parallel run instead.
begin_case() {
  if [[ -z $selected_case ]]; then
    case_names+=("$1")
    return 1
  fi
  [[ $1 == "$selected_case" ]] || return 1
  case_name=$1
}

# Every case starts from the same repository and mock commands, so the parallel
# run builds them once and each case copies them.
make_template() {
  export PR_RUNNER_TEMPLATE=$tmp_root/template
  local repo=$PR_RUNNER_TEMPLATE/repo mock_bin=$PR_RUNNER_TEMPLATE/mock-bin
  mkdir -p "$repo" "$mock_bin" "$PR_RUNNER_TEMPLATE/mock-state"
  git -C "$repo" init -q
  git -C "$repo" config user.email test@example.com
  git -C "$repo" config user.name Test
  printf 'fixture\n' >"$repo/fixture.txt"
  git -C "$repo" add fixture.txt
  git -C "$repo" commit -qm fixture
  git -C "$repo" remote add origin https://example.test/owner/repo.git
  cp "$test_dir/fixtures/mock-gh-pr" "$mock_bin/gh"
  cp "$test_dir/fixtures/mock-gh-pr" "$mock_bin/skill-set-git"
  chmod +x "$mock_bin/gh" "$mock_bin/skill-set-git"
}

make_fixture() {
  unset resolution_worktree
  case_dir=$tmp_root/$case_name
  repo=$case_dir/repo
  mock_bin=$case_dir/mock-bin
  [[ -n ${PR_RUNNER_TEMPLATE:-} ]] || make_template
  cp -R "$PR_RUNNER_TEMPLATE" "$case_dir"
  head_sha=$(git -C "$repo" rev-parse HEAD)
  new_sha=1111111111111111111111111111111111111111

  export MOCK_GH_SCENARIO=pass
  export MOCK_GH_HEAD=$head_sha
  export MOCK_GH_NEW_HEAD=$new_sha
  export MOCK_GH_BASE_SHA=$head_sha
  export MOCK_GH_BASE_BRANCH=main
  export MOCK_GH_HEAD_REPO=owner/repo
  export MOCK_GH_HEAD_BRANCH=feature
  export MOCK_GH_HOST=example.test
  export MOCK_GH_DIR=$case_dir/mock-state
  export MOCK_GH_LOG=$case_dir/gh.log
  export MOCK_GH_HEAD_FILE=$MOCK_GH_DIR/remote-head
  printf '%s\n' "$head_sha" >"$MOCK_GH_HEAD_FILE"
  : >"$MOCK_GH_LOG"

  export SKILL_SET_GIT_RUNNER=$mock_bin/skill-set-git
  test_path=$mock_bin:$PATH
}

run_ok() {
  local output stderr_file=$case_dir/run-ok.stderr
  if ! output=$(cd "$repo" && PATH=$test_path "$bash_bin" "$runner" "$@" 2>"$stderr_file"); then
    command cat "$stderr_file" >&2
    fail "expected command to succeed: $*"
  fi
  [[ ! -s $stderr_file ]] || { command cat "$stderr_file" >&2; fail "success wrote to stderr: $*"; }
  jq -e '.ok == true' >/dev/null <<<"$output"
  printf '%s\n' "$output"
}

run_fail() {
  local stdout_file=$case_dir/stdout.json
  local stderr_file=$case_dir/stderr.json
  if (cd "$repo" && PATH=$test_path "$bash_bin" "$runner" "$@") >"$stdout_file" 2>"$stderr_file"; then
    command cat "$stdout_file" >&2
    command cat "$stderr_file" >&2
    fail "expected command to fail: $*"
    return 1
  fi
  [[ ! -s "$stdout_file" ]] || fail "failure wrote to stdout: $*"
  jq -e '.ok == false and (.error.code | length > 0) and (.error.message | length > 0) and (.error.recovery | length > 0)' \
    "$stderr_file" >/dev/null
  cat "$stderr_file"
}

init_case() {
  run_ok init --pr 17 --repo owner/repo --ci-timeout-seconds 30 \
    --review-timeout-seconds 30 --now 100 "$@"
}

snapshot_case() {
  local state
  state=$(<"$repo/.git/skill-set/shipping-pr/17.json")
  [[ $state =~ \"run_id\":\"([^\"]+)\" ]] || fail "shipping state has no run_id"
  run_ok snapshot --pr 17 --expected-run-id "${BASH_REMATCH[1]}" --now "${1:-101}"
}

start_resolution() {
  local run_id=$1
  shift
  local target=${resolution_worktree:-$repo}
  local branch
  branch=$(git -C "$target" branch --show-current)
  run_ok transition --pr 17 --from blocked --to resolving --expected-run-id "$run_id" \
    --increment-cycle --worktree "$target" --resolver-branch "$branch" --remote origin \
    --remote-branch feature --expected-remote-sha "$head_sha" --base-sha "$head_sha" \
    --base-branch main --workspace-mode current "$@"
}

write_single_result() {
  local path=$1
  local agent=$2
  local result=$3
  local input_head=$4
  local output_head=$5
  local processed_review_body_keys=${6:-}
  if [[ -n $processed_review_body_keys ]]; then
    jq -cn --arg agent "$agent" --arg result "$result" --arg input "$input_head" \
      --arg output "$output_head" --argjson processed "$processed_review_body_keys" \
      '{results:[{agent:$agent,result:$result,input_head:$input,output_head:$output,
        processed_review_body_keys:$processed}]}' >"$path"
  else
    jq -cn --arg agent "$agent" --arg result "$result" --arg input "$input_head" \
      --arg output "$output_head" \
      '{results:[{agent:$agent,result:$result,input_head:$input,output_head:$output}]}' >"$path"
  fi
}

publish_single_result() {
  local run_id=$1
  local expected_head=$2
  local local_head=$3
  local results_file=$4
  shift 4
  run_ok publish --pr 17 --expected-run-id "$run_id" --expected-head-sha "$expected_head" \
    --expected-local-head-sha "$local_head" --results-file "$results_file" "$@"
}

count_log() {
  local pattern=$1
  { grep -E "$pattern" "$MOCK_GH_LOG" || true; } | wc -l | tr -d ' '
}

write_status_check() {
  local execution=$1 state=$2
  jq -cn --arg execution "$execution" --arg state "$state" '[
    {name:"verify",workflow:"",link:("https://example.test/build/" + $execution),state:$state,
      bucket:(if $state == "SUCCESS" then "pass" elif $state == "PENDING" then "pending" else "fail" end)}
  ]' >"$MOCK_GH_DIR/checks.json"
}

write_status_history() {
  jq -cn --arg head "$head_sha" '[
    {context:"verify",target_url:"https://example.test/build/B",state:"success",id:4},
    {context:"verify",target_url:"https://example.test/build/B",state:"pending",id:3},
    {context:"verify",target_url:"https://example.test/build/A",state:"success",id:2},
    {context:"verify",target_url:"https://example.test/build/A",state:"pending",id:1}
  ] | map(. + {url:("https://api.example.test/repos/owner/repo/statuses/" + $head)})' \
    >"$MOCK_GH_DIR/history-1.json"
}

if begin_case superseded-status-success; then
  make_fixture
  write_status_check A PENDING
  init_case >/dev/null
  assert_equals polling "$(snapshot_case 101 | jq -r .status)" "execution A starts pending"
  write_status_history
  write_status_check B SUCCESS
  superseded_success=$(snapshot_case 102)
  assert_equals clean "$(jq -r .status <<<"$superseded_success")" "exact historical success discharges superseded execution A"
fi

# Commit-status history must never discharge an unconfirmed or different execution.
for history_case in failure pending error unknown empty context url null-url; do
  begin_case "status-history-$history_case" || continue
  make_fixture
  write_status_check A PENDING
  init_case >/dev/null
  snapshot_case 101 >/dev/null
  assert_equals 0 "$(count_log '/statuses\?')" "no history query before disappearance"
  write_status_history
  case "$history_case" in
    failure|pending|error|unknown) filter=".[2].state = \"$history_case\" | .[3].state = \"success\"" ;;
    empty) filter='[]' ;;
    context) filter='map(.context = "other")' ;;
    url) filter='map(.target_url = "https://example.test/build/other")' ;;
    null-url) filter='map(.target_url = null)' ;;
  esac
  jq "$filter" "$MOCK_GH_DIR/history-1.json" >"$case_dir/history.json"
  mv "$case_dir/history.json" "$MOCK_GH_DIR/history-1.json"
  write_status_check B SUCCESS
  for tick in 102 103; do
    result=$(snapshot_case "$tick")
    jq -e '.status == "polling" and .checks.pending == 1 and
      (.check_details | any(.state == "MISSING" and .link == "https://example.test/build/A"))' <<<"$result" >/dev/null
  done
  assert_equals 0 "$(count_log 'reviews\(first:100')" "unconfirmed history prevents review sweep"
  # The marker must survive MISSING snapshots and permit later exact proof.
  write_status_history
  assert_equals clean "$(snapshot_case 104 | jq -r .status)" "later exact success recovers $history_case"
done

for required_only in true false; do
  for replacement in PENDING FAILURE ERROR; do
    begin_case "status-replacement-$required_only-$replacement" || continue
    make_fixture
    write_status_check A PENDING
    init_case --required-only "$required_only" >/dev/null
    snapshot_case 101 >/dev/null
    write_status_history
    write_status_check B "$replacement"
    result=$(snapshot_case 102)
    expected=blocked
    [[ $replacement != PENDING ]] || expected=polling
    assert_equals "$expected" "$(jq -r .status <<<"$result")" "replacement execution gates independently"
    jq -e 'all(.check_details[]; .state != "MISSING")' <<<"$result" >/dev/null
  done
done

for kind in check-run empty-workflow-check-run ambiguous unknown; do
  begin_case "status-history-kind-$kind" || continue
  make_fixture
  write_status_check A PENDING
  case "$kind" in
    check-run)
      jq '.[0].workflow = "CI"' "$MOCK_GH_DIR/checks.json" >"$case_dir/checks.json"
      mv "$case_dir/checks.json" "$MOCK_GH_DIR/checks.json" ;;
    empty-workflow-check-run)
      printf '%s\n' '[{"__typename":"CheckRun","name":"verify","detailsUrl":"https://example.test/build/A","status":"PENDING"}]' >"$MOCK_GH_DIR/rollup.json" ;;
    ambiguous)
      printf '%s\n' '[{"__typename":"CheckRun","name":"verify","detailsUrl":"https://example.test/build/A","status":"PENDING"},{"__typename":"StatusContext","context":"verify","targetUrl":"https://example.test/build/A","state":"PENDING"}]' >"$MOCK_GH_DIR/rollup.json" ;;
    unknown) printf '%s\n' '[]' >"$MOCK_GH_DIR/rollup.json" ;;
  esac
  init_case >/dev/null
  snapshot_case 101 >/dev/null
  write_status_history
  write_status_check B SUCCESS
  result=$(snapshot_case 102)
  assert_equals polling "$(jq -r .status <<<"$result")" "only proven StatusContext can use history"
  assert_equals 0 "$(count_log '/statuses\?')" "no history retrieval for $kind"
done

for history_case in second-page latest-failure latest-pending latest-error page-limit; do
  begin_case "status-history-$history_case" || continue
  make_fixture
  write_status_check A PENDING
  init_case >/dev/null
  snapshot_case 101 >/dev/null
  write_status_history
  cp "$MOCK_GH_DIR/history-1.json" "$MOCK_GH_DIR/history-2.json"
  jq --arg state "$history_case" '[range(0;100) as $i | .[0] +
    {context:("unrelated-" + ($i|tostring)),id:(1000 - $i)}]
    | if ($state | startswith("latest-")) then
        .[0] += {context:"verify",target_url:"https://example.test/build/A",state:($state | ltrimstr("latest-"))}
      else . end' "$MOCK_GH_DIR/history-2.json" >"$MOCK_GH_DIR/history-1.json"
  if [[ $history_case == page-limit ]]; then
    for page in {2..10}; do cp "$MOCK_GH_DIR/history-1.json" "$MOCK_GH_DIR/history-$page.json"; done
    write_status_history
    mv "$MOCK_GH_DIR/history-1.json" "$MOCK_GH_DIR/history-11.json"
    cp "$MOCK_GH_DIR/history-2.json" "$MOCK_GH_DIR/history-1.json"
  fi
  write_status_check B SUCCESS
  result=$(snapshot_case 102)
  expected=polling
  expected_pages=1
  case "$history_case" in
    second-page) expected=clean; expected_pages=2 ;;
    page-limit) expected_pages=10 ;;
  esac
  assert_equals "$expected" "$(jq -r .status <<<"$result")" "bounded newest-first history: $history_case"
  assert_equals "$expected_pages" "$(count_log '/statuses\?')" "bounded history calls: $history_case"
done

for history_case in api-error malformed wrong-head wrong-repo missing-state second-page-error; do
  begin_case "status-history-$history_case" || continue
  make_fixture
  write_status_check A PENDING
  initialized=$(init_case)
  history_run=$(jq -r .run_id <<<"$initialized")
  snapshot_case 101 >/dev/null
  write_status_history
  expected_error=invalid_github_response
  case "$history_case" in
    api-error)
      printf 'HTTP 403: API access denied\n' >"$MOCK_GH_DIR/history-1.error"
      expected_error=github_query_failed ;;
    malformed) printf '%s\n' '{not-json' >"$MOCK_GH_DIR/history-1.json" ;;
    wrong-head|wrong-repo|missing-state)
      # shellcheck disable=SC2016 # $head is a jq variable bound below.
      case "$history_case" in
        wrong-head) filter='map(.url = "https://api.example.test/repos/owner/repo/statuses/1111111111111111111111111111111111111111")' ;;
        wrong-repo) filter='map(.url = "https://api.example.test/repos/other/repo/statuses/" + $head)' ;;
        missing-state) filter='map(del(.state))' ;;
      esac
      jq --arg head "$head_sha" "$filter" "$MOCK_GH_DIR/history-1.json" >"$case_dir/history.json"
      mv "$case_dir/history.json" "$MOCK_GH_DIR/history-1.json" ;;
    second-page-error)
      jq '[range(0;100) as $i | .[0] + {context:("unrelated-" + ($i|tostring))}]' \
        "$MOCK_GH_DIR/history-1.json" >"$case_dir/history.json"
      mv "$case_dir/history.json" "$MOCK_GH_DIR/history-1.json"
      printf 'HTTP 500: API unavailable\n' >"$MOCK_GH_DIR/history-2.error"
      expected_error=github_query_failed ;;
  esac
  write_status_check B SUCCESS
  cp "$repo/.git/skill-set/shipping-pr/17.json" "$case_dir/before.json"
  result=$(run_fail snapshot --pr 17 --expected-run-id "$history_run" --now 102)
  assert_equals "$expected_error" "$(jq -r .error.code <<<"$result")" "invalid history fails closed"
  cmp "$case_dir/before.json" "$repo/.git/skill-set/shipping-pr/17.json"
done

for gate in conflict unresolved unthreaded-review required-context; do
  begin_case "status-history-gate-$gate" || continue
  make_fixture
  write_status_check A PENDING
  init_case >/dev/null
  snapshot_case 101 >/dev/null
  write_status_history
  write_status_check B SUCCESS
  export MOCK_GH_SCENARIO=$gate
  expected=blocked
  if [[ $gate == required-context ]]; then
    export MOCK_GH_SCENARIO=missing-required-review
    expected=polling
  fi
  result=$(snapshot_case 102)
  assert_equals "$expected" "$(jq -r .status <<<"$result")" "history recovery preserves $gate gate"
done

if begin_case status-history-head-race; then
  make_fixture
  write_status_check A PENDING
  init_case >/dev/null
  snapshot_case 101 >/dev/null
  write_status_history
  write_status_check B SUCCESS
  export MOCK_GH_SCENARIO=head-race
  printf '1\n' >"$MOCK_GH_DIR/pr-view.count"
  result=$(snapshot_case 102)
  jq -e '.status == "polling" and .discarded == true and .last_snapshot.discarded == true' <<<"$result" >/dev/null
fi

if begin_case status-history-new-head; then
  make_fixture
  write_status_check A PENDING
  init_case >/dev/null
  snapshot_case 101 >/dev/null
  printf '%s\n' "$new_sha" >"$MOCK_GH_HEAD_FILE"
  write_status_check B PENDING
  result=$(snapshot_case 102)
  jq -e '.status == "polling" and .head_changed == true and .checks.pending == 1' <<<"$result" >/dev/null
  assert_equals 0 "$(count_log '/statuses\?')" "old HEAD history never queried for new HEAD"
fi

for required_only in true false; do
  begin_case "status-history-optional-$required_only" || continue
  make_fixture
  touch "$MOCK_GH_DIR/no-required"
  printf '%s\n' '[]' >"$MOCK_GH_DIR/required-checks.json"
  write_status_check A PENDING
  init_case --required-only "$required_only" >/dev/null
  snapshot_case 101 >/dev/null
  write_status_history
  write_status_check B PENDING
  result=$(snapshot_case 102)
  jq -e '.status == "polling" and .checks.pending == 1 and
    all(.check_details[]; .state != "MISSING")' <<<"$result" >/dev/null
  write_status_check B FAILURE
  result=$(snapshot_case 103)
  expected=blocked
  [[ $required_only != true ]] || expected=clean
  assert_equals "$expected" "$(jq -r .status <<<"$result")" "optional replacement preserves required-only policy"
  assert_equals 1 "$(count_log '/statuses\?')" "history stops once missing identity is resolved"
done

if begin_case status-history-empty-rollup; then
  make_fixture
  write_status_check A PENDING
  init_case >/dev/null
  snapshot_case 101 >/dev/null
  printf '%s\n' '[]' >"$MOCK_GH_DIR/checks.json"
  result=$(snapshot_case 102)
  jq -e '.status == "polling" and .required_checks.missing == ["verify"]' <<<"$result" >/dev/null
  write_status_check B SUCCESS
  result=$(snapshot_case 103)
  assert_equals polling "$(jq -r .status <<<"$result")" "empty rollup must retain missing execution identity"
  write_status_history
  assert_equals clean "$(snapshot_case 104 | jq -r .status)" "exact proof still recovers after empty rollup"
fi

if begin_case status-history-multiple-identities; then
  make_fixture
  write_status_check A PENDING
  jq '. + [.[0] | .name = "lint" | .link = "https://example.test/build/C"]' \
    "$MOCK_GH_DIR/checks.json" >"$case_dir/checks.json"
  mv "$case_dir/checks.json" "$MOCK_GH_DIR/checks.json"
  init_case >/dev/null
  snapshot_case 101 >/dev/null
  write_status_history
  jq '.[2].state = "failure" | [.[2]] +
    [range(0;99) as $i | .[0] | .context = ("unrelated-" + ($i|tostring))]' \
    "$MOCK_GH_DIR/history-1.json" >"$case_dir/history.json"
  jq '[.[2], (.[2] | .context = "lint" | .target_url = "https://example.test/build/C")]' \
    "$MOCK_GH_DIR/history-1.json" >"$MOCK_GH_DIR/history-2.json"
  mv "$case_dir/history.json" "$MOCK_GH_DIR/history-1.json"
  write_status_check B SUCCESS
  result=$(snapshot_case 102)
  jq -e '.status == "polling" and .checks.pending == 1 and
    (.check_details | any(.name == "verify" and .state == "MISSING")) and
    (.check_details | all(.name != "lint"))' <<<"$result" >/dev/null
  assert_equals 2 "$(count_log '/statuses\?')" "older success cannot override latest failure while resolving another identity"
fi

if begin_case missing-status-without-url; then
  make_fixture
  write_status_check A PENDING
  jq '.[0].link = ""' "$MOCK_GH_DIR/checks.json" >"$case_dir/checks.json"
  mv "$case_dir/checks.json" "$MOCK_GH_DIR/checks.json"
  init_case >/dev/null
  snapshot_case 101 >/dev/null
  printf '%s\n' '[]' >"$MOCK_GH_DIR/checks.json"
  snapshot_case 102 >/dev/null
  write_status_check B SUCCESS
  result=$(snapshot_case 103)
  assert_equals polling "$(jq -r .status <<<"$result")" "real execution without URL is not a synthetic required placeholder"
  assert_equals 0 "$(count_log '/statuses\?')" "unknown execution cannot use history recovery"
fi


if begin_case optional-running; then
  make_fixture
  export MOCK_GH_SCENARIO=optional-running
  printf 'pending\n' >"$MOCK_GH_DIR/optional-bucket"
  init_case >/dev/null
  optional_pending=$(snapshot_case 101)
  assert_equals polling "$(jq -r .status <<<"$optional_pending")" "optional review must finish"
  assert_equals 0 "$(count_log 'reviews\(first:100')" "no final sweep before optional completion"
  printf 'pass\n' >"$MOCK_GH_DIR/optional-bucket"
  optional_complete=$(snapshot_case 102)
  assert_equals clean "$(jq -r .status <<<"$optional_complete")" "completed optional review"
fi

for required_only in true false; do
  begin_case "optional-partial-disappearance-$required_only" || continue
  make_fixture
  export MOCK_GH_SCENARIO=optional-running
  printf 'pending\n' >"$MOCK_GH_DIR/optional-bucket"
  init_case --required-only "$required_only" >/dev/null
  snapshot_case 101 >/dev/null
  touch "$MOCK_GH_DIR/optional-disappeared"
  for tick in 102 103; do
    missing_optional=$(snapshot_case "$tick")
    assert_equals polling "$(jq -r .status <<<"$missing_optional")" "partially missing optional check remains pending"
    jq -e '.checks.pending == 1 and (.check_details | any(.name == "optional-review" and .state == "MISSING"))' \
      <<<"$missing_optional" >/dev/null
  done
  assert_equals 0 "$(count_log 'reviews\(first:100')" "missing optional check prevents final sweep"
  rm "$MOCK_GH_DIR/optional-disappeared"
  printf 'pass\n' >"$MOCK_GH_DIR/optional-bucket"
  reappeared=$(snapshot_case 104)
  assert_equals clean "$(jq -r .status <<<"$reappeared")" "reappeared optional check completes"
done

for required_only in true false; do
  begin_case "optional-missing-timeout-$required_only" || continue
  make_fixture
  export MOCK_GH_SCENARIO=optional-running
  printf 'pending\n' >"$MOCK_GH_DIR/optional-bucket"
  init_case --required-only "$required_only" --ci-timeout-seconds 5 >/dev/null
  snapshot_case 101 >/dev/null
  touch "$MOCK_GH_DIR/optional-disappeared"
  missing_timeout=$(snapshot_case 106)
  assert_equals timed_out "$(jq -r .status <<<"$missing_timeout")" "partially missing optional check times out"
done

for binding in head repository branch base host; do
  begin_case "optional-missing-reset-$binding" || continue
  make_fixture
  export MOCK_GH_SCENARIO=optional-running
  printf 'pending\n' >"$MOCK_GH_DIR/optional-bucket"
  init_case >/dev/null
  snapshot_case 101 >/dev/null
  touch "$MOCK_GH_DIR/optional-disappeared"
  case "$binding" in
    head) printf '%s\n' "$new_sha" >"$MOCK_GH_HEAD_FILE" ;;
    repository) export MOCK_GH_HEAD_REPO=contributor/repo ;;
    branch) export MOCK_GH_HEAD_BRANCH=replacement ;;
    base) export MOCK_GH_BASE_BRANCH=release ;;
    host) export MOCK_GH_HOST=other.test ;;
  esac
  reset_optional=$(snapshot_case 102)
  assert_equals clean "$(jq -r .status <<<"$reset_optional")" "$binding binding drops old unfinished check"
  jq -e '.checks.pending == 0 and .head_changed == true' <<<"$reset_optional" >/dev/null
done

if begin_case optional-missing-discarded; then
  make_fixture
  export MOCK_GH_SCENARIO=optional-running
  printf 'pending\n' >"$MOCK_GH_DIR/optional-bucket"
  init_case >/dev/null
  snapshot_case 101 >/dev/null
  export MOCK_GH_SCENARIO=head-race
  printf '1\n' >"$MOCK_GH_DIR/pr-view.count"
  discarded_optional=$(snapshot_case 102)
  jq -e '.discarded == true and .last_snapshot.discarded == true' <<<"$discarded_optional" >/dev/null
  export MOCK_GH_SCENARIO=optional-running
  printf '%s\n' "$new_sha" >"$MOCK_GH_HEAD_FILE"
  touch "$MOCK_GH_DIR/optional-disappeared"
  after_discard=$(snapshot_case 103)
  assert_equals clean "$(jq -r .status <<<"$after_discard")" "discarded snapshot drops unfinished check history"
fi

if begin_case optional-feedback; then
  make_fixture
  export MOCK_GH_SCENARIO=optional-running
  printf 'pass\n' >"$MOCK_GH_DIR/optional-bucket"
  touch "$MOCK_GH_DIR/optional-feedback"
  feedback_init=$(init_case)
  feedback_run=$(jq -r .run_id <<<"$feedback_init")
  feedback=$(snapshot_case 101)
  assert_equals blocked "$(jq -r .status <<<"$feedback")" "optional workflow issue comment needs review"
  jq -e '.review_bodies[0].source == "issue_comment" and .unreviewed_review_bodies == 1' <<<"$feedback" >/dev/null
  start_resolution "$feedback_run" --resolver-agent pr-review-feedback >/dev/null
  results_file=$repo/resolver-results.json
  summary_file=$repo/summary.md
  write_single_result "$results_file" pr-review-feedback no-op "$head_sha" "$head_sha" \
    '["comment-optional:2026-09-04T00:00:00Z"]'
  printf 'Reviewed the workflow comment; the existing validation covers this case.\n' >"$summary_file"
  publish_single_result "$feedback_run" "$head_sha" "$head_sha" "$results_file" \
    --summary-file "$summary_file" >/dev/null
  run_ok transition --pr 17 --from resolving --to polling --expected-run-id "$feedback_run" \
    --resolver-attempt --resolver-result no-op >/dev/null
  feedback_clean=$(run_ok snapshot --pr 17 --expected-run-id "$feedback_run" --now 102 --dry-run)
  assert_equals clean "$(jq -r .status <<<"$feedback_clean")" "reviewed comment and own summary do not loop"

  touch "$MOCK_GH_DIR/edited-feedback"
  feedback_edited=$(snapshot_case 103)
  jq -e '.status == "blocked" and .review_bodies[0].key == "comment-optional:2026-09-04T00:01:00Z"' <<<"$feedback_edited" >/dev/null
fi

for required_only in true false; do
  begin_case "optional-failed-$required_only" || continue
  make_fixture
  export MOCK_GH_SCENARIO=optional-running
  printf 'fail\n' >"$MOCK_GH_DIR/optional-bucket"
  init_case --required-only "$required_only" >/dev/null
  optional_failed=$(snapshot_case 101)
  expected=clean
  [[ $required_only == false ]] && expected=blocked
  assert_equals "$expected" "$(jq -r .status <<<"$optional_failed")" "optional failure selection"
  jq -e '.observed_checks | any(.name == "optional-review" and .bucket == "fail")' <<<"$optional_failed" >/dev/null
done

if begin_case optional-timeout; then
  make_fixture
  export MOCK_GH_SCENARIO=optional-running
  printf 'unknown\n' >"$MOCK_GH_DIR/optional-bucket"
  touch "$MOCK_GH_DIR/no-required"
  init_case --ci-timeout-seconds 5 >/dev/null
  optional_timeout=$(snapshot_case 106)
  assert_equals timed_out "$(jq -r .status <<<"$optional_timeout")" "optional unknown check times out without required checks"
fi

if begin_case optional-disappeared; then
  make_fixture
  export MOCK_GH_SCENARIO=optional-running
  printf 'pending\n' >"$MOCK_GH_DIR/optional-bucket"
  touch "$MOCK_GH_DIR/no-required"
  init_case --ci-timeout-seconds 100 >/dev/null
  snapshot_case 101 >/dev/null
  touch "$MOCK_GH_DIR/checks-disappeared"
  optional_disappeared=$(snapshot_case 170)
  jq -e '.status == "polling" and .last_snapshot.checks_missing == true' <<<"$optional_disappeared" >/dev/null
fi

for scenario in checks-auth-error malformed-comments; do
  begin_case "$scenario" || continue
  make_fixture
  export MOCK_GH_SCENARIO=$scenario
  error_init=$(init_case)
  error_result=$(run_fail snapshot --pr 17 --expected-run-id "$(jq -r .run_id <<<"$error_init")" --now 101)
  expected=github_query_failed
  [[ $scenario == malformed-comments ]] && expected=invalid_github_response
  assert_equals "$expected" "$(jq -r .error.code <<<"$error_result")" "$scenario fails closed"
done

if begin_case delayed; then
  make_fixture
  export MOCK_GH_SCENARIO=delayed
  init_case >/dev/null
  first=$(snapshot_case 101)
  assert_equals polling "$(jq -r .status <<<"$first")" "delayed check state"
  jq -e '
    (.schema_version == 2) and
    (["schema_version","run_id","repo","github_host","head_repo","head_branch","pr","head_sha",
        "cycle","deadlines","blocker_fingerprint","status"]
      - (keys) | length == 0)
  ' <<<"$first" >/dev/null
  second=$(snapshot_case 102)
  assert_equals clean "$(jq -r .status <<<"$second")" "eventual check state"
fi

for scenario in fail cancel pending; do
  begin_case "$scenario" || continue
  make_fixture
  export MOCK_GH_SCENARIO=$scenario
  init_case >/dev/null
  result=$(snapshot_case 101)
  expected=blocked
  [[ $scenario == pending ]] && expected=polling
  assert_equals "$expected" "$(jq -r .status <<<"$result")" "$scenario state"
  jq -e --arg bucket "$scenario" '.checks[$bucket] == 1' <<<"$result" >/dev/null
done

if begin_case all-checks; then
  make_fixture
  export MOCK_GH_SCENARIO=fail
  init_case --required-only false >/dev/null
  all_checks=$(snapshot_case 101)
  assert_equals blocked "$(jq -r .status <<<"$all_checks")" "all-check failure state"
  assert_equals 2 "$(count_log '^pr checks ')" "all-check and required-inventory query count"
  assert_equals 1 "$(count_log '^pr checks .* --required( |$)')" "required-inventory query count"
fi

if begin_case skipping; then
  make_fixture
  export MOCK_GH_SCENARIO=skipping
  init_case >/dev/null
  skipping=$(snapshot_case 101)
  assert_equals clean "$(jq -r .status <<<"$skipping")" "skipping check state"
fi

if begin_case no-checks; then
  make_fixture
  export MOCK_GH_SCENARIO=no-checks
  init_case >/dev/null
  no_checks_wait=$(snapshot_case 101)
  jq -e '.status == "polling" and (.checks | add) == 0' <<<"$no_checks_wait" >/dev/null
  no_checks=$(snapshot_case 160)
  jq -e '.status == "clean" and (.checks | add) == 0' <<<"$no_checks" >/dev/null
fi

if begin_case no-required; then
  make_fixture
  export MOCK_GH_SCENARIO=no-required
  init_case >/dev/null
  no_required_wait=$(snapshot_case 101)
  jq -e '.status == "polling" and (.checks | add) == 0' <<<"$no_required_wait" >/dev/null
  no_required=$(snapshot_case 160)
  jq -e '.status == "clean" and (.checks | add) == 0' <<<"$no_required" >/dev/null
fi

if begin_case registration-delay; then
  make_fixture
  export MOCK_GH_SCENARIO=registration-delay
  init_case >/dev/null
  not_registered=$(snapshot_case 101)
  assert_equals polling "$(jq -r .status <<<"$not_registered")" "check registration grace"
  registered_pending=$(snapshot_case 110)
  assert_equals polling "$(jq -r .status <<<"$registered_pending")" "registered pending check"
  registered_pass=$(snapshot_case 120)
  assert_equals clean "$(jq -r .status <<<"$registered_pass")" "registered passing check"
fi

if begin_case missing-required-review; then
  make_fixture
  export MOCK_GH_SCENARIO=missing-required-review
  init_case >/dev/null
  missing_required_review=$(snapshot_case 101)
  jq -e '
    .status == "polling" and
    .checks.pass == 1 and
    .checks.pending == 1 and
    .required_checks.configured == ["signal-gated-review","verify"] and
    .required_checks.observed == ["verify"] and
    .required_checks.missing == ["signal-gated-review"]
  ' <<<"$missing_required_review" >/dev/null
  required_review_complete=$(snapshot_case 102)
  jq -e '
    .status == "clean" and
    .checks.pass == 2 and
    .checks.pending == 0 and
    .required_checks.observed == ["signal-gated-review","verify"] and
    .required_checks.missing == []
  ' <<<"$required_review_complete" >/dev/null
fi

if begin_case legacy-missing-required; then
  make_fixture
  export MOCK_GH_SCENARIO=legacy-missing-required
  init_case >/dev/null
  legacy_missing_required=$(snapshot_case 101)
  jq -e '
    .status == "polling" and
    .checks.pass == 1 and
    .checks.pending == 1 and
    .required_checks.configured == ["legacy-review","verify"] and
    .required_checks.missing == ["legacy-review"]
  ' <<<"$legacy_missing_required" >/dev/null
fi

if begin_case merge-state-blocked; then
  make_fixture
  export MOCK_GH_SCENARIO=merge-state-blocked
  init_case >/dev/null
  merge_state_blocked=$(snapshot_case 101)
  jq -e '
    .status == "clean" and
    .checks.pass == 1 and
    .checks.pending == 0 and
    .merge_state == "BLOCKED"
  ' <<<"$merge_state_blocked" >/dev/null
fi

if begin_case signal-gated-running; then
  make_fixture
  export MOCK_GH_SCENARIO=signal-gated-running
  signal_gated_init=$(init_case)
  signal_gated_run_id=$(jq -r .run_id <<<"$signal_gated_init")
  signal_gated_running=$(run_ok snapshot --pr 17 --expected-run-id "$signal_gated_run_id" --now 101)
  jq -e '
    .status == "polling" and
    .checks.pending == 1 and
    .check_details == [{bucket:"pending",name:"review",state:"PENDING",link:"https://example.test/check/review",workflow:"Signal-Gated PR Review"}]
  ' <<<"$signal_gated_running" >/dev/null
fi

if begin_case signal-gated-complete; then
  make_fixture
  export MOCK_GH_SCENARIO=signal-gated-complete
  signal_gated_init=$(init_case)
  signal_gated_run_id=$(jq -r .run_id <<<"$signal_gated_init")
  signal_gated_complete=$(run_ok snapshot --pr 17 --expected-run-id "$signal_gated_run_id" --now 101)
  jq -e '
    .status == "clean" and
    .checks.pass == 1 and
    .unresolved_actionable_threads == 0 and
    .unreviewed_review_bodies == 0 and
    .review_body_pages == 2 and
    .reviewers.states.claude == "not_expected" and
    .reviewers.states.codex == "not_expected" and
    .reviewers.required.claude == false and
    .reviewers.required.codex == false
  ' <<<"$signal_gated_complete" >/dev/null
fi

if begin_case signal-gated-thread; then
  make_fixture
  export MOCK_GH_SCENARIO=signal-gated-thread
  signal_gated_init=$(init_case)
  signal_gated_run_id=$(jq -r .run_id <<<"$signal_gated_init")
  signal_gated_thread=$(run_ok snapshot --pr 17 --expected-run-id "$signal_gated_run_id" --now 101)
  jq -e '
    .status == "blocked" and
    .checks.pass == 1 and
    .unresolved_actionable_threads == 1 and
    .review_threads[0].id == "thread-signal-gated"
  ' <<<"$signal_gated_thread" >/dev/null
fi

if begin_case unthreaded-review; then
  make_fixture
  export MOCK_GH_SCENARIO=unthreaded-review
  unthreaded_review_init=$(init_case)
  unthreaded_review_run_id=$(jq -r .run_id <<<"$unthreaded_review_init")
  unthreaded_review=$(run_ok snapshot --pr 17 --expected-run-id "$unthreaded_review_run_id" --now 101)
  jq -e '
    .status == "blocked" and
    .checks.pass == 1 and
    .unresolved_actionable_threads == 0 and
    .unreviewed_review_bodies == 1 and
    .review_bodies[0].id == "review-unthreaded" and
    .review_bodies[0].body == "Suggestion: inspect this before declaring the PR clean."
  ' <<<"$unthreaded_review" >/dev/null
  resolver_branch=$(git -C "$repo" branch --show-current)
  missing_review_resolver=$(run_fail transition --pr 17 --from blocked --to resolving \
    --expected-run-id "$unthreaded_review_run_id" --increment-cycle --worktree "$repo" \
    --resolver-branch "$resolver_branch" --remote origin --remote-branch feature \
    --expected-remote-sha "$head_sha" --base-sha "$head_sha" --base-branch main \
    --workspace-mode current --resolver-agent ci-failure-resolver)
  assert_equals incomplete_resolver_plan "$(jq -r .error.code <<<"$missing_review_resolver")" \
    "unthreaded review requires review resolver"
fi

if begin_case unthreaded-review-once; then
  make_fixture
  export MOCK_GH_SCENARIO=unthreaded-review
  unthreaded_once_init=$(init_case)
  unthreaded_once_run_id=$(jq -r .run_id <<<"$unthreaded_once_init")
  snapshot_case 101 >/dev/null
  start_resolution "$unthreaded_once_run_id" --resolver-agent pr-review-feedback >/dev/null
  results_file=$repo/resolver-results.json
  summary_file=$repo/summary.md
  write_single_result "$results_file" pr-review-feedback no-op "$head_sha" "$head_sha"
  printf 'Reviewed the current-HEAD review body with no code change.\n' >"$summary_file"
  missing_review_body_keys=$(run_fail publish --pr 17 --expected-run-id "$unthreaded_once_run_id" \
    --expected-head-sha "$head_sha" --expected-local-head-sha "$head_sha" \
    --results-file "$results_file" --summary-file "$summary_file")
  assert_equals incomplete_review_body_results \
    "$(jq -r .error.code <<<"$missing_review_body_keys")" \
    "review-body publication requires processed keys"
  write_single_result "$results_file" pr-review-feedback no-op "$head_sha" "$head_sha" \
    '["review-unthreaded:2026-09-04T00:00:00Z","review-unexpected:2026-09-04T00:00:00Z"]'
  unexpected_review_body_key=$(run_fail publish --pr 17 --expected-run-id "$unthreaded_once_run_id" \
    --expected-head-sha "$head_sha" --expected-local-head-sha "$head_sha" \
    --results-file "$results_file" --summary-file "$summary_file")
  assert_equals incomplete_review_body_results \
    "$(jq -r .error.code <<<"$unexpected_review_body_key")" \
    "review-body publication rejects unexpected processed keys"
  write_single_result "$results_file" pr-review-feedback no-op "$head_sha" "$head_sha" \
    '["review-unthreaded:2026-09-04T00:00:00Z"]'
  publish_single_result "$unthreaded_once_run_id" "$head_sha" "$head_sha" "$results_file" \
    --summary-file "$summary_file" >/dev/null
  state_file=$(git -C "$repo" rev-parse --git-common-dir)/skill-set/shipping-pr/17.json
  jq -e '
    .resolution.publication.processed_review_body_keys ==
      ["review-unthreaded:2026-09-04T00:00:00Z"]
  ' "$repo/$state_file" >/dev/null
  run_ok transition --pr 17 --from resolving --to polling \
    --expected-run-id "$unthreaded_once_run_id" --resolver-attempt --resolver-result no-op >/dev/null
  unthreaded_once_clean=$(snapshot_case 102)
  jq -e '
    .status == "clean" and
    .unreviewed_review_bodies == 0 and
    (.review_bodies | length) == 0 and
    (.reviewed_review_keys | length) == 1
  ' <<<"$unthreaded_once_clean" >/dev/null
fi

if begin_case conflict; then
  make_fixture
  export MOCK_GH_SCENARIO=conflict
  init_case >/dev/null
  conflict=$(snapshot_case 101)
  jq -e '.status == "blocked" and .last_snapshot.conflict == true' <<<"$conflict" >/dev/null
fi

if begin_case closed; then
  make_fixture
  export MOCK_GH_SCENARIO=closed
  closed=$(init_case)
  assert_equals closed "$(jq -r .status <<<"$closed")" "closed PR initialization"
fi

if begin_case default-timeouts; then
  make_fixture
  defaults=$(run_ok init --pr 17 --repo owner/repo --now 100)
  jq -e '.options.max_cycles == 5 and .options.review_timeout_seconds == 600 and .deadlines.review_epoch == 700' \
    <<<"$defaults" >/dev/null
fi

if begin_case reviewer-override-rejected; then
  make_fixture
  reviewer_override=$(run_fail init --pr 17 --repo owner/repo --now 100 --coderabbit-required false)
  assert_equals invalid_argument "$(jq -r .error.code <<<"$reviewer_override")" \
    "reviewer adapters are always auto-detected"
fi

if begin_case timeout; then
  make_fixture
  export MOCK_GH_SCENARIO=pending
  init_case --ci-timeout-seconds 5 >/dev/null
  timed_out=$(snapshot_case 106)
  assert_equals timed_out "$(jq -r .status <<<"$timed_out")" "pending timeout state"
fi

if begin_case pagination; then
  make_fixture
  export MOCK_GH_SCENARIO=pagination
  init_case >/dev/null
  paginated=$(snapshot_case 101)
  assert_equals blocked "$(jq -r .status <<<"$paginated")" "paginated review state"
  assert_equals 1 "$(jq -r .unresolved_actionable_threads <<<"$paginated")" "page-two unresolved thread"
  assert_equals 2 "$(count_log 'reviewThreads\(first:100')" "review thread GraphQL page count"
  assert_equals 0 "$(count_log 'reviews\(first:100')" "review body query before clean candidate"
fi

if begin_case head-change; then
  make_fixture
  export MOCK_GH_SCENARIO=head-change
  init_case >/dev/null
  changed=$(snapshot_case 120)
  jq -e --arg sha "$new_sha" '.head_changed == true and .head_sha == $sha and .status == "clean"' \
    <<<"$changed" >/dev/null
  state_file=$(git -C "$repo" rev-parse --git-common-dir)/skill-set/shipping-pr/17.json
  jq -e --arg sha "$new_sha" '.head_sha == $sha and .deadlines.checks_epoch == 150 and .deadlines.review_epoch == 150' \
    "$repo/$state_file" >/dev/null
fi

if begin_case head-race; then
  make_fixture
  export MOCK_GH_SCENARIO=head-race
  init_case >/dev/null
  raced=$(snapshot_case 120)
  jq -e --arg sha "$new_sha" '.head_changed == true and .head_sha == $sha and .status == "polling" and .discarded == true' \
    <<<"$raced" >/dev/null
fi

if begin_case close-race; then
  make_fixture
  export MOCK_GH_SCENARIO=close-race
  init_case >/dev/null
  closed_during_snapshot=$(snapshot_case 120)
  assert_equals closed "$(jq -r .status <<<"$closed_during_snapshot")" "close-during-snapshot state"
fi

if begin_case unresolved; then
  make_fixture
  export MOCK_GH_SCENARIO=unresolved
  init_case >/dev/null
  unresolved=$(snapshot_case 101)
  jq -e '.status == "blocked" and .unresolved_actionable_threads == 1' <<<"$unresolved" >/dev/null
fi

if begin_case praise-only; then
  make_fixture
  export MOCK_GH_SCENARIO=praise-only
  init_case >/dev/null
  praise_only=$(snapshot_case 101)
  jq -e '.status == "clean" and .unresolved_actionable_threads == 0 and
    (.review_threads | length) == 0' <<<"$praise_only" >/dev/null
fi

if begin_case praise-with-request; then
  make_fixture
  export MOCK_GH_SCENARIO=praise-with-request
  init_case >/dev/null
  praise_request=$(snapshot_case 101)
  jq -e '.status == "blocked" and .unresolved_actionable_threads == 1 and
    .review_threads[0].latest_comment.body == "LGTM, but please fix this"' \
    <<<"$praise_request" >/dev/null
fi

# The runner evaluates jq-quoted assignments, so GitHub text must stay inert data.
if begin_case shell-metacharacters; then
  make_fixture
  export MOCK_GH_SCENARIO=shell-metacharacters
  # shellcheck disable=SC2016 # The command substitutions must reach the runner unexpanded.
  export MOCK_GH_HEAD_BRANCH='fix/it'"'"';touch${IFS}branch-ran;$(touch${IFS}branch-ran)'
  # shellcheck disable=SC2016
  printf '%s\n' "it's broken'; touch body-ran; '" '$(touch body-ran) `touch body-ran` "quoted" \n \\ 한글' \
    >"$MOCK_GH_DIR/thread-body"
  init_case >/dev/null
  metacharacters=$(snapshot_case 101)
  jq -e --arg branch "$MOCK_GH_HEAD_BRANCH" --rawfile body "$MOCK_GH_DIR/thread-body" '
    .status == "blocked" and .head_branch == $branch and
    .review_threads[0].latest_comment.body == $body
  ' <<<"$metacharacters" >/dev/null
  # The second snapshot reads the same values back from the state file.
  run_ok transition --pr 17 --from blocked --to polling \
    --expected-run-id "$(jq -r .run_id <<<"$metacharacters")" >/dev/null
  jq -e --arg branch "$MOCK_GH_HEAD_BRANCH" '.head_branch == $branch and .head_changed == false' \
    <<<"$(snapshot_case 102)" >/dev/null
  [[ ! -e $repo/branch-ran && ! -e $repo/body-ran ]] || fail "GitHub text was executed"
fi

if begin_case wrong-remote-binding; then
  make_fixture
  export MOCK_GH_SCENARIO=fail
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  snapshot_case 101 >/dev/null
  git -C "$repo" remote add wrong https://example.test/attacker/repo.git
  resolver_branch=$(git -C "$repo" branch --show-current)
  : >"$MOCK_GH_LOG"
  wrong_remote=$(run_fail transition --pr 17 --from blocked --to resolving \
    --expected-run-id "$run_id" --increment-cycle --worktree "$repo" \
    --resolver-branch "$resolver_branch" --remote wrong --remote-branch feature \
    --expected-remote-sha "$head_sha" --base-sha "$head_sha" --base-branch main \
    --workspace-mode current \
    --resolver-agent ci-failure-resolver)
  assert_equals remote_binding_mismatch "$(jq -r .error.code <<<"$wrong_remote")" \
    "wrong remote repository binding"
  assert_equals 0 "$(count_log '^push ')" "wrong remote push count"
  assert_equals 0 "$(count_log '^pr comment ')" "wrong remote comment count"
fi

if begin_case workspace-mode-required; then
  make_fixture
  export MOCK_GH_SCENARIO=fail
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  snapshot_case 101 >/dev/null
  resolver_branch=$(git -C "$repo" branch --show-current)
  missing_workspace_mode=$(run_fail transition --pr 17 --from blocked --to resolving \
    --expected-run-id "$run_id" --increment-cycle --worktree "$repo" \
    --resolver-branch "$resolver_branch" --remote origin --remote-branch feature \
    --expected-remote-sha "$head_sha" --base-sha "$head_sha" --base-branch main \
    --resolver-agent ci-failure-resolver)
  assert_equals resolution_metadata_required "$(jq -r .error.code <<<"$missing_workspace_mode")" \
    "workspace mode requirement"

  invalid_workspace_mode=$(run_fail transition --pr 17 --from blocked --to resolving \
    --expected-run-id "$run_id" --increment-cycle --worktree "$repo" \
    --resolver-branch "$resolver_branch" --remote origin --remote-branch feature \
    --expected-remote-sha "$head_sha" --base-sha "$head_sha" --base-branch main \
    --workspace-mode temporary \
    --resolver-agent ci-failure-resolver)
  assert_equals invalid_workspace_mode "$(jq -r .error.code <<<"$invalid_workspace_mode")" \
    "workspace mode validation"

  workspace_resolution=$(run_ok transition --pr 17 --from blocked --to resolving \
    --expected-run-id "$run_id" --increment-cycle --worktree "$repo" \
    --resolver-branch "$resolver_branch" --remote origin --remote-branch feature \
    --expected-remote-sha "$head_sha" --base-sha "$head_sha" --base-branch main \
    --workspace-mode current \
    --resolver-agent ci-failure-resolver)
  assert_equals current "$(jq -r .resolution.workspace_mode <<<"$workspace_resolution")" \
    "persisted workspace mode"

  state_file=$(git -C "$repo" rev-parse --git-common-dir)/skill-set/shipping-pr/17.json
  jq 'del(.resolution.workspace_mode)' "$repo/$state_file" >"$repo/$state_file.tmp"
  mv "$repo/$state_file.tmp" "$repo/$state_file"
  legacy_workspace_resume=$(run_ok init --pr 17 --repo owner/repo --resume)
  assert_equals current "$(jq -r .resolution.workspace_mode <<<"$legacy_workspace_resume")" \
    "legacy current-worktree recovery"

  jq '.resolution.workspace_mode = "temporary"' "$repo/$state_file" >"$repo/$state_file.tmp"
  mv "$repo/$state_file.tmp" "$repo/$state_file"
  invalid_workspace_resume=$(run_fail init --pr 17 --repo owner/repo --resume)
  assert_equals invalid_state "$(jq -r .error.code <<<"$invalid_workspace_resume")" \
    "recovery workspace mode enforcement"
fi

# Two names already validated in this run must not vouch for a value that joins them.
if begin_case branch-name-newline; then
  make_fixture
  export MOCK_GH_SCENARIO=fail
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  snapshot_case 101 >/dev/null
  resolver_branch=$(git -C "$repo" branch --show-current)
  joined_branch=$(run_fail transition --pr 17 --from blocked --to resolving \
    --expected-run-id "$run_id" --increment-cycle --worktree "$repo" \
    --resolver-branch "$resolver_branch" --remote origin --remote-branch feature \
    --expected-remote-sha "$head_sha" --base-sha "$head_sha" \
    --base-branch "$resolver_branch"$'\n'feature --workspace-mode current \
    --resolver-agent ci-failure-resolver)
  assert_equals invalid_branch "$(jq -r .error.code <<<"$joined_branch")" \
    "newline in branch name"
fi

if begin_case wrong-branch-binding; then
  make_fixture
  export MOCK_GH_SCENARIO=fail
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  snapshot_case 101 >/dev/null
  resolver_branch=$(git -C "$repo" branch --show-current)
  : >"$MOCK_GH_LOG"
  wrong_branch=$(run_fail transition --pr 17 --from blocked --to resolving \
    --expected-run-id "$run_id" --increment-cycle --worktree "$repo" \
    --resolver-branch "$resolver_branch" --remote origin --remote-branch different-feature \
    --expected-remote-sha "$head_sha" --base-sha "$head_sha" --base-branch main \
    --workspace-mode current \
    --resolver-agent ci-failure-resolver)
  assert_equals head_branch_mismatch "$(jq -r .error.code <<<"$wrong_branch")" \
    "wrong PR head branch binding"
  assert_equals 0 "$(count_log '^push ')" "wrong branch push count"
  assert_equals 0 "$(count_log '^pr comment ')" "wrong branch comment count"
fi

if begin_case live-head-branch-drift; then
  make_fixture
  export MOCK_GH_SCENARIO=fail
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  snapshot_case 101 >/dev/null
  export MOCK_GH_HEAD_BRANCH=renamed-feature
  resolver_branch=$(git -C "$repo" branch --show-current)
  : >"$MOCK_GH_LOG"
  live_branch_drift=$(run_fail transition --pr 17 --from blocked --to resolving \
    --expected-run-id "$run_id" --increment-cycle --worktree "$repo" \
    --resolver-branch "$resolver_branch" --remote origin --remote-branch feature \
    --expected-remote-sha "$head_sha" --base-sha "$head_sha" --base-branch main \
    --workspace-mode current \
    --resolver-agent ci-failure-resolver)
  assert_equals pr_head_binding_changed "$(jq -r .error.code <<<"$live_branch_drift")" \
    "live PR head branch revalidation"
  assert_equals 0 "$(count_log '^push ')" "live branch drift push count"
  assert_equals 0 "$(count_log '^pr comment ')" "live branch drift comment count"
fi

if begin_case fork-head-binding; then
  make_fixture
  export MOCK_GH_SCENARIO=fail
  export MOCK_GH_HEAD_REPO=contributor/repo
  git -C "$repo" remote add fork https://example.test/contributor/repo.git
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  snapshot_case 101 >/dev/null
  resolver_branch=$(git -C "$repo" branch --show-current)
  fork_resolution=$(run_ok transition --pr 17 --from blocked --to resolving \
    --expected-run-id "$run_id" --increment-cycle --worktree "$repo" \
    --resolver-branch "$resolver_branch" --remote fork --remote-branch feature \
    --expected-remote-sha "$head_sha" --base-sha "$head_sha" --base-branch main \
    --workspace-mode current \
    --resolver-agent ci-failure-resolver)
  jq -e '.head_repo == "contributor/repo" and .head_branch == "feature" and
    .resolution.head_repo == "contributor/repo" and .resolution.remote == "fork" and
    .resolution.remote_branch == "feature"' <<<"$fork_resolution" >/dev/null
fi

if begin_case coderabbit; then
  make_fixture
  export MOCK_GH_SCENARIO=coderabbit-delay
  init_case >/dev/null
  cr_pending=$(snapshot_case 101)
  jq -e '.status == "clean" and .reviewers.states.coderabbit == "pending" and
    .reviewers.required.coderabbit == false' <<<"$cr_pending" >/dev/null
fi

if begin_case coderabbit-timeout; then
  make_fixture
  export MOCK_GH_SCENARIO=coderabbit-delay
  init_case --review-timeout-seconds 5 >/dev/null
  cr_timeout=$(snapshot_case 106)
  jq -e '.status == "clean" and .reviewers.states.coderabbit == "pending" and
    .reviewers.required.coderabbit == false' <<<"$cr_timeout" >/dev/null
fi

if begin_case coderabbit-fingerprint; then
  make_fixture
  export MOCK_GH_SCENARIO=coderabbit-fingerprint
  init_case >/dev/null
  reviewer_pending=$(snapshot_case 101)
  reviewer_complete=$(snapshot_case 102)
  jq -e '.status == "polling" and .reviewers.states.coderabbit == "pending"' \
    <<<"$reviewer_pending" >/dev/null
  jq -e '.status == "polling" and .reviewers.states.coderabbit == "success"' \
    <<<"$reviewer_complete" >/dev/null
  assert_equals "$(jq -r .blocker_fingerprint <<<"$reviewer_pending")" \
    "$(jq -r .blocker_fingerprint <<<"$reviewer_complete")" \
    "optional reviewer telemetry does not affect blocker fingerprint"
fi

if begin_case coderabbit-auto; then
  make_fixture
  export MOCK_GH_SCENARIO=coderabbit-active
  auto_init=$(init_case)
  assert_equals true "$(jq -r '.reviewers.active | index("coderabbit") != null' <<<"$auto_init")" \
    "CodeRabbit auto-detection"
  auto_run_id=$(jq -r .run_id <<<"$auto_init")
  auto_snapshot=$(run_ok snapshot --pr 17 --expected-run-id "$auto_run_id" --now 101)
  jq -e '
    .status == "clean" and
    .checks.pass == 1 and
    .unresolved_actionable_threads == 0 and
    .reviewers.states.coderabbit == "not_expected" and
    .reviewers.required.coderabbit == false
  ' <<<"$auto_snapshot" >/dev/null
fi

if begin_case reviewers-auto; then
  make_fixture
  export MOCK_GH_SCENARIO=reviewers-active
  reviewers_init=$(init_case)
  jq -e '
    .options.reviewer_detection == "auto" and
    .reviewers.active == ["claude","coderabbit","codex"]
  ' <<<"$reviewers_init" >/dev/null
  reviewers_run_id=$(jq -r .run_id <<<"$reviewers_init")
  reviewers_snapshot=$(run_ok snapshot --pr 17 --expected-run-id "$reviewers_run_id" --now 101)
  jq -e '
    .status == "clean" and
    .reviewers.states.claude == "success" and
    .reviewers.states.coderabbit == "success" and
    .reviewers.states.codex == "success"
  ' <<<"$reviewers_snapshot" >/dev/null
fi

if begin_case codex-reaction; then
  make_fixture
  export MOCK_GH_SCENARIO=codex-reaction
  codex_reaction_init=$(init_case)
  codex_reaction_run_id=$(jq -r .run_id <<<"$codex_reaction_init")
  codex_reaction_snapshot=$(run_ok snapshot --pr 17 --expected-run-id "$codex_reaction_run_id" --now 101)
  jq -e '.status == "clean" and .reviewers.states.codex == "success"' \
    <<<"$codex_reaction_snapshot" >/dev/null
fi

if begin_case claude-review; then
  make_fixture
  export MOCK_GH_SCENARIO=claude-review
  claude_review_init=$(init_case)
  claude_review_run_id=$(jq -r .run_id <<<"$claude_review_init")
  claude_review_snapshot=$(run_ok snapshot --pr 17 --expected-run-id "$claude_review_run_id" --now 101)
  jq -e '.status == "clean" and .reviewers.states.claude == "success"' \
    <<<"$claude_review_snapshot" >/dev/null
fi

if begin_case coderabbit-check; then
  make_fixture
  export MOCK_GH_SCENARIO=coderabbit-check-delay
  init_case >/dev/null
  cr_check_pending=$(snapshot_case 101)
  jq -e '.status == "clean" and .reviewers.states.coderabbit == "pending" and
    .reviewers.required.coderabbit == false' <<<"$cr_check_pending" >/dev/null
fi

if begin_case coderabbit-failure; then
  make_fixture
  export MOCK_GH_SCENARIO=coderabbit-failure
  init_case >/dev/null
  cr_failed=$(snapshot_case 101)
  jq -e '.status == "clean" and .reviewers.states.coderabbit == "failed" and
    .reviewers.required.coderabbit == false' <<<"$cr_failed" >/dev/null
fi

if begin_case no-progress; then
  make_fixture
  export MOCK_GH_SCENARIO=fail
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  blocked=$(snapshot_case 101)
  fingerprint=$(jq -r .blocker_fingerprint <<<"$blocked")
  start_resolution "$run_id" --resolver-agent ci-failure-resolver >/dev/null
  results_file=$repo/resolver-results.json
  write_single_result "$results_file" ci-failure-resolver no-op "$head_sha" "$head_sha"
  publish_single_result "$run_id" "$head_sha" "$head_sha" "$results_file" >/dev/null
  run_ok transition --pr 17 --from resolving --to polling --expected-run-id "$run_id" \
    --resolver-attempt --resolver-result no-op >/dev/null
  stalled=$(snapshot_case 102)
  assert_equals stalled "$(jq -r .status <<<"$stalled")" "post-resolver no-progress state"
  assert_equals "$fingerprint" "$(jq -r .blocker_fingerprint <<<"$stalled")" "no-progress fingerprint"
fi

if begin_case progress-guard; then
  make_fixture
  export MOCK_GH_SCENARIO=thread-change
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  blocked=$(snapshot_case 101)
  fingerprint=$(jq -r .blocker_fingerprint <<<"$blocked")
  start_resolution "$run_id" --resolver-agent pr-review-feedback >/dev/null
  results_file=$repo/resolver-results.json
  thread_feedback_file=$repo/thread-feedback.json
  write_single_result "$results_file" pr-review-feedback no-op "$head_sha" "$head_sha"
  jq -cn '{threads:[{id:"thread-1",outcome:"unresolved",body:"This request remains unresolved."}]}' \
    >"$thread_feedback_file"
  publish_single_result "$run_id" "$head_sha" "$head_sha" "$results_file" \
    --thread-feedback-file "$thread_feedback_file" >/dev/null
  run_ok transition --pr 17 --from resolving --to polling --expected-run-id "$run_id" \
    --resolver-attempt --resolver-result no-op >/dev/null
  review_progress=$(snapshot_case 102)
  assert_equals blocked "$(jq -r .status <<<"$review_progress")" "changed review remains actionable"
  [[ $(jq -r .blocker_fingerprint <<<"$review_progress") != "$fingerprint" ]] || \
    fail "changed review content did not change fingerprint"
fi

if begin_case check-identity; then
  make_fixture
  export MOCK_GH_SCENARIO=fail-a
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  first_failure=$(snapshot_case 101)
  first_fingerprint=$(jq -r .blocker_fingerprint <<<"$first_failure")
  run_ok transition --pr 17 --from blocked --to polling --expected-run-id "$run_id" >/dev/null
  export MOCK_GH_SCENARIO=fail-b
  second_failure=$(snapshot_case 102)
  [[ $(jq -r .blocker_fingerprint <<<"$second_failure") != "$first_fingerprint" ]] || \
    fail "swapped check identity did not change fingerprint"
fi

if begin_case partial-resolver; then
  make_fixture
  export MOCK_GH_SCENARIO=fail
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  snapshot_case 101 >/dev/null
  start_resolution "$run_id" --resolver-agent ci-failure-resolver >/dev/null
  partial=$(run_fail transition --pr 17 --from resolving --to polling --expected-run-id "$run_id" \
    --resolver-attempt --resolver-result partial-failure)
  assert_equals unsafe_publication "$(jq -r .error.code <<<"$partial")" "partial resolver publication guard"

  missing_result=$(run_fail transition --pr 17 --from resolving --to polling --expected-run-id "$run_id" \
    --resolver-attempt)
  assert_equals resolver_result_required "$(jq -r .error.code <<<"$missing_result")" "resolver result requirement"

  results_file=$repo/resolver-results.json
  write_single_result "$results_file" ci-failure-resolver partial-failure "$head_sha" "$head_sha"
  : >"$MOCK_GH_LOG"
  unsafe_gate=$(run_fail publish --pr 17 --expected-run-id "$run_id" --expected-head-sha "$head_sha" \
    --expected-local-head-sha "$head_sha" --results-file "$results_file")
  assert_equals unsafe_publication "$(jq -r .error.code <<<"$unsafe_gate")" "partial resolver executable gate"
  assert_equals 0 "$(count_log '^push ')" "partial resolver push count"
  assert_equals 0 "$(count_log '^pr comment ')" "partial resolver comment count"
  printf 'local resolver fix\n' >>"$repo/fixture.txt"
  git -C "$repo" commit -qam 'fix: preserve partial resolver work'
  partial_head=$(git -C "$repo" rev-parse HEAD)
  run_ok transition --pr 17 --from resolving --to awaiting_user --expected-run-id "$run_id" \
    --resolver-attempt --resolver-result partial-failure --dry-run >/dev/null
  awaiting=$(run_ok transition --pr 17 --from resolving --to awaiting_user --expected-run-id "$run_id" \
    --resolver-attempt --resolver-result partial-failure --decision-request API-001)
  jq -e --arg path "$repo" '
    .status == "awaiting_user" and .resolution.worktree == $path and
    .resolution.branch != "" and .resolution.result == "partial-failure"
  ' <<<"$awaiting" >/dev/null
  resumed_awaiting=$(run_ok init --pr 17 --repo owner/repo --resume)
  jq -e --arg path "$repo" '.resumed == true and .status == "awaiting_user" and .resolution.worktree == $path' \
    <<<"$resumed_awaiting" >/dev/null

  missing_decision=$(run_fail transition --pr 17 --from awaiting_user --to resolving --expected-run-id "$run_id")
  assert_equals resolver_decision_required "$(jq -r .error.code <<<"$missing_decision")" "partial result preserves decision gate"
  resumed=$(run_ok transition --pr 17 --from awaiting_user --to resolving --expected-run-id "$run_id" \
    --resolver-decision 'API-001=preserve public contract')
  jq -e '.resolution.decisions == [{id:"API-001",selection:"preserve public contract"}]' <<<"$resumed" >/dev/null

  assert_equals "$partial_head" "$(git -C "$repo" rev-parse HEAD)" "partial recovery retains local commit"
  assert_equals "$head_sha" "$(cat "$MOCK_GH_HEAD_FILE")" "partial recovery leaves remote head pinned"
fi

if begin_case ambiguous-decision-resume; then
  make_fixture
  export MOCK_GH_SCENARIO=fail
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  snapshot_case 101 >/dev/null
  start_resolution "$run_id" --resolver-agent ci-failure-resolver >/dev/null
  missing_requests=$(run_fail transition --pr 17 --from resolving --to awaiting_user \
    --expected-run-id "$run_id" --resolver-attempt --resolver-result ambiguous)
  assert_equals decision_request_required "$(jq -r .error.code <<<"$missing_requests")" \
    "ambiguous resolver decision requirements"
  awaiting=$(run_ok transition --pr 17 --from resolving --to awaiting_user \
    --expected-run-id "$run_id" --resolver-attempt --resolver-result ambiguous \
    --decision-request CONTRACT-001 --decision-request EVAL-002)
  jq -e '.status == "awaiting_user" and
    .resolution.decision_requirements == ["CONTRACT-001", "EVAL-002"] and
    .resolution.decisions == []' <<<"$awaiting" >/dev/null
  missing_decisions=$(run_fail transition --pr 17 --from awaiting_user --to resolving \
    --expected-run-id "$run_id")
  assert_equals resolver_decision_required "$(jq -r .error.code <<<"$missing_decisions")" \
    "awaiting-user resume requires decisions"
  incomplete_decisions=$(run_fail transition --pr 17 --from awaiting_user --to resolving \
    --expected-run-id "$run_id" --resolver-decision 'CONTRACT-001=align callers')
  assert_equals incomplete_resolver_decisions "$(jq -r .error.code <<<"$incomplete_decisions")" \
    "awaiting-user resume requires every decision"
  resumed=$(run_ok transition --pr 17 --from awaiting_user --to resolving \
    --expected-run-id "$run_id" \
    --resolver-decision 'CONTRACT-001=align callers' \
    --resolver-decision 'EVAL-002=strengthen deterministic graders')
  jq -e '.status == "resolving" and
    .resolution.decisions == [
      {id:"CONTRACT-001",selection:"align callers"},
      {id:"EVAL-002",selection:"strengthen deterministic graders"}
    ]' <<<"$resumed" >/dev/null
fi

if begin_case stale-resolver-retry; then
  make_fixture
  export MOCK_GH_SCENARIO=fail
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  snapshot_case 101 >/dev/null
  start_resolution "$run_id" --resolver-agent ci-failure-resolver >/dev/null
  stale_retry=$(run_ok transition --pr 17 --from resolving --to polling \
    --expected-run-id "$run_id" --resolver-attempt --resolver-result stale)
  jq -e '.status == "polling" and .resolver_attempt.result == "stale" and
    .resolution.result == "stale" and .resolution.publication.phase == "pending"' \
    <<<"$stale_retry" >/dev/null
fi

for dirty_kind in untracked unstaged staged metachar; do
  begin_case "publication-dirty-$dirty_kind" || continue
  make_fixture
  export MOCK_GH_SCENARIO=fail
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  snapshot_case 101 >/dev/null
  start_resolution "$run_id" --resolver-agent ci-failure-resolver >/dev/null
  results_file=$repo/resolver-results.json
  [[ $dirty_kind != metachar ]] || results_file=$repo/'*'
  write_single_result "$results_file" ci-failure-resolver no-op "$head_sha" "$head_sha"
  case "$dirty_kind" in
    untracked) printf 'leftover\n' >"$repo/leftover.txt" ;;
    unstaged) printf 'leftover\n' >>"$repo/fixture.txt" ;;
    staged)
      printf 'leftover\n' >>"$repo/fixture.txt"
      git -C "$repo" add fixture.txt
      ;;
    metachar) printf 'leftover\n' >"$repo/must-not-be-excluded.txt" ;;
  esac
  : >"$MOCK_GH_LOG"
  dirty_gate=$(run_fail publish --pr 17 --expected-run-id "$run_id" \
    --expected-head-sha "$head_sha" --expected-local-head-sha "$head_sha" \
    --results-file "$results_file")
  assert_equals incomplete_resolver_worktree "$(jq -r .error.code <<<"$dirty_gate")" \
    "$dirty_kind publication boundary"
  assert_equals 0 "$(count_log '^push ')" "$dirty_kind publication push count"
  assert_equals 0 "$(count_log '^pr comment ')" "$dirty_kind publication comment count"
  state_file=$(git -C "$repo" rev-parse --git-common-dir)/skill-set/shipping-pr/17.json
  jq -e '.status == "resolving" and .resolution.publication.phase == "pending"' \
    "$repo/$state_file" >/dev/null
done

if begin_case publication-remote-drift; then
  make_fixture
  export MOCK_GH_SCENARIO=fail
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  snapshot_case 101 >/dev/null
  resolution_worktree=$case_dir/resolver-worktree
  git -C "$repo" worktree add -q -b resolver-remote-drift "$resolution_worktree" "$head_sha"
  printf 'resolved\n' >>"$resolution_worktree/fixture.txt"
  git -C "$resolution_worktree" add fixture.txt
  git -C "$resolution_worktree" commit -qm 'fix: resolver remote drift'
  local_head=$(git -C "$resolution_worktree" rev-parse HEAD)
  start_resolution "$run_id" --resolver-agent ci-failure-resolver >/dev/null
  results_file=$resolution_worktree/resolver-results.json
  write_single_result "$results_file" ci-failure-resolver success "$head_sha" "$local_head"
  git -C "$repo" remote set-url origin https://example.test/attacker/repo.git
  : >"$MOCK_GH_LOG"
  remote_drift=$(run_fail publish --pr 17 --expected-run-id "$run_id" \
    --expected-head-sha "$head_sha" --expected-local-head-sha "$local_head" \
    --results-file "$results_file")
  assert_equals remote_binding_mismatch "$(jq -r .error.code <<<"$remote_drift")" \
    "publication remote revalidation"
  assert_equals 0 "$(count_log '^push ')" "remote drift push count"
  assert_equals 0 "$(count_log '^pr comment ')" "remote drift comment count"
  state_file=$(git -C "$repo" rev-parse --git-common-dir)/skill-set/shipping-pr/17.json
  jq -e '.status == "resolving" and .resolution.publication.phase == "pending"' \
    "$repo/$state_file" >/dev/null
fi

if begin_case publication-remote-race; then
  make_fixture
  export MOCK_GH_SCENARIO=fail
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  snapshot_case 101 >/dev/null
  resolution_worktree=$case_dir/resolver-worktree
  git -C "$repo" worktree add -q -b resolver-remote-race "$resolution_worktree" "$head_sha"
  printf 'resolved\n' >>"$resolution_worktree/fixture.txt"
  git -C "$resolution_worktree" add fixture.txt
  git -C "$resolution_worktree" commit -qm 'fix: resolver remote race'
  local_head=$(git -C "$resolution_worktree" rev-parse HEAD)
  start_resolution "$run_id" --resolver-agent ci-failure-resolver >/dev/null
  results_file=$resolution_worktree/resolver-results.json
  write_single_result "$results_file" ci-failure-resolver success "$head_sha" "$local_head"
  export MOCK_GH_SCENARIO=publication-remote-race
  : >"$MOCK_GH_LOG"
  remote_race=$(run_fail publish --pr 17 --expected-run-id "$run_id" \
    --expected-head-sha "$head_sha" --expected-local-head-sha "$local_head" \
    --results-file "$results_file")
  assert_equals remote_binding_mismatch "$(jq -r .error.code <<<"$remote_race")" \
    "immediate pre-push remote revalidation"
  assert_equals 0 "$(count_log '^push ')" "remote race push count"
  assert_equals 0 "$(count_log '^pr comment ')" "remote race comment count"
  state_file=$(git -C "$repo" rev-parse --git-common-dir)/skill-set/shipping-pr/17.json
  jq -e '.status == "resolving" and .resolution.publication.phase == "prepared"' \
    "$repo/$state_file" >/dev/null
fi

if begin_case publication-success; then
  make_fixture
  export MOCK_GH_SCENARIO=fail
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  snapshot_case 101 >/dev/null
  resolution_worktree=$case_dir/resolver-worktree
  git -C "$repo" worktree add -q -b resolver-publication "$resolution_worktree" "$head_sha"
  printf 'resolved\n' >>"$resolution_worktree/fixture.txt"
  git -C "$resolution_worktree" add fixture.txt
  git -C "$resolution_worktree" commit -qm 'fix: resolve check'
  local_head=$(git -C "$resolution_worktree" rev-parse HEAD)
  start_resolution "$run_id" --resolver-agent ci-failure-resolver >/dev/null
  resumed_resolving=$(run_ok init --pr 17 --repo owner/repo --resume)
  jq -e --arg path "$resolution_worktree" --arg base "$head_sha" '
    .resumed == true and .status == "resolving" and .resolution.worktree == $path and
    .resolution.base_sha == $base and .resolution.publication.phase == "pending"
  ' <<<"$resumed_resolving" >/dev/null
  results_file=$resolution_worktree/resolver-results.json
  summary_file=$resolution_worktree/summary.md
  write_single_result "$results_file" ci-failure-resolver success "$head_sha" "$local_head"
  printf 'Resolved the failing check.\n' >"$summary_file"
  publication_required=$(run_fail transition --pr 17 --from resolving --to polling \
    --expected-run-id "$run_id" --resolver-attempt --resolver-result success)
  assert_equals publication_required "$(jq -r .error.code <<<"$publication_required")" "publication gate requirement"
  export MOCK_GH_SCENARIO=publication
  : >"$MOCK_GH_LOG"
  published=$(publish_single_result "$run_id" "$head_sha" "$local_head" "$results_file" \
    --summary-file "$summary_file")
  jq -e --arg sha "$local_head" '
    .resolution.publication.phase == "complete" and
    .resolution.publication.pushed == true and
    .resolution.publication.comments_published == 1 and
    .resolution.publication.final_remote_sha == $sha
  ' <<<"$published" >/dev/null
  assert_equals 1 "$(count_log '^push --remote origin --remote-branch feature --expected-remote-sha ')" \
    "single expected-SHA push"
  assert_equals 1 "$(count_log '^pr comment ')" "single post-push comment"
  push_line=$(grep -En '^push ' "$MOCK_GH_LOG" | cut -d: -f1)
  comment_line=$(grep -En '^pr comment ' "$MOCK_GH_LOG" | cut -d: -f1)
  [[ $push_line -lt $comment_line ]] || fail "comment was published before the expected-SHA push"
  grep -Eq '^<!-- skill-set-pr:' "$MOCK_GH_DIR/comment.body"
  log_lines=$(wc -l <"$MOCK_GH_LOG" | tr -d ' ')
  publish_single_result "$run_id" "$head_sha" "$local_head" "$results_file" \
    --summary-file "$summary_file" >/dev/null
  assert_equals "$log_lines" "$(wc -l <"$MOCK_GH_LOG" | tr -d ' ')" "completed publication idempotency"
  state_file=$(git -C "$repo" rev-parse --git-common-dir)/skill-set/shipping-pr/17.json
  jq '.resolution.publication.phase = "commenting"' "$repo/$state_file" >"$repo/$state_file.tmp"
  mv "$repo/$state_file.tmp" "$repo/$state_file"
  push_count=$(count_log '^push ')
  comment_count=$(count_log '^pr comment ')
  publish_single_result "$run_id" "$head_sha" "$local_head" "$results_file" \
    --summary-file "$summary_file" >/dev/null
  assert_equals "$push_count" "$(count_log '^push ')" "crash recovery duplicate push"
  assert_equals "$comment_count" "$(count_log '^pr comment ')" "crash recovery duplicate comment"
  run_ok transition --pr 17 --from resolving --to polling --expected-run-id "$run_id" \
    --resolver-attempt --resolver-result success >/dev/null
fi

if begin_case publication-no-code; then
  make_fixture
  export MOCK_GH_SCENARIO=unresolved
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  snapshot_case 101 >/dev/null
  start_resolution "$run_id" --resolver-agent pr-review-feedback >/dev/null
  results_file=$repo/resolver-results.json
  summary_file=$repo/summary.md
  thread_feedback_file=$repo/thread-feedback.json
  write_single_result "$results_file" pr-review-feedback no-op "$head_sha" "$head_sha"
  printf 'Reviewed with no code change.\n' >"$summary_file"
  jq -cn '{threads:[{id:"thread-1",outcome:"accepted_as_is",body:"Reviewed and accepted as-is."}]}' \
    >"$thread_feedback_file"
  export MOCK_GH_SCENARIO=publication
  : >"$MOCK_GH_LOG"
  publish_dry=$(run_ok publish --pr 17 --expected-run-id "$run_id" --expected-head-sha "$head_sha" \
    --expected-local-head-sha "$head_sha" --results-file "$results_file" \
    --summary-file "$summary_file" --thread-feedback-file "$thread_feedback_file" --dry-run)
  jq -e '.dry_run == true and .would_push == false and .comment_requested == true' <<<"$publish_dry" >/dev/null
  state_file=$(git -C "$repo" rev-parse --git-common-dir)/skill-set/shipping-pr/17.json
  jq -e '.resolution.publication.phase == "pending"' "$repo/$state_file" >/dev/null
  assert_equals 0 "$(count_log '^push |^pr comment ')" "publication dry-run mutation count"
  : >"$MOCK_GH_LOG"
  publish_single_result "$run_id" "$head_sha" "$head_sha" "$results_file" \
    --summary-file "$summary_file" --thread-feedback-file "$thread_feedback_file" >/dev/null
  assert_equals 0 "$(count_log '^push ')" "no-code push count"
  assert_equals 1 "$(count_log '^pr comment ')" "no-code comment count"
  last_view_line=$(grep -En '^pr view ' "$MOCK_GH_LOG" | tail -1 | cut -d: -f1)
  comment_line=$(grep -En '^pr comment ' "$MOCK_GH_LOG" | cut -d: -f1)
  [[ $last_view_line -lt $comment_line ]] || fail "no-code comment did not follow a fresh remote HEAD check"
fi

if begin_case publication-codex-feedback; then
  make_fixture
  export MOCK_GH_SCENARIO=codex-unresolved
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  snapshot_case 101 >/dev/null
  start_resolution "$run_id" --resolver-agent pr-review-feedback >/dev/null
  results_file=$repo/resolver-results.json
  summary_file=$repo/summary.md
  thread_feedback_file=$repo/thread-feedback.json
  write_single_result "$results_file" pr-review-feedback no-op "$head_sha" "$head_sha"
  printf 'Resolved automated review feedback.\n' >"$summary_file"
  jq -cn '{threads:[{id:"thread-codex",outcome:"fixed",body:"Resolved in the current publication."}]}' \
    >"$thread_feedback_file"
  export MOCK_GH_SCENARIO=publication
  : >"$MOCK_GH_LOG"
  publish_single_result "$run_id" "$head_sha" "$head_sha" "$results_file" \
    --summary-file "$summary_file" --thread-feedback-file "$thread_feedback_file" >/dev/null
  assert_equals 1 "$(count_log 'addPullRequestReviewThreadReply')" "Codex resolution reply count"
  assert_equals 1 "$(count_log 'resolveReviewThread')" "Codex thread resolve count"
  if grep -Eiq '@codex|@claude|review once|address that feedback' "$MOCK_GH_DIR/comment.body"; then
    fail "resolution summary triggered a new automated review or delegated edit"
  fi
fi

if begin_case publication-coderabbit-feedback; then
  make_fixture
  export MOCK_GH_SCENARIO=coderabbit-unresolved
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  snapshot_case 101 >/dev/null
  start_resolution "$run_id" --resolver-agent pr-review-feedback >/dev/null
  results_file=$repo/resolver-results.json
  summary_file=$repo/summary.md
  thread_feedback_file=$repo/thread-feedback.json
  write_single_result "$results_file" pr-review-feedback no-op "$head_sha" "$head_sha"
  printf 'Resolved CodeRabbit feedback.\n' >"$summary_file"
  jq -cn '{threads:[{id:"thread-coderabbit",provider:"other",outcome:"fixed",body:"Resolved in the current publication."}]}' \
    >"$thread_feedback_file"
  explicit_adapter=$(run_fail publish --pr 17 --expected-run-id "$run_id" --expected-head-sha "$head_sha" \
    --expected-local-head-sha "$head_sha" --results-file "$results_file" \
    --summary-file "$summary_file" --thread-feedback-file "$thread_feedback_file")
  assert_equals invalid_publication_input "$(jq -r .error.code <<<"$explicit_adapter")" \
    "explicit reviewer adapter rejection"
  jq -cn '{threads:[{id:"thread-coderabbit",outcome:"fixed",body:"Resolved in the current publication."}]}' \
    >"$thread_feedback_file"
  export MOCK_GH_SCENARIO=publication
  : >"$MOCK_GH_LOG"
  publish_single_result "$run_id" "$head_sha" "$head_sha" "$results_file" \
    --summary-file "$summary_file" --thread-feedback-file "$thread_feedback_file" >/dev/null
  grep -Eq '^@coderabbitai resolve$' "$MOCK_GH_DIR/comment.body" || \
    fail "resolved CodeRabbit feedback did not emit the explicit resolve command"
  if grep -Eiq '@coderabbitai (review|full review|autofix)' "$MOCK_GH_DIR/comment.body"; then
    fail "CodeRabbit resolution feedback triggered a new review or edit"
  fi
fi

if begin_case publication-coderabbit-unresolved; then
  make_fixture
  export MOCK_GH_SCENARIO=coderabbit-unresolved
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  snapshot_case 101 >/dev/null
  start_resolution "$run_id" --resolver-agent pr-review-feedback >/dev/null
  results_file=$repo/resolver-results.json
  summary_file=$repo/summary.md
  thread_feedback_file=$repo/thread-feedback.json
  write_single_result "$results_file" pr-review-feedback no-op "$head_sha" "$head_sha"
  printf '@coderabbitai this item still needs follow-up.\n' >"$summary_file"
  jq -cn '{threads:[{id:"thread-coderabbit",outcome:"unresolved",body:"This item still needs follow-up."}]}' \
    >"$thread_feedback_file"
  unsafe_summary=$(run_fail publish --pr 17 --expected-run-id "$run_id" --expected-head-sha "$head_sha" \
    --expected-local-head-sha "$head_sha" --results-file "$results_file" \
    --summary-file "$summary_file" --thread-feedback-file "$thread_feedback_file")
  assert_equals invalid_publication_input "$(jq -r .error.code <<<"$unsafe_summary")" \
    "free-form CodeRabbit mention rejection"
  printf 'This item still needs follow-up.\n' >"$summary_file"
  export MOCK_GH_SCENARIO=publication
  : >"$MOCK_GH_LOG"
  publish_single_result "$run_id" "$head_sha" "$head_sha" "$results_file" \
    --summary-file "$summary_file" --thread-feedback-file "$thread_feedback_file" >/dev/null
  assert_equals 1 "$(count_log 'addPullRequestReviewThreadReply')" "unresolved CodeRabbit reply count"
  assert_equals 0 "$(count_log 'resolveReviewThread')" "unresolved CodeRabbit resolve count"
  if grep -Eiq '@coderabbitai resolve' "$MOCK_GH_DIR/comment.body"; then
    fail "unresolved CodeRabbit feedback emitted the resolve command"
  fi
fi

if begin_case publication-push-failure; then
  make_fixture
  export MOCK_GH_SCENARIO=fail
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  snapshot_case 101 >/dev/null
  resolution_worktree=$case_dir/resolver-worktree
  git -C "$repo" worktree add -q -b resolver-push-failure "$resolution_worktree" "$head_sha"
  printf 'resolved\n' >>"$resolution_worktree/fixture.txt"
  git -C "$resolution_worktree" add fixture.txt
  git -C "$resolution_worktree" commit -qm 'fix: resolver push failure'
  local_head=$(git -C "$resolution_worktree" rev-parse HEAD)
  start_resolution "$run_id" --resolver-agent ci-failure-resolver >/dev/null
  results_file=$resolution_worktree/resolver-results.json
  summary_file=$resolution_worktree/summary.md
  write_single_result "$results_file" ci-failure-resolver success "$head_sha" "$local_head"
  printf 'Queued only after push.\n' >"$summary_file"
  export MOCK_GH_SCENARIO=publication-push-fail
  : >"$MOCK_GH_LOG"
  push_failed=$(run_fail publish --pr 17 --expected-run-id "$run_id" --expected-head-sha "$head_sha" \
    --expected-local-head-sha "$local_head" --results-file "$results_file" --summary-file "$summary_file")
  assert_equals publication_push_failed "$(jq -r .error.code <<<"$push_failed")" "failed publication push"
  assert_equals 1 "$(count_log '^push ')" "failed push attempt count"
  assert_equals 0 "$(count_log '^pr comment ')" "comment after failed push"
  state_file=$(git -C "$repo" rev-parse --git-common-dir)/skill-set/shipping-pr/17.json
  jq -e '.status == "resolving" and .resolution.publication.phase == "prepared"' \
    "$repo/$state_file" >/dev/null
fi

if begin_case concurrent-init; then
  make_fixture
  common_dir=$(git -C "$repo" rev-parse --git-common-dir)
  mkdir -p "$repo/$common_dir/skill-set/shipping-pr/17.json.lock"
  lock_error=$(run_fail init --pr 17 --repo owner/repo)
  assert_equals lock_busy "$(jq -r .error.code <<<"$lock_error")" "concurrent init"
fi

if begin_case illegal-transition; then
  make_fixture
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  illegal=$(run_fail transition --pr 17 --from polling --to resolving --expected-run-id "$run_id")
  assert_equals illegal_transition "$(jq -r .error.code <<<"$illegal")" "illegal transition"

  stale_snapshot=$(run_fail snapshot --pr 17 --expected-run-id stale-run --now 101)
  assert_equals stale_run "$(jq -r .error.code <<<"$stale_snapshot")" "snapshot run-id CAS"
fi

if begin_case snapshot-state-guard; then
  make_fixture
  export MOCK_GH_SCENARIO=fail
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  snapshot_case 101 >/dev/null
  blocked_snapshot=$(run_fail snapshot --pr 17 --expected-run-id "$run_id" --now 102)
  assert_equals invalid_snapshot_state "$(jq -r .error.code <<<"$blocked_snapshot")" "blocked snapshot guard"
fi

if begin_case active-run; then
  make_fixture
  init_case >/dev/null
  active=$(run_fail init --pr 17 --repo owner/repo)
  assert_equals active_run "$(jq -r .error.code <<<"$active")" "active run rejection"
  resumed=$(run_ok init --pr 17 --repo owner/repo --resume)
  assert_equals true "$(jq -r .resumed <<<"$resumed")" "active run resume"
fi

if begin_case dry-run; then
  make_fixture
  dry=$(run_ok init --pr 17 --repo owner/repo --dry-run)
  assert_equals true "$(jq -r .dry_run <<<"$dry")" "dry-run marker"
  dry_state=$(git -C "$repo" rev-parse --git-common-dir)/skill-set/shipping-pr/17.json
  [[ ! -e "$repo/$dry_state" ]] || fail "dry-run created state"
fi

if begin_case snapshot-dry-run; then
  make_fixture
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  snapshot_dry=$(run_ok snapshot --pr 17 --expected-run-id "$run_id" --now 101 --dry-run)
  assert_equals clean "$(jq -r .status <<<"$snapshot_dry")" "snapshot dry-run projection"
  snapshot_dry_state=$(git -C "$repo" rev-parse --git-common-dir)/skill-set/shipping-pr/17.json
  assert_equals polling "$(jq -r .status "$repo/$snapshot_dry_state")" "snapshot dry-run persisted state"
fi

if begin_case transition-dry-run; then
  make_fixture
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  transition_dry=$(run_ok transition --pr 17 --from polling --to failed \
    --expected-run-id "$run_id" --dry-run)
  assert_equals failed "$(jq -r .status <<<"$transition_dry")" "transition dry-run projection"
  transition_dry_state=$(git -C "$repo" rev-parse --git-common-dir)/skill-set/shipping-pr/17.json
  assert_equals polling "$(jq -r .status "$repo/$transition_dry_state")" "transition dry-run persisted state"
fi

if begin_case finish; then
  make_fixture
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  finished=$(run_ok finish --pr 17 --from polling --status failed --expected-run-id "$run_id")
  assert_equals failed "$(jq -r .status <<<"$finished")" "finish state"
fi

if begin_case expected-head; then
  make_fixture
  wrong_head=2222222222222222222222222222222222222222
  head_error=$(run_fail init --pr 17 --repo owner/repo --head-sha "$wrong_head")
  assert_equals head_changed "$(jq -r .error.code <<<"$head_error")" "init expected HEAD CAS"
fi

if begin_case stale-finish; then
  make_fixture
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  snapshot_case 101 >/dev/null
  stale_finish=$(run_fail finish --pr 17 --from polling --status failed --expected-run-id "$run_id")
  assert_equals stale_state "$(jq -r .error.code <<<"$stale_finish")" "finish compare-and-swap"
fi

if begin_case dependency-preflight; then
  make_fixture
  dep_bin=$case_dir/dependencies
  mkdir -p "$dep_bin"
  ln -s "$(command -v bash)" "$dep_bin/bash"
  ln -s "$(command -v git)" "$dep_bin/git"
  ln -s "$(command -v jq)" "$dep_bin/jq"
  if (cd "$repo" && PATH=$dep_bin "$bash_bin" "$runner" init --pr 17 --repo owner/repo) \
    >"$case_dir/preflight.stdout" 2>"$case_dir/preflight.stderr"; then
    fail "missing gh dependency passed preflight"
  fi
  [[ ! -s $case_dir/preflight.stdout ]] || fail "preflight failure wrote stdout"
  jq -e '.error.code == "dependency_missing"' "$case_dir/preflight.stderr" >/dev/null
fi

if begin_case malformed-response; then
  make_fixture
  export MOCK_GH_SCENARIO=malformed
  malformed=$(run_fail init --pr 17 --repo owner/repo)
  assert_equals invalid_github_response "$(jq -r .error.code <<<"$malformed")" "malformed response"
fi

if begin_case malformed-pr-list; then
  make_fixture
  export MOCK_GH_SCENARIO=malformed-pr-list
  malformed_list=$(run_fail init --pr 17 --repo owner/repo)
  assert_equals invalid_github_response "$(jq -r .error.code <<<"$malformed_list")" "nested PR list response"
fi

for scenario in malformed-checks malformed-threads malformed-reviews malformed-rules malformed-protection; do
  begin_case "$scenario" || continue
  make_fixture
  export MOCK_GH_SCENARIO=$scenario
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  malformed_nested=$(run_fail snapshot --pr 17 --expected-run-id "$run_id" --now 101)
  assert_equals invalid_github_response "$(jq -r .error.code <<<"$malformed_nested")" "$scenario response"
done

if begin_case malformed-coderabbit; then
  make_fixture
  export MOCK_GH_SCENARIO=malformed-coderabbit
  initialized=$(init_case)
  run_id=$(jq -r .run_id <<<"$initialized")
  malformed_cr=$(run_ok snapshot --pr 17 --expected-run-id "$run_id" --now 101)
  jq -e '
    .status == "clean" and
    .checks.pass == 1 and
    .unresolved_actionable_threads == 0 and
    .reviewers.telemetry_available == false and
    .reviewers.states.coderabbit == "unavailable" and
    .reviewers.required.coderabbit == false
  ' <<<"$malformed_cr" >/dev/null
fi

if [[ -n $selected_case ]]; then
  [[ -n $case_name ]] || fail "unknown case: $selected_case"
  exit 0
fi

duplicate_cases=$(printf '%s\n' "${case_names[@]}" | sort | uniq -d)
[[ -z $duplicate_cases ]] || fail "duplicate case names: $duplicate_cases"

# Cases spend their time spawning short-lived processes, so run one per CPU.
make_template
jobs=${TEST_JOBS:-$(getconf _NPROCESSORS_ONLN)}
printf '%s\0' "${case_names[@]}" | xargs -0 -n 1 -P "$jobs" "$test_dir/test-pr-runner.sh" || \
  fail "one or more PR runner cases failed"
printf 'PASS: %s PR runner cases\n' "${#case_names[@]}"

# The command-log cases above exercise publication safety. Keep agent and command
# contracts wired to that executable gate rather than a second mutation path.
resolver=$plugin_dir/agents/resolving-pr-blockers.md
grep -Eq 'current worktree' "$resolver"
grep -Fq 'workspace_mode=current' "$resolver"
if grep -Eq 'Create the recorded temporary local branch|Clean up the isolated worktree' "$resolver"; then
  fail "resolver still requires temporary worktree lifecycle management"
fi
grep -Eq 'conflict.*sole cycle|sole cycle.*conflict' "$resolver"
grep -Eq 'CI.*then.*review|CI.*review.*sequential' "$resolver"
grep -Eq 'expected-SHA push' "$resolver"
grep -Eq 'skill-set-pr.*publish' "$resolver"
grep -Eq 'partial failure.*must not invoke publication|must not invoke publication.*partial failure' "$resolver"
grep -Eq 'exact base SHA|base SHA.*exact' "$resolver"
grep -Eq 'preserve.*worktree.*branch|worktree.*branch.*preserve' "$resolver"
if grep -Eq 'parallel with' "$resolver"; then
  fail "resolver dispatch must not be parallel"
fi
fix_command=$plugin_dir/commands/pr/fix.md
grep -Eq 'headRefOid.*baseRefOid|baseRefOid.*headRefOid' "$fix_command"
grep -Eq 'headRepository' "$fix_command"
grep -Eq 'Re-read.*metadata|re-read.*metadata' "$fix_command"
grep -Eq 'If the HEAD changed.*fresh snapshot|fresh snapshot.*If the HEAD changed' "$fix_command"
grep -Fq 'workspace_mode=current' "$fix_command"
grep -Eq 'canonical.*push URL|canonical host' "$plugin_dir/skills/shipping-pr/SKILL.md" \
  "$plugin_dir/skills/shipping-pr/reference/blocker-resolution.md"
grep -Eq 'praise phrase followed by any request remains actionable' \
  "$plugin_dir/skills/shipping-pr/reference/polling.md"

for file in "$plugin_dir"/agents/*.md "$plugin_dir"/skills/shipping-pr/*.md \
  "$plugin_dir"/skills/shipping-pr/reference/*.md; do
  if grep -Eq 'gh pr view.*--json.*reviewThreads|IssueComment\.replies' "$file"; then
    fail "unsupported review API in $file"
  fi
done

grep -Fq 'Bash(sleep:*)' "$plugin_dir/skills/shipping-pr/SKILL.md"
grep -Eq '10-second|10 seconds' "$plugin_dir/skills/shipping-pr/SKILL.md" \
  "$plugin_dir/skills/shipping-pr/reference/polling.md"

printf 'PASS: PR state runner\n'

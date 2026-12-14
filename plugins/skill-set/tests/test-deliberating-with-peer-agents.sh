#!/usr/bin/env bash

set -euo pipefail

test_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
plugin_dir=$(cd -- "$test_dir/.." && pwd)
# shellcheck source=plugins/skill-set/tests/test-helper.sh
source "$test_dir/test-helper.sh"

skill_file=$plugin_dir/skills/deliberating-with-peer-agents/SKILL.md

assert_file "$skill_file"
grep -Fq 'Codex, Claude, and Antigravity (agy)' "$skill_file" || \
  fail 'deliberation must name the default roster'
grep -Fq 'continue that session for follow-up exchanges' "$skill_file" || \
  fail 'deliberation availability must require follow-up exchanges'
grep -Fq 'If only one is available, deliberate with that single peer' "$skill_file" || \
  fail 'deliberation must accept a single available peer'
grep -Fq 'An explicit single participant is valid' "$skill_file" || \
  fail 'deliberation must accept a single requested peer'
grep -Fq 'write its own complete proposal before reading the peer' "$skill_file" || \
  fail 'single-peer deliberation must keep the coordinator proposal independent'
grep -Fq 'An explicit participant list replaces the default roster' "$skill_file" || \
  fail 'explicit participants must replace the default roster'
grep -Fq 'pass no model override' "$skill_file" || \
  fail 'deliberation must use each provider default model'

if grep -Eiq '(^|[^[:alnum:]_-])(orca|spawn_agent|Agent tool|Task tool|codex[[:space:]]+exec|claude[[:space:]]+-p|agy[[:space:]]+(-p|-i|--print|--prompt|--prompt-interactive))([^[:alnum:]_-]|$)' "$skill_file"; then
  fail 'deliberation must not prescribe a delegation tool or command'
fi

grep -Fq 'Use when the user asks for a discussion among agents or models' "$skill_file" || \
  fail 'deliberation must trigger on a requested discussion among agents'
grep -Fq 'the request need not mention consensus, rounds, or a joint proposal' "$skill_file" || \
  fail 'deliberation must not require consensus wording'
grep -Fq 'give it to every participant unchanged, with no defense of it and no expected verdict' "$skill_file" || \
  fail 'an existing plan must reach every participant unchanged and undefended'
grep -Fq 'the complete proposal is the participant'"'"'s own assessment of it' "$skill_file" || \
  fail 'participants must assess an existing plan independently'

printf 'PASS: peer deliberation roster and host neutrality\n'

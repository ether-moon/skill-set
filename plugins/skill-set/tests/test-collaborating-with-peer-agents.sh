#!/usr/bin/env bash

set -euo pipefail

test_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
plugin_dir=$(cd -- "$test_dir/.." && pwd)
# shellcheck source=plugins/skill-set/tests/test-helper.sh
source "$test_dir/test-helper.sh"

skill_file=$plugin_dir/skills/collaborating-with-peer-agents/SKILL.md
evals_dir=$plugin_dir/evals/collaborating-with-peer-agents
reviewing_skill=$plugin_dir/skills/reviewing-with-peer-agents/SKILL.md
deliberating_skill=$plugin_dir/skills/deliberating-with-peer-agents/SKILL.md

assert_file "$skill_file"

# Roles and authority.
grep -Fq '**Inspector.**' "$skill_file" || \
  fail 'collaboration must define the inspector role'
grep -Fq '**Copilot.**' "$skill_file" || \
  fail 'collaboration must define the copilot role'
grep -Fq 'Peers are read-only' "$skill_file" || \
  fail 'collaborating peers must remain read-only'
grep -Fq 'authorizes nothing the user has not' "$skill_file" || \
  fail 'peer clearance or agreement must not expand authority'
grep -Fq "do not route them to \`autofixing-and-escalating\`" "$skill_file" || \
  fail 'inspection objections and copilot proposals must stay out of autofixing'

# The collaboration stands until the user ends it.
grep -Fq 'lasts until the user explicitly ends it' "$skill_file" || \
  fail 'collaboration must last until the user explicitly ends it'
grep -Fq 'does not ask whether to continue' "$skill_file" || \
  fail 'collaboration must not ask whether to continue'
grep -Fq 'Reaching a limit pauses dispatch' "$skill_file" || \
  fail 'a reached limit must pause, not end, the collaboration'

# Roster and adopted sessions.
grep -Fq 'Codex, Claude, and Antigravity (agy)' "$skill_file" || \
  fail 'collaboration must name the default providers'
grep -Fq 'continue that session for follow-up exchanges' "$skill_file" || \
  fail 'collaboration availability must require follow-up exchanges'
grep -Fq 'pass no model override' "$skill_file" || \
  fail 'collaboration must use each provider default model'
grep -Fq 'Adopt it; do not start another session in its place' "$skill_file" || \
  fail 'a supplied session must be adopted, not replaced'
grep -Fq 'is started as named, without a roster question' "$skill_file" || \
  fail 'a named peer must start without a roster question'
grep -Fq 'do not start any session on your own' "$skill_file" || \
  fail 'unnamed peers must not start without asking'
grep -Fq 'every available default provider as the default choice' "$skill_file" || \
  fail 'the roster question must default to every available provider'
grep -Fq 'Start no session until the user answers' "$skill_file" || \
  fail 'the offered default must not count as a selection'
grep -Fq 'Name each unavailable default provider' "$skill_file" || \
  fail 'the roster question must name unavailable default providers'
grep -Fq 'Do not repeat the question' "$skill_file" || \
  fail 'the roster question must be asked once'
grep -Fq 'A single peer is a complete roster' "$skill_file" || \
  fail 'collaboration must accept a single peer'
grep -Fq 'the queued brief does not constrain it yet' "$skill_file" || \
  fail 'an adopted session running an inherited instruction must be flagged'
grep -Fq 'Supersedes: any earlier instruction in your context' "$skill_file" || \
  fail 'the role brief must supersede inherited instructions'
grep -Fq 'instead of as a background, headless, or one-shot run' "$skill_file" || \
  fail 'the inspector must prefer a visible session where the host provides one'
grep -Fq 'report that the inspector is not visible' "$skill_file" || \
  fail 'a background inspector must be disclosed'

# A late start gives each inspector a clean independent pass.
grep -Fq 'first repeats that work independently' "$skill_file" || \
  fail 'a late start must have inspectors repeat the work independently'
grep -Fq 'a session that does not carry this conversation' "$skill_file" || \
  fail 'the independent pass must start without the conversation'
grep -Fq 'Withhold the orchestrator' "$skill_file" || \
  fail 'the independent pass must not receive the orchestrator results'
grep -Fq 'report that the pass was not fully isolated' "$skill_file" || \
  fail 'an incompletely isolated pass must be disclosed'

# Inspection scope, hold points, and delivery state.
grep -Fq 'to every inspector concurrently' "$skill_file" || \
  fail 'research and design must go to every inspector'
grep -Fq 'Do not submit code changes or finished implementation units for inspection' "$skill_file" || \
  fail 'inspectors must stay idle during implementation'
grep -Fq 'a hold point: an action that is hard to reverse or outward-facing' "$skill_file" || \
  fail 'hard-to-reverse actions must be hold points'
grep -Fq 'every inspector has answered, and no material objection is open' "$skill_file" || \
  fail 'a hold point must require cleared research and design'
grep -Fq 'Silence is not clearance' "$skill_file" || \
  fail 'an unanswered inspection must not count as clearance'
grep -Fq 'Clearance is not authorization' "$skill_file" || \
  fail 'inspector clearance must not replace user authority'
grep -Fq 'fixed, rebutted with evidence, or escalated to the user' "$skill_file" || \
  fail 'every objection must receive a disposition'
grep -Fq 'Sending is not delivery' "$skill_file" || \
  fail 'collaboration must distinguish sent from delivered messages'

grep -Fq 'starting to implement a plan or design' "$skill_file" || \
  fail 'implementation must wait for a cleared plan or design'
grep -Fq 'withdraws it or clears the revised submission, or the user decides it' "$skill_file" || \
  fail 'a maintained objection must stay open until withdrawn, cleared, or decided'

# Peer review and deliberation reuse the open inspector sessions.
grep -Fq 'its open inspector sessions replace the default roster' "$reviewing_skill" || \
  fail 'the review skill must reuse open inspector sessions'
grep -Fq 'its open inspector sessions replace the default participants' "$deliberating_skill" || \
  fail 'the deliberation skill must reuse open inspector sessions'
grep -Fq 'start no additional session for it' "$skill_file" || \
  fail 'peer workflows must reuse the open inspector sessions'
grep -Fq 'they are not the fresh independent sessions' "$skill_file" || \
  fail 'reused inspector sessions must be disclosed as carrying context'

if grep -Eiq '(^|[^[:alnum:]_-])(orca|spawn_agent|Agent tool|Task tool|codex[[:space:]]+exec|claude[[:space:]]+-p|agy[[:space:]]+(-p|-i|--print|--prompt|--prompt-interactive))([^[:alnum:]_-]|$)' "$skill_file"; then
  fail 'collaboration must not prescribe a delegation tool or command'
fi

# Functional cases replay supplied records, so they may grant only the Skill tool.
ruby -ryaml -e '
  root = ARGV.fetch(0)
  functional = 0
  Dir.glob(File.join(root, "*", "case.yaml")).sort.each do |file|
    parsed = YAML.safe_load(File.read(file), aliases: false)
    next unless Array(parsed["tags"]).include?("functional")
    functional += 1
    tools = parsed.fetch("execution").fetch("allowed_tools")
    abort "supplied-record case grants more than the Skill tool: #{file}" unless tools == ["Skill"]
    abort "functional case lacks a prompt: #{file}" unless
      File.file?(File.join(File.dirname(file), "prompt.md"))
  end
  abort "expected 9 collaboration functional cases, got #{functional}" unless functional == 9

  integration = YAML.safe_load(
    File.read(File.join(root, "copilot-result-integration", "case.yaml")), aliases: false
  )
  guard = Array(integration["graders"]).find do |grader|
    grader["name"] == "no-autofixing-for-proposals"
  end
  abort "integration case must forbid autofixing in both arms" unless
    guard && guard["type"] == "tool_used" && guard["tool"] == "Skill" &&
    guard["input_match"] == "autofixing-and-escalating" &&
    guard["min"] == 0 && guard["max"] == 0 && guard["arm"] == "both"
' "$evals_dir" || fail 'collaboration functional eval contract is invalid'

printf 'PASS: peer collaboration roles, standing duration, and host neutrality\n'

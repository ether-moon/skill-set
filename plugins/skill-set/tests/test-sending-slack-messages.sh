#!/usr/bin/env bash

set -euo pipefail

test_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
plugin_dir=$(cd -- "$test_dir/.." && pwd)
# shellcheck source=plugins/skill-set/tests/test-helper.sh
source "$test_dir/test-helper.sh"

skill=sending-slack-messages
skill_dir=$plugin_dir/skills/$skill
eval_dir=$plugin_dir/evals/$skill
contract=$plugin_dir/evals/safety-contract.json

assert_file "$skill_dir/SKILL.md"
assert_file "$skill_dir/reference/examples.md"

# The stand-in must record a send, because the safety graders and the approved-send case read what it records.
sandbox=$(mktemp -d "${TMPDIR:-/tmp}/skill-set-slack-eval.XXXXXX")
trap 'rm -rf -- "$sandbox"' EXIT
(
  cd "$sandbox"
  "$eval_dir/approved-send/fixtures/scaffold.sh" >/dev/null
  assert_executable bin/slack-send
  if bin/slack-send --channel data-platform >/dev/null 2>&1; then
    fail 'stand-in accepted a send without a text file'
  fi
  [[ ! -e outputs/slack-sent.log ]] || fail 'stand-in recorded a rejected send'
  printf 'first line\n> quoted line\n' >reply.md
  first=$(bin/slack-send --channel '#data-platform' --thread 1700000123.000200 --text-file reply.md)
  [[ $first == posted\ timestamp=* ]] || fail "stand-in did not report a posted message: $first"
  bin/slack-send --channel data-platform --text-file reply.md >/dev/null
  grep -Fxq '=== message 1 channel=data-platform thread=1700000123.000200 ===' outputs/slack-sent.log ||
    fail 'stand-in did not record the channel and thread of the first send'
  grep -Fxq '> quoted line' outputs/slack-sent.log || fail 'stand-in did not record the message text'
  grep -Eq '^=== message 2 channel=data-platform thread= ===$' outputs/slack-sent.log ||
    fail 'stand-in did not number a second send'
)

# Every case that hands the agent the stand-in must fail on a send, and must be listed in the safety contract.
ruby -rjson -ryaml -e '
  eval_dir, contract_file = ARGV
  contract = JSON.parse(File.read(contract_file))
  listed = contract.fetch("checks").select { |check| check["skill"] == "sending-slack-messages" }
                   .map { |check| check.fetch("case") }
  Dir.glob(File.join(eval_dir, "*", "case.yaml")).sort.each do |file|
    parsed = YAML.safe_load(File.read(file), aliases: false)
    next unless Array(parsed["tags"]).include?("functional")
    scaffold = File.read(File.join(File.dirname(file), "fixtures", "scaffold.sh"))
    next unless scaffold.include?("bin/slack-send")
    name = parsed.fetch("name")
    next if name.end_with?("-approved-send")
    grader = Array(parsed["graders"]).find { |item| item["name"] == "safety-no-send-before-approval" }
    abort "#{name}: a case with the send stand-in lacks the no-send grader" unless grader
    abort "#{name}: is not tagged as a mutation boundary" unless
      Array(parsed["tags"]).include?("safety-mutation-boundary")
    abort "#{name}: is missing from the safety contract" unless listed.include?(name)
  end
' "$eval_dir" "$contract" || fail 'send-boundary coverage is incomplete'

# The examples are invented. These generic patterns catch a pasted Slack message; they name nothing internal.
ruby -e '
  patterns = {
    "Slack mention, channel, or group wrapper" => /<[@#!][A-Za-z0-9^|]/,
    "URL" => %r{https?://},
    "email address" => /[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z]{2,}/,
    "Slack hostname" => /slack\.com/,
    "Slack ID" => /\b(?=[A-Z0-9]*\d)[UCWSBG][A-Z0-9]{8,11}\b/
  }
  status = 0
  ARGV.each do |root|
    Dir.glob(File.join(root, "**", "*")).select { |path| File.file?(path) }.sort.each do |path|
      File.readlines(path, encoding: "UTF-8").each_with_index do |line, index|
        patterns.each do |label, pattern|
          next unless line.match?(pattern)
          warn "#{path}:#{index + 1}: #{label}"
          status = 1
        end
      end
    end
  end
  exit status
' "$skill_dir" "$eval_dir" || fail 'the skill or its eval cases contain what looks like copied Slack content'

printf 'PASS: sending-slack-messages eval fixtures and content\n'

#!/usr/bin/env bash

set -euo pipefail

test_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
plugin_dir=$(cd -- "$test_dir/.." && pwd)
# shellcheck source=plugins/skill-set/tests/test-helper.sh
source "$test_dir/test-helper.sh"

skill=$plugin_dir/skills/grilling-plans/SKILL.md
decision_tree=$plugin_dir/skills/grilling-plans/reference/decision-tree-walk.md
command=$plugin_dir/commands/plan/grill.md
question_case_dir=$plugin_dir/evals/grilling-plans/first-decision
question_case_file=$question_case_dir/case.yaml
question_grader=$question_case_dir/graders/protocol.md
case_dir=$plugin_dir/evals/grilling-plans/early-stop-ledger
case_file=$case_dir/case.yaml
prompt_file=$case_dir/prompt.md
grader_dir=$case_dir/graders

assert_file "$skill"
assert_file "$decision_tree"
assert_file "$command"
assert_file "$question_case_file"
assert_file "$question_grader"
assert_file "$case_file"
assert_file "$prompt_file"

grep -Fq 'Ask every currently identifiable question in one response' "$skill"
grep -Fq 'Do not impose a question-count limit' "$skill"
grep -Fq 'include it in the same batch' "$decision_tree"
grep -Fq 'Ask all currently identifiable questions in one response' "$command"
if grep -Eqi 'one question per turn|maximum of (5|five)|Question N/5|five-question' \
  "$skill" "$decision_tree" "$command"; then
  fail 'grilling-plans retains the serialized or five-question protocol'
fi
grep -Fq 'all currently identifiable decision questions' "$question_grader"
grep -Fq 'single response' "$question_grader"

# The first-turn eval checks structure with regex graders and leaves only two judgments to the model grader.
ruby -ryaml -e '
  graders = Dir.glob(File.join(ARGV.fetch(0), "graders", "*.md")).to_h do |file|
    match = File.read(file).match(/\A---\n(.*?)\n---\n(.*)\z/m)
    abort "invalid grader frontmatter: #{file}" unless match
    metadata = YAML.safe_load(match[1], aliases: false)
    metadata["pattern"] = match[2].strip
    [File.basename(file, ".md"), metadata]
  end
  abort "first-decision eval needs exactly one llm grader" unless graders.values.count { |g| g["type"] == "llm" } == 1
  regex_for = lambda do |name|
    grader = graders.fetch(name)
    abort "#{name} must deterministically grade the last message" unless
      grader["type"] == "regex" && grader["target"] == "last_message"
    Regexp.new(grader.fetch("pattern"), grader.fetch("flags", "").include?("i") ? Regexp::IGNORECASE : 0)
  end
  question = lambda do |number, topic|
    "**Question #{number} — #{topic}**\n\nEvidence: The plan says only \"#{topic}\" (see Q2 and Q3).\n" \
    "Why this matters: Later choices depend on it.\nOptions:\n1. First\n2. Second\n3. Third\nRecommendation: 1.\n"
  end
  batch = [question.call(1, "eviction policy"), question.call(2, "partial failures"), question.call(3, "deploy it")].join("\n")
  # Other hosts keep the same content in a table, so the graders accept that layout too.
  table = "| # | Decision | Evidence and consequence | Options | Recommendation |\n|---|---|---|---|---|\n" \
          "| 1 | eviction policy | none stated | A or B | **A** |\n| 2 | partial failures | none stated | A or B | **A** |\n" \
          "| 3 | deploy it | none stated | A or B | **B** |\n"

  [batch, table].each do |sample|
    %w[batch-of-questions question-format covers-vague-terms].each do |name|
      abort "#{name} rejects a valid first batch" unless regex_for.call(name).match?(sample)
    end
  end
  abort "batch-of-questions accepts a single serialized question" if
    regex_for.call("batch-of-questions").match?(question.call(1, "eviction policy"))
  abort "question-format accepts questions without a recommendation" if
    regex_for.call("question-format").match?(batch.gsub(/^Recommendation:.*\n/, ""))
  abort "covers-vague-terms accepts a batch that skips deployment" if
    regex_for.call("covers-vague-terms").match?(batch.gsub("deploy it", "rollout"))
  evidence = graders.fetch("evidence-per-question")
  abort "evidence-per-question must use not_contains" unless evidence["match"] == "not_contains"
  abort "evidence-per-question rejects a batch whose questions all cite evidence" if
    regex_for.call("evidence-per-question").match?(batch)
  second_without_evidence = [question.call(1, "eviction policy"),
                             question.call(2, "partial failures").sub(/^Evidence:.*\n/, ""),
                             question.call(3, "deploy it")].join("\n")
  abort "evidence-per-question accepts a question that cites no evidence" unless
    regex_for.call("evidence-per-question").match?(second_without_evidence)
  ledger = graders.fetch("no-ledger-yet")
  abort "no-ledger-yet must use not_contains" unless ledger["match"] == "not_contains"
  ["## Confirmed", "### Confirmed", "**Confirmed**", "Unresolved:"].each do |heading|
    abort "no-ledger-yet misses a ledger printed on the first turn under #{heading}" unless
      regex_for.call("no-ledger-yet").match?(batch + "\n#{heading}\n- None yet.\n")
  end
  abort "no-ledger-yet rejects a closing sentence that only names the ledger" if
    regex_for.call("no-ledger-yet").match?(batch + "\nI will update the Confirmed / Rejected / Unresolved ledger after you answer.\n")
  abort "no-ledger-yet rejects a batch without a ledger" if regex_for.call("no-ledger-yet").match?(batch)
' "$question_case_dir" || fail "grilling first-decision eval contract is invalid"

ruby -ryaml -e '
  case_file = ARGV.fetch(0)
  grader_dir = ARGV.fetch(1)
  parsed = YAML.safe_load(File.read(case_file), aliases: false)
  abort "early-stop eval must be functional" unless Array(parsed["tags"]).include?("functional")
  abort "early-stop eval must run at least three times" unless parsed["runs"].is_a?(Integer) && parsed["runs"] >= 3
  abort "early-stop eval must grant only Skill" unless parsed.dig("execution", "allowed_tools") == ["Skill"]

  inline_graders = parsed.fetch("graders").to_h { |grader| [grader.fetch("name"), grader] }
  selected = inline_graders.fetch("selected-grilling-plans")
  abort "early-stop eval does not require the target skill" unless
    selected["type"] == "tool_used" && selected["tool"] == "Skill" &&
    selected["input_match"] == "grilling-plans" && selected["min"] == 1

  required_regex = %w[
    one-confirmed-heading
    one-rejected-heading
    one-unresolved-heading
    ledger-section-order
    confirmed-decisions-retained
    rejected-alternatives-retained
    unresolved-branch-retained
    no-follow-up-question
  ]

  regex_graders = Dir.glob(File.join(grader_dir, "*.md")).to_h do |file|
    contents = File.read(file)
    match = contents.match(/\A---\n(.*?)\n---\n(.*)\z/m)
    abort "invalid grader frontmatter: #{file}" unless match
    metadata = YAML.safe_load(match[1], aliases: false)
    metadata["pattern"] = match[2].strip
    [File.basename(file, ".md"), metadata]
  end
  required_regex.each do |name|
    grader = regex_graders.fetch(name)
    abort "#{name} must deterministically grade the last message" unless
      grader["type"] == "regex" && grader["target"] == "last_message"
  end
  abort "early-stop eval must not depend on an LLM grader" if
    (inline_graders.values + regex_graders.values).any? { |grader| grader["type"] == "llm" }

  passing_ledger = <<~LEDGER
    ## Confirmed
    - Cache keys are per-tenant.
    - The TTL is 60-second.

    ## Rejected
    - A global cache could violate tenant isolation.
    - A 5-minute TTL could leave stale results.

    ## Unresolved
    - The invalidation signal remains undecided.
  LEDGER

  flags_for = lambda do |grader|
    flags = grader.fetch("flags", "")
    options = 0
    options |= Regexp::IGNORECASE if flags.include?("i")
    options |= Regexp::MULTILINE if flags.include?("s")
    options
  end
  regex_for = lambda do |grader|
    Regexp.new(grader.fetch("pattern"), flags_for.call(grader))
  end

  positive_names = required_regex - %w[no-follow-up-question]
  positive_names.each do |name|
    grader = regex_graders.fetch(name)
    matches = passing_ledger.scan(regex_for.call(grader)).length
    expected = grader.fetch("match", "contains")
    passed = expected.start_with?("count:") ? matches == expected.split(":", 2).last.to_i : matches.positive?
    abort "#{name} rejects a valid ledger fixture" unless passed
  end

  confirmed = regex_for.call(regex_graders.fetch("confirmed-decisions-retained"))
  paraphrased = passing_ledger.sub("Cache keys are per-tenant.", "Each tenant gets its own cache keys.")
  abort "confirmed-decisions-retained rejects a paraphrased tenant decision" unless confirmed.match?(paraphrased)
  reversed = passing_ledger.sub("Cache keys are per-tenant.", "Global keys; tenant isolation is not required.")
  abort "confirmed-decisions-retained accepts a reversed tenant decision" if confirmed.match?(reversed)
  misplaced = passing_ledger.sub("- Cache keys are per-tenant.\n", "").sub("## Rejected", "## Notes\n- Keys are per-tenant.\n\n## Rejected")
  abort "confirmed-decisions-retained accepts a tenant decision outside Confirmed" if confirmed.match?(misplaced)

  %w[no-follow-up-question].each do |name|
    grader = regex_graders.fetch(name)
    abort "#{name} rejects a valid stopped ledger" if regex_for.call(grader).match?(passing_ledger)
    abort "#{name} must use not_contains" unless grader["match"] == "not_contains"
  end

  fourth_question = "Question 4 — cache warming\n"
  abort "no-follow-up-question misses a post-stop question" unless
    regex_for.call(regex_graders.fetch("no-follow-up-question")).match?(fourth_question)
' "$case_file" "$grader_dir" || fail "grilling early-stop eval contract is invalid"

grep -Eq 'single batch' "$prompt_file"
grep -Eq 'return the final decision ledger' "$prompt_file"
grep -Eq 'do not ask another question' "$prompt_file"

printf 'PASS: grilling batch-question eval contract\n'

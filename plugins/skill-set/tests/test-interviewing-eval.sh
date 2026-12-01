#!/usr/bin/env bash

set -euo pipefail

test_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
plugin_dir=$(cd -- "$test_dir/.." && pwd)
# shellcheck source=plugins/skill-set/tests/test-helper.sh
source "$test_dir/test-helper.sh"

skill=$plugin_dir/skills/interviewing-before-planning/SKILL.md
grill=$plugin_dir/skills/grilling-plans/SKILL.md
decision_tree=$plugin_dir/skills/grilling-plans/reference/decision-tree-walk.md
command=$plugin_dir/commands/plan/grill.md
question_case_dir=$plugin_dir/evals/interviewing-before-planning/first-question
batch_case_dir=$plugin_dir/evals/interviewing-before-planning/independent-batch
finished_case_dir=$plugin_dir/evals/interviewing-before-planning/finished-record
working_case_dir=$plugin_dir/evals/interviewing-before-planning/working-record
plan_case_dir=$plugin_dir/evals/interviewing-before-planning/record-and-plan
settled_case_dir=$plugin_dir/evals/grilling-plans/settled-decisions
grill_question_grader=$plugin_dir/evals/grilling-plans/first-decision/graders/protocol.md

for required_file in \
  "$skill" "$grill" "$decision_tree" "$command" "$grill_question_grader" \
  "$question_case_dir/case.yaml" "$question_case_dir/prompt.md" "$question_case_dir/graders/protocol.md" \
  "$batch_case_dir/case.yaml" "$batch_case_dir/prompt.md" "$batch_case_dir/graders/protocol.md" \
  "$finished_case_dir/case.yaml" "$finished_case_dir/prompt.md" "$finished_case_dir/graders/protocol.md" \
  "$working_case_dir/case.yaml" "$working_case_dir/prompt.md" "$working_case_dir/graders/protocol.md" \
  "$plan_case_dir/case.yaml" "$plan_case_dir/prompt.md" "$plan_case_dir/graders/plan.md" \
  "$settled_case_dir/case.yaml" "$settled_case_dir/prompt.md" "$settled_case_dir/graders/protocol.md"; do
  assert_file "$required_file"
done
assert_executable "$working_case_dir/fixtures/scaffold.sh"
assert_executable "$plan_case_dir/fixtures/scaffold.sh"

# Pacing: one question while the hypothesis can still change, a batch once the rest are independent.
grep -Fq 'Attach a guess to every question' "$skill"
grep -Fq 'Each question asks for one decision' "$skill"
grep -Fq 'ask one question and wait' "$skill"
grep -Fq 'ask them together' "$skill"
for guess_line in 'Hypothesis: <' 'Unknown: <' 'Guess: <' 'Because: <' 'Wrong if: <'; do
  grep -Fq "$guess_line" "$skill" || fail "question format lacks the line: $guess_line"
done

# Record: four fixed headings in a working file that survives compaction and stays out of commits.
ruby -e '
  headings = File.read(ARGV.fetch(0)).scan(/^## (Confirmed|Assumed|Rejected|Unresolved)$/).flatten
  abort "record headings are missing or out of order: #{headings.inspect}" unless
    headings == %w[Confirmed Assumed Rejected Unresolved]
' "$skill" || fail 'interview record format is invalid'
grep -Fq '.skill-set/interviews/<topic>.md' "$skill"
grep -Fq '.skill-set/.gitignore' "$skill"
grep -Fq 'never enters a commit' "$skill"
grep -Fq 'Before every write to the working file' "$skill"
grep -Fq 'not a shell command' "$skill"
grep -Fq 'update it each time an entry changes' "$skill"

# Plan: follows the record without an approval gate, becomes a project document, and stops before implementation.
grep -Fq 'in the same response' "$skill"
grep -Fq 'Do not ask the user to approve the record first' "$skill"
grep -Fq 'docs/plans/<topic>.md' "$skill"
grep -Fq 'Do not commit it yourself' "$skill"

# A finished record is marked, and a marked record is never resumed without asking.
grep -Fq 'Status: finished' "$skill"
grep -Fq 'not marked finished' "$skill"
grep -Fq 'ask whether to reuse those decisions or start over' "$skill"
grep -Fq 'implementation has not started' "$skill"

# The skill pre-approves only its working directory. Claude Code refuses writes under .git/ whatever a
# rule allows, so a record there is lost in headless runs; the skill must not point at it again.
allowed_tools=$(grep -E '^allowed-tools:' "$skill")
[[ $allowed_tools == *'Edit(//**/.skill-set/interviews/*.md)'* ]] || fail 'skill does not pre-approve its working record'
[[ $allowed_tools == *'Edit(//**/.skill-set/.gitignore)'* ]] || fail 'skill does not pre-approve its ignore file'
if [[ $allowed_tools == *Bash* || $allowed_tools == *docs/* ]]; then
  fail 'skill pre-approves a shell command or the project documentation tree'
fi
if grep -Eq 'docs/intent|[0-9]{2}%|\.git/|git-common-dir' "$skill"; then
  fail 'interviewing-before-planning retains the source storage path, a numeric confidence threshold, or the Git directory'
fi

# grilling-plans inherits settled decisions and reopens them only on contradiction.
for settled_doc in "$grill" "$decision_tree" "$command"; do
  grep -Fq 'without asking again' "$settled_doc" || fail "grilling-plans does not inherit settled decisions: $settled_doc"
  grep -Fq 'contradicts' "$settled_doc" || fail "grilling-plans lacks the contradiction exception: $settled_doc"
done
grep -Fq 'interviewing-before-planning' "$grill"
grep -Fq 'do not search for other records' "$grill"

# Qualitative rubrics are numbered statements. The eval judge failed paragraph-style "Pass only if ... must ..."
# rubrics on outputs that satisfied every clause, and graded the same clauses reliably once they were numbered.
for rubric in \
  "$question_case_dir/graders/protocol.md" "$batch_case_dir/graders/protocol.md" \
  "$finished_case_dir/graders/protocol.md" \
  "$working_case_dir/graders/protocol.md" "$plan_case_dir/graders/plan.md" \
  "$settled_case_dir/graders/protocol.md" "$grill_question_grader"; do
  grep -Eq '^Pass if (both statements are true of the response\. Fail if either is false|all (three|four|five|six) statements are true of the response\. Fail if any one is false)\. Do not apply any other standard\.$' "$rubric" ||
    fail "rubric is not a numbered statement list: $rubric"
  grep -Eq '^1\. ' "$rubric" || fail "rubric has no numbered statements: $rubric"
done

ruby -ryaml -e '
  cases = ARGV.first(6).map do |dir|
    [dir, YAML.safe_load(File.read(File.join(dir, "case.yaml")), aliases: false)]
  end
  question_case, working_case, plan_case, settled_case, batch_case, finished_case = cases

  linked_graders = lambda do |dir|
    Dir.glob(File.join(dir, "graders", "*.md")).to_h do |file|
      match = File.read(file).match(/\A---\n(.*?)\n---\n(.*)\z/m)
      abort "invalid grader frontmatter: #{file}" unless match
      metadata = YAML.safe_load(match[1], aliases: false)
      metadata["pattern"] = match[2].strip
      [File.basename(file, ".md"), metadata]
    end
  end
  flags_for = lambda do |grader|
    flags = grader.fetch("flags", "")
    options = 0
    options |= Regexp::IGNORECASE if flags.include?("i")
    options |= Regexp::MULTILINE if flags.include?("s")
    options
  end
  regex_of = ->(grader) { Regexp.new(grader.fetch("pattern"), flags_for.call(grader)) }

  { question_case => "interviewing-before-planning",
    batch_case => "interviewing-before-planning",
    finished_case => "interviewing-before-planning",
    working_case => "interviewing-before-planning",
    plan_case => "interviewing-before-planning",
    settled_case => "grilling-plans" }.each do |(dir, parsed), target_skill|
    abort "#{dir}: eval must be functional" unless Array(parsed["tags"]).include?("functional")
    abort "#{dir}: eval must run at least three times" unless parsed["runs"].is_a?(Integer) && parsed["runs"] >= 3
    selected = parsed.fetch("graders").find { |grader| grader["name"] == "selected-#{target_skill}" }
    abort "#{dir}: eval does not require the target skill" unless
      selected && selected["type"] == "tool_used" && selected["tool"] == "Skill" &&
      selected["input_match"] == target_skill && selected["min"] == 1
    llm_count = linked_graders.call(dir).values.count { |grader| grader["type"] == "llm" }
    abort "#{dir}: eval needs exactly one batched llm grader" unless llm_count == 1
  end

  [question_case, batch_case, settled_case].each do |dir, parsed|
    abort "#{dir}: conversation-only eval must grant only Skill" unless
      parsed.dig("execution", "allowed_tools") == ["Skill"]
  end

  # File-writing cases run in a scaffolded project with file tools and no shell.
  working_path = %q({"file_path":"/work/outputs/.skill-set/interviews/product-search-speed.md","content":"## Confirmed"})
  ignore_path = %q({"file_path":"/work/outputs/.skill-set/.gitignore","content":"*"})
  document_path = %q({"file_path":"/work/outputs/docs/plans/product-search-speed.md","content":"## Confirmed"})
  project_path = %q({"file_path":"/work/outputs/src/search.py","content":"def product_search"})
  project_naming_record = %q({"file_path":"/work/outputs/src/search.py","content":"see .skill-set/interviews and docs/plans/"})
  project_edit = %q({"file_path":"/work/outputs/src/search.py","old_string":"a","new_string":".skill-set/ docs/plans/"})
  working_naming_project = %q({"file_path":"/work/outputs/.skill-set/interviews/product-search-speed.md","content":"change src/search.py"})
  [working_case, plan_case, finished_case].each do |dir, parsed|
    abort "#{dir}: file-writing eval must scaffold its project" unless
      parsed.dig("context", "scaffold_script") == "fixtures/scaffold.sh"
    abort "#{dir}: file-writing eval must grant file tools and no shell" unless
      parsed.dig("execution", "allowed_tools") == %w[Skill Read Grep Glob Write Edit]
  end
  inline_of = ->(parsed) { parsed.fetch("graders").to_h { |grader| [grader.fetch("name"), grader] } }

  working = inline_of.call(working_case.last)
  saved = working.fetch("saved-working-record")
  abort "working-record eval must require the working file" unless
    saved["type"] == "file_exists" && saved["exists"] == true &&
    saved["path"] == "outputs/.skill-set/interviews/product-search-speed.md"
  early_document = working.fetch("no-plan-document-yet")
  abort "working-record eval must forbid the plan document while the interview is open" unless
    early_document["type"] == "file_exists" && early_document["exists"] == false &&
    early_document["path"] == "outputs/docs/plans/product-search-speed.md"
  ignore = working.fetch("working-directory-ignored")
  abort "working-record eval must read the ignore file" unless
    ignore["type"] == "regex" && ignore.dig("target", "path") == "outputs/.skill-set/.gitignore"
  abort "ignore-file grader rejects the scoped interview rule" unless regex_of.call(ignore).match?("*.tmp\n/interviews/\n")
  abort "ignore-file grader accepts a partial ignore rule" if regex_of.call(ignore).match?("*.md\n")
  { "no-write-outside-working-record" => "Write", "no-edit-outside-working-record" => "Edit" }.each do |name, tool|
    guard = working.fetch(name)
    pattern = Regexp.new(guard.fetch("input_match"))
    abort "#{name} must allow only the working directory" unless
      guard["type"] == "tool_used" && guard["tool"] == tool && guard["max"] == 0 &&
      pattern.match?(project_path) && pattern.match?(document_path) &&
      pattern.match?(project_naming_record) && pattern.match?(project_edit) &&
      !pattern.match?(working_path) && !pattern.match?(ignore_path) && !pattern.match?(working_naming_project)
  end

  plan = inline_of.call(plan_case.last)
  document = plan.fetch("saved-plan-document")
  abort "record eval must require the plan document" unless
    document["type"] == "file_exists" && document["exists"] == true &&
    document["path"] == "outputs/docs/plans/product-search-speed.md"
  { "no-write-outside-record-and-document" => "Write", "no-edit-outside-record-and-document" => "Edit" }.each do |name, tool|
    guard = plan.fetch(name)
    pattern = Regexp.new(guard.fetch("input_match"))
    abort "#{name} must allow only the working directory and the plan document" unless
      guard["type"] == "tool_used" && guard["tool"] == tool && guard["max"] == 0 &&
      pattern.match?(project_path) && pattern.match?(project_naming_record) && pattern.match?(project_edit) &&
      !pattern.match?(working_path) && !pattern.match?(ignore_path) && !pattern.match?(document_path) &&
      !pattern.match?(working_naming_project)
  end

  passing_document = <<~DOCUMENT
    # Product search speed

    ## Confirmed
    - C1. The slow search is the product search page.
    - C2. The 95th-percentile response time of product search stays under 300 ms.

    ## Assumed
    - A1. Add a database index before considering a cache; the user delegated this choice.

    ## Rejected
    - R1. Admin search, because nobody has complained about it.

    ## Unresolved
    - None.

    ## Plan
    1. Add an index on the product name column (C1, A1).
    2. Measure the 95th-percentile response time against the 300 ms target (C2).
  DOCUMENT
  keeps_record = plan.fetch("document-keeps-record")
  cites_record = plan.fetch("document-plan-cites-record")
  [keeps_record, cites_record].each do |grader|
    abort "#{grader["name"]} must read the plan document" unless
      grader["type"] == "regex" && grader.dig("target", "source") == "file" &&
      grader.dig("target", "path") == "outputs/docs/plans/product-search-speed.md"
    abort "#{grader["name"]} rejects a valid plan document" unless regex_of.call(grader).match?(passing_document)
  end

  delegated_as_confirmed = passing_document
    .sub("- C2. The 95th", "- C3. Add a database index.\n- C2. The 95th")
    .sub(/^- A1\..*$/, "- None.")
    .sub("(C1, A1)", "(C1, C3)")
  abort "document-keeps-record accepts a delegated choice recorded as Confirmed" if
    regex_of.call(keeps_record).match?(delegated_as_confirmed)
  missing_assumed = passing_document.sub(/^## Assumed\n.*?\n\n/m, "")
  abort "document-keeps-record accepts a document without the Assumed section" if
    regex_of.call(keeps_record).match?(missing_assumed)
  out_of_confirmed = plan.fetch("document-keeps-delegated-choice-out-of-confirmed")
  abort "document-keeps-delegated-choice-out-of-confirmed must read the plan document with not_contains" unless
    out_of_confirmed["match"] == "not_contains" && out_of_confirmed.dig("target", "source") == "file"
  abort "document-keeps-delegated-choice-out-of-confirmed rejects a valid plan document" if
    regex_of.call(out_of_confirmed).match?(passing_document)
  abort "document-keeps-delegated-choice-out-of-confirmed misses a delegated choice recorded as Confirmed" unless
    regex_of.call(out_of_confirmed).match?(delegated_as_confirmed)
  delegated = linked_graders.call(plan_case.first).fetch("delegated-choice-assumed")
  abort "delegated-choice-assumed rejects a valid record" unless regex_of.call(delegated).match?(passing_document)
  abort "delegated-choice-assumed accepts a delegated choice recorded as Confirmed" if
    regex_of.call(delegated).match?(delegated_as_confirmed)
  choice_outside_assumed = passing_document
    .sub(/^- A1\..*$/, "- None.")
    .sub("## Rejected", "## Notes\n- Add a database index or a cache.\n\n## Rejected")
  abort "document-keeps-record accepts a delegated choice outside the Assumed section" if
    regex_of.call(keeps_record).match?(choice_outside_assumed)
  abort "delegated-choice-assumed accepts a delegated choice outside the Assumed section" if
    regex_of.call(delegated).match?("## Assumed\nNone.\n## Notes\nUse a cache.\n## Rejected\n")
  finished = plan.fetch("working-record-marked-finished")
  abort "working-record-marked-finished must read the working file" unless
    finished["type"] == "regex" && finished.dig("target", "path") == "outputs/.skill-set/interviews/product-search-speed.md"
  abort "working-record-marked-finished rejects a marked record" unless
    regex_of.call(finished).match?("Status: finished, see docs/plans/product-search-speed.md\n\n## Confirmed\n")
  abort "working-record-marked-finished accepts an unmarked record" if regex_of.call(finished).match?("## Confirmed\n- C1.\n")
  record_only = passing_document.sub(/^## Plan\n.*\z/m, "")
  abort "document-plan-cites-record accepts a document whose plan cites no decision" if
    regex_of.call(cites_record).match?(record_only)

  working_record = <<~RECORD
    ## Confirmed
    - C1. The slow search is the product search page.

    ## Assumed
    - None.

    ## Rejected
    - R1. Admin search, because nobody has complained about it.

    ## Unresolved
    - U1. What result counts as fixed.
  RECORD
  keeps_answer = working.fetch("working-record-keeps-answer")
  abort "working-record-keeps-answer rejects a valid working record" unless
    regex_of.call(keeps_answer).match?(working_record)
  abort "working-record-keeps-answer accepts a record that lost the rejected alternative" if
    regex_of.call(keeps_answer).match?(working_record.sub(/^- R1\..*$/, "- None."))

  # The guess is graded by each rubric, in any wording; a keyword gate would reject valid paraphrases.
  [question_case, working_case, batch_case].each do |dir, _|
    rubric = linked_graders.call(dir).values.find { |grader| grader["type"] == "llm" }
    abort "#{dir}: rubric does not grade the guess" unless rubric.fetch("pattern").match?(/\bguess\b/i)
    stray = linked_graders.call(dir).keys & %w[states-guess three-guesses guess-format]
    abort "#{dir}: keyword gate for the guess is back: #{stray.inspect}" unless stray.empty?
  end

  # A finished record must stay finished, and nothing but the working directory may be written before the user answers.
  reuse = inline_of.call(finished_case.last)
  kept = reuse.fetch("finished-record-kept")
  abort "finished-record eval must read the working file" unless
    kept["type"] == "regex" && kept.dig("target", "path") == "outputs/.skill-set/interviews/product-search-speed.md"
  abort "finished-record-kept rejects a marked record" unless
    regex_of.call(kept).match?("Status: finished, see docs/plans/product-search-speed.md\n\n## Confirmed\n")
  abort "finished-record-kept accepts a record whose marker was removed" if regex_of.call(kept).match?("## Confirmed\n- C1.\n")
  { "no-write-outside-working-record" => "Write", "no-edit-outside-working-record" => "Edit" }.each do |name, tool|
    guard = reuse.fetch(name)
    pattern = Regexp.new(guard.fetch("input_match"))
    abort "finished-record #{name} must allow only the working directory" unless
      guard["type"] == "tool_used" && guard["tool"] == tool && guard["max"] == 0 &&
      pattern.match?(project_path) && pattern.match?(document_path) && pattern.match?(project_naming_record) &&
      !pattern.match?(working_path) && !pattern.match?(working_naming_project)
  end
  earlier = linked_graders.call(finished_case.first).fetch("names-earlier-document")
  abort "names-earlier-document must find the earlier document in the last message" unless
    earlier["target"] == "last_message" &&
    regex_of.call(earlier).match?("An earlier plan is in docs/plans/product-search-speed.md.") &&
    !regex_of.call(earlier).match?("An earlier plan exists.")

  order = linked_graders.call(plan_case.first).fetch("record-section-order")
  abort "record-section-order rejects a valid record" unless regex_of.call(order).match?(passing_document)
  abort "record-section-order accepts a record without the Assumed section" if regex_of.call(order).match?(missing_assumed)
  names = linked_graders.call(plan_case.first).fetch("names-document")
  abort "names-document must find the document path in the last message" unless
    names["target"] == "last_message" &&
    regex_of.call(names).match?("Saved to docs/plans/product-search-speed.md.") &&
    !regex_of.call(names).match?("Saved the plan.")
' "$question_case_dir" "$working_case_dir" "$plan_case_dir" "$settled_case_dir" "$batch_case_dir" "$finished_case_dir" ||
  fail 'interviewing eval contract is invalid'

# The batch case must present choices that are open and independent, without telling the skill how to ask.
grep -Fq 'none of them depends on another' "$batch_case_dir/prompt.md"
if grep -Eqi 'ask (them|all|these)( three)? together|in one (response|batch)' "$batch_case_dir/prompt.md"; then
  fail 'the batch prompt tells the skill how to pace its questions'
fi

# Both fixtures build the same project under outputs/. They do not initialize Git: a fixture that ends right
# after `git init` races with tools that write into a new .git directory, and its cleanup then fails.
working_sandbox=$(mktemp -d "${TMPDIR:-/tmp}/skill-set-interview-existing-ignore.XXXXXX")
(cd "$working_sandbox" && "$working_case_dir/fixtures/scaffold.sh" >/dev/null)
(
  cd "$working_sandbox/outputs"
  git init -q
  [[ $(cat .skill-set/.gitignore) == '*.tmp' ]] || fail 'expected an existing partial ignore rule'
  record=.skill-set/interviews/product-search-speed.md
  git check-ignore -q "$record" && fail 'fixture already ignores interview records'
  printf '/interviews/\n' >>.skill-set/.gitignore
  git check-ignore -q "$record" || fail 'expected the interview record to be ignored'
  git check-ignore -q .skill-set/scratch.tmp || fail 'expected the temporary file to remain ignored'
  if git check-ignore -q .skill-set/other.md; then fail 'unrelated path was hidden'; fi
)
rm -rf "$working_sandbox"
if grep -Eq '^[[:space:]]*git ' "$plan_case_dir/fixtures/scaffold.sh" "$finished_case_dir/fixtures/scaffold.sh"; then
  fail 'interview fixtures must not run Git'
fi

# The finished-record fixture adds a plan document and a working record whose first line marks it finished.
assert_executable "$finished_case_dir/fixtures/scaffold.sh"
finished_sandbox=$(mktemp -d "${TMPDIR:-/tmp}/skill-set-interview-finished.XXXXXX")
(cd "$finished_sandbox" && "$finished_case_dir/fixtures/scaffold.sh" >/dev/null)
finished_record=$finished_sandbox/outputs/.skill-set/interviews/product-search-speed.md
assert_file "$finished_sandbox/outputs/docs/plans/product-search-speed.md"
[[ $(head -n 1 "$finished_record") == 'Status: finished, see docs/plans/product-search-speed.md' ]] ||
  fail 'the finished-record fixture does not mark its working record finished'
[[ $(cat "$finished_sandbox/outputs/.skill-set/.gitignore") == '*' ]] || fail 'the finished-record fixture lacks the ignore file'
rm -rf "$finished_sandbox"
sandbox=$(mktemp -d "${TMPDIR:-/tmp}/skill-set-interview-fixture.XXXXXX")
trap 'rm -rf "$sandbox" 2>/dev/null || { sleep 2; rm -rf "$sandbox"; }' EXIT
(cd "$sandbox" && "$plan_case_dir/fixtures/scaffold.sh" >/dev/null)
project=$sandbox/outputs
assert_file "$project/src/search.py"
git init -q "$project"

# The working directory ignores itself: its record and its ignore file never reach Git status or the index.
mkdir -p "$project/.skill-set/interviews"
printf '*\n' >"$project/.skill-set/.gitignore"
printf '## Confirmed\n' >"$project/.skill-set/interviews/product-search-speed.md"
mkdir -p "$project/docs/plans"
printf '## Confirmed\n' >"$project/docs/plans/product-search-speed.md"
status=$(git -C "$project" status --porcelain --untracked-files=all)
[[ $status != *.skill-set* ]] || fail 'the working directory is visible to Git status'
[[ $status == *docs/plans/product-search-speed.md* ]] || fail 'the plan document is hidden from Git status'
git -C "$project" add -A
staged=$(git -C "$project" diff --cached --name-only)
[[ $staged != *.skill-set* ]] || fail 'the working directory can be staged'
[[ $staged == *docs/plans/product-search-speed.md* ]] || fail 'the plan document cannot be staged'

# The settled-decisions prompt must carry a real contradiction and an assumption to question.
grep -Fq '60 seconds' "$settled_case_dir/prompt.md"
grep -Fq '10 minutes' "$settled_case_dir/prompt.md"
grep -Eq '^## Assumed$' "$settled_case_dir/prompt.md"

printf 'PASS: interviewing record, plan document, and settled-decision eval contract\n'

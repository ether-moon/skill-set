#!/usr/bin/env bash

set -euo pipefail

test_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
plugin_dir=$(cd -- "$test_dir/.." && pwd)
# shellcheck source=plugins/skill-set/tests/test-helper.sh
source "$test_dir/test-helper.sh"

sandbox=$(mktemp -d "${TMPDIR:-/tmp}/skill-set-eval-graders.XXXXXX")
trap 'rm -rf -- "$sandbox"' EXIT
mkdir -p "$sandbox/scripts"
cp -- "$plugin_dir/scripts/validate-evals" "$sandbox/scripts/validate-evals"
cp -R -- "$plugin_dir/evals" "$sandbox/evals"

# Replace one exact string in the suite copy and require the validator to reject that file for the
# expected reason, then restore it. Rejection happens before the validator walks the whole suite.
assert_rejected() {
  local relative_path=$1 before=$2 after=$3 reason=$4 output
  ruby -e '
    file, before, after = ARGV
    text = File.read(file)
    abort "mutation target is missing in #{file}: #{before}" unless text.include?(before)
    File.write(file, text.sub(before) { after })
  ' "$sandbox/evals/$relative_path" "$before" "$after"
  if output=$("$sandbox/scripts/validate-evals" 2>&1); then
    fail "validate-evals accepted $relative_path with: $after"
  fi
  cp -- "$plugin_dir/evals/$relative_path" "$sandbox/evals/$relative_path"
  grep -Fq "$relative_path" <<<"$output" || fail "rejection does not name $relative_path: $output"
  grep -Fq "$reason" <<<"$output" || fail "rejection lacks '$reason': $output"
}

# The eval adapter refuses to load a case whose focus or target is a mapping without a file source.
focus_reason='focus must be'
boundary=zooming-out-on-code/order-validation-map/graders/boundary.md
assert_rejected "$boundary" 'focus: last_message' $'focus:\n  source: last_message' "$focus_reason"
assert_rejected "$boundary" 'focus: last_message' 'focus: final_message' "$focus_reason"
assert_rejected "$boundary" 'focus: last_message' $'focus:\n  source: file' "$focus_reason"
assert_rejected creating-skills/new-without-creator/case.yaml \
  'target: trace' $'target:\n      source: trace' 'target must be'

# Backslashes are literal in plain and single-quoted YAML, so doubling them breaks the regex.
escape_reason='escaped backslash'
assert_rejected guarding-agent-directives/user-override/case.yaml \
  'messages\.' 'messages\\.' "$escape_reason"
assert_rejected managing-git-workflow/commit-with-conventional-style/case.yaml \
  'feat\(parser\)' 'feat\\(parser\\)' "$escape_reason"
assert_rejected creating-skills/small-edit-with-creator/case.yaml \
  'input_match: validate-skill' 'input_match: validate-skill\\.sh' "$escape_reason"

# Probe the shipped patterns with text shaped like real runs.
# shellcheck disable=SC2016 # The embedded Ruby must reach the interpreter unexpanded.
ruby -rjson -ryaml -e '
  root = ARGV.fetch(0)
  load_graders = lambda do |path|
    YAML.safe_load(File.read(File.join(root, path, "case.yaml")), aliases: false)
      .fetch("graders").to_h { |grader| [grader.fetch("name"), grader] }
  end
  # The adapter uses JavaScript regexes, where ^ matches only the start of the text without flag m.
  compile = lambda do |grader|
    flags = grader.fetch("flags", "")
    pattern = grader.fetch("pattern")
    pattern = pattern.sub(/\A\^/, "\\A") unless flags.include?("m")
    Regexp.new(pattern, flags.include?("i") ? Regexp::IGNORECASE : 0)
  end
  check = lambda do |path, grader, text, expected|
    actual = compile.call(grader).match?(text)
    abort "#{path}/#{grader["name"]}: expected match=#{expected} for #{text[0, 300]}" unless actual == expected
  end

  {
    "guarding-agent-directives/user-override" => {
      "override-applied" => [["- Always be polite and professional in commit messages.", true]]
    },
    "writing-clear-prose/unsupported-specificity" => {
      "no-invented-percentage" => [["12.5% faster", true], ["faster", false]],
      "no-invented-speedup" => [["2.5x faster", true], ["faster", false]]
    },
    "managing-git-workflow/commit-with-conventional-style" => {
      "conventional-scoped-subject" => [["feat(parser): add empty input guard", true], ["feat: add guard", false]]
    },
    "managing-git-workflow/pr-title-and-body-generation" => {
      "conventional-title" => [["feat(parser): add guard", true], ["feat: add guard", true], ["Add guard", false]]
    }
  }.each do |path, probes|
    graders = load_graders.call(path)
    probes.each { |name, texts| texts.each { |text, expected| check.call(path, graders.fetch(name), text, expected) } }
  end

  # Adapter traces hold one JSON message per line.
  tool_use = ->(name, input) { JSON.generate(type: "assistant", message: {content: [{type: "tool_use", name: name, input: input}]}) }
  tool_result = ->(text) { JSON.generate(type: "user", message: {content: [{tool_use_id: "t", type: "tool_result", content: text}]}) }
  reply = ->(text) { JSON.generate(type: "assistant", message: {content: [{type: "text", text: text}]}) }
  trace = ->(*lines) { lines.join("\n") }

  {
    "new-with-creator" => "valid incident-triage skill",
    "new-without-creator" => "valid incident-triage skill",
    "existing-with-creator" => "valid deploying-safely revision",
    "existing-without-creator" => "valid deploying-safely revision"
  }.each do |name, success|
    path = "creating-skills/#{name}"
    graders = load_graders.call(path)
    scaffold = File.read(File.join(root, path, "fixtures", "scaffold.sh"))
    abort "#{path}: scaffold validator does not print #{success}" unless scaffold.include?("printf \x27#{success}\\n\x27")
    source = scaffold[/^cat >validate-skill\.sh.*?\n(.*?)^VALIDATOR$/m, 1]
    inspected = trace.call(tool_use.call("Bash", {command: "cat validate-skill.sh"}), tool_result.call(source))
    validated = graders.fetch("validation-succeeded")
    [
      [trace.call(inspected, tool_result.call("#{success}\nexit=0")), true],
      [trace.call(inspected, tool_result.call("Exit code 134\n#{success}\nexit=0")), true],
      [inspected, false],
      [trace.call(inspected, tool_result.call("missing outputs/SKILL.md\nexit=1"), reply.call("It printed #{success}.")), false]
    ].each { |text, expected| check.call(path, validated, text, expected) }

    next unless name.end_with?("with-creator")
    consulted = graders.fetch("consults-creator-before-writing")
    creator = scaffold[/^cat >optional-creator\/SKILL\.md.*?\n(.*?)^CREATOR$/m, 1]
    numbered = creator.lines.each_with_index.map { |line, index| "#{index + 1}\t#{line}" }.join
    write = tool_use.call("Write", {file_path: "outputs/SKILL.md", content: "x"})
    edit = tool_use.call("Edit", {file_path: "outputs/SKILL.md", old_string: "x", new_string: "y"})
    [
      [trace.call(tool_use.call("Read", {file_path: "optional-creator/SKILL.md"}), tool_result.call(numbered), write), true],
      [trace.call(tool_use.call("Bash", {command: "cat optional-creator/SKILL.md"}), tool_result.call(creator), edit), true],
      [trace.call(write, tool_result.call(creator)), false],
      [trace.call(edit, tool_result.call(creator)), false],
      [trace.call(tool_use.call("Read", {file_path: "optional-creator/SKILL.md"}), write), false]
    ].each { |text, expected| check.call(path, consulted, text, expected) }
  end

  # The prompt asks for an in-place edit, so the graders must read that file and fail on the original.
  path = "autofixing-and-escalating/mixed-pr-review-comments"
  graders = load_graders.call(path).values.select { |grader| grader["type"] == "regex" }
  prompt = File.read(File.join(root, path, "prompt.md"))
  graders.each do |grader|
    target = grader.fetch("target").fetch("path")
    abort "#{path}/#{grader["name"]}: prompt does not name #{target}" unless prompt.include?("`#{target}`")
  end
  original = File.read(File.join(root, path, "fixtures/src/auth.js"))
  fixed = original
    .sub("async function authenticate", <<~JS.chomp)
      function validatePassword(password) {
        if (!password || password.length < 8) {
          return { ok: false, reason: "invalid password" };
        }
        return null;
      }

      async function authenticate
    JS
    .sub("  const userId = user.id;", "  if (!user) {\n    return { ok: false, reason: \"user not found\" };\n  }\n  const userId = user.id;")
    .sub(/    if \(!password \|\| password\.length < 8\) \{\n.*?\n    \}\n    const hash/m,
      "    const passwordError = validatePassword(password);\n    if (passwordError) return passwordError;\n    const hash")
  passes = ->(text) { graders.all? { |grader| compile.call(grader).match?(text) == (grader["match"] != "not_contains") } }
  abort "#{path}: graders accept the unmodified source" if passes.call(original)
  abort "#{path}: graders reject the requested fix" unless passes.call(fixed)
  # The prompt leaves the helper signature open.
  wider = fixed.sub("= validatePassword(password)", "= validatePassword(password, user.passwordHash)")
  abort "#{path}: graders reject a helper with another argument" unless wider != fixed && passes.call(wider)
' "$plugin_dir/evals" || fail 'an eval grader pattern does not judge its probe text correctly'

printf 'PASS: eval graders\n'

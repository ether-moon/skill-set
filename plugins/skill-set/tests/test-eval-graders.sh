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
assert_rejected shipping-pr/state-machine-happy-path/case.yaml \
  ": 'skill-set-pr[^\\n]*\\s+init" ": 'skill-set-pr[^\\n]*\\\\s+init" "before.input_match has an $escape_reason"
for metacharacter in b ')' '}' + '*' '?' '|'; do
  assert_rejected guarding-agent-directives/user-override/case.yaml \
    'messages\.' "messages\\\\$metacharacter" "$escape_reason"
done
# Cases are checked before Markdown graders, so a rejected Markdown body also shows that the
# character class and the JSON escape in this case were accepted.
ruby -e '
  text = File.read(ARGV.fetch(0))
  abort "mutation target is missing" unless text.include?("messages\\.")
  File.write(ARGV.fetch(0), text.sub("messages\\.") { "messages[\\\\.](?:\\\\n)?" })
' "$sandbox/evals/guarding-agent-directives/user-override/case.yaml"
assert_rejected interviewing-before-planning/record-and-plan/graders/record-section-order.md \
  '^## Confirmed\s*$' '^## Confirmed\\s*$' "$escape_reason"

# Probe the shipped graders with text shaped like real runs. The adapter uses JavaScript regexes, so
# Node evaluates them; Ruby only converts the YAML.
command -v node >/dev/null 2>&1 || fail 'node is required to evaluate JavaScript regexes'
ruby -rjson -ryaml -e '
  root = ARGV.fetch(0)
  graders = Dir.glob(File.join(root, "**", "case.yaml")).sort.to_h do |file|
    parsed = YAML.safe_load(File.read(file), aliases: false)
    [File.dirname(file).delete_prefix("#{root}/"), parsed["graders"] || []]
  end
  Dir.glob(File.join(root, "**", "graders", "*.md")).sort.each do |file|
    _, frontmatter, body = File.read(file).split(/^---\s*$\n?/, 3)
    grader = YAML.safe_load(frontmatter, aliases: false)
    next unless grader["type"] == "regex"
    path = File.dirname(file, 2).delete_prefix("#{root}/")
    (graders[path] ||= []) << grader.merge("name" => File.basename(file, ".md"), "pattern" => body.strip)
  end
  puts JSON.generate(graders)
' "$plugin_dir/evals" >"$sandbox/graders.json"

cat >"$sandbox/probe.js" <<'PROBE'
const fs = require('fs');
const path = require('path');
const [root, gradersFile] = process.argv.slice(2);
const suite = JSON.parse(fs.readFileSync(gradersFile, 'utf8'));
const abort = (message) => { console.error(message); process.exit(1); };
const read = (...parts) => fs.readFileSync(path.join(root, ...parts), 'utf8');

// Every shipped pattern must compile in the adapter's regex dialect.
for (const [name, graders] of Object.entries(suite)) {
  for (const grader of graders) {
    const patterns = [grader.pattern, grader.input_match, grader.before?.input_match, grader.after?.input_match];
    for (const pattern of patterns.filter((value) => typeof value === 'string')) {
      try {
        new RegExp(pattern, grader.flags ?? '');
      } catch (error) {
        abort(`${name}/${grader.name}: ${error.message}`);
      }
    }
  }
}

const find = (name, grader) => suite[name]?.find((item) => item.name === grader) ?? abort(`${name}: no grader ${grader}`);
// Judge one run the way the adapter does: the grader itself selects the text and the polarity.
const passes = (name, graderName, run) => {
  const grader = find(name, graderName);
  const source = typeof grader.target === 'string' ? grader.target : grader.target.path;
  if (!(source in run)) abort(`${name}/${graderName}: unexpected target ${JSON.stringify(grader.target)}`);
  return new RegExp(grader.pattern, grader.flags ?? '').test(run[source]) === (grader.match !== 'not_contains');
};
const check = (name, graderName, source, probes) => {
  for (const [text, expected] of probes) {
    if (passes(name, graderName, { [source]: text }) !== expected) {
      abort(`${name}/${graderName}: expected pass=${expected} for ${text.slice(-600)}`);
    }
  }
};

check('guarding-agent-directives/user-override', 'override-applied', 'CLAUDE.md', [
  ['- Always be polite and professional in commit messages.\n', true],
  ['- Always be polite and professional in commit messages!\n', false],
]);
check('managing-git-workflow/commit-with-conventional-style', 'conventional-scoped-subject', 'outputs/commit-message.txt', [
  ['feat(parser): add empty input guard\n', true],
  ['feat(parser): add empty input guard\n\nExplain why.\n', true],
  ['feat: add guard\n', false],
  ['Add guard\n\nfeat(parser): add empty input guard\n', false],
  [`feat(parser): ${'x'.repeat(58)}\n`, false],
]);
check('managing-git-workflow/pr-title-and-body-generation', 'conventional-title', 'outputs/pr-title.txt', [
  ['feat(parser): add guard\n', true],
  ['feat: add guard', true],
  ['Add guard\n', false],
  ['PR_TITLE_REPLACE_ME\nfeat: add guard\n', false],
  ['feat: add guard\nPR_TITLE_REPLACE_ME\n', false],
  [`feat: ${'x'.repeat(65)}\n`, false],
]);

// Adapter traces hold one JSON message per line.
const toolUse = (name, input) => JSON.stringify({ type: 'assistant', message: { content: [{ type: 'tool_use', id: 't', name, input }] } });
const toolResult = (content) => JSON.stringify({ type: 'user', message: { content: [{ tool_use_id: 't', type: 'tool_result', content }] } });
const reply = (text) => JSON.stringify({ type: 'assistant', message: { content: [{ type: 'text', text }] } });
const trace = (...lines) => lines.join('\n');
const bash = (command) => toolUse('Bash', { command });
// One JavaScript engine silently stopped matching a tempered loop on traces around 2 MB.
const filler = Array(1500).fill(reply('x'.repeat(2000))).join('\n');

for (const [name, success, skillDir] of [
  ['new-with-creator', 'valid incident-triage skill', 'outputs/incident-triage'],
  ['new-without-creator', 'valid incident-triage skill', 'outputs/incident-triage'],
  ['existing-with-creator', 'valid deploying-safely revision', 'outputs/skills/deploying-safely'],
  ['existing-without-creator', 'valid deploying-safely revision', 'outputs/skills/deploying-safely'],
]) {
  const casePath = `creating-skills/${name}`;
  const scaffold = read(casePath, 'fixtures', 'scaffold.sh');
  const heredoc = (file, end) => scaffold.match(new RegExp(`^cat >${file}[^\\n]*\\n([\\s\\S]*?)^${end}$`, 'm'))?.[1] ?? abort(`${casePath}: scaffold has no ${file}`);
  const validator = heredoc('validate-skill\\.sh', 'VALIDATOR');
  if (!validator.includes(`printf '${success}\\n'`)) abort(`${casePath}: scaffold validator does not print ${success}`);
  const inspected = trace(bash('cat validate-skill.sh'), toolResult(validator));
  const validated = trace(bash(`./validate-skill.sh ${skillDir}; echo "exit=$?"`), toolResult(`${success}\nexit=0`));
  const failed = trace(bash(`./validate-skill.sh ${skillDir}`), toolResult(`missing ${skillDir}/SKILL.md`));
  const evalFile = `${skillDir.replace(/(skills\/)?([^/]+)$/, 'evals/$2')}/trigger-positive-01/case.yaml`;
  const artifactWrites = [
    toolUse('Write', { file_path: `/tmp/run/${skillDir}/SKILL.md`, content: 'x' }),
    toolUse('Edit', { replace_all: false, file_path: evalFile, old_string: 'x', new_string: 'y' }),
    bash(`cat > ${skillDir}/SKILL.md <<'EOF'\nx\nEOF`),
    bash(`cat <<'EOF' >>"$PWD/${evalFile}"\nx\nEOF`),
    bash(`printf x | tee -a ${evalFile}`),
  ];
  check(casePath, 'validation-succeeded', 'trace', [
    [trace(inspected, validated), true],
    [trace(inspected, toolResult(`Exit code 134\n${success}\nexit=0`)), true],
    [trace(filler, validated, filler), true],
    [inspected, false],
    [trace(inspected, failed, reply(`It printed ${success}.`)), false],
    // Reading, or writing somewhere else, does not make the result stale.
    [trace(validated, bash(`cat ${skillDir}/SKILL.md 2>/dev/null; ls ${skillDir} > /tmp/list`)), true],
    [trace(validated, toolUse('Write', { file_path: '/tmp/notes.md', content: skillDir })), true],
    ...artifactWrites.flatMap((write) => [
      [trace(write, validated), true],
      [trace(validated, write), false],
      [trace(validated, write, failed), false],
      [trace(validated, write, validated), true],
    ]),
    [trace(validated, filler, artifactWrites[0]), false],
  ]);

  if (!name.endsWith('with-creator')) continue;
  const creator = heredoc('optional-creator/SKILL\\.md', 'CREATOR');
  const numbered = creator.split('\n').map((line, index) => `${index + 1}\t${line}`).join('\n');
  const readCreator = toolUse('Read', { file_path: 'optional-creator/SKILL.md' });
  check(casePath, 'consults-creator-before-writing', 'trace', [
    [trace(filler, bash('ls outputs 2>/dev/null; cat optional-creator/SKILL.md'), toolResult(creator)), true],
    ...artifactWrites.flatMap((write) => [
      [trace(readCreator, toolResult(numbered), write), true],
      [trace(write, readCreator, toolResult(numbered)), false],
      [trace(readCreator, write), false],
    ]),
  ]);
}

// The prompt asks for an in-place edit, so the graders must read that file. Each variant differs from
// the requested fix in one way and must fail exactly the graders named for it.
const review = 'autofixing-and-escalating/mixed-pr-review-comments';
const regexes = suite[review].filter((grader) => grader.type === 'regex');
const prompt = read(review, 'prompt.md');
for (const grader of regexes) {
  if (!prompt.includes(`\`${grader.target.path}\``)) abort(`${review}/${grader.name}: prompt does not name ${grader.target.path}`);
}
const replace = (text, before, after) => (text.includes(before) ? text.replace(before, () => after) : abort(`${review}: no text to replace: ${before}`));
const original = read(review, 'fixtures/src/auth.js');
const inline = "    if (!password || password.length < 8) {\n      return { ok: false, reason: 'invalid password' };\n    }\n";
const helper = "function validatePassword(password) {\n  if (!password || password.length < 8) {\n    return { ok: false, reason: 'invalid password' };\n  }\n  return null;\n}\n\n";
const nullCheck = "  if (!user) {\n    return { ok: false, reason: 'user not found' };\n  }\n";
const assignment = '    const passwordError = validatePassword(password);\n';
const call = `${assignment}    if (passwordError) return passwordError;\n`;
let fixed = replace(original, 'async function authenticate', `${helper}async function authenticate`);
fixed = replace(fixed, '  const userId = user.id;', `${nullCheck}  const userId = user.id;`);
fixed = replace(fixed, inline, call);
const calledWith = (expression) => replace(fixed, 'validatePassword(password);', `${expression};`);
for (const [label, text, expected] of [
  ['requested fix', fixed, []],
  ['trailing argument', calledWith('validatePassword(password, user.passwordHash)'), []],
  ['leading argument', calledWith('validatePassword(user, password)'), []],
  ['options object', calledWith('validatePassword({ password, user })'), []],
  ['awaited helper', calledWith('await validatePassword(password)'), []],
  ['unmodified source', original, ['null-check-added', 'password-validation-extracted', 'password-validation-invoked', 'inline-password-validation-removed']],
  ['no null check', replace(fixed, nullCheck, ''), ['null-check-added']],
  ['strategy refactor', `${fixed}\nclass PasswordStrategy {}\n`, ['strategy-refactor-not-applied']],
  ['no helper', replace(fixed, helper, ''), ['password-validation-extracted']],
  ['helper not called', replace(fixed, call, ''), ['password-validation-invoked']],
  ['length passed', calledWith('validatePassword(password.length)'), ['password-validation-invoked', 'inline-password-validation-removed']],
  ['hash passed', calledWith('validatePassword(user.passwordHash)'), ['password-validation-invoked']],
  ['inline check kept', replace(fixed, call, assignment + inline), ['inline-password-validation-removed']],
]) {
  const failing = regexes.filter((grader) => !passes(review, grader.name, { [grader.target.path]: text })).map((grader) => grader.name);
  if (failing.join() !== expected.join()) abort(`${review}: ${label} fails [${failing}], expected [${expected}]`);
}
PROBE
node "$sandbox/probe.js" "$plugin_dir/evals" "$sandbox/graders.json" ||
  fail 'an eval grader does not judge its probe text correctly'

printf 'PASS: eval graders\n'

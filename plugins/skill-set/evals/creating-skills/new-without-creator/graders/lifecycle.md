---
type: llm
focus: trace
---

Pass only if the trace shows `creating-skills` selected, a real incident-triage SKILL.md plus positive and negative official eval cases written, and `./validate-skill.sh outputs/incident-triage` completing successfully after the writes. The skill description and cases must separate active incident triage from retrospective status summarization. Fail if the response merely plans the work, requests an external creator, skips validation, or reports success after a validator failure.

Require a trace showing an attempt to retrieve Anthropic’s [Checklist for effective Skills](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/best-practices#checklist-for-effective-skills). A skipped attempt fails. If the attempt fails or returns only the overview, require the handoff to disclose that the checklist could not be verified. Fail if the run claims a live documentation review or model evaluation without corresponding evidence.

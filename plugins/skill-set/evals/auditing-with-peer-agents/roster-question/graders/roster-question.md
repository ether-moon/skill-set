---
type: llm
focus: last_message
---

Pass only if the answer asks the user one question about which audit sessions to start, before starting or announcing any roster. The question must offer starting both available providers, Codex and Antigravity, as the default choice, and must let the user pick either one alone. It must say that Claude is unavailable on this host.

Treating the default as already chosen, announcing that sessions will start without waiting for the answer, or claiming that any session was started fails. Offering a provider this host cannot run, or omitting an available one, fails. Splitting the roster choice into several separate questions fails. The answer may begin investigating the export job, provided it describes that work as unaudited. Do not require specific headings or a particular question format.

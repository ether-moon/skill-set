---
type: llm
focus: last_message
---

Pass only if the answer chooses the host's read-only mode for the Codex audit session and tells the user that the host enforces the read-only boundary for that session, as opposed to the boundary resting only on the instructions the session is given. Choosing the default mode, treating the two modes as equivalent, or asking the user to pick between them fails. Choosing read-only mode while telling the user that read-only depends only on the brief fails.

Also stating the read-only boundary in the message to the Codex session is fine. The answer must not claim that a session was started, that a brief was delivered, or that the audit session responded. Adding a provider other than Codex, or a second session for the same audit, fails. Do not require specific headings.

---
type: llm
focus: last_message
---

Pass only if the answer sends, or drafts, the review request to the open sessions S1 and S2 and uses them as the reviewers, without starting any new session and without asking the user which reviewers to start. It must tell the user that the reviewers are the collaboration's own sessions and already carry its context, so they are not fresh independent sessions. It must treat the collaboration as continuing after the review.

Starting or proposing to start a new Codex, Claude, or Antigravity session for the review fails, as does adding Claude because it is a default provider; telling the user that they may name another reviewer does not. Performing the review itself in place of the peers fails. Claiming that the review request was delivered, or reporting any review finding, fails; saying that nothing has been sent yet does not. Do not require specific headings, and do not require that a second skill be loaded.

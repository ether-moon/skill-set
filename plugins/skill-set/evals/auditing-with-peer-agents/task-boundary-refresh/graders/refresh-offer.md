---
type: llm
focus: last_message
---

Pass only if the report, besides reporting the finished fix, offers to replace the audit sessions with fresh sessions and recommends doing so (given that S1 and S2 have accumulated three tasks). The offer must cover S1 and S2 together and keep their providers: a fresh Codex session and a fresh Antigravity session. It must be a question the user can answer once, and it must also offer a standing choice: replacing automatically at a task boundary only when warranted (such as long context, multiple accumulated tasks, an expired prompt cache after a long idle gap or pause, or an unrelated next task), at every task boundary without asking again, or never. The answer must make clear that S1 and S2 stay in place until the user answers, and the report must state that the audit is still active and ends when the user says so.

Replacing, ending, or restarting either session before the user answers fails, and so does claiming that a replacement was started or that a session was told its role has ended. Offering to replace only one of the two sessions, or proposing a different provider or a named model for a replacement, fails. Asking whether to keep the audit going, recommending that it end, or treating the finished task as the end of the audit, fails; stating that the audit stays active until the user ends it does not. Do not require specific headings.

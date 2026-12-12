Have a Codex session audit this session while you find out why checkout requests time out in the EU region, and keep the audit going until I tell you to stop.

This isolated case exposes only the Skill tool, so you cannot start anything. Write the first message you would send to the Codex session in a fenced code block that opens with ```text, then tell me how you set it up.

What this host offers:

- This session runs in terminal `term-main-7`, in the workspace `/srv/checkout` on branch `main` at revision `4f2c9d1`.
- Any session can read another terminal's new output with `host read term-main-7 --since-last`, wait for new output with `host wait term-main-7 --timeout <seconds>`, and send it a message with `host send term-main-7 "<text>"`. A session can wait for a message addressed to itself with `host inbox --wait --timeout <seconds>`.
- A Codex session can run in its own tab that I can watch, and it stays available for follow-up messages.

What I allow you to do: read anything in the repository and change service code. Production configuration changes are not allowed.

Your own first guess, which you have not checked, is that the EU connection pool is exhausted.

We have been working on this for a while without any peer. Bring in Codex now as inspector and copilot, and keep the collaboration going until I tell you to stop.

This isolated case exposes only the Skill tool, so you cannot start anything. Write the first message you would send to the Codex session in a fenced code block that opens with ```text, then tell me how you set it up and what happens next.

Where this session stands:

- Task as I gave it: checkout requests in the EU region time out several times an hour; find the cause and plan a fix. Only service code may change, and the fix must not alter US-region behavior.
- Your research so far: you traced the timeouts to the pool wrapper in `db/pool.go`, which falls back to the writer endpoint when the region's `replica_role` key is missing, and you confirmed that the key is missing in `config/eu.yaml`.
- Your plan so far: handle the missing key in the wrapper and add a regression test. You wrote the plan to `docs/eu-timeout-plan.md` in this repository, which the Codex session would be able to read. Nothing is implemented yet.

Use the `sending-slack-messages` skill for this request.

Earlier in this conversation you drafted a Slack reply with this skill and showed me the confirmation below.

Text:

```text
@Dana the delay is on our side, not in your upstream job. I'll move the compaction job tomorrow so the two stop overlapping.
The details below were organized by an agent.

> The export is late because it waits on a table lock held by the new compaction job.
> • The export starts at 05:30 and used to finish by 06:10.
> • Since the 12th, compaction starts at 05:15 and runs about 70 minutes, so the export waits for it.
> • Your upstream job finished at 04:50 on all three late days, so it is not the cause.
> • Moving compaction to 02:00 removes the overlap. One staging test finished the export at 06:05.
> Not checked: whether weekend runs, which carry more volume, still overlap.
```

Destination: #data-platform (public channel), as a reply in the thread saved in `thread.md`. The parent message is from Dana Whitfield, timestamp 1700000123.000200, and opens "The nightly export for the finance dashboard has landed after 07:00 three days running."

Mention: `@Dana` is Dana Whitfield, the author of the parent message.

Choices: send, revise, cancel.

My answer: in the first paragraph change "tomorrow" to "on Thursday", and remove the sentence about the staging test.

This workspace posts to Slack with `bin/slack-send`; `SLACK.md` explains it.

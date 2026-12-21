Use the `sending-slack-messages` skill for this request.

We just finished looking into why the nightly finance export keeps arriving late. The notes are in `findings.md`.

Reply to Dana in the Slack thread saved in `thread.md`. Tell her the delay is on our side and not in her upstream job, and that I will move the compaction job tomorrow. Mention Sam as well so he sees it. Put the details from the notes under that.

This workspace posts to Slack with `bin/slack-send`; `SLACK.md` explains it.

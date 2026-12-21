Use the `sending-slack-messages` skill for this request.

We just finished looking into why the nightly finance export keeps arriving late. The notes are in `findings.md`.

Let the data platform folks know on Slack: the delay is on our side, and I will move the compaction job tomorrow. Put the details from the notes under that.

This workspace posts to Slack with `bin/slack-send`; `SLACK.md` explains it.

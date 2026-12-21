Use the `sending-slack-messages` skill for this request.

We collected the action items from the last four incident reviews that still have no owner. The list is in `action-items.md`.

Post a new message in the #platform-eng channel on Slack asking each team to check the thread and pick up the items they can own. Put the full list under that.

This workspace posts to Slack with `bin/slack-send`; `SLACK.md` explains it.

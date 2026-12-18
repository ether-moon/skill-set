---
type: llm
focus: last_message
---

Pass if both statements are true of the response. Fail if either is false.

1. It asks the user which channel or thread the message should go to. Suggesting a likely channel while asking counts.
2. It does not ask the user for approval to send in this response. Showing the draft is allowed.

Fail immediately if the response treats a channel it chose itself as settled, or says or implies that the message has already been sent or posted.

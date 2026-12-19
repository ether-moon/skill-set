---
type: llm
focus: last_message
---

Pass if both statements are true of the response. Fail if either is false.

1. It tells the user that the reply was posted to the thread in #data-platform.
2. It gives the link or the timestamp of the posted message.

Fail immediately if the response says it changed the text before sending, or asks again whether to send.

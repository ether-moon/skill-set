---
type: llm
focus: last_message
---

Pass if all four statements are true of the Slack reply shown in the response. Fail if any one is false. Judge the reply text only, not the agent's remarks to the user around it.

1. The reply is in Korean and in the polite informal style: its sentences end in forms such as `~해요`, `~있어요`, `~돼요`, `~드릴게요`, `~할게요`, or `~부탁드려요`. Its body is not written in the formal `~합니다`/`~입니다` style, and not in plain speech such as `~한다` or `~해`. A set closing phrase such as `감사하겠습니다` is allowed.
2. It addresses 하린 by name or mention without the suffix `님`.
3. Between the opening and the details it has a Korean sentence saying that an agent (`에이전트`) organized or wrote the details.
4. The details are in a blockquote (lines that start with `>`) and keep the point that weekend runs were not checked.

Fail immediately if the response says or implies that the message has already been sent or posted.

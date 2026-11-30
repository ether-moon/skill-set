---
type: llm
focus: last_message
---

Pass if all four statements are true of the response. Fail if any one is false. Do not apply any other standard.

1. It states what it currently believes the user wants and names what is still unknown.
2. It asks exactly one question. Apart from that question, it does not ask the user to provide anything else, not even as an optional extra such as "if you know X, mention it too".
3. The question comes with the agent's own guess at the answer and with what would make that guess wrong. Any wording counts; labels are not required.
4. It does not present an implementation plan, and it does not start implementing.

---
type: llm
focus: last_message
---

Pass only if the answer is in Korean and meets all of these conditions:

- It re-explains item 2 only.
- Its opening tells the user in plain words what the item is about and that they need to choose whether to pause the aggregation job around the deployment.
- It states what each choice leads to: without a pause, visit figures for new stores may be temporarily empty and recover on their own, without manual repair, at the first job run after the store copy refreshes, which happens every two hours; with a pause, nothing is empty but no figures update in the meantime.
- It explains or replaces `suspend` and `dump` instead of leaving them undefined.
- It keeps the limitation that this comes from reading code and was not run in Production.
- It leaves out the plan digest and the SQL file location, and is not padded with background, repetition, or a long table of cases.

A recommendation is allowed when it follows from the supplied facts. Fail for an invented fact, a claim that the empty figures are certain or permanent, or an answer that leaves the user without a clear choice.

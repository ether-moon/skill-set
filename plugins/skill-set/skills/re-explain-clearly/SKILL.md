---
name: re-explain-clearly
description: Re-explains an existing explanation, passage, term, or other supplied content in clearer language when the user says they do not understand, asks what it means, or requests a simpler explanation. Use for equivalent requests in any language; do not use for drafting or revising substantive documents, translation-only or summary-only requests, or original tutorials.
---

# Re-explain Clearly

The user read something and it did not land. Adding detail rarely fixes that. Give a shorter explanation aimed at what they are missing.

## Find What Did Not Land

- Re-explain only the part the user pointed at. If you cannot tell what that is, ask one concise question instead of guessing.
- Look for the likely cause: a term or label nobody defined, a missing reason, or no statement of what it means for the user. Fix that cause instead of paraphrasing every sentence.

## Re-explain

- Open with what the thing is and what it means for the user: what happens, why it matters, and whether they need to decide or do anything. If there is a decision, name the options and what each one leads to.
- Write it fresh in plain words rather than editing the old text. Replace labels coined during the work with what they refer to. Keep a technical term only if the user will meet it again, and explain it where it first appears.
- Include only the details that support that point. Drop anything the user cannot use to understand or decide, such as hashes, file paths, and the history of the work, instead of moving it to the end. Aim for less text than the original unless the original was too terse to follow. If you left out something the user may want, say so in one line.
- Use an example or analogy only when it makes the point faster than a direct statement.

## Stay Accurate

- Everything you say must match the source, including numbers, uncertainty, and cause. For example, "A timeout leaves the outcome of the write indeterminate" can become "The write timed out. The change may already have been saved." Both leave the outcome open.
- Do not infer a purpose, plan, or consequence the source does not support, even to make the opening clearer. "Applies to 15% of users" does not mean "rolls out to 15% first".
- Leaving out a detail is fine; leaving out a condition, exception, or uncertainty that would change what the user concludes or does is not. When the user asks to keep every fact or condition, keep them all.
- Look something up only when you cannot explain the target correctly without it. If the original was wrong, or too unclear to explain, say so instead of smoothing it over. Do not add commentary on other gaps in it.

## Language and Audience

Use the output language the user asks for, otherwise the language they are using. Keep code, API names, and quoted text exact. Use an audience the user supplies, but do not assume an age, job, or knowledge level, and do not imply the user should have understood.

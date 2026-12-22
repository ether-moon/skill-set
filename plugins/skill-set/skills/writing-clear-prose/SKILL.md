---
name: writing-clear-prose
description: Drafts and revises substantive non-fiction such as reports, proposals, technical documents, and explanatory articles. Use when a user asks to compose or materially improve a document's clarity, structure, specificity, concision, or factual fidelity; do not use for short operational text, creative work, or software-authoring metadata.
---

# Writing Clear Prose

## Scope

Use this skill for substantial non-fiction documents:

- reports and research summaries;
- proposals and decision documents;
- technical documentation and design explanations; and
- explanatory or persuasive articles grounded in supplied evidence.

Do not trigger for these near misses:

- skill authoring or SKILL.md changes;
- commit and PR messages;
- code comments, docstrings, or identifiers;
- creative writing, fiction, poetry, or slogans;
- everyday conversation, chat, email, or short status updates.

Handle those requests directly or with a more specific workflow. Do not hand off automatically.

## Factual Contract

Know the document's purpose, audience, and scope, and which facts, requirements, sources, and unknowns the user supplied. Ask only when a missing answer would materially change the document. Every draft and revision preserves those facts and requirements. A clearer sentence is worse if it changes truth, obligation, uncertainty, or technical semantics.

- Missing evidence: report only the supplied observation or action and mark the unknown. Removing a number does not make an unsupported improvement or causal claim valid.
- Conflicting sources: expose the conflict; do not silently choose one.
- Unclear requirement strength: preserve the original modal verb and ask if needed.
- Source is unavailable: limit changes to structure and wording that can be proven meaning-preserving.

Hard fail: any invented or unsupported number or claim.

Hard fail: any change to technical meaning, requirement strength, uncertainty, or source attribution.

When a hard fail appears, restore the source meaning and revise again. Never trade fidelity for fluency.

## Writing Preferences

- **Structure** — lead with the outcome or decision the reader needs, and summarize once. Keep conditions, evidence, and exceptions beside the claim they limit. Use headings only for topics a reader would look up separately; a short note needs paragraphs or a list.
- **Clarity** — define unfamiliar terms on first use and keep one term per concept. Supply the context this audience lacks from the current conversation without re-teaching what the user says it knows.
- **Specificity** — prefer concrete, verifiable language, but never fabricate precision.
- **Concision** — use direct verbs and the shortest wording that preserves meaning. Do not target a word-count reduction unless the user asks for one.
- **Adaptation** — carry over the intent of translated or jargon-heavy material, not its syntax.
- **Counterarguments** — in persuasive or comparative work, represent the strongest opposing view faithfully before rebutting it. Do not add a debate to an explanatory note.

Use the [anti-patterns](reference/anti-patterns.md) when a draft reads as formulaic or machine-written.

## Revising

Fix structure before polishing sentences, and compare the result with the source before returning it. Keep a focused correction focused. Identify an addition that would change the scope separately instead of inserting it.

Return the usable document on its own. Flag an editorial decision separately only if the user requested feedback or a material uncertainty prevents a faithful revision. Follow an existing revision-history convention, but do not create version metadata for a prose edit.

Use the requested document language and audience tone. Keep code, paths, API names, and citations exact.

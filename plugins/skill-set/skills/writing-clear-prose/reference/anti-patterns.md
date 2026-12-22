# Anti-Patterns

Treat these as editing prompts, not evidence of authorship. Revise wording only when it adds filler, obscures meaning, or overstates the source. Preserve precise technical terms and exact quotations.

Sources: Orwell, Strunk & White, [tropes.fyi](https://tropes.fyi/tropes-md), [Wikipedia: Signs of AI writing](https://en.wikipedia.org/wiki/Wikipedia:Signs_of_AI_writing), [louisabraham/load-bearing at `6a79d8c`](https://github.com/louisabraham/load-bearing/tree/6a79d8c)

## Formulaic Prose

- **Vocabulary:** stock openers and closers ("It's important to note", "In conclusion"), inflated words ("leverage", "robust", "seamless", "pivotal"), and intensifiers that add nothing ("fundamentally", "simply").
- **Sentences:** "It's not X — it's Y", "Not X. Not Y. Just Z.", self-answered questions ("The result? ..."), repeated sentence openings, reflexive groups of three, false "from X to Y" ranges, "serves as" for "is", and trailing participles that add no evidence ("highlighting its importance").
- **Tone:** inflated stakes or symbolism, asserted obviousness ("The truth is simple"), unnamed authorities ("experts argue"), promotional wording, and problems named only to be dismissed.
- **Structure:** a summary at every level, one point restated many ways, a list disguised as prose, paragraphs of identical shape, and specific details smoothed into generic praise.
- **Formatting:** more than two or three em dashes per piece, a bold label on every bullet, and a transition word between every sentence.

## Assertive Verification Narrative

A vocabulary cluster that describes intent and verification in assertive, narrative terms instead of citing what was done. It rose sharply during 2025–2026 in GitHub pull-request descriptions from non-bot accounts (source: [louisabraham/load-bearing at `6a79d8c`](https://github.com/louisabraham/load-bearing/tree/6a79d8c), per-word charts read on 2026-08-28; the corpus updates daily). That study measured co-occurrence and growth, not the quality of any word: a word used for its precise meaning with supporting evidence is fine. Expect the list to drift between model generations; treat the category as the durable test and refresh the dated examples when the source's leading words change.

| Pattern | Dated examples | Fix |
|---|---|---|
| Structural metaphors for ordinary nouns | load-bearing, seam, chokepoint, backstop, blast-radius | Name the dependency, boundary, or affected scope. Keep a term only where the document defines it as a term of art |
| Self-validating verification claims | re-verified, cross-checked, mutation-checked, proved, survived, falsified | State the command or check that ran and its result; name what was not run |
| Narrative intensifiers | plainly, genuinely, deliberately | Delete, or replace with the observable fact; keep an adverb that discriminates cases, as in "genuinely ambiguous" |
| Absolute outcome words | byte-identical, bit-for-bit, root-caused, fail-loud, self-heals | Keep only with the evidence that shows it: a diff, a hash comparison, a reproduced failure |

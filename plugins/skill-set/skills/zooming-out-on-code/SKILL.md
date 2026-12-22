---
name: zooming-out-on-code
description: Produces a compact, read-only system map of unfamiliar project code in domain vocabulary. Use when a user asks for the big picture, a module tour, where code fits, what calls it, what it depends on, or orientation before changing an unfamiliar area.
allowed-tools: Read, Grep, Glob
---

# Zooming Out on Code

## Boundary

Orient one level above the requested symbol, file, module, or package. This is read-only analysis. Do not modify files, recommend refactors, identify architecture candidates, debug a defect, or propose next steps.

If `CONTEXT.md` or relevant ADRs exist, read them as vocabulary and decision evidence only. Never create or update them. When they are absent, infer terms from package names, public types, tests, and callers and record uncertainty.

## Evidence

Identify the containing unit one level above the requested target and state its single domain responsibility, then the direct callers, direct dependencies, and siblings in the same package or layer. Do not expand transitive graphs. Search re-exports, routes, and configuration if direct callers appear empty. Cite concrete paths, distinguish evidence from inference, and put unresolved or conflicting evidence under Unknowns. Stop after the five-field map.

## Output

For example, a map of a reservation service could read as follows. Use evidence from the requested project for each entry.

```text
## Responsibility
ReservationService holds available stock for an order.

## Callers
- Checkout.submit (checkout/submit.ts) calls ReservationService.hold before confirming an order.

## Dependencies
- StockStore.tryHold (stock/store.ts) records the hold if enough units remain.

## Siblings
- ReleaseService (stock/release.ts) returns expired holds to available stock.

## Unknowns
- The worker loads handlers from deployment configuration. Its active handler list is outside this checkout.
```

Use exactly these sections: Responsibility, Callers, Dependencies, Siblings, Unknowns. If a section has no verified item, say `None found` and explain the search limit under Unknowns.

## Stop Conditions

- The target is a top-level package: describe its product role; do not expand into product strategy.
- A dependency or caller requires unrelated-system exploration: record it under Unknowns.
- The user asks for recommendations: finish the orientation map first and let the user make a separate request.

Use the user's language for explanations. Keep identifiers and paths exact.

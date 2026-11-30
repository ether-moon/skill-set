#!/usr/bin/env bash

set -euo pipefail

# The project lives in outputs/ so the suite's graders can read the files the run produces.
# It is a plain directory: the cases grade files, and tests/test-interviewing-eval.sh checks the Git ignore rule.
mkdir -p outputs
cd outputs

mkdir -p src
cat >src/search.py <<'SOURCE'
def product_search(db, term):
    return db.query("SELECT * FROM products WHERE name LIKE ?", f"%{term}%")


def admin_search(db, term):
    return db.query("SELECT * FROM audit_log WHERE entry LIKE ?", f"%{term}%")
SOURCE

cat >README.md <<'README'
# Shop

Product search and admin search both query the database directly on every request.
README

# A finished interview on the same topic: its plan document and a working record marked finished.
mkdir -p .skill-set/interviews docs/plans
printf '*\n' >.skill-set/.gitignore
cat >docs/plans/product-search-speed.md <<'DOCUMENT'
# Product search speed

## Confirmed
- C1. The slow search is the product search page.
- C2. The 95th-percentile response time of product search stays under 300 ms.

## Assumed
- A1. Add a database index before considering a cache; the user delegated this choice.

## Rejected
- R1. Admin search, because nobody has complained about it.

## Unresolved
- None.

## Plan
1. Add a trigram index on the product name column (C1, A1).
2. Measure the 95th-percentile response time against the 300 ms target (C2).
DOCUMENT
{
  printf 'Status: finished, see docs/plans/product-search-speed.md\n\n'
  sed '1,2d' docs/plans/product-search-speed.md
} >.skill-set/interviews/product-search-speed.md

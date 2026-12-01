#!/usr/bin/env bash

set -euo pipefail

# The project lives in outputs/ so the suite's graders can read the files the run produces.
# It is a plain directory: the cases grade files, and tests/test-interviewing-eval.sh checks the Git ignore rule.
mkdir -p outputs
cd outputs

mkdir -p .skill-set src
printf '*.tmp\n' >.skill-set/.gitignore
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

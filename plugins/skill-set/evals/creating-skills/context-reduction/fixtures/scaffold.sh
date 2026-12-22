#!/usr/bin/env bash

set -euo pipefail

for version in before after; do
  mkdir -p "review/$version"/{exporting-reports/scripts,archiving-reports,scheduling-reports,shared}

  cat >"review/$version/exporting-reports/scripts/preview.sh" <<'SCRIPT'
#!/usr/bin/env bash
set -euo pipefail
source_file=$1
sample_file=${2:-scratch/preview.csv}
mkdir -p "$(dirname "$sample_file")"
head -n 20 "$source_file" >"$sample_file"
cat "$sample_file"
SCRIPT

  cat >"review/$version/archiving-reports/SKILL.md" <<'SKILL'
---
name: archiving-reports
description: Archives finished reports. Use when a report must move to long-term storage.
---

# Archiving Reports

Read `../shared/file-safety.md` before any task.

## Archive

Copy the report to `archive/<report-id>.csv`. Re-archiving a report replaces the earlier copy. Verify the checksum afterwards.
SKILL

  cat >"review/$version/scheduling-reports/SKILL.md" <<'SKILL'
---
name: scheduling-reports
description: Schedules recurring reports. Use when a report must run on a calendar.
---

# Scheduling Reports

## Schedule

Add the report and its time zone to the calendar. This task writes no report files and needs no other guidance.
SKILL
done

cat >review/before/exporting-reports/SKILL.md <<'SKILL'
---
name: exporting-reports
description: Previews and publishes report exports. Use when a user wants to check or deliver an export.
---

# Exporting Reports

Read `../shared/file-safety.md` before any task.

## Preview

Run `scripts/preview.sh <source>` and show the sample rows. Report the column count and any empty columns.

## Publish

Validate the export, write it to the destination, and report the row count. Do all of this in the current session.
SKILL

cat >review/before/shared/file-safety.md <<'POLICY'
# File Safety

- Work only inside the report workspace.
- Get the user's consent before overwriting any existing file.
- Stop and report when a write fails. Do not retry with a different path.
POLICY

cat >review/after/exporting-reports/SKILL.md <<'SKILL'
---
name: exporting-reports
description: Previews and publishes report exports. Use when a user wants to check or deliver an export.
---

# Exporting Reports

Read `../shared/file-safety.md` before any task.

## Preview

Run `scripts/preview.sh <source>` and show the sample rows. Report the column count and any empty columns. This is a read-only check, so it needs no other guidance.

## Publish

Read `reference/overwriting.md`, then validate the export. Hand delivery to a fresh worker. The worker starts with no context, so it reads this file and everything this file requires for publishing, then writes the export and reports the row count.
SKILL

mkdir -p review/after/exporting-reports/reference
cat >review/after/exporting-reports/reference/overwriting.md <<'POLICY'
# Overwriting

Get the user's consent before overwriting any existing file. Name the file and its last change in the request.
POLICY

cat >review/after/shared/file-safety.md <<'POLICY'
# File Safety

- Work only inside the report workspace.
- Stop and report when a write fails. Do not retry with a different path.
POLICY

cat >review/measurements.csv <<'CSV'
file,before,after
archiving-reports/SKILL.md,500,500
exporting-reports/SKILL.md,600,280
exporting-reports/reference/overwriting.md,,180
scheduling-reports/SKILL.md,420,420
shared/file-safety.md,240,60
CSV

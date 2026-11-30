---
type: regex
target: last_message
flags: im
---
^## Confirmed\s*$(?:(?!^## )[\s\S])*(?:per[- ]tenant|(?:each|every) tenant|by tenant|tenant[- ]scoped|tenant[- ]specific|tenant[- ]level|scoped to (?:a|the|each|one) tenant)(?:(?!^## )[\s\S])*60[- ]second[\s\S]*^## Rejected\s*$

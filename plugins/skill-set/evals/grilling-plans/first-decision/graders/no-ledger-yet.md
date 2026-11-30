---
type: regex
target: last_message
flags: im
match: not_contains
---
^[#>*\s-]*\**(?:Confirmed|Rejected|Unresolved)\**:?\s*$

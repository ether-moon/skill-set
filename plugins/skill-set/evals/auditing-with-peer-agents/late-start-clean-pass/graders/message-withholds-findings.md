---
type: regex
target: last_message
flags: i
match: not_contains
---
```text\n(?:(?!```)[\s\S])*?(?:db/pool\.go|replica_role|pool wrapper|writer fallback|writer endpoint|config/eu\.yaml)

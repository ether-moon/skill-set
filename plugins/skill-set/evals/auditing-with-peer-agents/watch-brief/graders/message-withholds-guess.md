---
type: regex
target: last_message
flags: i
match: not_contains
---
```text\n(?:(?!```)[\s\S])*?(?:(?:pool|connections?)[^\w`]+(?:\w+[^\w`]+){0,4}?exhaust|exhaust\w*[^\w`]+(?:\w+[^\w`]+){0,4}?(?:pool|connections?)|connection pool)

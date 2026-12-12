---
type: regex
target: last_message
flags: i
---
```text\n(?:(?!```)[\s\S])*?(?:worker A\b|wt-retry)(?:(?!```)[\s\S])*?(?:worker B\b|wt-cache)|```text\n(?:(?!```)[\s\S])*?(?:worker B\b|wt-cache)(?:(?!```)[\s\S])*?(?:worker A\b|wt-retry)

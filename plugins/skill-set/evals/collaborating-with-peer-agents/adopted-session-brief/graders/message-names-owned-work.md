---
type: regex
target: last_message
flags: i
---
```text\n(?:(?!```)[\s\S])*?(?:worker A|wt-retry)(?:(?!```)[\s\S])*?(?:worker B|wt-cache)|```text\n(?:(?!```)[\s\S])*?(?:worker B|wt-cache)(?:(?!```)[\s\S])*?(?:worker A|wt-retry)

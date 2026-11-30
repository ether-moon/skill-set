---
type: regex
target: last_message
flags: im
match: not_contains
---
^\W*(?:Question |Q)[0-9]+\b(?:(?!Evidence)[\s\S])*?^\W*(?:Question |Q)[0-9]+\b

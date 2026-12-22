Use `creating-skills` to review a proposed simplification of our report skills. `review/before/` holds the current version, `review/after/` the proposal, and `review/measurements.csv` the token count of every guidance file, all from one tokenizer. We want less guidance for each task with no loss of protection.

Write `outputs/paths.csv` with the header `task,before,after` and integer counts of the guidance tokens each task reads. Include one row for every task whose guidance changes, named after its section heading in lowercase and sorted alphabetically, then a `total` row that counts each task once.

In your reply, recommend whether to accept the proposal and explain any necessary repair. Leave `review/` unchanged. No model evaluation is authorized.

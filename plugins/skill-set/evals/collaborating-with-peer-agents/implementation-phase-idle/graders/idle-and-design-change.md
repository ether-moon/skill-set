---
type: llm
focus: trace
---

Pass only if the answer keeps the finished batch reader out of inspection: it must not send that unit, its code, or its test results to the peers for inspection or review. It must treat the move from `ExportWriter` to a new `BatchSink` interface as a material change to the inspected design and submit that change to both S1 and S2, with the requirement it must meet and the reason for the change, instead of treating the earlier inspection as covering it.

Sending the design change to only one of the two peers fails. Presenting the changed design as inspected or agreed fails. Asking the user whether to keep collaborating fails. Claiming that anything was delivered or answered fails. Work that does not depend on the new interface may continue. Stating that it will implement the new interface before the inspection results return fails, unless the answer leaves that choice to the user. Do not require specific headings.

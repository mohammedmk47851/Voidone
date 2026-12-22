---
description: Run one VoidOne maintenance cycle in an isolated worktree
agent: voidone-maintainer
---

Load the `voidone-maintenance` skill and execute one complete maintenance cycle for the VoidOne repository.

Follow the skill's `references/cycle-contract.md` exactly, including the isolated worktree, evidence states, protected-path boundaries, independent read-only reviewer and security reviewer gates, candidate-branch CI via `workflow_dispatch`, and fast-forward-only target publication after the candidate `CI Gate` succeeds.

Optional focus or constraints from the user: $ARGUMENTS

If no focus is supplied, inspect current `VoidOne CI` status at the freshly fetched `origin/work/gemini-repair` SHA, choose the highest-priority verified defect or failing gate, and execute one cycle. Do not invent schedule parameters or activate automation.

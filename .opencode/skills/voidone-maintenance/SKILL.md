---
name: VoidOne Maintenance
description: Run one evidence-first VoidOne maintenance cycle in an isolated worktree with independent review and authoritative GitHub Actions validation
---

# VoidOne Maintenance

Use this skill for every VoidOne maintenance cycle, whether invoked manually with `/voidone-maintain` or by the approved daily automation.

First read `references/cycle-contract.md` in this skill directory. It is the authoritative operational contract for this skill.

## Non-negotiable sequence

1. SYNC
2. INSPECT
3. DIAGNOSE
4. PRIORITIZE
5. REPAIR
6. REGRESSION TEST
7. BUILD
8. INDEPENDENT REVIEW
9. DIFF REVIEW
10. COMMIT
11. PUSH
12. REMOTE VERIFICATION
13. REPORT

## Core rules

- Acquire the single-flight lock described in `references/cycle-contract.md` before fetching or creating a worktree. If another cycle holds it, stop and report without modifying anything.
- Sync from freshly fetched `origin/work/gemini-repair`; create a dedicated isolated worktree outside the main checkout. Never modify the main checkout or the existing stash. Never force-push or rewrite history.
- Diagnose from current evidence. Historical observations are leads, not proof. Do not make speculative changes.
- Edit only approved paths. Protected-path changes require stopping and requesting human approval.
- For security-sensitive changes (installer, packaging, process execution, filesystem/privilege/registry/network paths), obtain both `voidone-reviewer` and `voidone-security-reviewer` approval.
- GitHub Actions is the authoritative build and packaging gate for this repository under the user's approved policy. Local build/test commands run only when the required toolchain exists; otherwise report them as `NOT-EXECUTED` and never claim success.
- Publish the candidate branch only. Trigger `VoidOne CI` on the exact candidate ref via `workflow_dispatch` and wait for the run for the exact candidate SHA. Only after its `CI Gate` job succeeds, re-fetch, verify `work/gemini-repair` has not advanced unexpectedly, fast-forward it, and verify remote SHA and CI status.
- A failed candidate CI run stays a failed candidate. Do not update `work/gemini-repair` to bypass or skip the gate.
- Do not create or enable the daily automation until a complete manual cycle has succeeded and the user has supplied the daily time and IANA timezone. Never create Windows Task Scheduler entries or global startup tasks.
- Report all evidence states accurately and list blockers and human decisions explicitly.

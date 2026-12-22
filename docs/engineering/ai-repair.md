# VoidOne AI-Assisted Code Repair

VoidOne contains experimental AI-assisted development infrastructure for diagnosing CI failures and generating repair candidates.

> **AI output is untrusted. Deterministic validation and human review remain authoritative.**

## Pipeline

```text
Failed VoidOne CI run (same repository, main or release/*)
     │
     ▼
generate job (API key, read-only, trusted main checkout)
  failure analysis → second opinion → patch generation
  → path/content policy → independent model review
     │
     ├── FAIL → report artifact, retry with validation feedback
     └── PASS → hash candidate → upload candidate artifact
                         │
                         ▼
validate job (no secrets, read-only, isolated checkout)
  re-verify hash → apply patch → re-run policy + workflow/package/build validators
  → reverse patch → upload report
                         │
                         ▼
publish job (write token, never executes patch)
  re-verify hash → git apply --cached → verify staged paths against trusted policies
  → commit ai/repair/<run_id> → push bot branch → open draft PR
```

Model roles are configurable and are resolved through the configured OpenAI-compatible gateway. Runtime model availability is checked against the provider's model catalog rather than assumed.

## Configuration

The repair workflow uses:

- `EXPLABS_API_KEY` — GitHub Actions secret containing the API credential; never commit it to the repository.
- `EXPLABS_BASE_URL` — fixed in the workflow to `https://api.experientiallabs.ai/v1` (the engine also defaults to this URL).
- `EXPLABS_DIAGNOSIS_MODEL` — repository variable for the fast failure-analysis model.
- `EXPLABS_SECOND_OPINION_MODEL` — repository variable for the independent analysis model.
- `EXPLABS_REPAIR_MODEL` — repository variable for the candidate patch generation model.
- `EXPLABS_REVIEW_MODEL` — repository variable for the independent review model.

Model identifiers should be treated as configuration, not permanent project assumptions. The provider is restricted to the configured Experiential Labs endpoint; only the `generate` job receives `EXPLABS_API_KEY`.

## Security model

1. A failed CI run is selected by run ID. Automated `workflow_run` triggers require the `VoidOne CI` workflow, conclusion `failure`, and `head_repository` equal to this repository.
2. The run API response is re-checked for repository, workflow path (`.github/workflows/c.cpp.yml`), conclusion, a 40-hex commit SHA, and branch `main` or `release/*`. Fork runs, tag/detached runs, feature branches, and other workflows are rejected.
3. Only failed-step logs are supplied to the repair process; logs, AI output, artifact contents, and PR text are always treated as untrusted data.
4. The repair engine and policy files are checked out from `main` with `persist-credentials: false`. The failed revision is checked out separately at the exact `head_sha`; generation receives that worktree as its read-only source context and verifies `git rev-parse HEAD` against the expected SHA before reading files. Failed/untrusted build output is never executed with the API secret.
5. Jobs are isolated by trust boundary:
   - `generate` has `actions: read`, `contents: read`, receives `EXPLABS_API_KEY`, and never applies or executes the patch;
   - `validate` has `actions: read`, `contents: read`, receives no repository secrets, and is the only job that applies the patch and runs CMake configure;
   - `publish` has `actions: read`, `contents: write`, `pull-requests: write`, receives no AI secret, and never runs CMake, the validation dispatcher, or patch-controlled code; it runs only trusted Git/gh commands and the stdlib path verifier.
6. Generated patches pass deterministic policy checks. `.ai/policies/allowed-paths.yml`, `.ai/policies/forbidden-files.yml`, and `.ai/policies/security-policy.yml` are mandatory and fail closed: missing files, unknown keys, malformed values, or unparseable YAML abort validation instead of falling back to defaults.
7. Path matching is segment-aware (`*` never crosses `/`; `**/` is recursive), case-insensitive for protection, and rejects unsafe paths, case collisions, symlinks, submodules, test-file additions/modifications/deletions, `tests/` and `_test` paths, secrets, telemetry, test-disabling markers, and destructive operations.
8. `validate` re-verifies the candidate SHA-256, applies the patch in a clean workspace, runs the trusted workflow/package/build validators, and reverses the patch in a `finally` block. It has no write token.
9. `publish` re-verifies the candidate SHA-256, stages the patch with `git apply --cached` (never touching the working tree), and runs `scripts/ci/verify_patch_paths.py` against the staged raw diff with `--policy-root trusted/.ai/policies`. The verifier uses only the Python standard library and does not trust the candidate tree's policy files.
10. The published branch is `ai/repair/<run_id>` and the PR is always opened as a draft. Automated merging is disabled; a human must review the diff and the authoritative Windows CI run before merging. The canonical workflow runs on pull requests targeting both `main` and `release/*`, so repairs for either allowed branch receive the same CI gate.
11. Review remains independent from patch generation, and reports plus accepted candidates are retained as workflow artifacts.
12. Context collection prioritizes source paths named in compiler/linker logs and includes bounded C/C++ headers and sources plus QML files; generated build trees and Python bytecode caches are excluded from scanning.

13. Generated patches may not modify CI, policy, or verification infrastructure: `.github/`, `.ai/`, `.gitmodules`, `scripts/ai/`, `scripts/ci/`, `scripts/validation/`, `scripts/reporting/`, or `scripts/requirements-ai-repair.txt`.

The workflow-level token permission is `contents: read`; write scopes exist only in the `publish` job of the AI workflow and the `release` job of the canonical pipeline. Dependencies are hash-pinned in `scripts/requirements-ai-repair.txt` (`PyYAML==6.0.5` plus hashes), and the HTTP client uses only the Python standard library and refuses cross-origin redirects.

Deterministic validation checks the workflow and packaging contracts and runs a local CMake configure. When CMake or Ninja is missing in GitHub Actions, validation fails closed. On the Ubuntu validation runner, if CMake and Ninja are present and the configure fails only at the canonical Qt `find_package(Qt6 6.11.2 ...)` lookup, validation reports an explicit `SKIPPED` rather than a passed build; the authoritative Windows CI run on the repair PR remains the build and runtime gate.

## Engineering rules

- Never store API keys, certificates, passwords, or signing material in source control.
- Never treat model output as trusted code.
- Keep repair candidates reviewable as ordinary Git diffs.
- Prefer deterministic validators over model self-assessment.
- Keep AI infrastructure separate from player-facing VoidOne Intelligence.
- Record enough context in artifacts to reproduce and audit a repair attempt.

## Scope

This system is **developer tooling**, not a runtime dependency of VoidOne. A user installation must remain functional without the AI repair infrastructure or its provider credentials.

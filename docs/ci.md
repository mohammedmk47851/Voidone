# VoidOne CI/CD

The canonical pipeline is `.github/workflows/c.cpp.yml` and its workflow name is
**VoidOne CI**. The historical filename is intentionally preserved because the
README badge and the AI repair workflow reference it.

The pipeline is designed around one rule: **build once, verify that exact
payload everywhere, and publish only from a validated version tag.** Downstream
jobs never rebuild the application. They consume the `voidone-package` artifact
produced by the build job, and packaging consumes that same artifact again.

## 1. Triggers

| Event | Scope |
|---|---|
| `push` | `main`, `release/*`, `work/gemini-repair` |
| `push` (tags) | `v*` |
| `pull_request` | targeting `main`, `release/*` |
| `workflow_dispatch` | manual validation |

Concurrency is keyed on `github.ref`. In-progress runs are cancelled for branch
and pull-request refs, but never for tags, so a release cannot be interrupted by
a later push.

The workflow default token permission is `contents: read`. Each job declares
only what it needs; see [Permissions](#9-permissions).

## 2. Job graph

```text
prepare ──┬── lint
          │
          └── build ──┬── package ────── package-qa ──┐
                      ├── runtime-qa ────────────────┼── ci-gate ── release (tags only)
                      └── graphics-diagnostics *     │
                                                     │
                          * non-blocking diagnostics ─┘
```

| Job | Runner | Purpose |
|---|---|---|
| `prepare` | `ubuntu-24.04` | Validate the ref and derive the version |
| `lint` | `ubuntu-24.04` | Run actionlint against every workflow |
| `build` | `windows-2025` | Provision the toolchain, configure, build, run CTest, stage the canonical payload |
| `package` | `windows-2025` | Build the NSIS installer and portable ZIP from the payload |
| `runtime-qa` | `windows-2025` | Three cold starts of the packaged application |
| `package-qa` | `windows-2025` | Verify checksums, installer metadata, ZIP structure, a portable-ZIP round trip, and a silent install/uninstall round trip |
| `graphics-diagnostics` | `windows-2025` | Non-blocking startup checks for `default`, `software`, `d3d11`, and `opengl` |
| `ci-gate` | `ubuntu-24.04` | Single required status check for branch protection |
| `release` | `ubuntu-24.04` | Publish a GitHub Release, only for validated tags |

`graphics-diagnostics` uses `continue-on-error`, runs only for
`workflow_dispatch`, and is deliberately excluded from `ci-gate`. This keeps
four additional Windows runner instances off ordinary pushes and pull requests.
A graphics backend that cannot initialize on a headless runner is useful
diagnostic evidence, but it is not a release blocker. The blocking runtime
check uses the offscreen platform and the application's default Qt Quick
backend.

## 3. Versioning

### Tag format

Release tags must match:

```text
vMAJOR.MINOR.PATCH
vMAJOR.MINOR.PATCH-PRERELEASE
```

The exact rule is enforced by `prepare`:

- three numeric components, no leading zeros;
- each numeric component must be `<= 65535` for the Windows version resource;
- an optional prerelease suffix made of dot-separated ASCII alphanumeric
  or hyphenated identifiers (for example `-rc.1`, `-beta.2`, or
  `-preview-build.3`);
- numeric prerelease identifiers cannot contain leading zeroes;
- build metadata (`+...`) and empty prerelease identifiers are rejected.

Examples: `v1.2.3`, `v1.2.3-rc.1`, `v2.0.0-beta.2`.

### Non-tag builds

Branches, pull requests, and manual runs use:

```text
0.0.0-dev.<short-sha>
```

This value is not a release and can never publish a GitHub Release.

### Version flow

`prepare` is the single source of truth:

1. `version` is written to `VOIDONE_VERSION` for the build job.
2. CMake resolves the same value. `CMakeLists.txt` prefers an explicit
   `VOIDONE_VERSION_OVERRIDE`, then a tag's `GITHUB_REF_NAME`, then
   `VOIDONE_VERSION`, then a local fallback.
3. The compiled application reports it in the startup log on the `Version`
   line (`Version          : "<version>"`; QDebug quotes the `QString` value).
4. The NSIS installer receives `/DVERSION=<version>` and
   `/DWINDOWS_VERSION=<major.minor.patch.0>`.
5. `runtime-qa` and `package-qa` assert that the log and installer metadata
   contain the expected version.

A release is published only when `prepare` reports a valid tag **and** every
required gate succeeds. Ordinary pushes, pull requests, and manual runs never
publish.

## 4. Toolchain provisioning

| Component | Pin | How it is provisioned |
|---|---|---|
| Runner | `windows-2025` | Explicit, non-deprecated runner label (maps to the Windows Server 2025 + Visual Studio 2026 image) |
| Visual Studio / MSVC | Preinstalled VS 2026 | Activated with `VsDevCmd.bat -arch=amd64`; `cl` must be at least 19.40 |
| Qt | 6.12.1, `win64_msvc2022_64` | `jurplel/install-qt-action` v4.5.0 (SHA-pinned) with `aqtsource` pinned to aqtinstall commit `4c759852b1108cc801d8e24979136b895b5155d4` and `py7zr==1.1.4` |
| CMake | 4.5.2 | Pinned Kitware ZIP, SHA-256 verified |
| Ninja | Preinstalled | Verified with `ninja --version` |
| NSIS | 3.13 | Pinned `tauri-apps/binary-releases` mirror ZIP, SHA-256 verified, package job only |
| actionlint | 1.7.12 | Pinned release tarball, SHA-256 verified, lint job only |
| VC++ Redistributable | Latest `aka.ms/vc14` | Downloaded at package time and Authenticode-verified as Microsoft |

The project's `CMakeLists.txt` still declares Qt 6.11.2 as its minimum supported
version. CI validates the newest stable release, Qt 6.12.1, which supports both
MSVC 2022 and MSVC 2026 on Windows. The minimum is intentionally not raised by
CI maintenance alone.

### Why `aqtsource` is pinned instead of `aqtinstall==3.3.0`

`install-qt-action` v4.5.0 defaults to `aqtinstall==3.3.0`, which cannot install
Qt 6.11 or newer on Windows because Qt changed its Windows repository layout.
The action supports `aqtsource` for exactly this case. The workflow pins the
upstream aqtinstall commit `4c759852b1108cc801d8e24979136b895b5155d4`
(2026-11-22), which includes Qt 6.12 support and the 7z archive detection fix.
That commit requires `py7zr>=1.1.3`, so the workflow pins `py7zr==1.1.4`
instead of the action's default `py7zr==1.1.0`. Both inputs participate in the
action's cache key, so cached Qt installations cannot mask a backend change.

### Why the MSVC minor version is not pinned

The runner image owns the Visual Studio installation. Installing a second Build
Tools tree is slow, can conflict with the image, and previously caused the
pipeline to fail because it asserted an exact compiler minor version that the
image did not ship.

The pipeline instead:

1. locates the newest VS installation with the x86/x64 C++ tools;
2. activates its x64 developer environment;
3. verifies `cl`, `link`, `dumpbin`, and `ninja` are available;
4. requires MSVC major `19` and minor `>= 40`.

The exact toolset is printed in the log (`MSVC toolset` and `MSVC redist`) so a
release can be traced back to the compiler that produced it.

### Qt environment

`install-qt-action` sets `QT_ROOT_DIR`, `QT_PLUGIN_PATH`, and
`QML2_IMPORT_PATH`, and adds Qt's `bin` directory to `PATH`. It does not set
`CMAKE_PREFIX_PATH`, so the configure step passes it explicitly:

```powershell
cmake --preset ci-windows "-DCMAKE_PREFIX_PATH=$env:QT_ROOT_DIR"
```

### Action pinning

Every third-party action is pinned to an immutable commit SHA with a version
comment. Dependabot updates the SHA and the comment together. When reviewing a
Dependabot PR, verify that the SHA matches the upstream tag and that the version
comment was updated.

## 5. Build and test

The build job uses the repository preset:

```powershell
cmake --preset ci-windows "-DCMAKE_PREFIX_PATH=$env:QT_ROOT_DIR"
cmake --build --preset ci-windows --parallel
```

The preset configures:

- Ninja;
- `build/ci-windows` as the binary directory;
- `Release`;
- tests enabled;
- warnings as errors;
- link-time optimization.

The test suite currently contains four Qt Test executables:

- `voidone_database_tests`
- `voidone_database_lifecycle_tests`
- `voidone_save_backup_tests`
- `voidone_steam_scanner_tests`

They are registered with CTest. The pipeline runs:

```powershell
ctest --test-dir build/ci-windows --output-on-failure --no-tests=error --timeout 300 --output-junit build/test-results/ctest.xml
```

`--no-tests=error` prevents a silently empty test run from passing. The JUnit
report is summarized in the job summary and uploaded as an artifact. Qt runtime
DLLs are deployed next to each test executable with `windeployqt`, and
`QT_PLUGIN_PATH` points at the Qt plugin directory so the SQLite driver loads.

## 6. Canonical runtime payload

The build job stages `package/` once:

1. copy `VoidOne.exe` from `build/ci-windows`;
2. run `windeployqt --release --compiler-runtime --no-translations --qmldir src\ui\qml`;
3. ensure `platforms\qoffscreen.dll` is present;
4. copy the exact x64 MSVC runtime DLLs from `VCToolsRedistDir`;
5. verify the required DLLs, platform plugins, SQLite driver, and deployed QML
   modules;
6. verify every shipped EXE and DLL is an x64 PE image and scan each image's import table for Debug CRT dependencies with `dumpbin`;
7. write `build/artifacts/package-manifest.csv` with a SHA-256 for every file;
8. upload `package/` as the `voidone-package` artifact and the manifest as
   `voidone-package-manifest`.

Required payload files include:

```text
VoidOne.exe
Qt6Core.dll
Qt6Gui.dll
Qt6Qml.dll
Qt6Quick.dll
Qt6Sql.dll
Qt6Network.dll
platforms/qwindows.dll
platforms/qoffscreen.dll
sqldrivers/qsqlite.dll
msvcp140.dll
vcruntime140.dll
vcruntime140_1.dll
```

`package/`, `build/`, and `dist/` are generated directories and are ignored by
Git.

## 7. Packaging

The package job downloads `voidone-package` and `voidone-package-manifest` and
never rebuilds the application. Before packaging, it re-hashes every downloaded
file and rejects any missing, extra, or modified payload entry, so the installer
and portable ZIP are built from exactly the payload the build job recorded. It
installs NSIS 3.13, downloads and signature-checks the VC++ Redistributable,
and compiles:

```powershell
$installerScript = (Resolve-Path -LiteralPath 'packaging\windows\installer.nsi').Path
makensis /V2 "/DVERSION=$env:VERSION" "/DWINDOWS_VERSION=$env:WINDOWS_VERSION" "/DVC_REDIST_SOURCE=$redist" "$installerScript"
```

The script path is resolved to an absolute path before invoking `makensis`:
NSIS changes its working directory to the script location, so a relative script
argument breaks `${__FILEDIR__}`-relative inputs such as `assets/app-icon.ico`.

Outputs:

```text
dist/VoidOne-Setup-x64.exe
dist/VoidOne-Portable-x64.zip
dist/SHA256SUMS.txt
```

`SHA256SUMS.txt` contains exactly two lines in `sha256sum` format:

```text
<lowercase-hex>  VoidOne-Setup-x64.exe
<lowercase-hex>  VoidOne-Portable-x64.zip
```

The job asserts the installer's `ProductName`, `CompanyName`, and exact
`FileVersion`, and verifies that the portable ZIP contains the expected runtime
files. The three files are uploaded as the `voidone-dist` artifact.

The package job is the only job that downloads the VC++ Redistributable. It
verifies the Authenticode signature and Microsoft signer before compiling NSIS,
then passes the verified file to the installer with `/DVC_REDIST_SOURCE`. The
installer source requires this compile-time define (`!ifndef VC_REDIST_SOURCE`
fails the build) and contains no runtime or build-time download path.

## 8. Verification

### Runtime startup (`runtime-qa`)

`scripts/ci/Test-VoidOneStartup.ps1` launches the packaged application three
times with `QT_QPA_PLATFORM=offscreen`. For each iteration it:

1. clears the per-user VoidOne logs, lock file, and (on the first iteration) the
   database;
2. starts `VoidOne.exe` and waits for `voidone_event_loop.ok`, written by a queued Qt callback after `app.exec()` enters the event loop;
3. waits for database initialization and the SQLite file;
4. lets the application settle so delayed QML or renderer failures surface;
5. fails on fatal markers such as `[UI-FATAL]`, `[FATAL]`,
   `[Database] Initialization failed`, `[CRITICAL]`, a missing Qt platform
   plugin, or an RHI creation failure;
6. asserts the exact `Version` and `Qt` log lines match the expected
   application and Qt versions;
7. stops the process and repeats.

Diagnostics (application log, rotated log, and crash dumps) are uploaded as
`voidone-runtime-diagnostics` even when the job fails.

The script deletes the current user's VoidOne logs, lock file, and database on
the ephemeral runner. Outside GitHub Actions it refuses to run unless
`-AllowLocalProfileReset` is passed, because that deletion is destructive to
local state.

### Portable round trip (`package-qa`)

The package QA job verifies the published checksums, installer metadata, and ZIP
structure, then extracts the actual `VoidOne-Portable-x64.zip` and runs the same
startup verification against the extracted executable. This proves the
distributed archive is runnable, not just structurally complete. AI repair PRs
targeting `release/*` branches run the same canonical pull-request pipeline as
`main`-targeted PRs, so their authoritative Windows CI gate runs before review
or merge.

### Installer round trip (`package-qa`)

The package QA job installs into a dedicated child directory of `RUNNER_TEMP`,
verifies the registry's recorded path exactly matches that directory, compares
every installed payload hash with the portable ZIP, and launches the installed
executable through the startup harness. It then runs `Uninstall.exe /S` and
verifies the installation directory and Windows integration entries are gone.
Cleanup only recursively removes the exact temporary directory created by the
test; it never trusts a path read from Registry.

### Graphics diagnostics (`graphics-diagnostics`)

Four non-blocking jobs start the packaged application once each:

| Backend | Environment |
|---|---|
| `default` | no backend override |
| `software` | `QT_QUICK_BACKEND=software` |
| `d3d11` | `QSG_RHI_BACKEND=d3d11` |
| `opengl` | `QSG_RHI_BACKEND=opengl` |

Each job uploads its own diagnostics artifact. Failures are visible but do not
block the gate.

## 9. Permissions

| Job | Token permissions |
|---|---|
| `prepare`, `ci-gate` | none |
| `lint` | `contents: read` |
| `build`, `package`, `runtime-qa`, `package-qa`, `graphics-diagnostics` | `contents: read` |
| `release` | `contents: write`, `id-token: write`, `attestations: write` |

Pull requests from forks receive a read-only token, no repository secrets, and
cannot reach the release job. The release job exists only on tag pushes and
requires `ci-gate` to succeed first. Its write and OIDC/attestation permissions
are limited to the release job; no build, test, or packaging job holds a write
token.

## 10. CI gate and branch protection

`ci-gate` is the single required status check. It fails unless `prepare`, `lint`,
`build`, `package`, `runtime-qa`, and `package-qa` all report `success`.

Configure branch protection for `main` to require the **CI Gate** check. Do not
require the individual jobs separately; the gate already aggregates them and a
single required check is easier to keep correct.

`graphics-diagnostics` is intentionally not part of the gate.

## 11. Release process

1. Merge the release-ready commit to `main` (or a `release/*` branch).
2. Create and push a tag that matches the version rule, for example:

   ```bash
   git tag v1.2.3
   git push origin v1.2.3
   ```

3. The pipeline runs every gate against the tagged commit.
4. `release` checks out full history, confirms `GITHUB_REF_TYPE=tag`, and
   requires the tagged commit to be an ancestor of `origin/main` or an
   `origin/release/*` branch. A tag on an unreachable commit or unrelated
   history is rejected even if the build itself passed.
5. `release` downloads `voidone-dist`, re-verifies `SHA256SUMS.txt`, creates
   build provenance attestations for the installer and portable ZIP with
   `actions/attest-build-provenance`, and publishes with the first-party
   `gh release create --verify-tag --generate-notes`:
   - `VoidOne-Setup-x64.exe`
   - `VoidOne-Portable-x64.zip`
   - `SHA256SUMS.txt`
6. A tag containing a prerelease suffix (for example `v1.2.3-rc.1`) is published
   as a GitHub prerelease.

Release signing is not configured. `VOIDONE_ENABLE_CODE_SIGNING` is enabled by
default in CMake, but it is a no-op unless `VOIDONE_SIGN_CERT_PATH` and
`VOIDONE_SIGN_PASSWORD` are provided. CI has no signing certificate, so
published binaries are unsigned. Do not claim otherwise in release notes.

Tag creation is a privileged operation. Protect release tags with repository
rules and review tag pushes the same way as release commits.

## 12. AI repair workflow

`.github/workflows/ai-code-repair.yml` is separate from the release pipeline. It
listens for a failed **VoidOne CI** run (or a manually dispatched `run_id`) and
opens a human-reviewable draft PR.

The pipeline is split into three jobs with separate credentials and trust
boundaries:

| Job | Permissions | Secrets | What it can do |
|---|---|---|---|
| `generate` | `actions: read`, `contents: read` | `EXPLABS_API_KEY` | Read the failed run and logs; call the AI provider; write a candidate patch and report artifact. It never applies or executes the patch. |
| `validate` | `actions: read`, `contents: read` | none | Verify the candidate hash, apply the patch in an isolated workspace, run policy/structural checks and a local CMake configure, then reverse the patch. It has no write token and no AI credential. |
| `publish` | `actions: read`, `contents: write`, `pull-requests: write` | none | Verify the candidate hash again, stage the patch with `git apply --cached`, verify the staged diff against the trusted policy root, commit a bot branch, and open a draft PR. It never runs CMake or the validation dispatcher, and never executes patch-controlled code. |

Target validation is deliberately strict:

- `workflow_run` only accepts a failed run of the **VoidOne CI** workflow whose
  `head_repository` equals this repository; fork runs, non-failed runs, and runs
  from another workflow are rejected;
- the run API response is checked again for repository, workflow path,
  conclusion `failure`, a 40-hex commit SHA, and branch `main` or `release/*`;
  feature branches, detached/tag runs, and other branches are rejected;
- the repair engine and policy files are always checked out from `main` with
  `persist-credentials: false`;
- actions are pinned to immutable commit SHAs.

Patch policy and publication controls:

- `.ai/policies/allowed-paths.yml` and `.ai/policies/forbidden-files.yml` are
  mandatory and fail closed; unknown keys, missing files, and malformed entries
  abort the run instead of falling back to defaults;
- matching is segment-aware (`*` never crosses `/`, `**/` is recursive),
  case-insensitive for protection decisions, and rejects unsafe paths, case
  collisions, symlinks, submodules, test-file additions/modifications/deletions,
  `tests/` and `_test` paths, secrets, telemetry, test-disabling markers, and
  destructive operations;
- `.github/`, `.ai/`, `.gitmodules`, `scripts/ai/`, `scripts/ci/`,
  `scripts/validation/`, `scripts/reporting/`, and
  `scripts/requirements-ai-repair.txt` are protected;
- the publish job stages with `git apply --cached` rather than touching the
  working tree, then runs `scripts/ci/verify_patch_paths.py` against the staged
  raw diff using `--policy-root trusted/.ai/policies`; the verifier uses only
  the Python standard library and never trusts the candidate tree's policies;
- the candidate hash from `generate` is re-verified in both `validate` and
  `publish`;
- the published branch is `ai/repair/<run_id>` and the PR is always a **draft**;
  automated merging is disabled and a human must review the PR and wait for the
  authoritative Windows CI run.

The AI generation job uses `python scripts/ai/dispatcher.py --stage generate`
from the trusted checkout. Its dependencies are hash-pinned in
`scripts/requirements-ai-repair.txt` (`PyYAML==6.0.5` plus hashes) and HTTP is
performed with the standard library; redirects to another origin are refused so
the API key is not forwarded off-origin.

`.github/workflows/audacity-ci-reference.yml` is a manual-only research helper.
It does not run on pushes.

## 13. Artifacts

| Artifact | Produced by | Retention |
|---|---|---|
| `voidone-package` | `build` | 7 days |
| `voidone-package-manifest` | `build` | 7 days |
| `voidone-test-results` | `build` | 14 days |
| `voidone-build-diagnostics` | `build` (failure only) | 14 days |
| `voidone-dist` | `package` | 30 days |
| `voidone-runtime-diagnostics` | `runtime-qa` | 14 days |
| `voidone-package-qa-diagnostics` | `package-qa` | 14 days |
| `voidone-graphics-<backend>` | `graphics-diagnostics` | 14 days |

Artifacts are scoped to the workflow run; downstream jobs consume them by name
from the same run.

## 14. Local reproduction

A local Windows build needs Visual Studio 2026 (or a compatible MSVC x64
toolchain), Qt 6.12.1 `msvc2022_64` (Qt 6.11.2 or newer satisfies
`CMakeLists.txt`), CMake 3.25 or newer, and Ninja.

```powershell
$env:VOIDONE_VERSION = '0.0.0-dev.local'
cmake --preset ci-windows "-DCMAKE_PREFIX_PATH=C:\Qt\6.12.1\msvc2022_64"
cmake --build --preset ci-windows --parallel
ctest --preset ci-windows
```

To reproduce the startup check against a staged payload:

```powershell
# This deletes the current user's VoidOne logs, lock file, and database.
./scripts/ci/Test-VoidOneStartup.ps1 `
  -ExePath package\VoidOne.exe `
  -AllowLocalProfileReset
```

Without `-AllowLocalProfileReset`, the script refuses to reset local state unless
`GITHUB_ACTIONS=true` is set.

To reproduce the NSIS packaging step, install NSIS 3.13, stage `package/`, place
the VC++ Redistributable somewhere, and run:

```powershell
$installerScript = (Resolve-Path -LiteralPath 'packaging\windows\installer.nsi').Path
makensis /V2 "/DVERSION=1.2.3" "/DWINDOWS_VERSION=1.2.3.0" "/DVC_REDIST_SOURCE=C:\path\vc_redist.x64.exe" "$installerScript"
```

## 15. Maintenance

- **Action updates:** let Dependabot propose SHA updates. Verify the new SHA
  against the upstream tag before merging. Dependabot is configured for the
  `github-actions`, `cmake`, and `pip` (`/scripts`) ecosystems; the workflow
  tool pins below are not owned by Dependabot and must be updated manually.
- **Python dependency updates:** `requirements-ai-repair.txt` is hash-pinned.
  Update the version and every `--hash` together, then verify with
  `python -m pip install --dry-run --require-hashes -r scripts/requirements-ai-repair.txt`.
- **Qt updates:** update `QT_VERSION` and `QT_ARCH`, verify that the pinned
  aqtinstall commit can list and install the requested Qt version on Windows,
  then re-check the QML deployment and startup verification. Leave the
  `CMakeLists.txt` minimum unchanged unless compatibility is deliberately
  dropped.
- **CMake updates:** update `CMAKE_VERSION` and `CMAKE_SHA256` together. The
  checksum is verified before extraction.
- **NSIS updates:** update `NSIS_VERSION` and `NSIS_SHA256` together.
- **actionlint updates:** update `ACTIONLINT_VERSION` and `ACTIONLINT_SHA256`
  together.
- **Runner image changes:** re-check `vswhere`, the MSVC baseline, CMake, Ninja,
  and Python. The `windows-2025` label is explicit and non-deprecated; the old
  `windows-2025-vs2026` label began deprecation on 2026-12-01.
- **Workflow edits:** run actionlint locally with the same flags as CI:

  ```powershell
  actionlint -shellcheck= -pyflakes= .github/workflows/*.yml
  ```

- **PowerShell edits:** parse every `pwsh` block and run the startup script
  against a disposable fake executable before relying on it in CI.

## 16. Troubleshooting

| Symptom | Likely cause | Action |
|---|---|---|
| `No Visual Studio installation ...` | Runner image changed or C++ tools missing | Check the runner image and `vswhere` output |
| `MSVC ... older than the supported 19.40 baseline` | Unexpected toolset | Re-check the runner image; update the baseline only with a deliberate decision |
| Qt install fails | `aqtinstall`/Python or Qt repository issue | Check the install-qt-action log; the workflow pins `aqtsource` to aqtinstall commit `4c759852b1108cc801d8e24979136b895b5155d4` |
| `windeployqt` not found | Qt `bin` not on `PATH` | Check the install-qt-action output and `QT_ROOT_DIR` |
| Configure cannot find Qt | `CMAKE_PREFIX_PATH` missing | Ensure the configure step passes `$env:QT_ROOT_DIR` |
| NSIS compile fails | Missing payload or redist source | Check `package/` and the `VC_REDIST_SOURCE` path |
| Startup test times out | Marker or database never reached | Read the `voidone-runtime-diagnostics` artifact; inspect the log and stderr |
| Checksum mismatch | Corrupted or mismatched artifact | Re-run `package`; never publish a mismatched checksum |
| Release skipped | Not a tag, invalid tag, a gate failed, or the tagged commit is not reachable from `main` or `release/*` | Check `prepare` output, `ci-gate`, and the release ancestry step |

## 17. Known gaps

These are deliberate, documented limitations rather than hidden behavior:

- published Windows binaries are unsigned;
- build provenance attestations are created for the installer and portable ZIP
  with `actions/attest-build-provenance`, but no SBOM is generated yet;
- Qt is installed from Qt's servers through an aqtinstall git commit pinned by
  commit SHA (`4c759852b1108cc801d8e24979136b895b5155d4`). aqtinstall verifies
  Qt's own archive hashes, but the Qt archives are not pinned to
  repository-level hashes;
- the pinned aqtinstall source is installed from GitHub by pip rather than a
  hash-pinned PyPI wheel, so aqtinstall's transitive Python dependencies are
  resolved at run time (`py7zr` itself is pinned to `1.1.4` by the workflow);
- the VC++ Redistributable is fetched from Microsoft at package time and
  verified by Authenticode, not pinned by hash;
- Python AI repair dependencies are hash-pinned (`PyYAML==6.0.5`); dependency
  updates require updating the hashes with the version;
- the AI validation job runs on Ubuntu where Qt is not installed (the project
  minimum is Qt 6.11.2; CI uses 6.12.1), so if CMake and Ninja are present and
  the only configure failure is the canonical Qt lookup, the local CMake
  configure reports an explicit `SKIPPED`; CMake or Ninja absence in GitHub
  Actions fails closed, and the authoritative Windows CI run on the repair PR
  remains the build and runtime gate;
- the AI repair workflow does not automatically merge, by design.

Closing these gaps is future work; the pipeline must not claim guarantees it
does not provide.

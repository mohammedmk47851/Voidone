# Windows Release Engineering

This document describes the supported release path for VoidOne on Windows x64.

## Release source of truth

A release version comes from a Git tag:

```text
vMAJOR.MINOR.PATCH[-PRERELEASE]
```

Example:

```text
v0.0.2-beta.1
```

Pull-request and non-tag builds do not publish releases and use an ephemeral development version based on the commit SHA. Tagged releases use the tag (with a leading `v` removed) as the authoritative version.

## Pipeline

```text
Git tag / branch / PR
    │
    ▼
Version resolution (strict semver tag validation for releases)
    │
    ▼
Workflow lint
    │
    ▼
CMake configure + build
    │
    ▼
CTest validation
    │
    ▼
windeployqt canonical payload
    │
    ├── VoidOne.exe
    ├── Qt runtime/plugins
    └── Windows platform plugin
    │
    ▼
NSIS installer + portable ZIP + SHA256SUMS.txt
    │
    ├── VoidOne-Setup-x64.exe
    ├── VoidOne-Portable-x64.zip
    └── SHA256SUMS.txt
    │
    ▼
Artifact verification (checksums, metadata, post-event-loop startup,
portable round trip, isolated install/launch/uninstall round trip)
    │
    ▼
CI gate (all required jobs must succeed)
    │
    ▼
Release gate (tag ref + commit reachable from main or release/*)
    │
    ▼
Build provenance attestation + GitHub Release publication
(validated tags only, first-party gh CLI)
```

## Release artifacts

- `VoidOne-Setup-x64.exe` — full Windows installer.
- `VoidOne-Portable-x64.zip` — portable application package.
- `SHA256SUMS.txt` — SHA-256 checksums for both distributables.

The installer and portable package are generated from the same staged `package/` directory to minimize divergence between distribution formats. The package job downloads the VC++ Redistributable, verifies its Authenticode signature and Microsoft signer, and embeds it through the required `/DVC_REDIST_SOURCE` compile-time define; the installer has no runtime download path.

## Release gates

Publication is allowed only when all of the following hold:

- the ref is a tag matching `vMAJOR.MINOR.PATCH[-PRERELEASE]` with each numeric component `<= 65535`;
- `prepare`, `lint`, `build`, `package`, `runtime-qa`, and `package-qa` all succeed, and the aggregate `ci-gate` reports success;
- the tag commit is reachable from `origin/main` or an `origin/release/*` branch (verified against full Git history in the release job);
- `SHA256SUMS.txt` verifies for both distributables;
- build provenance attestations are created for the installer and portable ZIP before publication.

`graphics-diagnostics` runs only on manual workflow dispatch as non-blocking diagnostic evidence and is not a release blocker. Publication uses the first-party `gh release create --verify-tag --generate-notes`, with `contents: write`, `id-token: write`, and `attestations: write` limited to the release job. A tag on an unrelated or unreachable commit is rejected even if its build passed.

## Pre-release checklist

Before creating a release tag:

- [ ] C++ and QML changes are merged and reviewed.
- [ ] CMake configuration succeeds from a clean build directory.
- [ ] CTest passes.
- [ ] Windows x64 packaging succeeds.
- [ ] Installer input preflight passes.
- [ ] Installer metadata matches the Git tag.
- [ ] Portable ZIP contains the application and required Qt runtime.
- [ ] `SHA256SUMS.txt` matches both distributables.
- [ ] Headless startup reaches the Qt event loop, and portable round-trip passes.
- [ ] Installer QA uses an isolated temporary path, launches the installed executable, and completes silent uninstall.
- [ ] The tag commit is on `main` or the intended `release/*` branch.
- [ ] Release notes and provenance attestation are reviewed after GitHub generates them.

Release signing is not configured in CI. Do not describe published binaries as signed.

## Versioning rules

Do not manually edit the application version in the installer for a release. The Git tag is authoritative; CI derives the human-readable and Windows numeric versions automatically.

The Windows PE version must remain numeric (`X.X.X.X`) even when the Git tag contains a prerelease suffix.

## Recovery

If packaging fails, fix the source or packaging issue and push a new commit. Do not reuse a broken release artifact.

If a tag has already been published with incorrect artifacts, treat the release as an incident: preserve the existing tag history, document the correction, and publish corrected artifacts according to the repository's release policy.

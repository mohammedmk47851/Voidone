from __future__ import annotations

import json
from pathlib import Path
import re
from typing import Any

try:
    import yaml
except ImportError:  # pragma: no cover - PyYAML is a declared AI dependency
    yaml = None  # type: ignore[assignment]


DANGEROUS = (
    r"curl\s+[^\n]*\|\s*(?:sh|bash)",
    r"wget\s+[^\n]*\|\s*(?:sh|bash)",
    r"git\s+push\s+--force",
    r"git\s+reset\s+--hard\s+HEAD",
    r"chmod\s+777",
    r"\bgh\s+pr\s+merge\b",
    r"\bgit\s+clean\s+-[a-z]*f",
)

CANONICAL = "c.cpp.yml"
AI_REPAIR = "ai-code-repair.yml"

WRITE_SCOPES = ("actions", "attestations", "checks", "contents", "deployments",
                "discussions", "id-token", "issues", "packages", "pages",
                "pull-requests", "repository-projects", "security-events", "statuses")

REQUIRED_TRIGGERS = {
    "push": None,
    "pull_request": None,
    "workflow_dispatch": None,
}


class ContractError(RuntimeError):
    pass


def _workflow_files(repo: Path) -> list[Path]:
    root = repo / ".github" / "workflows"
    if not root.is_dir():
        return []
    return sorted(root.glob("*.yml")) + sorted(root.glob("*.yaml"))


def _load(path: Path) -> dict[str, Any]:
    if yaml is None:
        raise ContractError("PyYAML is required to validate GitHub Actions workflows.")
    try:
        data = yaml.safe_load(path.read_text(encoding="utf-8", errors="strict"))
    except Exception as exc:
        raise ContractError(f"Invalid YAML in {path.name}: {exc}") from exc
    if not isinstance(data, dict):
        raise ContractError(f"Workflow root must be a mapping: {path.name}")
    return data


def _normalize_on(document: dict[str, Any]) -> dict[str, Any]:
    # PyYAML implements YAML 1.1, where an unquoted `on` key resolves to True.
    for key in ("on", True):
        value = document.get(key)
        if value is None:
            continue
        if isinstance(value, str):
            return {value: None}
        if isinstance(value, list):
            return {str(item): None for item in value}
        if isinstance(value, dict):
            return {str(item): item_value for item, item_value in value.items()}
    raise ContractError("Workflow has no trigger block.")


def _as_list(value: Any) -> list[str]:
    if value is None:
        return []
    if isinstance(value, str):
        return [value]
    if isinstance(value, list):
        return [str(item) for item in value]
    return []


def _iter_steps(job: dict[str, Any]) -> list[dict[str, Any]]:
    steps = job.get("steps")
    if not isinstance(steps, list):
        return []
    return [step for step in steps if isinstance(step, dict)]


def _effective_permissions(workflow: dict[str, Any], job: dict[str, Any]) -> Any:
    if "permissions" in job:
        return job["permissions"]
    return workflow.get("permissions")


def _permission(permissions: Any, scope: str) -> str | None:
    if permissions is None:
        return None
    if isinstance(permissions, str):
        if permissions == "write-all":
            return "write"
        if permissions == "read-all":
            return "read"
        return None
    if isinstance(permissions, dict):
        value = permissions.get(scope)
        return str(value) if value is not None else None
    return None


def _write_scopes(permissions: Any) -> list[str]:
    return [scope for scope in WRITE_SCOPES if _permission(permissions, scope) == "write"]


def _check_pinning(path: Path, document: dict[str, Any]) -> None:
    for job_name, job in document.get("jobs", {}).items():
        if not isinstance(job, dict):
            raise ContractError(f"Job must be a mapping in {path.name}: {job_name}")
        for step in _iter_steps(job):
            reference = step.get("uses")
            if not isinstance(reference, str):
                continue
            if reference.startswith("./"):
                continue
            if reference.startswith("docker://"):
                raise ContractError(f"Unpinned docker action in {path.name}: {reference}")
            if not re.search(r"@[0-9a-f]{40}$", reference):
                raise ContractError(f"Unpinned action in {path.name}: {reference}")


def _check_common(path: Path, document: dict[str, Any]) -> None:
    triggers = _normalize_on(document)
    if "pull_request_target" in triggers:
        raise ContractError(f"pull_request_target is not allowed: {path.name}")

    permissions = document.get("permissions")
    if _write_scopes(permissions):
        raise ContractError(f"Workflow-level write permissions are not allowed: {path.name}")

    for job_name, job in document.get("jobs", {}).items():
        if not isinstance(job, dict):
            raise ContractError(f"Job must be a mapping in {path.name}: {job_name}")
        for step in _iter_steps(job):
            run = step.get("run")
            if not isinstance(run, str):
                continue
            for pattern in DANGEROUS:
                if re.search(pattern, run, re.I):
                    raise ContractError(f"Suspicious command in {path.name}: {job_name}")
            if step.get("uses"):
                raise ContractError(f"Step has both run and uses in {path.name}: {job_name}")

        for step in _iter_steps(job):
            reference = step.get("uses")
            if isinstance(reference, str) and reference.startswith("actions/checkout@"):
                options = step.get("with") or {}
                if options.get("persist-credentials") is not False:
                    raise ContractError(
                        f"Checkout must set persist-credentials: false in {path.name}: {job_name}"
                    )

    _check_pinning(path, document)


def _job(document: dict[str, Any], name: str, path: Path) -> dict[str, Any]:
    jobs = document.get("jobs")
    if not isinstance(jobs, dict) or name not in jobs or not isinstance(jobs[name], dict):
        raise ContractError(f"Missing job '{name}' in {path.name}")
    return jobs[name]


def _validate_canonical(path: Path, document: dict[str, Any]) -> None:
    if document.get("name") != "VoidOne CI":
        raise ContractError("Canonical workflow must be named 'VoidOne CI'.")

    triggers = _normalize_on(document)
    push = triggers.get("push")
    if not isinstance(push, dict):
        raise ContractError("Canonical workflow must define a push trigger.")
    if "v*" not in _as_list(push.get("tags")):
        raise ContractError("Canonical workflow must accept v* version tags.")
    if "main" not in _as_list(push.get("branches")):
        raise ContractError("Canonical workflow must build main.")
    pull_request = triggers.get("pull_request")
    pull_request_branches = _as_list(pull_request.get("branches")) if isinstance(pull_request, dict) else []
    if "main" not in pull_request_branches:
        raise ContractError("Canonical workflow must validate pull requests against main.")
    if "release/*" not in pull_request_branches:
        raise ContractError("Canonical workflow must validate pull requests against release/* branches.")

    concurrency = document.get("concurrency")
    if not isinstance(concurrency, dict):
        raise ContractError("Canonical workflow must define concurrency.")
    cancel = str(concurrency.get("cancel-in-progress", ""))
    if "refs/tags/" not in cancel or "startsWith" not in cancel:
        raise ContractError("Tag runs must be excluded from cancellation.")

    jobs = document.get("jobs")
    if not isinstance(jobs, dict):
        raise ContractError("Canonical workflow has no jobs.")

    env = document.get("env")
    if not isinstance(env, dict):
        raise ContractError("Canonical workflow must define a top-level env mapping.")
    for key in ("QT_VERSION", "QT_ARCH", "CMAKE_VERSION", "CMAKE_SHA256",
                "NSIS_VERSION", "NSIS_SHA256", "BUILD_DIR"):
        if not str(env.get(key, "")).strip():
            raise ContractError(f"Canonical workflow is missing env.{key}.")
    for key in ("CMAKE_SHA256", "NSIS_SHA256"):
        if not re.fullmatch(r"[0-9a-f]{64}", str(env.get(key, ""))):
            raise ContractError(f"env.{key} must be a lowercase SHA-256 digest.")

    build = _job(document, "build", path)
    if build.get("runs-on") != "windows-2025":
        raise ContractError("Build must run on windows-2025.")
    build_text = json.dumps(build)
    for marker in ("cmake --preset ci-windows", "ctest", "windeployqt", "dumpbin"):
        if marker not in build_text:
            raise ContractError(f"Build job is missing: {marker}")
    qt_steps = [
        step for step in _iter_steps(build)
        if str(step.get("uses", "")).startswith("jurplel/install-qt-action@")
    ]
    if len(qt_steps) != 1:
        raise ContractError("Build job must use exactly one install-qt-action step.")
    qt_with = qt_steps[0].get("with") or {}
    if not re.fullmatch(
        r"git\+https://github\.com/miurahr/aqtinstall\.git@[0-9a-f]{40}",
        str(qt_with.get("aqtsource", "")),
    ):
        raise ContractError("install-qt-action must pin aqtinstall through aqtsource to a 40-hex commit.")
    if "aqtversion" in qt_with:
        raise ContractError("install-qt-action must not use aqtversion for Qt 6.11+ on Windows.")
    if not re.fullmatch(r"==[0-9]+(?:\.[0-9]+)+", str(qt_with.get("py7zrversion", ""))):
        raise ContractError("install-qt-action must pin py7zrversion to an exact version.")

    package = _job(document, "package", path)
    if package.get("runs-on") != "windows-2025":
        raise ContractError("Packaging must run on windows-2025.")
    package_text = json.dumps(package)
    for marker in ("makensis", "SHA256SUMS.txt", "Get-AuthenticodeSignature",
                   "/DVC_REDIST_SOURCE=", "O=Microsoft Corporation",
                   "voidone-package-manifest", "Payload checksum mismatch",
                   "$installerScript = (Resolve-Path -LiteralPath"):
        if marker not in package_text:
            raise ContractError(f"Packaging job is missing: {marker}")
    if package_text.count("$installerScript") < 2:
        raise ContractError("Packaging job must invoke makensis with the resolved installer script path.")
    if "Invoke-WebRequest" not in package_text:
        raise ContractError("Packaging job must download the Redistributable explicitly.")

    for name in ("runtime-qa", "graphics-diagnostics", "package-qa"):
        job = _job(document, name, path)
        if job.get("runs-on") != "windows-2025":
            raise ContractError(f"{name} must run on windows-2025.")
        if "Test-VoidOneStartup.ps1" not in json.dumps(job):
            raise ContractError(f"{name} must execute the startup harness.")

    gate = _job(document, "ci-gate", path)
    if gate.get("if") != "always()":
        raise ContractError("ci-gate must run with if: always().")
    gate_needs = set(_as_list(gate.get("needs")))
    required = {"prepare", "lint", "build", "package", "runtime-qa", "package-qa"}
    missing = required - gate_needs
    if missing:
        raise ContractError("ci-gate is missing dependencies: " + ", ".join(sorted(missing)))

    release = _job(document, "release", path)
    release_needs = set(_as_list(release.get("needs")))
    if not {"prepare", "ci-gate"}.issubset(release_needs):
        raise ContractError("Release must depend on prepare and ci-gate.")
    condition = re.sub(r"\s+", "", str(release.get("if", "")))
    if condition != "needs.prepare.outputs.is_release=='true'":
        raise ContractError("Release must be gated on a validated version tag.")
    permissions = _effective_permissions(document, release)
    for scope in ("contents", "id-token", "attestations"):
        if _permission(permissions, scope) != "write":
            raise ContractError(f"Release is missing {scope}: write.")

    release_text = json.dumps(release)
    for marker in ("gh release create", "--verify-tag", "--generate-notes",
                   "actions/attest-build-provenance@", "subject-path",
                   "actions/checkout@", "GITHUB_REF_TYPE",
                   "merge-base --is-ancestor", "refs/remotes/origin/main",
                   "refs/remotes/origin/release/"):
        if marker not in release_text:
            raise ContractError(f"Release job is missing: {marker}")
    release_checkouts = [
        step for step in _iter_steps(release)
        if str(step.get("uses", "")).startswith("actions/checkout@")
    ]
    if not any((step.get("with") or {}).get("fetch-depth") == 0 for step in release_checkouts):
        raise ContractError("Release checkout must fetch full history for tag ancestry verification.")
    if "softprops/action-gh-release" in release_text:
        raise ContractError("Release must use the first-party gh CLI.")

    for job_name, job in jobs.items():
        if not isinstance(job, dict):
            continue
        scopes = _write_scopes(_effective_permissions(document, job))
        if scopes and job_name != "release":
            raise ContractError(
                f"Only the release job may hold write permissions; {job_name} has {scopes}."
            )


def _validate_ai_repair(path: Path, document: dict[str, Any]) -> None:
    triggers = _normalize_on(document)
    if "workflow_run" not in triggers or "workflow_dispatch" not in triggers:
        raise ContractError("AI repair must support workflow_run and workflow_dispatch.")

    workflow_run = triggers.get("workflow_run")
    if isinstance(workflow_run, dict):
        if "VoidOne CI" not in _as_list(workflow_run.get("workflows")):
            raise ContractError("AI repair must listen for the VoidOne CI workflow.")

    jobs = document.get("jobs")
    if not isinstance(jobs, dict):
        raise ContractError("AI repair workflow has no jobs.")
    for name in ("generate", "validate", "publish"):
        if name not in jobs:
            raise ContractError(f"AI repair must define an isolated '{name}' job.")

    generate = _job(document, "generate", path)
    validate = _job(document, "validate", path)
    publish = _job(document, "publish", path)

    if "generate" not in _as_list(validate.get("needs")):
        raise ContractError("Validation job must depend on generate.")
    publish_needs = set(_as_list(publish.get("needs")))
    if not {"generate", "validate"}.issubset(publish_needs):
        raise ContractError("Publish job must depend on generate and validate.")
    if "actions/checkout@" not in json.dumps(validate) or "persist-credentials" not in json.dumps(validate):
        raise ContractError("Validation job must check out with persist-credentials: false.")

    generate_text = json.dumps(generate)
    if '"path": "target"' not in generate_text or "steps.target.outputs.sha" not in generate_text:
        raise ContractError("Generation must inspect the failed revision in a separate target checkout.")
    if "--repo target" not in generate_text or "--expected-sha" not in generate_text:
        raise ContractError("Generation must bind diagnosis to the exact failed commit SHA.")
    if '"ref": "main"' not in generate_text:
        raise ContractError("The trusted repair engine must be checked out from main.")
    if "head_repository.full_name == github.repository" not in generate_text:
        raise ContractError("AI repair must reject fork runs.")
    if "workflow_run.conclusion == 'failure'" not in generate_text:
        raise ContractError("AI repair must require a failed run.")
    if "EXPLABS_API_KEY" not in generate_text:
        raise ContractError("Generation job is missing the provider key.")
    if "main" not in generate_text or "release/*" not in generate_text:
        raise ContractError("AI repair must restrict automated repair to main and release/*.")
    for forbidden in ("git apply", "cmake", "ninja", "ctest", "--stage validate"):
        if forbidden in generate_text:
            raise ContractError(f"Generation job must not execute repairs: {forbidden}")
    if _write_scopes(_effective_permissions(document, generate)):
        raise ContractError("Generation job must be read-only.")

    validate_text = json.dumps(validate)
    if "secrets." in validate_text:
        raise ContractError("Validation job must not receive repository secrets.")
    if "dispatcher.py" not in validate_text or "--policy-root" not in validate_text:
        raise ContractError("Validation job must use the trusted policy root.")
    if "sha256sum --check" not in validate_text:
        raise ContractError("Validation job must verify the candidate hash.")
    if _write_scopes(_effective_permissions(document, validate)):
        raise ContractError("Validation job must be read-only.")

    publish_text = json.dumps(publish).replace("\\n", "\n")
    if "verify_patch_paths.py" not in publish_text:
        raise ContractError("Publish job must verify staged paths.")
    if "--policy-root" not in publish_text or "trusted/.ai/policies" not in publish_text:
        raise ContractError("Publish job must use the trusted allowlist and protected-path policies.")
    if "sha256sum --check" not in publish_text:
        raise ContractError("Publish job must verify the candidate hash.")
    if not re.search(r"\bgit\b[^\n]*\bapply\s+(?:--cached|--index)\b", publish_text):
        raise ContractError("Publish job must stage the patch through the Git index.")
    if re.search(r"\bgit\b[^\n]*\badd\s+(?:-A|--all|\.)", publish_text):
        raise ContractError("Publish job must not stage the working tree with git add.")
    for forbidden in ("cmake", "ninja", "ctest", "dispatcher.py", "pip install"):
        if forbidden in publish_text:
            raise ContractError(f"Publish job must not execute the patch: {forbidden}")
    permissions = _effective_permissions(document, publish)
    if _permission(permissions, "contents") != "write":
        raise ContractError("Publish job needs contents: write.")
    if _permission(permissions, "pull-requests") != "write":
        raise ContractError("Publish job needs pull-requests: write.")
    if publish.get("if") != "needs.validate.result == 'success'":
        raise ContractError("Publish must require a successful validation job.")
    if "gh pr merge" in publish_text or "--auto" in publish_text:
        raise ContractError("AI repair workflow must not merge pull requests automatically.")


def validate_workflow(repo: Path) -> tuple[bool, str]:
    root = repo / ".github" / "workflows"
    if not root.is_dir():
        return False, "Missing .github/workflows directory."

    files = _workflow_files(repo)
    if not files:
        return False, "No workflow files found."

    try:
        documents = {path.name: _load(path) for path in files}
        for path in files:
            _check_common(path, documents[path.name])

        canonical_path = root / CANONICAL
        if not canonical_path.is_file():
            return False, "Authoritative VoidOne CI workflow is missing: .github/workflows/c.cpp.yml"
        _validate_canonical(canonical_path, documents[CANONICAL])

        ai_path = root / AI_REPAIR
        if not ai_path.is_file():
            return False, f"AI repair workflow is missing: .github/workflows/{AI_REPAIR}"
        _validate_ai_repair(ai_path, documents[AI_REPAIR])
    except ContractError as exc:
        return False, str(exc)

    return True, f"Validated {len(files)} workflow file(s)."

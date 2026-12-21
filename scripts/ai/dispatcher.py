from __future__ import annotations

import argparse
import hashlib
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

REPO_ROOT = Path(__file__).resolve().parents[2]
if str(REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(REPO_ROOT))

from scripts.ai.diagnosis import collect_context, diagnose
from scripts.ai.policy import Policy, validate_patch
from scripts.ai.repair import generate_patch
from scripts.ai.reviewer import review
from scripts.reporting.repair_report import write_report
from scripts.validation.build_validator import validate_build
from scripts.validation.package_validator import validate_package
from scripts.validation.workflow_validator import validate_workflow


def run(repo: Path, *args: str, input_text: str | None = None, timeout: int = 180) -> tuple[int, str]:
    process = subprocess.run(
        [*args],
        cwd=repo,
        input=input_text,
        text=True,
        capture_output=True,
        timeout=timeout,
        check=False,
    )
    return process.returncode, (process.stdout + "\n" + process.stderr)[-12000:]


def _repo_is_clean(repo: Path) -> tuple[bool, str]:
    code, output = run(repo, "git", "status", "--porcelain", "--untracked-files=all")
    return code == 0 and not output.strip(), output


def _apply_patch(repo: Path, patch: str) -> None:
    code, output = run(repo, "git", "apply", "--check", "--whitespace=error-all", input_text=patch)
    if code != 0:
        raise RuntimeError("git apply --check failed: " + output)
    code, output = run(repo, "git", "apply", "--whitespace=error-all", input_text=patch)
    if code != 0:
        raise RuntimeError("git apply failed: " + output)


def _reverse_patch(repo: Path, patch: str) -> None:
    status_code, status_output = run(repo, "git", "status", "--porcelain", "--untracked-files=all")
    if status_code == 0 and not status_output.strip():
        return
    code, output = run(repo, "git", "apply", "-R", "--whitespace=nowarn", input_text=patch)
    if code != 0:
        print(
            "WARNING: the candidate patch could not be reversed cleanly; "
            "the validation worktree may contain partial changes:\n" + output,
            file=sys.stderr,
        )


def _sha256(text: str) -> str:
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def generate_stage(repo: Path, log: str, policy: Policy, output_root: Path) -> dict[str, Any]:
    diagnosis = diagnose(repo, log)
    context = collect_context(repo, diagnosis)
    report: dict[str, Any] = {
        "stage": "generate",
        "diagnosis": diagnosis,
        "attempts": [],
        "status": "FAILED",
    }
    previous = ""
    max_attempts = max(1, int(os.getenv("AI_REPAIR_MAX_ATTEMPTS", "2")))

    for attempt in range(1, max_attempts + 1):
        item: dict[str, Any] = {"attempt": attempt}
        try:
            result = generate_patch(repo, log, diagnosis, context, previous)
            item["ai"] = {
                key: result.get(key)
                for key in ("status", "diagnosis", "confidence", "provider", "model")
            }
            if result.get("status") != "PATCH":
                raise RuntimeError("AI returned NO_FIX")
            confidence = float(result.get("confidence", 0))
            if confidence < 65:
                raise RuntimeError(f"AI confidence below threshold: {confidence:.0f}")
            patch = str(result.get("patch", ""))

            ok, reason = validate_patch(repo, patch, policy)
            item["policy"] = {"ok": ok, "reason": reason}
            if not ok:
                raise RuntimeError(reason)

            if policy.require_independent_review:
                review_ok, review_reason = review(repo, log, patch, diagnosis, policy)
                item["review"] = {"ok": review_ok, "reason": review_reason}
                if not review_ok:
                    raise RuntimeError(review_reason)

            patch_path = output_root / "repair-candidate.patch"
            patch_path.write_text(patch, encoding="utf-8", newline="\n")
            report["attempts"].append(item)
            report["status"] = "SUCCESS"
            report["final"] = {
                "patch_sha256": _sha256(patch),
                "patch_files": patch.count("diff --git "),
                "review": item.get("review", {}).get("reason", "review not required"),
                "candidate_patch": str(patch_path),
            }
            write_report(repo, report)
            return report
        except Exception as exc:
            item["error"] = str(exc)
            report["attempts"].append(item)
            previous = str(exc)

    report["final_error"] = previous or "No repair candidate accepted"
    write_report(repo, report)
    return report


def validate_stage(repo: Path, patch: str, policy: Policy, output_root: Path) -> dict[str, Any]:
    report: dict[str, Any] = {
        "stage": "validate",
        "status": "FAILED",
        "patch_sha256": _sha256(patch),
        "ai_credentials_present": bool(os.getenv("EXPLABS_API_KEY")),
        "authoritative_ci_required": policy.require_authoritative_ci,
    }

    if os.getenv("GITHUB_ACTIONS") == "true" and os.getenv("EXPLABS_API_KEY"):
        report["error"] = "AI credentials must not be present in the validation stage."
        write_report(repo, report)
        return report

    ok, reason = validate_patch(repo, patch, policy)
    report["policy"] = {"ok": ok, "reason": reason}
    if not ok:
        report["error"] = reason
        write_report(repo, report)
        return report

    applied = True
    try:
        _apply_patch(repo, patch)

        diff_code, diff_output = run(repo, "git", "diff", "--check")
        if diff_code != 0:
            raise RuntimeError("git diff --check failed: " + diff_output)

        status_code, status_output = run(repo, "git", "status", "--porcelain", "--untracked-files=all")
        if status_code != 0 or not status_output.strip():
            raise RuntimeError("The candidate patch produced no changes.")

        workflow_ok, workflow_reason = validate_workflow(repo)
        package_ok, package_reason = validate_package(repo)
        build_ok, build_reason = validate_build(repo)
        report["validation"] = {
            "workflow": [workflow_ok, workflow_reason],
            "package": [package_ok, package_reason],
            "build_configure": [build_ok, build_reason],
        }
        if not (workflow_ok and package_ok and build_ok):
            raise RuntimeError("Deterministic validation failed")

        report["status"] = "SUCCESS"
        write_report(repo, report)
        return report
    except Exception as exc:
        report["error"] = str(exc)
        write_report(repo, report)
        return report
    finally:
        if applied:
            _reverse_patch(repo, patch)


def main() -> int:
    parser = argparse.ArgumentParser(description="VoidOne AI CI/package repair platform")
    parser.add_argument("--repo", default=".")
    parser.add_argument("--stage", choices=("generate", "validate"), default="generate")
    parser.add_argument("--policy-root", help="Trusted policy directory (defaults to the repo root)")
    parser.add_argument("--expected-sha", help="Require the target worktree to match this exact commit SHA")
    parser.add_argument("--log-file")
    parser.add_argument("--patch-file")
    args = parser.parse_args()

    repo = Path(args.repo).resolve()
    if not repo.is_dir():
        print("Invalid repository path", file=sys.stderr)
        return 2

    if args.expected_sha:
        expected = args.expected_sha.strip().lower()
        if len(expected) != 40 or any(ch not in "0123456789abcdef" for ch in expected):
            print("Invalid --expected-sha; expected a 40-character hexadecimal commit SHA.", file=sys.stderr)
            return 2
        code, actual = run(repo, "git", "rev-parse", "HEAD")
        if code != 0 or actual.strip().lower() != expected:
            print(f"Target checkout does not match expected SHA: expected {expected}, got {actual.strip()}", file=sys.stderr)
            return 2

    clean, status_text = _repo_is_clean(repo)
    if not clean:
        print("Repository must be clean before AI repair:\n" + status_text, file=sys.stderr)
        return 2

    output_root = Path(os.getenv("AI_REPAIR_TEMP_DIR") or tempfile.mkdtemp(prefix="voidone-ai-"))
    output_root.mkdir(parents=True, exist_ok=True)

    policy_root = Path(args.policy_root).resolve() if args.policy_root else repo
    if not (policy_root / ".ai" / "policies").is_dir():
        print("Trusted policy directory is missing", file=sys.stderr)
        return 2
    try:
        policy = Policy.load(policy_root / ".ai" / "policies")
    except (ValueError, OSError) as exc:
        print(f"Unable to load trusted AI repair policy: {exc}", file=sys.stderr)
        return 2

    if args.stage == "generate":
        if not args.log_file:
            print("--log-file is required for the generate stage", file=sys.stderr)
            return 2
        log_path = Path(args.log_file).resolve()
        if not log_path.is_file():
            print("Invalid log path", file=sys.stderr)
            return 2
        log = log_path.read_text(encoding="utf-8", errors="replace")[-60000:]
        report = generate_stage(repo, log, policy, output_root)
    else:
        if not args.patch_file:
            print("--patch-file is required for the validate stage", file=sys.stderr)
            return 2
        patch_path = Path(args.patch_file).resolve()
        if not patch_path.is_file():
            print("Invalid patch path", file=sys.stderr)
            return 2
        patch = patch_path.read_text(encoding="utf-8", errors="strict")
        report = validate_stage(repo, patch, policy, output_root)

    print(json.dumps(report, indent=2, ensure_ascii=False))
    return 0 if report.get("status") == "SUCCESS" else 1


if __name__ == "__main__":
    raise SystemExit(main())

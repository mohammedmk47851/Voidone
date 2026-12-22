from __future__ import annotations

import argparse
import re
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
if str(REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(REPO_ROOT))

from scripts.ai.policy import Policy, is_test_path, validate_path  # noqa: E402


FORBIDDEN_MODES = frozenset({"120000", "160000"})


class VerificationError(RuntimeError):
    pass


@dataclass(frozen=True)
class Change:
    status: str
    old_mode: str
    new_mode: str
    old_path: str | None
    new_path: str | None


def git(repo: Path, *args: str) -> bytes:
    try:
        process = subprocess.run(
            ["git", "-C", str(repo), *args],
            capture_output=True,
            check=False,
            timeout=60,
        )
    except subprocess.TimeoutExpired as exc:
        raise VerificationError(f"git {' '.join(args)} timed out.") from exc
    if process.returncode != 0:
        raise VerificationError(
            f"git {' '.join(args)} failed: "
            + process.stderr.decode("utf-8", "replace")[:2000]
        )
    return process.stdout


def parse_raw_diff(output: bytes) -> list[Change]:
    tokens = output.decode("utf-8", "strict").split("\x00")
    changes: list[Change] = []
    index = 0
    while index < len(tokens):
        header = tokens[index]
        index += 1
        if not header:
            continue
        if not header.startswith(":"):
            raise VerificationError(f"Unexpected raw diff token: {header[:120]!r}")
        fields = header[1:].split()
        if len(fields) != 5:
            raise VerificationError(f"Malformed raw diff header: {header[:120]!r}")
        old_mode, new_mode, _old_sha, _new_sha, status = fields
        if not re.fullmatch(r"[0-7]{6}", old_mode) or not re.fullmatch(r"[0-7]{6}", new_mode):
            raise VerificationError(f"Malformed file mode in raw diff: {header[:120]!r}")
        if not status or status[0] not in {"A", "C", "D", "M", "R", "T"}:
            raise VerificationError(f"Unsupported change status: {status!r}")
        letter = status[0]
        if letter in {"R", "C"}:
            if index + 1 >= len(tokens):
                raise VerificationError("Truncated rename/copy record in raw diff.")
            old_path = tokens[index]
            new_path = tokens[index + 1]
            index += 2
        else:
            if index >= len(tokens):
                raise VerificationError("Truncated path record in raw diff.")
            path = tokens[index]
            index += 1
            if letter == "A":
                old_path, new_path = None, path
            elif letter == "D":
                old_path, new_path = path, None
            else:
                old_path, new_path = path, path
        changes.append(Change(status, old_mode, new_mode, old_path, new_path))
    return changes


def verify_changes(changes: list[Change], policy: Policy) -> None:
    if not changes:
        raise VerificationError("The staged repair patch contains no file changes.")

    seen: dict[str, str] = {}
    for change in changes:
        if change.old_mode in FORBIDDEN_MODES or change.new_mode in FORBIDDEN_MODES:
            raise VerificationError(
                f"Symlink or submodule change is forbidden: {change.old_path or change.new_path}"
            )

        if policy.forbid_test_disabling:
            if change.old_path and change.new_path is None and is_test_path(change.old_path):
                raise VerificationError(f"Deleting a test file is forbidden: {change.old_path}")
            if change.old_path and change.new_path is not None and is_test_path(change.old_path):
                action = "Renaming" if change.old_path != change.new_path else "Modifying"
                raise VerificationError(f"{action} a test file is forbidden: {change.old_path}")
            if change.new_path is not None and is_test_path(change.new_path):
                raise VerificationError(
                    f"Adding or moving a test file is forbidden: {change.new_path}"
                )

        deleted = change.new_path is None
        for path in (change.old_path, change.new_path):
            if not path:
                continue
            violation = validate_path(path, policy, deleted=deleted)
            if violation:
                raise VerificationError(violation)
            key = path.lower()
            previous = seen.get(key)
            if previous is not None and previous != path:
                raise VerificationError(
                    f"Case-colliding paths are not accepted: {previous} and {path}"
                )
            seen[key] = path


def main() -> int:
    parser = argparse.ArgumentParser(description="Verify a staged AI repair patch")
    parser.add_argument("--repo", required=True)
    parser.add_argument(
        "--policy-root",
        required=True,
        help="Trusted .ai/policies directory containing allowed-paths.yml and forbidden-files.yml",
    )
    args = parser.parse_args()

    repo = Path(args.repo).resolve()
    if not repo.is_dir():
        print("Repository path does not exist.", file=sys.stderr)
        return 2

    try:
        policy_root = Path(args.policy_root).resolve()
        if not policy_root.is_dir():
            raise VerificationError(f"Policy directory does not exist: {policy_root}")
        policy = Policy.load_path_policies(policy_root)
        changes = parse_raw_diff(
            git(repo, "diff", "--cached", "--raw", "-z", "-M", "--no-ext-diff")
        )
        verify_changes(changes, policy)
    except (VerificationError, ValueError, OSError, UnicodeDecodeError) as exc:
        print(f"::error::{exc}", file=sys.stderr)
        return 1

    for change in changes:
        if change.old_path and change.new_path and change.old_path != change.new_path:
            print(f"{change.status[0]} {change.old_path} -> {change.new_path}")
        else:
            print(f"{change.status[0]} {change.new_path or change.old_path}")
    print(
        f"Verified {len(changes)} changed file(s); all staged paths satisfy the "
        "trusted allowlist and protected-path policy."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

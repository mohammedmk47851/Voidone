from __future__ import annotations

from dataclasses import dataclass
from functools import lru_cache
import json
from pathlib import Path, PurePosixPath
import re
import subprocess
from typing import Any

try:
    import yaml
except ImportError:  # pragma: no cover - PyYAML is a declared AI dependency
    yaml = None  # type: ignore[assignment]


DEFAULT_PROTECTED: tuple[str, ...] = (
    ".git/",
    ".gitmodules",
    ".ai/",
    ".github/",
    "scripts/ai/",
    "scripts/ci/",
    "scripts/validation/",
    "scripts/reporting/",
    "scripts/requirements-ai-repair.txt",
)

REPAIR_ENGINE_ROOTS: tuple[str, ...] = (
    ".gitmodules",
    ".ai/",
    ".github/",
    "scripts/ai/",
    "scripts/ci/",
    "scripts/validation/",
    "scripts/reporting/",
    "scripts/requirements-ai-repair.txt",
)

DEFAULT_ALLOWED_SUFFIXES: tuple[str, ...] = (
    ".cpp", ".cc", ".cxx", ".c", ".h", ".hpp", ".qml", ".cmake", ".py", ".ps1",
    ".sh", ".bat", ".cmd", ".yml", ".yaml", ".nsi", ".nsh", ".wxs", ".wxi",
    ".in", ".json", ".xml", ".ini", ".toml", ".md", ".txt",
)

DEFAULT_FORBIDDEN_OPERATIONS: tuple[str, ...] = (
    r"\bgit\s+push\b",
    r"\bgit\s+reset\b",
    r"\bgit\s+clean\b",
    r"\bgit\s+checkout\s+--\b",
    r"\brm\s+-rf\b",
    r"\bmkfs\b",
    r"\bdd\s+if=",
    r"\bcurl\b[^\n|]*\|\s*(?:sh|bash|zsh)\b",
    r"\bwget\b[^\n|]*\|\s*(?:sh|bash|zsh)\b",
)

SECRET_PATTERNS: tuple[str, ...] = (
    r"AIza[0-9A-Za-z_-]{20,}",
    r"ghp_[A-Za-z0-9]{30,}",
    r"github_pat_[A-Za-z0-9_]{20,}",
    r"-----BEGIN .* PRIVATE KEY-----",
    r"(?i)\b(?:password|passwd|secret|token|api[_-]?key)\b\s*[:=]\s*['\"][^'\"]{8,}",
)

TELEMETRY_PATTERNS: tuple[str, ...] = (
    r"\bsentry(?:sdk|_sdk|\.init|\.capture|\.add_breadcrumb)?\b",
    r"\bposthog\b",
    r"\bmixpanel\b",
    r"\bamplitude\b",
    r"\bsegment\.(?:io|analytics)\b",
    r"\bgoogle[-_ ]analytics\b",
    r"\bgtag\s*\(",
    r"\btelemetry\b",
    r"\bphone[-_ ]home\b",
)

TEST_DISABLE_MARKERS: tuple[str, ...] = (
    r"BUILD_TESTING\s*(?:=|:)\s*OFF",
    r"VOIDONE_BUILD_TESTS\s*(?:=|:)\s*OFF",
    r"VOIDONE_WARNINGS_AS_ERRORS\s*(?:=|:)\s*OFF",
    r"set\s*\(\s*BUILD_TESTING\s+OFF\s*\)",
    r"set\s*\(\s*VOIDONE_BUILD_TESTS\s+OFF\s*\)",
    r"skipTests",
    r"--skip-build",
)

TEST_PATH_RE = re.compile(
    r"(?i)(?:^|/)(?:tests?|testing)/"
    r"|(?:^|/)[^/]*(?:_test|_tests)\.(?:cpp|cc|cxx|c|h|hpp|py)$"
    r"|(?:^|/)test_[^/]+\.py$"
)

TEST_REGISTRATION_MARKERS: tuple[str, ...] = (
    r"\badd_test\s*\(",
    r"\bqt_add_test\b",
    r"\bQTEST_MAIN\s*\(",
    r"\benable_testing\s*\(",
)

FORBIDDEN_FILE_MODES: tuple[str, ...] = ("120000", "160000")

RESERVED_WINDOWS_NAMES: frozenset[str] = frozenset(
    {"CON", "PRN", "AUX", "NUL"}
    | {f"COM{i}" for i in range(1, 10)}
    | {f"LPT{i}" for i in range(1, 10)}
)

POLICY_KEYS = {
    "fail_closed",
    "max_patch_files",
    "max_added_lines",
    "max_removed_lines",
    "max_patch_chars",
    "forbidden_operations",
    "forbid_secrets",
    "forbid_telemetry",
    "forbid_test_disabling",
    "forbid_repair_engine_changes",
    "require_independent_review",
    "require_authoritative_ci",
}


class PatchParseError(ValueError):
    """Raised when a candidate patch cannot be parsed safely."""


@dataclass(frozen=True)
class FileChange:
    old: str | None
    new: str | None


@dataclass(frozen=True)
class Policy:
    protected: tuple[str, ...]
    allowed: tuple[str, ...]
    allowed_suffixes: tuple[str, ...]
    max_files: int = 25
    max_added: int = 1500
    max_removed: int = 1500
    max_chars: int = 120000
    fail_closed: bool = True
    forbidden_operations: tuple[re.Pattern[str], ...] = ()
    forbid_secrets: bool = True
    forbid_telemetry: bool = True
    forbid_test_disabling: bool = True
    forbid_repair_engine_changes: bool = True
    require_independent_review: bool = True
    require_authoritative_ci: bool = True

    @classmethod
    def load(cls, root: Path) -> "Policy":
        protected, allowed = _load_path_policies(root)

        max_files = 25
        max_added = 1500
        max_removed = 1500
        max_chars = 120000
        fail_closed = True
        forbid_secrets = True
        forbid_telemetry = True
        forbid_test_disabling = True
        forbid_repair_engine_changes = True
        require_independent_review = True
        require_authoritative_ci = True

        operations: list[re.Pattern[str]] = [
            re.compile(pattern, re.IGNORECASE) for pattern in DEFAULT_FORBIDDEN_OPERATIONS
        ]

        policy_path = root / "security-policy.yml"
        if not policy_path.is_file():
            raise ValueError(f"Required policy file is missing: {policy_path}")
        data = _yaml_load(policy_path)
        if data is None:
            raise ValueError(f"Unable to parse {policy_path}.")
        unknown = set(data) - {"version", "policy"}
        if unknown:
            raise ValueError(f"Unknown keys in {policy_path}: {sorted(unknown)}")
        if "version" in data and data["version"] != 1:
            raise ValueError(f"Unsupported policy version in {policy_path}: {data['version']!r}")
        section = data.get("policy")
        if not isinstance(section, dict):
            raise ValueError(f"'policy' in {policy_path} must be a mapping.")
        unknown = set(section) - POLICY_KEYS
        if unknown:
            raise ValueError(f"Unknown policy keys in {policy_path}: {sorted(unknown)}")

        max_files = _policy_int(section, "max_patch_files", max_files, 1, 200)
        max_added = _policy_int(section, "max_added_lines", max_added, 0, 100000)
        max_removed = _policy_int(section, "max_removed_lines", max_removed, 0, 100000)
        max_chars = _policy_int(section, "max_patch_chars", max_chars, 1, 500000)

        fail_closed = _policy_bool(section, "fail_closed", fail_closed)
        if not fail_closed:
            raise ValueError("security-policy.yml must keep fail_closed: true.")
        forbid_secrets = _policy_bool(section, "forbid_secrets", forbid_secrets)
        forbid_telemetry = _policy_bool(section, "forbid_telemetry", forbid_telemetry)
        forbid_test_disabling = _policy_bool(section, "forbid_test_disabling", forbid_test_disabling)
        forbid_repair_engine_changes = _policy_bool(
            section, "forbid_repair_engine_changes", forbid_repair_engine_changes
        )
        require_independent_review = _policy_bool(
            section, "require_independent_review", require_independent_review
        )
        require_authoritative_ci = _policy_bool(
            section, "require_authoritative_ci", require_authoritative_ci
        )

        if "forbidden_operations" in section:
            configured = section["forbidden_operations"]
            if not isinstance(configured, list) or not configured:
                raise ValueError("forbidden_operations must be a non-empty list.")
            for operation in configured:
                if not isinstance(operation, str) or not operation.strip():
                    raise ValueError(f"Invalid forbidden operation: {operation!r}")
                operations.append(_compile_literal_operation(operation))

        seen: set[tuple[str, int]] = set()
        unique_operations: list[re.Pattern[str]] = []
        for pattern in operations:
            key = (pattern.pattern, pattern.flags)
            if key in seen:
                continue
            seen.add(key)
            unique_operations.append(pattern)

        return cls(
            protected=protected,
            allowed=allowed,
            allowed_suffixes=DEFAULT_ALLOWED_SUFFIXES,
            max_files=max_files,
            max_added=max_added,
            max_removed=max_removed,
            max_chars=max_chars,
            fail_closed=fail_closed,
            forbidden_operations=tuple(unique_operations),
            forbid_secrets=forbid_secrets,
            forbid_telemetry=forbid_telemetry,
            forbid_test_disabling=forbid_test_disabling,
            forbid_repair_engine_changes=forbid_repair_engine_changes,
            require_independent_review=require_independent_review,
            require_authoritative_ci=require_authoritative_ci,
        )

    @classmethod
    def load_path_policies(cls, root: Path) -> "Policy":
        """Load only the path policies using a stdlib fallback when PyYAML is absent.

        The publish job must remain independent of PyYAML and must never install
        dependencies, but it still needs the exact same protected/allowed path
        semantics as the validation job.
        """

        protected, allowed = _load_path_policies(root)
        return cls(
            protected=protected,
            allowed=allowed,
            allowed_suffixes=DEFAULT_ALLOWED_SUFFIXES,
            forbidden_operations=tuple(
                re.compile(pattern, re.IGNORECASE) for pattern in DEFAULT_FORBIDDEN_OPERATIONS
            ),
        )

    def is_protected(self, path: str) -> bool:
        p = _normalize_for_match(path)
        return any(_glob_or_prefix_match(entry, p) for entry in self.protected)

    def is_repair_engine_path(self, path: str) -> bool:
        p = _normalize_for_match(path)
        return any(_glob_or_prefix_match(entry, p) for entry in REPAIR_ENGINE_ROOTS)

    def is_allowed(self, path: str) -> bool:
        if not self.allowed:
            return False
        p = _normalize_for_match(path)
        return any(_glob_or_prefix_match(entry, p) for entry in self.allowed)


def _load_path_policies(root: Path) -> tuple[tuple[str, ...], tuple[str, ...]]:
    protected_entries = list(DEFAULT_PROTECTED)
    protected_entries.extend(_load_policy_list(root / "forbidden-files.yml", "forbidden"))
    allowed_entries = _load_policy_list(root / "allowed-paths.yml", "allowed")
    protected = tuple(dict.fromkeys(protected_entries))
    allowed = tuple(dict.fromkeys(allowed_entries))
    if not allowed:
        raise ValueError("allowed-paths.yml must define at least one allowed path.")
    return protected, allowed


def _load_policy_list(path: Path, key: str) -> list[str]:
    if not path.is_file():
        raise ValueError(f"Required policy file is missing: {path}")
    if yaml is None:
        return _load_policy_list_without_yaml(path, key)

    data = _yaml_load(path)
    if data is None:
        raise ValueError(f"Unable to parse {path}.")
    unknown = set(data) - {"version", key}
    if unknown:
        raise ValueError(f"Unknown keys in {path}: {sorted(unknown)}")
    if "version" in data and data["version"] != 1:
        raise ValueError(f"Unsupported policy version in {path}: {data['version']!r}")
    entries = data.get(key)
    if not isinstance(entries, list) or not entries:
        raise ValueError(f"'{key}' in {path} must be a non-empty list.")
    result: list[str] = []
    for entry in entries:
        if not isinstance(entry, str) or not entry.strip():
            raise ValueError(f"Invalid path policy entry in {path}: {entry!r}")
        result.append(_normalize_policy_glob(entry))
    return result


def _load_policy_list_without_yaml(path: Path, key: str) -> list[str]:
    try:
        text = path.read_text(encoding="utf-8", errors="strict")
    except (OSError, UnicodeDecodeError) as exc:
        raise ValueError(f"Unable to read policy file {path}: {exc}") from exc

    entries: list[str] = []
    seen_key = False
    seen_version = False
    in_list = False
    for number, raw_line in enumerate(text.splitlines(), 1):
        line = raw_line.rstrip()
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        if "\t" in line:
            raise ValueError(f"Tabs are not supported in {path}:{number}.")
        if line[0].isspace():
            if not in_list:
                raise ValueError(f"Unexpected indented line in {path}:{number}.")
            if not stripped.startswith("-"):
                raise ValueError(f"Expected a list item in {path}:{number}.")
            value = stripped[1:].strip()
            if not value:
                raise ValueError(f"Empty list item in {path}:{number}.")
            entries.append(
                _normalize_policy_glob(_parse_simple_yaml_scalar(value, path, number))
            )
            continue

        in_list = False
        name, separator, value = stripped.partition(":")
        if not separator:
            raise ValueError(f"Malformed top-level line in {path}:{number}.")
        name = name.strip()
        value = value.strip()
        if name == "version":
            if seen_version:
                raise ValueError(f"Duplicate version key in {path}:{number}.")
            if value != "1":
                raise ValueError(f"Unsupported policy version in {path}:{value!r}")
            seen_version = True
        elif name == key:
            if seen_key:
                raise ValueError(f"Duplicate {key} key in {path}:{number}.")
            if value:
                raise ValueError(f"'{key}' in {path} must be a block list.")
            seen_key = True
            in_list = True
        else:
            raise ValueError(f"Unknown key '{name}' in {path}:{number}.")

    if not seen_key:
        raise ValueError(f"'{key}' in {path} is missing.")
    if not entries:
        raise ValueError(f"'{key}' in {path} must be a non-empty list.")
    return entries


def _parse_simple_yaml_scalar(value: str, path: Path, number: int) -> str:
    if value.startswith('"'):
        if len(value) < 2 or not value.endswith('"'):
            raise ValueError(f"Malformed quoted value in {path}:{number}.")
        try:
            parsed = json.loads(value)
        except json.JSONDecodeError as exc:
            raise ValueError(f"Malformed quoted value in {path}:{number}.") from exc
        if not isinstance(parsed, str):
            raise ValueError(f"Policy entry must be a string in {path}:{number}.")
        return parsed
    if value.startswith("'"):
        if len(value) < 2 or not value.endswith("'"):
            raise ValueError(f"Malformed quoted value in {path}:{number}.")
        return value[1:-1].replace("''", "'")
    if any(character in value for character in "#:") or any(
        character.isspace() for character in value
    ):
        raise ValueError(f"Unsupported unquoted value in {path}:{number}.")
    return value


def _normalize_policy_glob(entry: str) -> str:
    pattern = entry.strip().replace("\\", "/")
    while pattern.startswith("./"):
        pattern = pattern[2:]
    if not pattern:
        raise ValueError("Policy glob cannot be empty.")
    if pattern.startswith("/"):
        raise ValueError(f"Policy glob must be relative: {entry!r}")
    if any(part in ("", ".", "..") for part in pattern.split("/")):
        raise ValueError(f"Invalid path component in policy glob: {entry!r}")
    return pattern


def _normalize_for_match(path: str) -> str:
    p = path.replace("\\", "/").lower()
    while p.startswith("./"):
        p = p[2:]
    return p.lstrip("/")


def _segment_to_regex(segment: str) -> str:
    output: list[str] = []
    index = 0
    while index < len(segment):
        character = segment[index]
        if character == "*":
            output.append("[^/]*")
            index += 1
        elif character == "?":
            output.append("[^/]")
            index += 1
        elif character == "[":
            end = index + 1
            if end < len(segment) and segment[end] in "!^":
                end += 1
            if end < len(segment) and segment[end] == "]":
                end += 1
            while end < len(segment) and segment[end] != "]":
                end += 1
            if end >= len(segment):
                output.append(r"\[")
                index += 1
                continue
            body = segment[index + 1:end]
            if body.startswith("!"):
                body = "^" + body[1:]
            elif body.startswith("^"):
                body = r"\^" + body[1:]
            body = body.replace("\\", "\\\\")
            output.append("[" + body + "]")
            index = end + 1
        else:
            output.append(re.escape(character))
            index += 1
    return "".join(output)


@lru_cache(maxsize=256)
def _compile_policy_glob(pattern: str) -> re.Pattern[str]:
    normalized = pattern.strip("/").lower()
    parts = [part for part in normalized.split("/") if part]
    collapsed: list[str] = []
    for part in parts:
        if part == "**" and collapsed and collapsed[-1] == "**":
            continue
        collapsed.append(part)

    def build(index: int) -> str:
        if index >= len(collapsed):
            return ""
        part = collapsed[index]
        rest = build(index + 1)
        if part == "**":
            if index == len(collapsed) - 1:
                return ".*"
            return "(?:[^/]+/)*" + rest
        segment = _segment_to_regex(part)
        if index == len(collapsed) - 1:
            return segment
        return segment + "/" + rest

    return re.compile("^" + build(0) + "$")


def _glob_or_prefix_match(entry: str, normalized_path: str) -> bool:
    pattern = entry.rstrip("/").lower()
    if not pattern:
        return False
    if any(ch in pattern for ch in "*?["):
        return bool(_compile_policy_glob(pattern).fullmatch(normalized_path))
    return normalized_path == pattern or normalized_path.startswith(pattern + "/")


def _policy_int(section: dict[str, Any], key: str, default: int, minimum: int, maximum: int) -> int:
    if key not in section:
        return default
    value = section[key]
    if isinstance(value, bool) or not isinstance(value, int):
        raise ValueError(f"{key} must be an integer.")
    if not minimum <= value <= maximum:
        raise ValueError(f"{key} must be between {minimum} and {maximum}.")
    return value


def _policy_bool(section: dict[str, Any], key: str, default: bool) -> bool:
    if key not in section:
        return default
    value = section[key]
    if not isinstance(value, bool):
        raise ValueError(f"{key} must be true or false.")
    return value


def _compile_literal_operation(operation: str) -> re.Pattern[str]:
    parts = [re.escape(part) for part in operation.split()]
    if not parts:
        raise ValueError("Forbidden operation cannot be empty.")
    return re.compile(r"\s+".join(parts), re.IGNORECASE)


def _yaml_load(path: Path) -> dict[str, Any] | None:
    if yaml is None:
        raise ValueError("PyYAML is required to load AI policy files.")
    try:
        data = yaml.safe_load(path.read_text(encoding="utf-8", errors="strict"))
    except Exception as exc:
        raise ValueError(f"Unable to parse {path}: {exc}") from exc
    return data if isinstance(data, dict) else None


def _parse_header_path(line: str, marker: str) -> str | None:
    if not line.startswith(marker):
        raise PatchParseError(f"Unsupported diff header: {line[:120]!r}")
    raw = line[len(marker):].split("\t", 1)[0].rstrip("\r")
    if raw == "/dev/null":
        return None
    if not raw:
        raise PatchParseError("Empty path in diff header.")
    if raw.startswith('"') or raw.endswith('"'):
        raise PatchParseError(f"Quoted diff paths are not accepted: {raw!r}")
    if "\\" in raw:
        raise PatchParseError(f"Windows path separator in diff header: {raw!r}")
    prefix = "a/" if marker == "--- " else "b/"
    if not raw.startswith(prefix):
        raise PatchParseError(f"Unexpected diff path prefix: {raw!r}")
    path = raw[len(prefix):]
    if not path:
        raise PatchParseError("Empty path in diff header.")
    return path


def _parse_meta_path(line: str, marker: str) -> str:
    raw = line[len(marker):].rstrip("\r")
    if not raw:
        raise PatchParseError(f"Empty path in {marker.strip()} header.")
    if raw.startswith('"') or raw.endswith('"'):
        raise PatchParseError(f"Quoted diff paths are not accepted: {raw!r}")
    if "\\" in raw:
        raise PatchParseError(f"Windows path separator in diff header: {raw!r}")
    return raw


@dataclass(frozen=True)
class ParsedPatch:
    changes: tuple[FileChange, ...]
    meta: tuple[tuple[str, str, str], ...]
    added: tuple[str, ...]
    removed: tuple[str, ...]


HUNK_HEADER_RE = re.compile(
    r"^@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@(?: .*)?\r?$"
)
NO_NEWLINE_MARKER = r"\ No newline at end of file"


def _parse_patch(patch: str) -> ParsedPatch:
    """Parse file headers, rename/copy metadata, and hunk lines with strict state.

    Hunk content is consumed by the declared old/new line counts so content
    lines that begin with ``--- `` or ``+++ `` are never mistaken for headers.
    """

    changes: list[FileChange] = []
    meta: list[tuple[str, str, str]] = []
    added: list[str] = []
    removed: list[str] = []
    old: str | None = None
    pending_old = False
    pending_meta: tuple[str, str] | None = None
    in_hunk = False
    old_remaining = 0
    new_remaining = 0

    for line in patch.split("\n"):
        if in_hunk:
            if line.rstrip("\r") == NO_NEWLINE_MARKER:
                continue
            if not line:
                raise PatchParseError("Truncated hunk at end of patch.")
            prefix = line[0]
            if prefix == " ":
                if old_remaining <= 0 or new_remaining <= 0:
                    raise PatchParseError("Hunk context exceeds declared line counts.")
                old_remaining -= 1
                new_remaining -= 1
            elif prefix == "+":
                if new_remaining <= 0:
                    raise PatchParseError("Hunk addition exceeds declared line counts.")
                new_remaining -= 1
                added.append(line[1:])
            elif prefix == "-":
                if old_remaining <= 0:
                    raise PatchParseError("Hunk removal exceeds declared line counts.")
                old_remaining -= 1
                removed.append(line[1:])
            else:
                raise PatchParseError(f"Unexpected line inside hunk: {line[:120]!r}")
            if old_remaining == 0 and new_remaining == 0:
                in_hunk = False
            continue

        if line.startswith("--- "):
            if pending_old:
                raise PatchParseError("Consecutive old-file headers without a new-file header.")
            if not (line.startswith("--- a/") or line.startswith("--- /dev/null")):
                raise PatchParseError(f"Unsupported old-file header: {line[:120]!r}")
            old = _parse_header_path(line, "--- ")
            pending_old = True
            continue
        if line.startswith("+++ "):
            if not pending_old:
                raise PatchParseError("New-file header without a preceding old-file header.")
            if not (line.startswith("+++ b/") or line.startswith("+++ /dev/null")):
                raise PatchParseError(f"Unsupported new-file header: {line[:120]!r}")
            new = _parse_header_path(line, "+++ ")
            changes.append(FileChange(old=old, new=new))
            old = None
            pending_old = False
            continue
        if line.startswith("@@"):
            if pending_old:
                raise PatchParseError("Hunk header before new-file header.")
            if not changes:
                raise PatchParseError("Hunk header before any file header.")
            match = HUNK_HEADER_RE.match(line)
            if not match:
                raise PatchParseError(f"Malformed hunk header: {line[:120]!r}")
            old_remaining = int(match.group(2)) if match.group(2) is not None else 1
            new_remaining = int(match.group(4)) if match.group(4) is not None else 1
            if old_remaining == 0 and new_remaining == 0:
                raise PatchParseError("Empty hunks are not allowed.")
            in_hunk = True
            continue
        if line.startswith("rename from "):
            if pending_meta:
                raise PatchParseError("Unpaired rename/copy metadata.")
            pending_meta = ("rename", _parse_meta_path(line, "rename from "))
            continue
        if line.startswith("rename to "):
            if not pending_meta or pending_meta[0] != "rename":
                raise PatchParseError("rename to without rename from.")
            meta.append(("rename", pending_meta[1], _parse_meta_path(line, "rename to ")))
            pending_meta = None
            continue
        if line.startswith("copy from "):
            if pending_meta:
                raise PatchParseError("Unpaired rename/copy metadata.")
            pending_meta = ("copy", _parse_meta_path(line, "copy from "))
            continue
        if line.startswith("copy to "):
            if not pending_meta or pending_meta[0] != "copy":
                raise PatchParseError("copy to without copy from.")
            meta.append(("copy", pending_meta[1], _parse_meta_path(line, "copy to ")))
            pending_meta = None
            continue
        if line.startswith("diff --git "):
            if pending_old:
                raise PatchParseError("New diff header before new-file header.")
            if pending_meta:
                raise PatchParseError("New diff header before paired rename/copy metadata.")
            continue

    if in_hunk:
        raise PatchParseError("Patch ends inside a hunk.")
    if pending_old:
        raise PatchParseError("Old-file header without a new-file header.")
    if pending_meta:
        raise PatchParseError("Unpaired rename/copy metadata.")
    return ParsedPatch(
        changes=tuple(changes),
        meta=tuple(meta),
        added=tuple(added),
        removed=tuple(removed),
    )


def _changes(patch: str) -> list[FileChange]:
    return list(_parse_patch(patch).changes)


def _meta_changes(patch: str) -> list[tuple[str, str, str]]:
    return list(_parse_patch(patch).meta)


def _git_patch_paths(repo: Path, patch: str) -> tuple[list[str], list[str], int, int]:
    """Ask Git to parse the patch, then return paths, modes, and line counts."""

    try:
        payload = patch.encode("utf-8")
    except UnicodeEncodeError as exc:
        raise PatchParseError("Patch is not valid UTF-8.") from exc

    def run_git(*args: str) -> bytes:
        process = subprocess.run(
            ["git", "-C", str(repo), *args],
            input=payload,
            capture_output=True,
            check=False,
            timeout=60,
        )
        if process.returncode != 0:
            detail = process.stderr.decode("utf-8", "replace").strip()[:500]
            raise PatchParseError(f"Git could not parse the patch: {detail or 'unknown error'}")
        return process.stdout

    paths: list[str] = []
    modes: list[str] = []
    added_total = 0
    removed_total = 0

    for record in run_git("apply", "--numstat", "-z").split(b"\x00"):
        if not record:
            continue
        fields = record.split(b"\t", 2)
        if len(fields) != 3:
            raise PatchParseError("Malformed git apply --numstat record.")
        added_field, removed_field, raw_path = fields
        if added_field == b"-" or removed_field == b"-":
            raise PatchParseError("Binary patches are not accepted.")
        if not added_field.isdigit() or not removed_field.isdigit():
            raise PatchParseError("Malformed git apply --numstat counts.")
        added_total += int(added_field)
        removed_total += int(removed_field)
        try:
            path = raw_path.decode("utf-8", "strict")
        except UnicodeDecodeError as exc:
            raise PatchParseError("Patch contains a non-UTF-8 path.") from exc
        if path:
            paths.append(path)

    for line in run_git("apply", "--summary").decode("utf-8", "replace").splitlines():
        if line.startswith(" "):
            line = line[1:]
        if line.startswith("mode change "):
            match = re.match(r"mode change ([0-7]{6}) => ([0-7]{6}) (.+)$", line)
            if not match:
                raise PatchParseError(f"Malformed mode summary: {line!r}")
            modes.extend((match.group(1), match.group(2)))
            paths.append(match.group(3))
        elif line.startswith("create mode ") or line.startswith("delete mode "):
            match = re.match(r"(?:create|delete) mode ([0-7]{6}) (.+)$", line)
            if not match:
                raise PatchParseError(f"Malformed mode summary: {line!r}")
            modes.append(match.group(1))
            paths.append(match.group(2))
        elif line.startswith("rename ") or line.startswith("copy "):
            # Exact old/new names come from the rename/copy metadata, which is
            # parsed separately. Git's summary rendering is ambiguous for paths
            # containing spaces, so only the mode encoded by the patch applies.
            continue
        elif line.strip():
            raise PatchParseError(f"Unexpected git apply summary: {line!r}")

    return paths, modes, added_total, removed_total


def _path_problem(path: str) -> str | None:
    if not path:
        return "empty path"
    if path.startswith('"') or path.endswith('"'):
        return "quoted path"
    if "\\" in path:
        return "Windows path separator"
    if any(ord(ch) < 0x20 or ord(ch) > 0x7E for ch in path):
        return "non-printable or non-ASCII path"
    if path.startswith("/"):
        return "absolute path"
    if re.match(r"^[A-Za-z]:", path):
        return "drive-absolute path"
    if ":" in path:
        return "colon in path"
    if any(character in '<>:"|?*' for character in path):
        return "Windows-invalid path character"
    if "//" in path:
        return "empty path component"
    parts = path.split("/")
    if any(part in ("", ".", "..") for part in parts):
        return "relative or empty path component"
    if any(part.lower() == ".git" for part in parts):
        return "reserved .git path component"
    for part in parts:
        if part.endswith(" ") or part.endswith("."):
            return "Windows-ambiguous path component"
        if part.split(".", 1)[0].upper() in RESERVED_WINDOWS_NAMES:
            return "Windows reserved device name"
    return None


def _is_test_path(path: str) -> bool:
    return bool(TEST_PATH_RE.search(path.replace("\\", "/")))


def _validate_path(path: str, policy: Policy, *, deleted: bool = False) -> str | None:
    problem = _path_problem(path)
    if problem:
        return f"Unsafe path ({problem}): {path}"
    if policy.is_protected(path):
        return f"Protected or unsafe path: {path}"
    if policy.forbid_repair_engine_changes and policy.is_repair_engine_path(path):
        return f"Repair-engine path is forbidden: {path}"
    if not policy.is_allowed(path):
        return f"Path is outside the AI repair allowlist: {path}"
    if not deleted:
        suffix = PurePosixPath(path).suffix.lower()
        if suffix not in policy.allowed_suffixes and PurePosixPath(path).name not in {
            "CMakeLists.txt",
            "Dockerfile",
            "Makefile",
        }:
            return f"Unexpected file type: {path}"
    return None


def validate_path(path: str, policy: Policy, *, deleted: bool = False) -> str | None:
    return _validate_path(path, policy, deleted=deleted)


def path_problem(path: str) -> str | None:
    return _path_problem(path)


def is_test_path(path: str) -> bool:
    return _is_test_path(path)


def validate_patch(repo: Path, patch: str, policy: Policy) -> tuple[bool, str]:
    if not patch.strip():
        return False, "Empty patch."
    if len(patch) > policy.max_chars:
        return False, "Patch exceeds size policy."
    if "\x00" in patch:
        return False, "Patch contains a NUL byte."
    if not re.search(r"(?m)^(?:diff --git |--- (?:a/|/dev/null))", patch):
        return False, "Patch has no unified-diff file header."
    if "GIT binary patch" in patch or re.search(r"(?m)^Binary files .* differ\r?$", patch):
        return False, "Binary patches are not accepted."

    for line in patch.splitlines():
        mode: str | None = None
        for marker in ("new file mode ", "old mode ", "new mode ", "deleted file mode "):
            if line.startswith(marker):
                mode = line[len(marker):].strip()
                break
        if mode is None and line.startswith("index "):
            fields = line.split()
            if len(fields) >= 2:
                mode = fields[-1]
        if mode in FORBIDDEN_FILE_MODES:
            return False, "Symlink and submodule entries are not accepted."

    try:
        parsed = _parse_patch(patch)
        changes = list(parsed.changes)
        meta = list(parsed.meta)
        added = list(parsed.added)
        removed = list(parsed.removed)
        git_paths, git_modes, git_added, git_removed = _git_patch_paths(repo, patch)
    except (PatchParseError, OSError, subprocess.TimeoutExpired) as exc:
        return False, str(exc)

    if any(mode in FORBIDDEN_FILE_MODES for mode in git_modes):
        return False, "Symlink and submodule entries are not accepted."
    if len(added) != git_added or len(removed) != git_removed:
        return False, "Patch line counts disagree between Git and the policy parser."

    all_paths: list[str] = []
    primary_paths: set[str] = set()
    for change in changes:
        primary = change.new or change.old
        if primary is not None:
            primary_paths.add(primary)
        if change.old is not None:
            all_paths.append(change.old)
        if change.new is not None:
            all_paths.append(change.new)
    for _kind, old, new in meta:
        primary_paths.add(new)
        all_paths.extend((old, new))
    for path in git_paths:
        primary_paths.add(path)
        all_paths.append(path)

    if not all_paths:
        return False, "No changed files detected."
    if len(primary_paths) > policy.max_files:
        return False, "Patch changes too many files."

    seen_case: dict[str, str] = {}
    for path in all_paths:
        problem = _validate_path(path, policy)
        if problem:
            return False, problem
        key = path.lower()
        previous = seen_case.get(key)
        if previous is not None and previous != path:
            return False, f"Case-colliding paths are not accepted: {previous} and {path}"
        seen_case[key] = path

    if len(added) > policy.max_added or len(removed) > policy.max_removed:
        return False, "Patch exceeds line-change policy."

    if policy.forbid_test_disabling:
        def reject_test_path(old_path: str | None, new_path: str | None) -> str | None:
            if old_path and new_path is None and _is_test_path(old_path):
                return f"Deleting a test file is forbidden: {old_path}"
            if old_path and new_path is not None and _is_test_path(old_path):
                action = "Renaming" if old_path != new_path else "Modifying"
                return f"{action} a test file is forbidden: {old_path}"
            if new_path is not None and _is_test_path(new_path):
                return f"Adding or moving a test file is forbidden: {new_path}"
            return None

        for change in changes:
            problem = reject_test_path(change.old, change.new)
            if problem:
                return False, problem
        for _kind, old, new in meta:
            problem = reject_test_path(old, new)
            if problem:
                return False, problem
        for line in removed:
            for marker in TEST_REGISTRATION_MARKERS:
                if re.search(marker, line, re.IGNORECASE):
                    return False, f"Removing test registration is forbidden: {line.strip()}"

    added_text = "\n".join(added)
    for pattern in policy.forbidden_operations:
        if pattern.search(added_text):
            return False, f"Suspicious command in patch: {pattern.pattern}"
    if policy.forbid_secrets:
        for pattern in SECRET_PATTERNS:
            if re.search(pattern, added_text):
                return False, "Potential credential material detected."
    if policy.forbid_telemetry:
        for pattern in TELEMETRY_PATTERNS:
            if re.search(pattern, added_text, re.IGNORECASE):
                return False, f"Telemetry-like change is forbidden: {pattern}"
    if policy.forbid_test_disabling:
        for pattern in TEST_DISABLE_MARKERS:
            if re.search(pattern, added_text, re.IGNORECASE):
                return False, f"Test disabling change is forbidden: {pattern}"
    return True, f"Patch policy passed for {len(primary_paths)} file(s)."

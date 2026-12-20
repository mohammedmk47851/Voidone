from __future__ import annotations

import os
import re
import shutil
import subprocess
import tempfile
from pathlib import Path


def _run(repo: Path, args: list[str], timeout: int = 240) -> tuple[int, str]:
    process = subprocess.run(
        args,
        cwd=repo,
        text=True,
        capture_output=True,
        timeout=timeout,
        check=False,
    )
    return process.returncode, (process.stdout + "\n" + process.stderr)[-8000:]


def _qt_missing_only(output: str) -> bool:
    """Return True only when the first fatal CMake error is the Qt lookup.

    A patch can add its own fatal errors, and a machine can have an old Qt.
    Treating any output that merely mentions Qt as a skip would hide real
    configuration failures, so require the canonical Qt6 find_package block and
    no earlier or later fatal error.
    """

    errors = list(re.finditer(r"(?m)^CMake Error at ", output))
    if len(errors) != 1:
        return False
    start = errors[0].start()
    header = output[start:].splitlines()[0]
    if "(find_package)" not in header:
        return False
    return 'Could not find a package configuration file provided by "Qt6"' in output[start:]


def validate_build(repo: Path) -> tuple[bool, str]:
    if not (repo / "CMakeLists.txt").is_file():
        return False, "CMakeLists.txt is missing."

    cmake = shutil.which("cmake")
    ninja = shutil.which("ninja")
    in_ci = os.getenv("GITHUB_ACTIONS") == "true"
    if cmake is None or ninja is None:
        missing = "CMake" if cmake is None else "Ninja"
        if in_ci:
            return False, f"{missing} is unavailable in CI; refusing to skip build validation."
        return True, (
            f"{missing} is not installed; skipped local configure. "
            "Authoritative Windows CI remains required."
        )

    build_dir = Path(tempfile.mkdtemp(prefix="voidone-ai-build-"))
    try:
        code, output = _run(
            repo,
            [
                cmake,
                "-S",
                str(repo),
                "-B",
                str(build_dir),
                "-G",
                "Ninja",
                "-DCMAKE_BUILD_TYPE=Release",
                "-DVOIDONE_BUILD_TESTS=ON",
                "-DVOIDONE_WARNINGS_AS_ERRORS=ON",
                "-DVOIDONE_GENERATE_INSTALLER=OFF",
            ],
        )
        if code != 0:
            if _qt_missing_only(output):
                return True, (
                    "SKIPPED: Qt 6.11.2 or newer (CI uses 6.12.1) is not available; local configure could not run. "
                    "Authoritative Windows CI remains required for MSVC/Qt/package validation."
                )
            return False, "CMake configure failed:\n" + output
        return True, (
            "CMake configure passed; authoritative Windows CI remains required "
            "for MSVC/Qt/build/package validation."
        )
    finally:
        shutil.rmtree(build_dir, ignore_errors=True)

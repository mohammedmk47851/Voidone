from __future__ import annotations

from pathlib import Path
import re
import zipfile
import xml.etree.ElementTree as ET


INSTALLER_REQUIRED = (
    "!ifndef VC_REDIST_SOURCE",
    '!error "VC_REDIST_SOURCE is required',
    'File /oname=vc_redist.x64.exe "${VC_REDIST_SOURCE}"',
    'SetOutPath "${INSTALL_BIN_DIR}"',
    'File /r "${PACKAGE_DIR}\\*"',
    "WriteUninstaller",
    'RMDir /r "$INSTDIR"',
    'DeleteRegKey HKCR "${PROTOCOL_SCHEME}"',
    'DeleteRegKey HKCR ".${FILE_EXT}"',
    'DeleteRegKey HKLM "${UNINST_KEY}"',
    'DeleteRegKey HKLM "${APP_REG_KEY}"',
)

INSTALLER_FORBIDDEN = (
    "Invoke-WebRequest",
    "aka.ms/vc14",
    "VC_REDIST_URL",
    "URLDownloadToFile",
    "NSISdl::",
    "inetc::",
    "System::Call 'urlmon",
)

WORKFLOW_REQUIRED = (
    "Get-AuthenticodeSignature",
    "O=Microsoft Corporation",
    "/DVC_REDIST_SOURCE=",
    "SHA256SUMS.txt",
    "Expand-Archive",
    "Test-VoidOneStartup.ps1",
    "voidone-package-manifest",
    "Payload checksum mismatch",
)


def _zip_problem(name: str) -> str | None:
    if not name:
        return "empty entry name"
    if name.startswith(("/", "\\")):
        return "absolute entry"
    if "\\" in name:
        return "backslash entry"
    if re.match(r"^[A-Za-z]:", name):
        return "drive-absolute entry"
    parts = name.split("/")
    if any(part == ".." for part in parts):
        return "parent-directory entry"
    return None


def validate_package(repo: Path) -> tuple[bool, str]:
    installer_sources = (
        list(repo.rglob("*.nsi"))
        + list(repo.rglob("*.nsh"))
        + list(repo.rglob("*.wxs"))
        + list(repo.rglob("*.wxi"))
        + list(repo.rglob("*.wixproj"))
    )
    for path in installer_sources:
        text = path.read_text(encoding="utf-8", errors="replace")
        relative = path.relative_to(repo)
        if path.suffix.lower() in {".wxs", ".wxi"}:
            try:
                ET.parse(path)
            except ET.ParseError as exc:
                return False, f"Invalid WiX XML: {relative}: {exc}"
        if "package\\*" in text.lower() and not (repo / ".github" / "workflows" / "c.cpp.yml").is_file():
            return False, f"Installer expects CI staging but authoritative workflow is missing: {relative}"

    nsis = repo / "packaging" / "windows" / "installer.nsi"
    if not nsis.is_file():
        return False, "Canonical NSIS installer is missing: packaging/windows/installer.nsi"

    nsis_text = nsis.read_text(encoding="utf-8", errors="replace")
    for marker in INSTALLER_REQUIRED:
        if marker not in nsis_text:
            return False, f"Installer contract missing: {marker}"
    nsis_lower = nsis_text.lower()
    for marker in INSTALLER_FORBIDDEN:
        if marker.lower() in nsis_lower:
            return False, f"Installer must not download or fetch the runtime: {marker}"
    if nsis_text.count("VC_REDIST_SOURCE") < 2:
        return False, "Installer must require an explicit VC_REDIST_SOURCE."

    artifacts = []
    for root_name in ("package", "dist", "packages", "artifacts"):
        root = repo / root_name
        if root.is_dir():
            artifacts.extend(
                path
                for path in root.rglob("*")
                if path.is_file() and path.suffix.lower() in {".exe", ".msi", ".zip"}
            )
    for path in artifacts:
        if path.stat().st_size <= 0:
            return False, f"Empty package artifact: {path.relative_to(repo)}"
        if path.suffix.lower() == ".zip":
            try:
                with zipfile.ZipFile(path) as archive:
                    names = archive.namelist()
                    if not names:
                        return False, f"Empty ZIP: {path.relative_to(repo)}"
                    for name in names:
                        problem = _zip_problem(name)
                        if problem:
                            return False, f"Unsafe ZIP entry ({problem}) in {path.relative_to(repo)}: {name!r}"
            except zipfile.BadZipFile:
                return False, f"Invalid ZIP: {path.relative_to(repo)}"

    workflow = repo / ".github" / "workflows" / "c.cpp.yml"
    if not workflow.is_file():
        return False, "Authoritative workflow is missing: .github/workflows/c.cpp.yml"
    workflow_text = workflow.read_text(encoding="utf-8", errors="replace")
    for marker in WORKFLOW_REQUIRED:
        if marker not in workflow_text:
            return False, f"Packaging contract missing: {marker}"
    workflow_lower = workflow_text.lower()
    if "softprops/action-gh-release" in workflow_lower:
        return False, "Packaging must not rely on a third-party release action."
    if "prdownloads.sourceforge.net/nsis" in workflow_lower:
        return False, "NSIS must be downloaded from the verified mirror, not a SourceForge interstitial."

    return True, (
        f"Package contract passed: {len(installer_sources)} installer source(s), "
        f"{len(artifacts)} local artifact(s)."
    )

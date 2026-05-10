#!/usr/bin/env python3
"""Normalize CI helper files to LF at runtime.

This protects GitLab CI from Windows CRLF line endings in shell scripts.
"""

from pathlib import Path

ROOTS = [
    Path("CI"),
]

EXTENSIONS = {
    ".sh",
    ".py",
}

changed = []

for root in ROOTS:
    if not root.exists():
        continue

    for path in root.rglob("*"):
        if not path.is_file():
            continue

        if path.suffix not in EXTENSIONS:
            continue

        raw = path.read_bytes()
        normalized = raw.replace(b"\r\n", b"\n").replace(b"\r", b"\n")

        if raw != normalized:
            path.write_bytes(normalized)
            changed.append(str(path))

if changed:
    print("Normalized line endings:")
    for item in changed:
        print(f"- {item}")
else:
    print("Line endings already normalized.")
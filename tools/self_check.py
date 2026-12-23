#!/usr/bin/env python3
"""Repository self-check.

The heavyweight structural validation lives in tools/project_validator; this
entry point adds the cheap hygiene checks (formatting, JSON, file counts) and
returns a single pass/fail code so it can sit in a pre-commit hook.

    python3 tools/self_check.py
"""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
failures: list[str] = []


def fail(message: str) -> None:
    failures.append(message)


def check_crlf_and_tabs() -> None:
    for path in ROOT.glob("scripts/**/*.gd"):
        raw = path.read_bytes()
        if b"\r\n" in raw:
            fail(f"{path.relative_to(ROOT)} uses CRLF line endings")
        text = raw.decode("utf-8")
        if not text.endswith("\n"):
            fail(f"{path.relative_to(ROOT)} has no trailing newline")
        for index, line in enumerate(text.splitlines(), start=1):
            if line.startswith(" ") and line.strip():
                fail(f"{path.relative_to(ROOT)}:{index} is indented with spaces")
                break


def check_json() -> None:
    count = 0
    for path in ROOT.glob("data/**/*.json"):
        count += 1
        try:
            json.loads(path.read_text(encoding="utf-8"))
        except json.JSONDecodeError as exc:
            fail(f"{path.relative_to(ROOT)} invalid JSON: {exc}")
    if count < 40:
        fail(f"expected at least 40 data files, found {count}")


def check_counts() -> None:
    levels = list(ROOT.glob("scenes/hospital/*.tscn")) + list(ROOT.glob("scenes/mercer_city/*.tscn"))
    levels += list(ROOT.glob("scenes/ost_arcues/*.tscn"))
    if len(levels) != 11:
        fail(f"expected 11 level scenes, found {len(levels)}")
    documents = [path for path in ROOT.glob("data/documents/*.json") if path.name != "index.json"]
    if len(documents) != 33:
        fail(f"expected 33 documents, found {len(documents)}")
    if not (ROOT / "project.godot").exists():
        fail("project.godot missing")


def run_validator() -> None:
    validator = ROOT / "tools" / "project_validator" / "validate_project.py"
    result = subprocess.run([sys.executable, str(validator)], cwd=ROOT)
    if result.returncode != 0:
        fail("project validator reported errors")


def main() -> int:
    check_crlf_and_tabs()
    check_json()
    check_counts()
    run_validator()
    for message in failures:
        print(f"SELF-CHECK FAIL: {message}")
    if failures:
        print(f"{len(failures)} failure(s)")
        return 1
    print("SELF-CHECK OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())

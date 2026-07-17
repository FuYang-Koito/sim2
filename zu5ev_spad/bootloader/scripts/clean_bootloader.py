#!/usr/bin/env python3
"""
Bootloader build artifact cleaner
Place: zu5ev_spad/bootloader/scripts/clean_bootloader.py
Usage: python3 clean_bootloader.py [-n]
  -n  dry-run, only print what would be deleted
"""

import sys
import shutil
from pathlib import Path

SCRIPT_DIR = Path(__file__).parent.resolve()
BASE = SCRIPT_DIR / ".."

TARGETS = [
    # workspace-level
    ".metadata",
    ".Xil",
    ".analytics",
    "IDE.log",
    # ssbl
    "ssbl/_ide",
    "ssbl/Release",
    "ssbl/.cproject",
    "ssbl/.project",
    "ssbl/ssbl.prj",
    # generated platform / system
    "spad-platform",
    "ssbl-system",
]


def clean(dry_run: bool = False) -> None:
    removed = 0
    skipped = 0

    for rel in TARGETS:
        path = (BASE / rel).resolve()
        if not path.exists():
            print(f"  [skip]   {path}")
            skipped += 1
            continue

        if path.is_dir():
            label = "rmtree"
        else:
            label = "unlink"

        print(f"  [{label}] {path}")
        if not dry_run:
            if path.is_dir():
                shutil.rmtree(path)
            else:
                path.unlink()
        removed += 1

    print(f"\n{'[DRY-RUN] ' if dry_run else ''}Done: {removed} removed, {skipped} not found.")


if __name__ == "__main__":
    dry_run = "-n" in sys.argv
    if dry_run:
        print("=== DRY-RUN mode, nothing will be deleted ===\n")
    clean(dry_run)
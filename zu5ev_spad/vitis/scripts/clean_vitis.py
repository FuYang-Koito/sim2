#!/usr/bin/env python3
"""
Vitis build artifact cleaner
Place: zu5ev_spad/vitis/scripts/clean_vitis.py
Usage: python3 clean_vitis.py [-n]
  -n  dry-run, only print what would be deleted
"""

import sys
import shutil
from pathlib import Path

SCRIPT_DIR = Path(__file__).parent.resolve()
VITIS = SCRIPT_DIR / ".."

# Targets: directories are removed recursively, files are removed directly
TARGETS = [
    # workspace-level
    ".metadata",
    ".Xil",
    ".analytics",
    "IDE.log",
    # spad-app
    "spad-app/_ide",
    "spad-app/Release",
    "spad-app/.cproject",
    "spad-app/.project",
    "spad-app/spad-app.prj",
    # spad-data-process-app
    "spad-data-process-app/_ide",
    "spad-data-process-app/Release",
    "spad-data-process-app/.cproject",
    "spad-data-process-app/.project",
    "spad-data-process-app/spad-data-process-app.prj",
    # spad-probing-app
    "spad-probing-app/_ide",
    "spad-probing-app/Release",
    "spad-probing-app/.cproject",
    "spad-probing-app/.project",
    "spad-probing-app/spad-probing-app.prj",
    # real-time
    "real-time/_ide",
    "real-time/Release",
    "real-time/.cproject",
    "real-time/.project",
    "real-time/real-time.prj",
    # generated platform / system
    "spad-platform",
    "spad-system",
]


def clean(dry_run: bool = False) -> None:
    removed = 0
    skipped = 0

    for rel in TARGETS:
        path = (VITIS / rel).resolve()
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
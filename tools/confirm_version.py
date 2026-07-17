#!/usr/bin/env python3

import re
import subprocess
import sys
import os

from optparse import OptionParser

# Confirm version based on git release-* tag and RELEASE_NOTE.md
SCRIPT_PATH = os.path.dirname(os.path.realpath(__file__))
RELEASE_NOTE = os.path.join(SCRIPT_PATH, "..", "RELEASE_NOTES.md")

VERSION_REGX = re.compile(r"###\s+Version\s+(\d+)\.(\d+)\.(\d+)")
MODEL_HL_REGX = re.compile(r"\*\*\s*(.+)\s*\*\*")

CCP_TAG_PATTERNS = "release-ccp-*"


def find_model_versions(f):
    model_versions = dict()

    with open(f, "r") as fd:
        model = None

        for line in fd.readlines():
            m = MODEL_HL_REGX.search(line)
            if m:
                model = m[1].lower()
            else:
                m = VERSION_REGX.search(line)

                if m:
                    if model and model not in model_versions:
                        tripplet = (int(m[1]), int(m[2]), int(m[3]))
                        model_versions[model] = tripplet

    return model_versions


def main():
    parser = OptionParser("script to find current version")
    parser.add_option(
        "-M",
        "--model",
        type="choice",
        choices=["cepton-core-program"],
        dest="model",
        default="cepton-core-program",
        help="device model",
    )
    parser.add_option(
        "-U",
        "--update",
        action="store_true",
        dest="do_tag_update",
        help="create a release-* tag if newer version was found",
    )

    (opts, _) = parser.parse_args()

    model = opts.model

    tag_pattern = CCP_TAG_PATTERNS

    model_versions = find_model_versions(RELEASE_NOTE)

    if model not in model_versions:
        sys.exit(f"Model `{model}` does not included in releases yet")

    release_version_tripplet = model_versions[model]

    if (
        release_version_tripplet[0] >= 255
        or release_version_tripplet[1] >= 255
        or release_version_tripplet[2] >= 255
    ):
        sys.exit(
            f"Version from {RELEASE_NOTE} not valid for release: {release_version_tripplet[0]}.{release_version_tripplet[1]}.{release_version_tripplet[2]}"
        )

    # Figure out build version
    base_version = (
        subprocess.check_output(
            ["git", "describe", "--tags", "--abbrev=0", f"--match={tag_pattern}"]
        )
        .decode("utf8")
        .strip()
    )

    m = re.search(r"(\d+)\.(\d+)\.(\d+)", base_version)

    if not m:
        sys.exit(f"Cannot decode version from git tag:{base_version}")

    build = int(
        subprocess.check_output(["git", "rev-list", f"{base_version}..", "--count"])
    )

    if build >= 255:
        sys.exit("Error: Build number exceeding 254 are not supported")

    # Version from git
    tagged_version_tripplet = (int(m[1]), int(m[2]), int(m[3]))

    if tagged_version_tripplet == release_version_tripplet:
        print(
            f"{tagged_version_tripplet[0]}.{tagged_version_tripplet[1]}.{tagged_version_tripplet[2]}.{build}",
            end="",
        )
    elif release_version_tripplet > tagged_version_tripplet:
        # Create and push git tag
        if opts.do_tag_update:
            tag = tag_pattern.replace(
                "*",
                f"{release_version_tripplet[0]}.{release_version_tripplet[1]}.{release_version_tripplet[2]}",
            )
            subprocess.check_output(["git", "tag", tag])
            subprocess.check_output(["git", "push", "origin", tag])
        print(
            f"{release_version_tripplet[0]}.{release_version_tripplet[1]}.{release_version_tripplet[2]}.0",
            end="",
        )
    else:
        print(
            f"{release_version_tripplet[0]}.{release_version_tripplet[1]}.{release_version_tripplet[2]}.255",
            end="",
        )


if __name__ == "__main__":
    main()

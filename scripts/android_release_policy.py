"""Decide whether a main push changes anything beyond this CI policy."""
import os
import re
import subprocess

CI_ONLY = {
    b".github/workflows/quality-checks.yml",
    b".github/workflows/build-apk.yml",
    b"scripts/android_release_policy.py",
    b"scripts/test_android_release_policy.py",
}


def should_build(event, before, head):
    if event != "push":
        return True
    for revision in (before, head):
        if not re.fullmatch(r"[0-9a-f]{40}", revision) or int(revision, 16) == 0:
            return True
    try:
        changes = subprocess.check_output([
            "git", "diff", "--name-only", "-z", "--no-renames",
            "--ignore-submodules=none", f"{before}^{{commit}}", f"{head}^{{commit}}", "--",
        ])
    except (OSError, subprocess.CalledProcessError):
        return True
    return not (changes.endswith(b"\0") and set(changes[:-1].split(b"\0")) <= CI_ONLY)


if __name__ == "__main__":
    build = should_build(
        os.environ.get("GITHUB_EVENT_NAME", ""),
        os.environ.get("PUSH_BEFORE", ""),
        os.environ.get("GITHUB_SHA", ""),
    )
    with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as output:
        print(f"build={str(build).lower()}", file=output)
    print("Run Android build." if build else "Skip Android build: CI-only changes.")

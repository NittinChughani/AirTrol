"""Check the README version layout and require docs for app changes in PRs."""
import os
import re
import subprocess
from pathlib import Path

readme = Path("README.md").read_text()
version = re.search(r"^version:\s*([\d.]+)", Path("pubspec.yaml").read_text(), re.M)
if not version:
    raise SystemExit("Missing app version in pubspec.yaml")
current = re.search(r"^## Current version · ([\d.]+)\s*$", readme, re.M)
if not current or current.group(1) != version.group(1):
    raise SystemExit("README current version must match pubspec.yaml")
start = readme.index("## Current version")
end = readme.index("<details>", start)
section = readme[start:end]
if "### What’s new" not in section or "### Improvements and fixes" not in section:
    raise SystemExit("Keep current changes above Previous updates")
history = re.search(r"<details>\s*<summary><strong>Previous updates</strong></summary>(.*?)</details>", readme, re.S)
if not history or re.search(r"### \[" + re.escape(version.group(1)) + r"\]", history.group(1)):
    raise SystemExit("Previous updates must contain only earlier versions")

base = os.environ.get("README_BASE_SHA")
if base:
    paths = subprocess.check_output(
        ["git", "diff", "--name-only", base, "HEAD"], text=True
    ).splitlines()
    app_paths = ("lib/", "android/", "ios/", "assets/", "backend/")
    if any(p.startswith(app_paths) or p in ("pubspec.yaml", "pubspec.lock") for p in paths):
        if "README.md" not in paths:
            raise SystemExit("Update README.md alongside app changes")
print("README version and update checks passed")

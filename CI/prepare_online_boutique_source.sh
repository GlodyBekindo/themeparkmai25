#!/usr/bin/env bash
set -euo pipefail

APP_DIR="Application/online-boutique"
UPSTREAM_REPO="https://github.com/DataScientest/microservice-devops-project.git"
UPSTREAM_BRANCH="master"

if [ -f "${APP_DIR}/helm-chart/Chart.yaml" ] && [ -d "${APP_DIR}/src" ]; then
  echo "Using application source already present in ${APP_DIR}"
else
  echo "Application source not found in ${APP_DIR}; cloning upstream repository for this CI run."
  rm -rf "${APP_DIR}"
  git clone --depth 1 --branch "${UPSTREAM_BRANCH}" "${UPSTREAM_REPO}" "${APP_DIR}"
  rm -rf "${APP_DIR}/.git"
fi

echo "Patching upstream Dockerfiles for CI-compatible distroless base images..."

python3 - <<'PY'
from pathlib import Path

app_dir = Path("Application/online-boutique")

if not app_dir.exists():
    raise SystemExit("Application/online-boutique does not exist after source preparation")

replacements = {
    "gcr.io/distroless/static:latest": "gcr.io/distroless/static-debian12:nonroot",
    "gcr.io/distroless/static:nonroot": "gcr.io/distroless/static-debian12:nonroot",
    "gcr.io/distroless/static": "gcr.io/distroless/static-debian12:nonroot",
}

patched_files = []

for dockerfile in app_dir.rglob("Dockerfile"):
    text = dockerfile.read_text(encoding="utf-8")
    original = text

    for old, new in replacements.items():
        text = text.replace(old, new)

    if text != original:
        dockerfile.write_text(text, encoding="utf-8")
        patched_files.append(str(dockerfile))

if patched_files:
    print("Patched Dockerfiles:")
    for path in patched_files:
        print(f"- {path}")
else:
    print("No distroless/static references found to patch.")

remaining = []

for dockerfile in app_dir.rglob("Dockerfile"):
    text = dockerfile.read_text(encoding="utf-8")
    if "gcr.io/distroless/static" in text and "gcr.io/distroless/static-debian12:nonroot" not in text:
        remaining.append(str(dockerfile))

if remaining:
    print("ERROR: unsupported distroless/static references remain:")
    for path in remaining:
        print(f"- {path}")
    raise SystemExit(1)

print("Dockerfile patching completed.")
PY

echo "Final distroless references:"
grep -R "gcr.io/distroless" -n "${APP_DIR}/src" || true
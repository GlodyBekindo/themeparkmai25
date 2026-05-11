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

echo "Patching upstream Dockerfiles for CI-compatible runtime images..."

python3 - <<'PY'
from pathlib import Path
import re

app_dir = Path("Application/online-boutique")

if not app_dir.exists():
    raise SystemExit("ERROR: Application/online-boutique does not exist after source preparation")

patched_files = []

for dockerfile in app_dir.rglob("Dockerfile"):
    text = dockerfile.read_text(encoding="utf-8")
    original = text

    # GitLab/Kaniko runner currently cannot authenticate against gcr.io.
    # For Go static services, replace distroless/static runtime with scratch.
    text = re.sub(
        r"FROM\s+gcr\.io/distroless/static[^\s]*",
        "FROM scratch",
        text,
    )

    # If upstream used the named distroless user, scratch has no /etc/passwd.
    # Numeric UID/GID is valid and avoids runtime user lookup failures.
    text = re.sub(
        r"(?m)^USER\s+nonroot\s*$",
        "USER 65532:65532",
        text,
    )

    # Defensive patch: if a Go build command exists and CGO is not explicitly disabled,
    # force static-friendly compilation.
    if "FROM scratch" in text and "CGO_ENABLED=0" not in text:
        text = re.sub(
            r"RUN\s+go\s+build\s+",
            "RUN CGO_ENABLED=0 GOOS=linux go build ",
            text,
        )

    if text != original:
        dockerfile.write_text(text, encoding="utf-8")
        patched_files.append(str(dockerfile))

if patched_files:
    print("Patched Dockerfiles:")
    for path in patched_files:
        print(f"- {path}")
else:
    print("No Dockerfile required runtime patching.")

remaining = []

for dockerfile in app_dir.rglob("Dockerfile"):
    text = dockerfile.read_text(encoding="utf-8")
    if "gcr.io/distroless/static" in text:
        remaining.append(str(dockerfile))

if remaining:
    print("ERROR: gcr.io/distroless/static references remain:")
    for path in remaining:
        print(f"- {path}")
    raise SystemExit(1)

print("Dockerfile runtime patching completed.")
PY

echo "Final runtime base references:"
grep -R "FROM scratch\|gcr.io/distroless\|USER 65532" -n "${APP_DIR}/src" || true
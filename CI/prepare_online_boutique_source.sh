#!/usr/bin/env bash
set -euo pipefail

APP_DIR="Application/online-boutique"

APP_REPO_URL="${APP_REPO_URL:-https://gitlab.com/JohnMcFrank/online-boutique-app.git}"
APP_BRANCH="${APP_BRANCH:-main}"
APP_COMMIT_SHA="${APP_COMMIT_SHA:-}"

echo "Application repository: ${APP_REPO_URL}"
echo "Application branch: ${APP_BRANCH}"
echo "Application commit requested: ${APP_COMMIT_SHA:-latest branch head}"

rm -rf "${APP_DIR}"
mkdir -p "$(dirname "${APP_DIR}")"

git clone --no-checkout "${APP_REPO_URL}" "${APP_DIR}"

cd "${APP_DIR}"

if [ -n "${APP_COMMIT_SHA}" ]; then
  git fetch --depth 1 origin "${APP_COMMIT_SHA}"
  git checkout --detach "${APP_COMMIT_SHA}"
else
  git fetch --depth 1 origin "${APP_BRANCH}"
  git checkout -B "${APP_BRANCH}" FETCH_HEAD
fi

APP_SOURCE_SHA="$(git rev-parse --short=12 HEAD)"
APP_IMAGE_TAG="app-${APP_SOURCE_SHA}"

cd -

cat > app-source.env <<EOF
APP_SOURCE_SHA=${APP_SOURCE_SHA}
APP_IMAGE_TAG=${APP_IMAGE_TAG}
EOF

echo "Application source SHA: ${APP_SOURCE_SHA}"
echo "Application image tag: ${APP_IMAGE_TAG}"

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

    text = re.sub(
        r"FROM\s+gcr\.io/distroless/static[^\s]*",
        "FROM scratch",
        text,
    )

    text = re.sub(
        r"(?m)^USER\s+nonroot\s*$",
        "USER 65532:65532",
        text,
    )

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

echo "Patching Helm probes and resources for GitLab CI / small Kubernetes lab..."

python3 - <<'PY'
from pathlib import Path
import re

chart_dir = Path("Application/online-boutique/helm-chart")

if not chart_dir.exists():
    raise SystemExit("ERROR: Helm chart directory does not exist")

patched = []

def patch_probe_block(text: str) -> str:
    # Replace very aggressive probe defaults.
    text = re.sub(r"initialDelaySeconds:\s*0\b", "initialDelaySeconds: 30", text)
    text = re.sub(r"initialDelaySeconds:\s*5\b", "initialDelaySeconds: 30", text)
    text = re.sub(r"initialDelaySeconds:\s*10\b", "initialDelaySeconds: 30", text)
    text = re.sub(r"initialDelaySeconds:\s*15\b", "initialDelaySeconds: 30", text)

    text = re.sub(r"timeoutSeconds:\s*1\b", "timeoutSeconds: 5", text)

    # Do not kill slow Python services too early.
    text = re.sub(r"periodSeconds:\s*5\b", "periodSeconds: 10", text)
    text = re.sub(r"failureThreshold:\s*3\b", "failureThreshold: 12", text)

    return text

for yaml_file in list(chart_dir.rglob("*.yaml")) + list(chart_dir.rglob("*.yml")):
    text = yaml_file.read_text(encoding="utf-8")
    original = text

    text = patch_probe_block(text)

    if text != original:
        yaml_file.write_text(text, encoding="utf-8")
        patched.append(str(yaml_file))

if patched:
    print("Patched Helm probe files:")
    for path in patched:
        print(f"- {path}")
else:
    print("No Helm probe patch was required.")

# Diagnostic output.
print("Final probe settings found in chart:")
for yaml_file in list(chart_dir.rglob("*.yaml")) + list(chart_dir.rglob("*.yml")):
    text = yaml_file.read_text(encoding="utf-8")
    if "livenessProbe" in text or "readinessProbe" in text:
        print(f"--- {yaml_file} ---")
        for line in text.splitlines():
            if any(key in line for key in [
                "livenessProbe",
                "readinessProbe",
                "initialDelaySeconds",
                "timeoutSeconds",
                "periodSeconds",
                "failureThreshold",
            ]):
                print(line)
PY

echo "Final runtime base references:"
grep -R "FROM scratch\|gcr.io/distroless\|USER 65532" -n "${APP_DIR}/src" || true
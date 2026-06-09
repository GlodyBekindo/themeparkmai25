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

echo "Applying security dependency upgrades before Docker builds..."

python3 - <<'PY'
from pathlib import Path
import json
import re

app_dir = Path("Application/online-boutique")
src_dir = app_dir / "src"

if not app_dir.exists():
    raise SystemExit("ERROR: Application/online-boutique does not exist after source preparation")

changed = []

def write_if_changed(path: Path, text: str, original: str) -> None:
    if text != original:
        path.write_text(text, encoding="utf-8")
        changed.append(str(path))

# 1) Refresh vulnerable OS packages in Alpine-based runtime and builder images.
for dockerfile in app_dir.rglob("Dockerfile"):
    text = dockerfile.read_text(encoding="utf-8")
    original = text

    replacements = {
        r"node:20\.20\.0-alpine@sha256:[a-f0-9]+": "node:20-alpine",
        r"alpine:3\.23\.2@sha256:[a-f0-9]+": "alpine:3.23",
        r"alpine:3\.22\.2@sha256:[a-f0-9]+": "alpine:3.22",
        r"python:3\.14\.2-alpine@sha256:[a-f0-9]+": "python:3.14-alpine",
        r"eclipse-temurin:25\.0\.1_8-jre-alpine@sha256:[a-f0-9]+": "eclipse-temurin:25-jre-alpine",
        r"golang:1\.25\.6-alpine@sha256:[a-f0-9]+": "golang:1.25.11-alpine",
        r"golang:1\.25\.6-alpine": "golang:1.25.11-alpine",
    }

    for pattern, replacement in replacements.items():
        text = re.sub(pattern, replacement, text)

    text = text.replace("apk add --no-cache", "apk add --no-cache --upgrade")
    text = text.replace("apk add --update --no-cache", "apk add --update --no-cache --upgrade")

    text = text.replace("npm install --only=production", "npm install --omit=dev --audit=false --fund=false")
    text = text.replace("npm ci --only=production", "npm install --omit=dev --audit=false --fund=false")
    text = text.replace("npm ci --omit=dev", "npm install --omit=dev --audit=false --fund=false")

    # Critical fix:
    # After go.mod has been patched, go.sum must be regenerated before go build.
    # The source files are needed for go mod tidy, so this must happen after COPY . .
    if "go build" in text and "go.mod" in text and "go mod tidy" not in text:
        text = text.replace(
            "COPY . .\n",
            "COPY . .\nRUN go mod tidy && go mod download\n",
            1,
        )

    write_if_changed(dockerfile, text, original)

# 2) Node.js currencyservice: upgrade vulnerable transitive packages reported by Trivy.
currency_pkg = src_dir / "currencyservice" / "package.json"
if currency_pkg.exists():
    original = currency_pkg.read_text(encoding="utf-8")
    data = json.loads(original)

    deps = data.setdefault("dependencies", {})

    direct_updates = {
        "@opentelemetry/sdk-node": "0.217.0",
        "@opentelemetry/exporter-otlp-grpc": "0.217.0",
        "@opentelemetry/instrumentation-grpc": "0.217.0",
        "@opentelemetry/resources": "2.7.0",
        "@opentelemetry/sdk-trace-base": "2.7.0",
        "@opentelemetry/semantic-conventions": "1.43.0",
        "protobufjs": "7.5.6",
    }

    for package, version in direct_updates.items():
        if package in deps or package == "protobufjs":
            deps[package] = version

    overrides = data.setdefault("overrides", {})
    overrides.update({
        "@opentelemetry/exporter-prometheus": "0.217.0",
        "@opentelemetry/sdk-node": "0.217.0",
        "lodash": "4.18.0",
        "minimatch": "3.1.4",
        "protobufjs": "7.5.6",
        "tar": "7.5.11",
        "tmp": "0.2.6",
        "underscore": "1.13.8",
    })

    rendered = json.dumps(data, indent=2, sort_keys=True) + "\n"
    write_if_changed(currency_pkg, rendered, original)

# 3) Python services: fix urllib3 everywhere, not only loadgenerator.
for req in src_dir.rglob("requirements.txt"):
    original = req.read_text(encoding="utf-8")
    text = re.sub(r"urllib3==2\.6\.3\b", "urllib3==2.7.0", original)
    write_if_changed(req, text, original)

# 4) Go services: fix vulnerable Go toolchain, gRPC and OpenTelemetry modules.
for gomod in src_dir.rglob("go.mod"):
    original = gomod.read_text(encoding="utf-8")
    text = original

    text = re.sub(r"toolchain go1\.[0-9]+\.[0-9]+\b", "toolchain go1.25.11", text)

    text = re.sub(
        r"(google\.golang\.org/grpc\s+)v[0-9]+\.[0-9]+\.[0-9]+",
        r"\1v1.79.3",
        text,
    )

    otel_modules = [
        "go.opentelemetry.io/otel",
        "go.opentelemetry.io/otel/metric",
        "go.opentelemetry.io/otel/trace",
        "go.opentelemetry.io/otel/sdk",
        "go.opentelemetry.io/otel/sdk/metric",
        "go.opentelemetry.io/otel/exporters/otlp/otlptrace",
        "go.opentelemetry.io/otel/exporters/otlp/otlptrace/otlptracegrpc",
        "go.opentelemetry.io/otel/exporters/otlp/otlpmetric",
        "go.opentelemetry.io/otel/exporters/otlp/otlpmetric/otlpmetricgrpc",
    ]

    for module in otel_modules:
        pattern = rf"({re.escape(module)}\s+)v[0-9]+\.[0-9]+\.[0-9]+"
        text = re.sub(pattern, r"\1v1.43.0", text)

    write_if_changed(gomod, text, original)

# 5) Java adservice: force fixed Netty versions while keeping the upstream Gradle layout.
adservice_gradle = src_dir / "adservice" / "build.gradle"
if adservice_gradle.exists():
    original = adservice_gradle.read_text(encoding="utf-8")
    text = original

    text = re.sub(r'def grpcVersion = "1\.78\.0"', 'def grpcVersion = "1.79.3"', text)

    if "def nettyVersion" not in text:
        text = text.replace(
            'def grpcVersion = "1.79.3"',
            'def grpcVersion = "1.79.3"\ndef nettyVersion = "4.1.135.Final"',
        )

    if "resolutionStrategy.force" not in text:
        resolution_block = '''
configurations.configureEach {
    resolutionStrategy.force \\
        "io.netty:netty-codec:${nettyVersion}", \\
        "io.netty:netty-codec-http:${nettyVersion}", \\
        "io.netty:netty-codec-http2:${nettyVersion}", \\
        "io.netty:netty-handler:${nettyVersion}", \\
        "io.netty:netty-transport:${nettyVersion}", \\
        "io.netty:netty-buffer:${nettyVersion}", \\
        "io.netty:netty-common:${nettyVersion}", \\
        "io.netty:netty-resolver:${nettyVersion}"
}
'''
        text = text.replace("dependencies {", resolution_block + "\ndependencies {", 1)

    write_if_changed(adservice_gradle, text, original)

if changed:
    print("Security-patched files:")
    for path in changed:
        print(f"- {path}")
else:
    print("No security dependency patch was required.")
PY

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

    # Safety net: make sure all Go Dockerfiles regenerate go.sum after the full source is copied.
    if "go build" in text and "go.mod" in text and "go mod tidy" not in text:
        text = text.replace(
            "COPY . .\n",
            "COPY . .\nRUN go mod tidy && go mod download\n",
            1,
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
    text = re.sub(r"initialDelaySeconds:\s*0\b", "initialDelaySeconds: 30", text)
    text = re.sub(r"initialDelaySeconds:\s*5\b", "initialDelaySeconds: 30", text)
    text = re.sub(r"initialDelaySeconds:\s*10\b", "initialDelaySeconds: 30", text)
    text = re.sub(r"initialDelaySeconds:\s*15\b", "initialDelaySeconds: 30", text)

    text = re.sub(r"timeoutSeconds:\s*1\b", "timeoutSeconds: 5", text)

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
grep -R "FROM scratch\|gcr.io/distroless\|USER 65532\|golang:1.25.11\|apk add --no-cache --upgrade\|go mod tidy" -n "${APP_DIR}/src" || true
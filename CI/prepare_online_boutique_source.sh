#!/usr/bin/env bash
set -euo pipefail

APP_DIR="Application/online-boutique"
UPSTREAM_REPO="https://github.com/DataScientest/microservice-devops-project.git"
UPSTREAM_BRANCH="master"

if [ -f "${APP_DIR}/helm-chart/Chart.yaml" ] && [ -d "${APP_DIR}/src" ]; then
  echo "Using application source already present in ${APP_DIR}"
  exit 0
fi

echo "Application source not found in ${APP_DIR}; cloning upstream repository for this CI run."
rm -rf "${APP_DIR}"
git clone --depth 1 --branch "${UPSTREAM_BRANCH}" "${UPSTREAM_REPO}" "${APP_DIR}"
rm -rf "${APP_DIR}/.git"

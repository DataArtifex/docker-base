#!/usr/bin/env bash
set -euo pipefail

IMAGE_NAME="${1:-dartfx/base:latest}"

echo "=== Verifying Docker Image: ${IMAGE_NAME} ==="

# 1. Check system utilities
echo -n "Checking curl... "
docker run --rm "${IMAGE_NAME}" curl --version >/dev/null && echo "OK" || { echo "FAILED"; exit 1; }

echo -n "Checking jq... "
docker run --rm "${IMAGE_NAME}" jq --version >/dev/null && echo "OK" || { echo "FAILED"; exit 1; }

# 2. Check full-featured qsv binary installation
echo -n "Checking qsv version... "
QSV_VER_OUTPUT=$(docker run --rm "${IMAGE_NAME}" qsv --version) || { echo "FAILED"; exit 1; }
ACTUAL_QSV_VER=$(echo "${QSV_VER_OUTPUT}" | awk '{print $2}' | cut -d'-' -f1 | sed 's/^v//')
if [ -n "${EXPECTED_QSV_VERSION:-}" ] && [ "${ACTUAL_QSV_VER}" != "${EXPECTED_QSV_VERSION#v}" ]; then
  echo "FAILED (expected v${EXPECTED_QSV_VERSION#v}, found v${ACTUAL_QSV_VER})"
  exit 1
fi
echo "OK (v${ACTUAL_QSV_VER})"
DARTFX_QSV_VER=$(docker run --rm "${IMAGE_NAME}" python -c "import importlib.metadata; print(importlib.metadata.version('dartfx-qsv'))" 2>/dev/null || true)
if [ -n "${DARTFX_QSV_VER}" ]; then
  echo "Checking dartfx-qsv package version... v${DARTFX_QSV_VER}"
fi

echo -n "Checking qsv polars engine (sqlp)... "
docker run --rm "${IMAGE_NAME}" qsv sqlp --help >/dev/null && echo "OK" || { echo "FAILED (full features missing)"; exit 1; }

echo -n "Checking qsv scripting engine (luau)... "
docker run --rm "${IMAGE_NAME}" qsv luau --help >/dev/null && echo "OK" || { echo "FAILED (full features missing)"; exit 1; }


# 3. Check Python namespace package imports
echo "Checking Python packages..."
PACKAGES=(
  "dartfx.utils"
  "dartfx.cdif"
  "dartfx.croissant"
  "dartfx.crosswalk"
  "dartfx.dcat"
  "dartfx.ddi"
  "dartfx.fairschema"
  "dartfx.ckan"
  "dartfx.dataverse"
  "dartfx.nada"
  "dartfx.qsv"
  "dartfx.rdf"
  "dartfx.socrata"
  "dartfx.unf"
  "psycopg"
)

for pkg in "${PACKAGES[@]}"; do
  echo -n "  - Importing ${pkg}... "
  docker run --rm "${IMAGE_NAME}" python -c "import ${pkg}" >/dev/null 2>&1 && echo "OK" || { echo "FAILED"; exit 1; }
done

echo "=== All checks passed successfully! ==="

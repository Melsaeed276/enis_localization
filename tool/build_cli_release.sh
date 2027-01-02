#!/usr/bin/env bash
# Build the command line tools for a GitHub Release, one archive per tool.
#
# Uses `dart build cli` because `dart compile exe` refuses packages whose
# dependencies have build hooks. Each archive keeps the bin/ and lib/ folders
# together, since an executable loads its libraries from ../lib.
#
# Usage: tool/build_cli_release.sh [output-dir] [platform-label]
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

OUT_DIR="${1:-build/release}"
PLATFORM="${2:-linux-x64}"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "${WORK_DIR}"' EXIT

mkdir -p "${OUT_DIR}"

for TOOL in localization_gen anas_cli cli; do
  NAME="${TOOL}-${PLATFORM}"
  dart build cli --target="bin/${TOOL}.dart" --output="${WORK_DIR}/${TOOL}"
  test -x "${WORK_DIR}/${TOOL}/bundle/bin/${TOOL}"
  mv "${WORK_DIR}/${TOOL}/bundle" "${WORK_DIR}/${NAME}"
  tar -czf "${OUT_DIR}/${NAME}.tar.gz" -C "${WORK_DIR}" "${NAME}"
  echo "Built ${OUT_DIR}/${NAME}.tar.gz"
done

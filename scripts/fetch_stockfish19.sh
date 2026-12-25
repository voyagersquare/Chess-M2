#!/usr/bin/env bash
set -euo pipefail

# Fetches the official Stockfish 19 universal ARM64 Android binary (GPL-3.0)
# Release: https://github.com/official-stockfish/Stockfish/releases/tag/sf_19

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET_DIR="${REPO_ROOT}/android/app/src/main/jniLibs/arm64-v8a"
TARGET_FILE="${TARGET_DIR}/libstockfish.so"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

URL="https://github.com/official-stockfish/Stockfish/releases/download/sf_19/stockfish-android-arm64-universal.tar.gz"

mkdir -p "${TARGET_DIR}" "${REPO_ROOT}/assets/licenses"

echo "Downloading official Stockfish 19 (Android ARM64 universal)..."
if command -v gh >/dev/null 2>&1; then
  gh release download sf_19 --repo official-stockfish/Stockfish \
    --pattern "stockfish-android-arm64-universal.tar.gz" --dir "${TMP_DIR}"
else
  curl -fL "${URL}" -o "${TMP_DIR}/stockfish-android-arm64-universal.tar.gz"
fi

echo "Extracting binary and GPL-3.0 license..."
tar -xzf "${TMP_DIR}/stockfish-android-arm64-universal.tar.gz" \
  -C "${TMP_DIR}" \
  stockfish/stockfish-android-arm64-universal \
  stockfish/Copying.txt

cp "${TMP_DIR}/stockfish/stockfish-android-arm64-universal" "${TARGET_FILE}"
chmod 755 "${TARGET_FILE}"
cp "${TMP_DIR}/stockfish/Copying.txt" "${REPO_ROOT}/assets/licenses/STOCKFISH_GPL3.txt"

echo "Installed Stockfish 19 to: ${TARGET_FILE}"
ls -lh "${TARGET_FILE}"

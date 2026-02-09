#!/usr/bin/env bash

# Sync even-recorder from repo to WoW AddOns folders on Windows (Git Bash)

set -euo pipefail

SRC_DIR="$(cd "$(dirname "$0")" && pwd)"
ADDON_NAME="even-recorder"

DEST_DIRS=(
  "/c/World of Warcraft/_retail_/Interface/AddOns/${ADDON_NAME}"
  "/c/World of Warcraft/_beta_/Interface/AddOns/${ADDON_NAME}"
)

echo "Source: ${SRC_DIR}"

cd "${SRC_DIR}"
shopt -s dotglob nullglob

for DEST_DIR in "${DEST_DIRS[@]}"; do
  echo ""
  echo "Syncing to: ${DEST_DIR}"

  if [ ! -d "${DEST_DIR}" ]; then
    echo "  Creating destination directory..."
    mkdir -p "${DEST_DIR}"
  fi

  rm -rf "${DEST_DIR}/.git" \
         "${DEST_DIR}/.github" \
         "${DEST_DIR}/.vscode" \
         "${DEST_DIR}/sync_to_wow.sh" 2>/dev/null || true

  for ITEM in "${SRC_DIR}"/*; do
    BASE_NAME="$(basename "${ITEM}")"
    case "${BASE_NAME}" in
      .git|.github|.vscode|sync_to_wow.sh)
        continue
        ;;
    esac

    cp -r "${ITEM}" "${DEST_DIR}/"
  done

  echo "  Done."
done

echo ""
echo "Both _retail_ and _beta_ are up to date. Use /reload in-game."

#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MANIFEST="${REPO_ROOT}/build/install_manifest.txt"

if [[ ! -f "${MANIFEST}" ]]; then
    echo "Error: Install manifest not found at ${MANIFEST}" >&2
    echo "Run scripts/build-and-install.sh first, or remove installed files manually." >&2
    exit 1
fi

echo "==> Removing files listed in ${MANIFEST}..."
while IFS= read -r file; do
    [[ -z "${file}" ]] && continue
    if [[ -e "${file}" || -L "${file}" ]]; then
        if [[ -w "$(dirname "${file}")" ]]; then
            rm -v "${file}"
        else
            sudo rm -v "${file}"
        fi
    fi
done < "${MANIFEST}"

echo "==> Uninstall complete."

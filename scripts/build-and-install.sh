#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
UPSTREAM_URL="https://github.com/KDE/haruna.git"
UPSTREAM_TAG="v1.9.1"
INSTALL_PREFIX="/usr/local"
BUILD_ONLY=false

usage() {
    cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Clones KDE Haruna, applies patches from patches/, compiles in Release mode,
and installs to ${INSTALL_PREFIX}.

Options:
  --tag <git-tag>      Upstream Haruna tag to build (default: ${UPSTREAM_TAG})
  --prefix <path>      CMake install prefix (default: ${INSTALL_PREFIX})
  --build-only         Configure and compile without installing
  -h, --help           Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --tag)
            UPSTREAM_TAG="$2"
            shift 2
            ;;
        --prefix)
            INSTALL_PREFIX="$2"
            shift 2
            ;;
        --build-only)
            BUILD_ONLY=true
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown option: $1" >&2
            usage >&2
            exit 1
            ;;
    esac
done

UPSTREAM_DIR="${REPO_ROOT}/upstream/haruna"
BUILD_DIR="${REPO_ROOT}/build"
PATCH_DIR="${REPO_ROOT}/patches"

# Prefer system CMake/Ninja so third-party toolchains earlier in PATH do not interfere
if [[ -x /usr/bin/cmake ]]; then
    CMAKE_BIN="/usr/bin/cmake"
else
    CMAKE_BIN="$(command -v cmake)"
fi

CMAKE_GENERATOR_ARGS=()
if [[ -x /usr/bin/ninja ]]; then
    CMAKE_GENERATOR_ARGS=(-G Ninja -DCMAKE_MAKE_PROGRAM=/usr/bin/ninja)
elif command -v ninja >/dev/null 2>&1; then
    CMAKE_GENERATOR_ARGS=(-G Ninja)
fi

echo "==> Preparing upstream Haruna (${UPSTREAM_TAG})..."
mkdir -p "${REPO_ROOT}/upstream"
if [[ ! -d "${UPSTREAM_DIR}/.git" ]]; then
    git clone --branch "${UPSTREAM_TAG}" --depth 1 "${UPSTREAM_URL}" "${UPSTREAM_DIR}"
else
    git -C "${UPSTREAM_DIR}" fetch --depth 1 origin "refs/tags/${UPSTREAM_TAG}:refs/tags/${UPSTREAM_TAG}"
    git -C "${UPSTREAM_DIR}" checkout --force "${UPSTREAM_TAG}"
    git -C "${UPSTREAM_DIR}" clean -fdx
fi

echo "==> Applying patches from ${PATCH_DIR}..."
shopt -s nullglob
PATCHES=("${PATCH_DIR}"/*.patch)
if [[ ${#PATCHES[@]} -eq 0 ]]; then
    echo "Error: No patch files found in ${PATCH_DIR}" >&2
    exit 1
fi
for patch in "${PATCHES[@]}"; do
    echo "    Applying $(basename "${patch}")"
    git -C "${UPSTREAM_DIR}" apply --check "${patch}"
    git -C "${UPSTREAM_DIR}" apply "${patch}"
done

echo "==> Configuring CMake (prefix: ${INSTALL_PREFIX})..."
"${CMAKE_BIN}" -S "${UPSTREAM_DIR}" -B "${BUILD_DIR}" \
    "${CMAKE_GENERATOR_ARGS[@]}" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="${INSTALL_PREFIX}"

echo "==> Building Haruna..."
"${CMAKE_BIN}" --build "${BUILD_DIR}" --parallel

if [[ "${BUILD_ONLY}" == true ]]; then
    echo "==> Build complete (--build-only specified)."
    echo "    Binary: ${BUILD_DIR}/bin/haruna"
    exit 0
fi

echo "==> Installing Haruna to ${INSTALL_PREFIX}..."
if [[ -w "${INSTALL_PREFIX}" ]]; then
    "${CMAKE_BIN}" --install "${BUILD_DIR}"
else
    sudo "${CMAKE_BIN}" --install "${BUILD_DIR}"
fi

# Refresh desktop database if available
if command -v update-desktop-database >/dev/null 2>&1 && [[ -d "${INSTALL_PREFIX}/share/applications" ]]; then
    if [[ -w "${INSTALL_PREFIX}/share/applications" ]]; then
        update-desktop-database "${INSTALL_PREFIX}/share/applications" || true
    else
        sudo update-desktop-database "${INSTALL_PREFIX}/share/applications" || true
    fi
fi

echo "==> Done! Installed binary: ${INSTALL_PREFIX}/bin/haruna"
"${INSTALL_PREFIX}/bin/haruna" --version || true

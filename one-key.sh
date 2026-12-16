#!/usr/bin/env bash
###############################################################################
# One-key entry point for the camellia / camellian kernel build + packaging.
#
# Running this single script installs apt dependencies, fetches the pinned
# fork branches, compiles the built-in connectivity kernel image, downloads
# the manager APK, and assembles the final flashable AnyKernel3 zip.
#
# It is a thin wrapper over build.sh: no patch is applied and no source file
# is edited here. All fixes live in the fork branches.
#
# Usage:
#   bash one-key.sh
#   bash one-key.sh /path/to/build
#   BASE=/path/to/build PROXY=http://10.0.0.2:7890 JOBS=28 bash one-key.sh
###############################################################################
set -euo pipefail

SCRIPTS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Defaults; any value already exported in the environment wins.
export BASE="${BASE:-$HOME/camellia-build}"
export PROXY="${PROXY:-http://10.0.0.2:7890}"
export JOBS="${JOBS:-28}"

# Pre-flight: missing base tools are installed by build.sh [1/9] via apt, so
# this only warns instead of aborting on a fresh Ubuntu.
for bin in git curl zip; do
  if ! command -v "$bin" >/dev/null 2>&1; then
    echo "~ $bin not found; will be installed by the apt step"
  fi
done

echo "=== one-key: build dir = $BASE ==="
echo "=== one-key: proxy    = $PROXY ==="
echo "=== one-key: jobs     = $JOBS ==="
echo ""

# Hand off to the main build script; forward any positional argument (build
# dir) and keep the environment overrides intact.
exec bash "$SCRIPTS/build.sh" "$@"

#!/bin/bash
###############################################################################
# One-shot reproducible build for camellia / camellian.
#
# Checks out the pinned fork branches (source fixes already committed there),
# wires the KSU/module symlinks, compiles the built-in connectivity kernel
# image, and assembles the AnyKernel3 flashable zip.
#
# This script applies NO patch and edits NO source file: all built-in module
# wiring, defconfig options, 4.14 backports and the bootloop adb_root disable
# live in the fork branches themselves.
#
# Usage:
#   bash build.sh [BUILD_DIR]
#   BASE=/path/to/build PROXY=http://10.0.0.2:7890 JOBS=28 bash build.sh
###############################################################################
set -euo pipefail

SCRIPTS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=config.sh
source "$SCRIPTS/config.sh"

BASE="${1:-${BASE:-$HOME/camellia-build}}"
CLANG_REF="${CLANG_REF:-$HOME/camellia-kernel/clang/clang-r383902}"

export https_proxy="$PROXY" http_proxy="$PROXY" HTTPS_PROXY="$PROXY" HTTP_PROXY="$PROXY"

mkdir -p "$BASE"
cd "$BASE"

ssudo() { echo "${SUDO_PASS:-jinmo-admin}" | sudo -S -p '' "$@"; }

# clone_or_fetch <dir> <url> <branch>
clone_or_fetch() {
  local dir="$1" url="$2" branch="$3"
  if [ -d "$dir/.git" ]; then
    git -C "$dir" fetch origin "$branch"
    git -C "$dir" checkout -B "$branch" "origin/$branch"
  else
    git clone --depth 1 -b "$branch" "$url" "$dir"
  fi
}

echo "[1/9] apt dependencies"
PKGS="git make gcc flex bison bc cpio zip unzip python3 libssl-dev libc6-dev device-tree-compiler xz-utils"
if ! dpkg -s libssl-dev >/dev/null 2>&1 || ! dpkg -s device-tree-compiler >/dev/null 2>&1; then
  ssudo apt-get update
  ssudo apt-get install -y $PKGS
else
  echo "      already present, skip apt install"
fi

echo "[2/9] fetch sources at pinned branches"
clone_or_fetch "$BASE/kernel"  "$REPO_KERNEL"  "$BRANCH_KERNEL"
clone_or_fetch "$BASE/modules" "$REPO_MODULES" "$BRANCH_MODULES"
clone_or_fetch "$BASE/device"  "$REPO_DEVICE"  "$BRANCH_DEVICE"
clone_or_fetch "$BASE/AnyKernel3" "$REPO_AK3"  "$BRANCH_AK3"
# KernelSU-Next fork lives inside the kernel tree to match the drivers/kernelsu
# symlink layout used by the KSU Kbuild.
clone_or_fetch "$BASE/kernel/KernelSU-Next" "$REPO_KSU" "$BRANCH_KSU"

echo "[3/9] wire KSU / module symlinks (build layout only, not committed)"
ln -sfn ../KernelSU-Next/kernel "$BASE/kernel/drivers/kernelsu"

mkdir -p "$BASE/vendor/mediatek"
ln -sfn ../../modules/mediatek/kernel_modules "$BASE/vendor/mediatek/kernel_modules"

mkdir -p "$BASE/kernel/xiaomi/vendor/mediatek/kernel_modules"
ln -sfn "$BASE/modules/mediatek/kernel_modules/connectivity" \
        "$BASE/kernel/xiaomi/vendor/mediatek/kernel_modules/connectivity"

echo "[4/9] toolchain"
if [ ! -x "$BASE/$CLANG_SUBDIR/bin/clang" ]; then
  if [ -x "$CLANG_REF/bin/clang" ]; then
    echo "      reuse prebuilt clang from $CLANG_REF"
    cp -a "$CLANG_REF" "$BASE/$CLANG_SUBDIR"
  else
    echo "      clone clang prebuilt"
    git clone --depth 1 -b "$CLANG_BRANCH" "$CLANG_TREE" "$BASE/clang"
  fi
fi

echo "[5/9] build environment"
export ARCH=arm64 SUBARCH=arm64
export PATH="$BASE/$CLANG_SUBDIR/bin:$PATH"
export LLVM=1 LLVM_IAS=1
export CC=clang LD=ld.lld AR=llvm-ar NM=llvm-nm OBJCOPY=llvm-objcopy OBJDUMP=llvm-objcopy STRIP=llvm-strip
export CROSS_COMPILE=aarch64-linux-androidkernel-
export CLANG_TRIPLE=aarch64-linux-gnu-
export KSU_VERSION_OVERRIDE

cd "$BASE/kernel"

# Files the KSU Kbuild backports touch; warm-up lets any Kbuild shell action
# land on disk first, then rebuild these objects against final sources.
BACKPORT_FILES="fs/namespace.c fs/internal.h include/linux/seccomp.h \
security/selinux/hooks.c security/selinux/selinuxfs.c security/selinux/xfrm.c \
security/selinux/include/objsec.h"

echo "[6/9] defconfig"
make O=out "$DEFCONFIG"

echo "[7/9] compile Image.gz (warm-up pass, then final)"
make O=out -j"$JOBS" Image.gz || true
( cd "$BASE/kernel" && for f in $BACKPORT_FILES; do [ -f "$f" ] && touch "$f"; done )
make O=out -j"$JOBS" Image.gz
make O=out -j"$JOBS" dtbs || true

echo "[8/9] manager APK"
mkdir -p "$BASE/dist"
APK="$BASE/dist/KernelSU_Next_v3.4.0_33294-release.apk"
if [ ! -f "$APK" ]; then
  curl -fsSL -o "$APK" "$APK_URL"
fi

echo "[9/9] assemble AK3 flashable zip"
BUILTIN="$BUILTIN" BASE="$BASE" SCRIPTS="$SCRIPTS" bash "$SCRIPTS/pack_ak3.sh"

echo ""
echo "[+] DONE. artifacts under: $BASE/dist"
ls -la "$BASE/dist"

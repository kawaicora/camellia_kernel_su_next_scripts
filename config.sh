###############################################################################
# camellia / camellian (M2103K19C, MT6833, aarch64) build configuration.
#
# Every source fix (built-in connectivity, KSU wiring, 4.14 backports, bootloop
# adb_root disable) is already committed in the forks below. The build checks
# out the pinned branch/tag and compiles it directly; it applies NO patches
# and runs NO source sed edits.
#
# Override any value via environment variable before running build.sh.
###############################################################################

# Kernel fork
REPO_KERNEL="${REPO_KERNEL:-https://github.com/kawaicora/android_kernel_xiaomi_camellia}"
BRANCH_KERNEL="${BRANCH_KERNEL:-lineage-24.0}"

# Connectivity modules fork
REPO_MODULES="${REPO_MODULES:-https://github.com/kawaicora/android_kernel_modules_xiaomi_camellia}"
BRANCH_MODULES="${BRANCH_MODULES:-lineage-24.0}"

# Device tree (upstream, read-only reference; not used to build Image.gz).
# Skipped by default; set CLONE_DEVICE=1 to fetch it.
REPO_DEVICE="${REPO_DEVICE:-https://github.com/cristidclxvi/android_device_xiaomi_camellia}"
BRANCH_DEVICE="${BRANCH_DEVICE:-lineage-24.0}"

# KernelSU-Next fork. tag340 is pinned to the v3.4.0-legacy tag (uapi 4) to
# match the 33294 manager; adb_root is disabled there to avoid the 4.14 bootloop.
REPO_KSU="${REPO_KSU:-https://github.com/kawaicora/KernelSU-Next}"
BRANCH_KSU="${BRANCH_KSU:-tag340}"

# AnyKernel3 (upstream)
REPO_AK3="${REPO_AK3:-https://github.com/osm0sis/AnyKernel3.git}"
BRANCH_AK3="${BRANCH_AK3:-master}"

# Clang prebuilt toolchain
CLANG_TREE="${CLANG_TREE:-https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86}"
CLANG_BRANCH="${CLANG_BRANCH:-android-12.1.0_r27}"
CLANG_SUBDIR="${CLANG_SUBDIR:-clang/clang-r383902}"

# Manager APK matched to the KSU legacy versionCode 33294
APK_URL="${APK_URL:-https://github.com/KernelSU-Next/KernelSU-Next/releases/download/v3.4.0/KernelSU_Next_v3.4.0_33294-release.apk}"

# Pin the reported KSU version to match the bundled manager APK versionCode.
# The commit-count derived value drifts as the KSU branch moves; pin it instead.
KSU_VERSION_OVERRIDE="${KSU_VERSION_OVERRIDE:-33294}"

# Build options
DEFCONFIG="${DEFCONFIG:-camellian_gl_defconfig}"
JOBS="${JOBS:-28}"
PROXY="${PROXY:-http://10.0.0.2:7890}"
# Connectivity drivers are built into vmlinux; no standalone .ko are bundled.
BUILTIN=1

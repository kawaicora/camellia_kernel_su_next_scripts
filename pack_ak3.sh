#!/bin/bash
###############################################################################
# Assemble the AnyKernel3 flashable zip from the compiled Image.gz and the
# manager APK. Connectivity drivers are built into vmlinux, so no standalone
# .ko are bundled; anykernel.sh removes stale vendor .ko copies on flash.
###############################################################################
set -euo pipefail

BASE="${BASE:-$HOME/camellia-build}"
SCRIPTS="${SCRIPTS:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
OUT="$BASE/dist"

rm -rf "$OUT/ak3-final"
cp -r "$BASE/AnyKernel3" "$OUT/ak3-final"
cp "$BASE/kernel/out/arch/arm64/boot/Image.gz" "$OUT/ak3-final/Image.gz"
cp "$SCRIPTS/templates/anykernel.sh" "$OUT/ak3-final/anykernel.sh"
chmod +x "$OUT/ak3-final/anykernel.sh"

# Built-in mode: no .ko are copied. (Standalone .ko path is intentionally
# omitted; connectivity comes up from the built-in initcalls.)
if [ "${BUILTIN:-1}" != "1" ]; then
  echo "! standalone .ko build is not supported in this layout" >&2
  exit 1
fi

# Manager APK as a preinstalled system app; anykernel.sh copies it to
# /product/app/KernelSU on flash.
APK_SRC="$OUT/KernelSU_Next_v3.4.0_33294-release.apk"
APK_DEST="$OUT/ak3-final/product/app/KernelSU"
mkdir -p "$APK_DEST"
cp -f "$APK_SRC" "$APK_DEST/manager.apk"

cd "$OUT/ak3-final"
rm -rf .git .github

ZIP="$OUT/camellia-camellian-KSU-Next-legacy-AnyKernel3.zip"
rm -f "$ZIP"
zip -r9 "$ZIP" . -x '*.git*'

cd "$OUT"
sha256sum "$(basename "$ZIP")" KernelSU_Next_v3.4.0_33294-release.apk > SHA256SUMS.txt

echo "[+] AK3 zip : $ZIP"
echo "[+] modules : built-in (no .ko bundled)"
echo "[+] manager : $APK_DEST/manager.apk ($(stat -c%s "$APK_DEST/manager.apk" 2>/dev/null || echo 0) bytes)"
echo "[+] checksums: $OUT/SHA256SUMS.txt"
ls -la "$ZIP"

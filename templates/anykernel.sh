### AnyKernel3 Ramdisk Mod Script
## osm0sis @ xda-developers

### AnyKernel setup
# global properties
properties() { '
kernel.string=LineageOS24 camellia kernel 4.14.357 + KernelSU-Next legacy (kprobe) + built-in WiFi/BT/connfem + system manager
do.devicecheck=1
do.modules=0
do.systemless=0
do.cleanup=1
do.cleanuponabort=0
device.name1=camellia
device.name2=camellian
device.name3=
device.name4=
device.name5=
supported.versions=
supported.patchlevels=
supported.vendorpatchlevels=
'; } # end properties


### AnyKernel install
## boot files attributes
boot_attributes() {
set_perm_recursive 0 0 755 644 $RAMDISK/*;
set_perm_recursive 0 0 750 750 $RAMDISK/init* $RAMDISK/sbin;
} # end attributes

# boot shell variables
BLOCK=boot;
IS_SLOT_DEVICE=1;
RAMDISK_COMPRESSION=auto;
PATCH_VBMETA_FLAG=auto;

# import functions/variables and setup patching - see for reference (DO NOT REMOVE)
. tools/ak3-core.sh;

# boot install
dump_boot; # unpack current boot, replace kernel only (dtb/ramdisk kept from current boot)

write_boot; # repack and flash to active slot

### Clean up vendor for built-in connectivity drivers
# Wi-Fi (wmt_drv / wmt_chrdev_wifi / wlan_drv_gen4m), connfem and the BT
# driver (bt_drv_connac1x) are compiled into vmlinux. The stock vendor .ko
# copies are CRC-pinned to the old kernel and, if insmod'd by wmt_loader,
# would clash with the built-in drivers or fail with Unknown symbol. Remove
# those stale .ko and prune modules.dep entries that reference them. No .ko is
# copied in this mode; connectivity comes up from the built-in initcalls.
cleanup_builtin_conn_modules() {
  local vblock=""
  local p
  for p in /dev/block/mapper/vendor$SLOT /dev/block/by-name/vendor$SLOT /dev/block/bootdevice/by-name/vendor$SLOT; do
    [ -e "$p" ] && vblock="$p" && break
  done

  local mnt="/vendor"
  local fresh=0
  if ! grep -q " $mnt " /proc/mounts; then
    [ -z "$vblock" ] && { ui_print "! vendor block device not found; cleanup skipped"; return 1; }
    mnt="$AKHOME/mnt/vendor"
    mkdir -p "$mnt"
    mount -o rw "$vblock" "$mnt" || { ui_print "! Failed to mount vendor; cleanup skipped"; return 1; }
    fresh=1
  else
    mount -o rw,remount "$mnt" || ui_print "! Warning: could not remount vendor read-write"
  fi

  local moddir="$mnt/lib/modules"

  # Drivers built into vmlinux: remove their stale vendor .ko copies.
  local builtin="wmt_drv.ko connfem.ko wmt_chrdev_wifi.ko wlan_drv_gen4m.ko bt_drv_connac1x.ko"
  # Dependent stale modules that cannot load without wmt_drv and are not
  # rebuilt here; drop them so the loader does not retry dead modules.
  local stale="fmradio_drv_mt6631_6635.ko gps_drv.ko"

  local removed=0 m
  for m in $builtin $stale; do
    if [ -f "$moddir/$m" ]; then
      rm -f "$moddir/$m" && removed=$((removed+1)) && ui_print "  removed $m"
    fi
  done

  # Prune modules.dep: drop any line listing a removed ko (as subject or dep).
  local dep="$moddir/modules.dep"
  if [ -f "$dep" ]; then
    local keep="/tmp/modules.dep.keep"
    : > "$keep"
    local line drop
    while IFS= read -r line; do
      drop=0
      for m in $builtin $stale; do
        case "$line" in *"$m"*) drop=1; break;; esac
      done
      [ "$drop" == 0 ] && echo "$line" >> "$keep"
    done < "$dep"
    cp -f "$keep" "$dep"
    rm -f "$keep"
    ui_print "  pruned modules.dep"
  fi

  ui_print " " "Vendor stale connectivity ko removed: $removed"

  if [ "$fresh" == 1 ]; then
    umount "$mnt" || true
  else
    mount -o ro,remount "$mnt" || true
  fi
}

### Deploy the KernelSU manager APK as a preinstalled system app on /product/app
# Bundled in the AK3 zip; installed into the product partition on flash so it
# is a system app on first boot, no manual `adb install` needed.
deploy_system_app() {
  local src="$AKHOME/product/app/KernelSU/manager.apk"
  [ -f "$src" ] || { ui_print "! No bundled manager APK"; return 0; }

  local pblock=""
  local p
  for p in /dev/block/mapper/product$SLOT /dev/block/by-name/product$SLOT /dev/block/bootdevice/by-name/product$SLOT; do
    [ -e "$p" ] && pblock="$p" && break
  done

  local mnt="/product"
  local fresh=0
  if ! grep -q " $mnt " /proc/mounts; then
    [ -z "$pblock" ] && { ui_print "! product block device not found; manager not deployed"; return 1; }
    mnt="$AKHOME/mnt/product"
    mkdir -p "$mnt"
    mount -o rw "$pblock" "$mnt" || { ui_print "! Failed to mount product; manager not deployed"; return 1; }
    fresh=1
  else
    mount -o rw,remount "$mnt" || ui_print "! Warning: could not remount product read-write"
  fi

  mkdir -p "$mnt/app/KernelSU"
  if cp -f "$src" "$mnt/app/KernelSU/manager.apk"; then
    set_perm 0 0 644 "$mnt/app/KernelSU/manager.apk"
    chcon u:object_r:product_app_file:s0 "$mnt/app/KernelSU/manager.apk" 2>/dev/null || true
    ui_print " " "Manager APK deployed to /product/app/KernelSU"
  else
    ui_print "! Failed to deploy manager APK"
  fi

  if [ "$fresh" == 1 ]; then
    umount "$mnt" || true
  else
    mount -o ro,remount "$mnt" || true
  fi
}

cleanup_builtin_conn_modules;
deploy_system_app;
## end boot install

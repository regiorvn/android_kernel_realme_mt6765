# AnyKernel3 Ramdisk Mod Script
# osm0sis @ xda-developers
# Changes for SkyDragon by HolyAngel @ xda-developers
# Changes for NetHunter by Re4son

## AnyKernel setup
# begin properties
properties() { '
kernel.string=NetHunter Kernel (4.9.190-MT6765 + UB500)
do.devicecheck=1
do.modules=1
do.systemless=0 #Never use this for NetHunter kernels as it prevents us from writing to /lib/modules
do.cleanup=1
do.cleanuponabort=0
device.name1=RMX2180
device.name2=RMX2185
device.name3=RMX2189
device.name4=Nightmare
supported.versions=
supported.patchlevels=
'; } # end properties

# shell variables
block=/dev/block/by-name/boot;
is_slot_device=0;
ramdisk_compression=auto;

## AnyKernel methods (DO NOT CHANGE)
# import patching functions/variables - see for reference
. tools/ak3-core.sh;

## Automatic pre-flash boot backup (safety fallback)
backup_boot_image() {
  local bdir="" bpath=""
  for cand in /sdcard /data/media/0 /external_sd /usb_otg; do
    if [ -d "$cand" ] && [ -w "$cand" ]; then
      if mkdir -p "$cand/NetHunter-Backup" 2>/dev/null; then
        bdir="$cand/NetHunter-Backup"
        break
      fi
    fi
  done

  if [ -n "$bdir" ] && [ -e "$block" ]; then
    if [ ! -f "$bdir/boot_stock_backup.img" ]; then
      ui_print " " "Saving original boot backup to $bdir/boot_stock_backup.img..."
      if dd if="$block" of="$bdir/boot_stock_backup.img" bs=1048576 2>/dev/null; then
        sync
        ui_print "Original boot backup saved successfully."
      else
        ui_print "Warning: Could not write boot_stock_backup.img (continuing)."
        rm -f "$bdir/boot_stock_backup.img"
      fi
    else
      ui_print " " "Preserving existing $bdir/boot_stock_backup.img"
    fi

    ui_print "Saving pre-flash snapshot to $bdir/boot_last_backup.img..."
    if dd if="$block" of="$bdir/boot_last_backup.img" bs=1048576 2>/dev/null; then
      sync
    else
      rm -f "$bdir/boot_last_backup.img"
    fi
  else
    ui_print " " "Warning: No writable storage (/sdcard) mounted for auto boot backup."
    ui_print "Take a manual TWRP Backup -> Boot if you haven't already."
  fi
}

## Install TP-Link UB500 (RTL8761BU) firmware with RO-/vendor fallback
install_bt_firmware() {
  local fwsrc="$home/firmware/rtl_bt"
  [ -d "$fwsrc" ] || return 0

  ui_print " " "Installing RTL8761BU (TP-Link UB500) Bluetooth firmware..."

  # Primary path checked first by drivers/base/firmware_class.c fw_path[]
  if [ -d /data/misc ] || [ -d /data ]; then
    if mkdir -p /data/misc/firmware/active/rtl_bt 2>/dev/null; then
      cp -f "$fwsrc"/rtl8761bu_* /data/misc/firmware/active/rtl_bt/ 2>/dev/null
      chown 0:0 /data/misc/firmware/active/rtl_bt/rtl8761bu_* 2>/dev/null
      chmod 644 /data/misc/firmware/active/rtl_bt/rtl8761bu_* 2>/dev/null
      ui_print "Installed UB500 firmware to /data/misc/firmware/active/rtl_bt/"
    fi
  fi

  # Secondary best-effort copy to /vendor/firmware/rtl_bt/ (non-fatal if /vendor is RO)
  mount -o rw,remount /vendor 2>/dev/null
  if mkdir -p /vendor/firmware/rtl_bt 2>/dev/null; then
    if cp -f "$fwsrc"/rtl8761bu_* /vendor/firmware/rtl_bt/ 2>/dev/null; then
      chown 0:0 /vendor/firmware/rtl_bt/rtl8761bu_* 2>/dev/null
      chmod 644 /vendor/firmware/rtl_bt/rtl8761bu_* 2>/dev/null
      chcon u:object_r:vendor_firmware_file:s0 /vendor/firmware/rtl_bt/rtl8761bu_* 2>/dev/null
      ui_print "Installed UB500 firmware to /vendor/firmware/rtl_bt/"
    fi
  fi
  mount -o ro,remount /vendor 2>/dev/null
}

## Install Magisk boot script to disable USB autosuspend and auto-load BT USB modules
install_magisk_autoload() {
  if [ -d /data/adb/service.d ] || [ -d /data/adb ]; then
    if mkdir -p /data/adb/service.d 2>/dev/null; then
      cat << 'EOF' > /data/adb/service.d/99-nethunter-usb-bt.sh
#!/system/bin/sh
# NetHunter MT6765: disable USB autosuspend (prevents UB500/Wi-Fi dropouts)
# and auto-load USB Bluetooth modules (TP-Link UB500 RTL8761BU) on boot.

# Wait for boot completion
while [ "$(getprop sys.boot_completed)" != "1" ]; do
  sleep 2
done

# Disable USB autosuspend for stable OTG BT/Wi-Fi adapters
if [ -w /sys/module/usbcore/parameters/autosuspend ]; then
  echo -1 > /sys/module/usbcore/parameters/autosuspend
fi

# Expose /system/lib/modules at /lib/modules so modprobe works natively
if [ -d "/system/lib/modules/$(uname -r)" ] && [ -d /lib/modules ]; then
  mount --bind /system/lib/modules /lib/modules 2>/dev/null || true
fi

# Auto-load USB Bluetooth stack (btusb + Realtek RTL8761BU)
MODBASE="/system/lib/modules/$(uname -r)/kernel/drivers/bluetooth"
if [ -d "$MODBASE" ]; then
  for mod in btintel.ko btbcm.ko btrtl.ko btusb.ko; do
    [ -f "$MODBASE/$mod" ] && insmod "$MODBASE/$mod" 2>/dev/null
  done
fi
EOF
      chmod 755 /data/adb/service.d/99-nethunter-usb-bt.sh 2>/dev/null
      chown 0:0 /data/adb/service.d/99-nethunter-usb-bt.sh 2>/dev/null
      ui_print " " "Installed Magisk boot autoload script: /data/adb/service.d/99-nethunter-usb-bt.sh"
    fi
  fi
}

## AnyKernel install
backup_boot_image;

split_boot;

# Auto-select Image.gz vs Image.gz-dtb based on stock boot.img layout
if [ -d "$home/kernel_images" ]; then
  if [ -f "$split_img/dtb" ] || [ -f "$split_img/kernel_dtb" ]; then
    ui_print " " "Detected separate DTB in stock boot.img -> flashing Image.gz (preserving stock DTB)"
    cp -f "$home/kernel_images/Image.gz" "$home/Image.gz"
  else
    ui_print " " "No separate DTB in stock boot.img -> flashing Image.gz-dtb"
    cp -f "$home/kernel_images/Image.gz-dtb" "$home/Image.gz-dtb"
  fi
fi

flash_boot;

install_bt_firmware;
install_magisk_autoload;
## end install

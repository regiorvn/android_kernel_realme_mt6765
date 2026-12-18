# Android Kernel for Realme MT6765 (NetHunter)

Linux 4.9.190 ARM64 kernel source for MediaTek Helio G35 (`mt6765`) Realme devices:
- Realme C15 (`RMX2180`)
- Realme C11 (`RMX2185`)
- Realme C12 (`RMX2189`)

Tested on Android 11 (Havoc-OS `RMX2185`).

## Key Additions & Fixes

- **Kali NetHunter Core & USB Gadget:**
  - ConfigFS USB HID, RNDIS, ECM, NCM, and Mass Storage (`nethunter.config` merged into `arch/arm64/configs/nethunter_defconfig`).
  - Fixed MediaTek's `#if 0` bypass in `drivers/usb/gadget/function/f_hid.c` so ConfigFS userspace HID report descriptors work for BadUSB/DuckHunter, and fixed the spinlock double-unlock in `f_hidg_write()`.
  - Fixed `f_ncm.c` compilation against MediaTek's `u_ether.h` (`no_skb_reserve`).
  - Enabled `SYSVIPC`, `nftables`, IPv6 NAT, `CONFIG_BPF_JIT`, `CONFIG_CRYPTO_ADIANTUM`, and `CONFIG_USB_ANNOUNCE_NEW_DEVICES`.
- **External USB Bluetooth (TP-Link UB500 / Realtek RTL8761BU):**
  - Backported RTL8761B/RTL8761BU support (`hci_rev=0x000b`, `project_id=14`, >127-fragment index rollover, `rtl_bt/rtl8761bu_fw.bin` + `rtl8761bu_config.bin`) in `drivers/bluetooth/btrtl.c`.
  - Added TP-Link UB500 (`2357:0604`) and companion RTL8761BU USB IDs in `drivers/bluetooth/btusb.c`.
  - Built `btusb.ko` / `btrtl.ko` / `btbcm.ko` / `btintel.ko` as loadable modules to avoid early-boot firmware loading failures.
- **USB OTG, Serial, Ethernet & Wireless Monitor Mode:**
  - Enabled USB serial (`ftdi_sio`, `cp210x`, `ch341`, `pl2303`, `cdc_acm`) and USB Ethernet (`rtl8152`, `ax8817x`, `cdc_ether`, `rndis_host`).
  - Built `ath9k_htc`, `rt2800usb`, `mt7601u`, `88XXau` (`rtl8812au`), and `8188eu` (`rtl8188eus`) as loadable modules with ARM64 Makefile fixes and exported OPPO display LED symbols for `MODPOST`.
- **Android 11 Compatibility & Optimizations:**
  - Enabled `CONFIG_MTK_VIDEOX_LINEAGE_LIVEDISPLAY` so Lineage/Havoc-OS `IDisplayColorCalibration` starts without Watchdog timeouts.
  - Configured TCP BBR (`fq`/`fq_codel`), `deadline` default I/O scheduler for eMMC, and disabled `CONFIG_DEBUG_INFO`.
- **AnyKernel3 Packaging (`kali-nethunter-kernel/anykernel3/anykernel.sh`):**
  - Pre-flash automatic boot partition backup to `/sdcard/NetHunter-Backup/`.
  - Auto-selects `Image.gz` vs `Image.gz-dtb` based on stock `boot.img` DTB layout.
  - Installs `rtl8761bu_*` firmware to `/data/misc/firmware/active/rtl_bt/` (and best-effort `/vendor/firmware/rtl_bt/`) and adds a Magisk boot script (`/data/adb/service.d/99-nethunter-usb-bt.sh`) to disable USB autosuspend and auto-load `btusb`/`btrtl`.

## Build Instructions

Requires Google Android Clang 10.0 (`clang`, `llvm-ar`, `llvm-nm`, `llvm-strip`, `llvm-readelf`) and AArch64 GCC 4.9 binutils (`aarch64-linux-android-ld`, `as`).

### Option 1: NetHunter Kernel Builder

```bash
cd kali-nethunter-kernel
./build.sh
```

Select **Setup environment** to download toolchains into `~/android/toolchains/`, then build using `kali-nethunter-kernel/local.config` (`CONFIG=nethunter_defconfig`).

### Option 2: Direct Make

```bash
export PATH="$HOME/android/toolchains/clang-10.0/bin:$HOME/android/toolchains/aarch64-4.9/bin:$PATH"
export LD_LIBRARY_PATH="$HOME/android/toolchains/clang-10.0/lib64:$LD_LIBRARY_PATH"
export ARCH=arm64 SUBARCH=arm64 LOCALVERSION=-NetHunter-MT6765

make O=out CC=clang ARCH=arm64 nethunter_defconfig
make O=out CC=clang ARCH=arm64 -j$(nproc) \
  HEADER_ARCH=arm64 SUBARCH=arm64 \
  AR=llvm-ar NM=llvm-nm STRIP=llvm-strip READELF=llvm-readelf \
  CROSS_COMPILE=aarch64-linux-android- CLANG_TRIPLE=aarch64-linux-gnu- \
  Image.gz-dtb modules

make O=out CC=clang ARCH=arm64 -j$(nproc) \
  HEADER_ARCH=arm64 SUBARCH=arm64 \
  AR=llvm-ar NM=llvm-nm STRIP=llvm-strip READELF=llvm-readelf \
  CROSS_COMPILE=aarch64-linux-android- CLANG_TRIPLE=aarch64-linux-gnu- \
  INSTALL_MOD_PATH="$(pwd)/modules_out" modules_install
```

Outputs are generated in `out/arch/arm64/boot/` (`Image.gz`, `Image.gz-dtb`) and `modules_out/lib/modules/4.9.190-NetHunter-MT6765/`.

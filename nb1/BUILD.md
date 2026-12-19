# Building fuHKernel NB1 – Real OC

Tested on Ubuntu (x86_64). The result is byte-identical to the released boot image when you use the same base boot image.

## 1. Toolchain

GCC 4.9 from LineageOS. This gives the same compiler string as the original fuHKernel build:

```
git clone --depth 1 -b lineage-19.1 \
  https://github.com/LineageOS/android_prebuilts_gcc_linux-x86_aarch64_aarch64-linux-android-4.9 gcc49
```

`bin/aarch64-linux-android-gcc` is a Python 2 wrapper. If you don't have Python 2, point `CC` at `bin/real-aarch64-linux-android-gcc` directly, as below.

## 2. Configure and build

`fuH_defconfig` produces exactly the configuration of the running fuHKernel (verified against the device's `/proc/config.gz`).

```
export TC=$PWD/gcc49/bin
make O=out ARCH=arm64 fuH_defconfig
make O=out -j$(nproc) ARCH=arm64 \
  CROSS_COMPILE=$TC/aarch64-linux-android- \
  CC=$TC/real-aarch64-linux-android-gcc \
  HOSTCFLAGS=-fcommon \
  Image.gz-dtb
```

- `HOSTCFLAGS=-fcommon` is needed with GCC ≥ 10 on the host. Otherwise the bundled `dtc` fails to link ("multiple definition of yylloc").
- Output: `out/arch/arm64/boot/Image.gz-dtb`, a gzip kernel plus 59 appended DTBs. The NB1 uses *"MSM8998 v2.1 MTP, FIH NB1 PVT1"*, board-id `<8 0 1 0>`.

## 3. Make a flashable boot.img

The NB1 has no separate recovery partition. OrangeFox (and Magisk) live in the boot image's ramdisk. So instead of building a ramdisk, reuse the one from **your own boot image backup** and swap in only the kernel:

```
python3 nb1/mkboot.py out/arch/arm64/boot/Image.gz-dtb boot_a_backup.img new-boot.img
```

`mkboot.py` keeps the header (v0, page size 4096) and cmdline, keeps the ramdisk byte for byte, recomputes the image id, and re-applies Magisk's kernel patch (`skip_initramfs` → `want_initramfs`). That patch is required for a Magisk-patched ramdisk to boot on this system-as-root device.

## Notes for developers

- **GPU**: `drivers/clk/msm/clock-gpu-8998.c` (gfx3d frequency table and PLL fmax). The GFX CPR3 regulator and the KGSL power levels are in `arch/arm/boot/dts/qcom/msm8998-v2.dtsi`. If you change the number of GFX corners, **every** per-corner CPR array must change length too. A missed one (`qcom,cpr-ro-scaling-factor`) kills the GFX regulator and the GPU with it.
- **CPU**: the OSM LUT is `qcom,perfcl-speedbin2-v0` (`<freq freq_data override spare vcorner>`). The core count is bits 18:16 of `freq_data`. Only 4-core entries (plus the last one) are used as frequency limits. The CPRh corners are in `apc1_perfcl_vreg`. CPRh hardware limits: 39 functional corners, 255 voltage steps, 511 quotient steps.
- **Gotchas found the hard way**:
  - `cprh_kbss_populate_opp_table()` panics if two corners share a frequency. This fork skips duplicates.
  - Any error in the OSM clock driver's probe calls `panic("Unable to Setup OSM")`.
- Speed bins of the test device: big (perfcl) bin 2, little (pwrcl) bin 0, GFX fuse combo 2. Only big **speed bin 2** has the new 2457.6/2592 entries. If your phone reports a different bin in `dmesg | grep "speed bin"`, you'll see stock tables.

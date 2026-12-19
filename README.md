# fuHKernel NB1 – Real OC

A fork of **fuHKernel** for the **Nokia 8 (NB1, Snapdragon 835 / MSM8998)** that turns its overclocks into *real* ones.

The original fuHKernel advertised a 850 MHz GPU and a 2592 MHz big cluster, but measuring the actual clocks with the SoC's own hardware clock counters showed the phone never ran at those speeds. This fork fixes the frequency and voltage tables so the GPU really reaches 770/850 MHz and all four big cores really reach 2457.6/2592 MHz. It keeps everything fuHKernel does well at stock frequencies.

> ⚠️ Overclocking runs your SoC outside Nokia's spec. Use it at your own risk. Back up both boot slots before flashing.

---

## Credits

- **Original kernel: fuHKernel by zbieracz2000.** All credit for the base kernel (undervolting, kcal, the original OC entries, etc.) goes to him.
  - Source: <https://github.com/zbieracz2000/fuHKernel-NB1> (this repo keeps his history; his two commits are the base)
  - XDA thread: <https://xdaforums.com/t/4461821/>
- Based on Nokia's / HMD's MSM8998 Linux 4.4.153 kernel source (GPLv2).
- Real-OC fixes: TechNoobForSale, with the analysis and patches developed together with Claude (Anthropic).

I couldn't reach the original developer, so I'm publishing this as a fork with full credit. If zbieracz2000 wants these changes merged upstream, or wants anything changed here, he's very welcome to.

---

## Requirements

- **Nokia 8 (NB1)** with an **unlocked bootloader**.
- **Android 9 Pie, preferably stock Nokia firmware** (built and tested on stock 00WW_5_16A). Other Android versions are untested and most likely will not boot.
- Flashed to the **active boot slot** (normally `boot_a`).
- The CPU OC steps exist for **big-cluster speed bin 2**, which is what the test phone has. Check yours with `adb shell "su -c 'dmesg | grep \"perfcl speed bin\"'"`. Other bins boot with the regular tables (no 2457.6/2592). The GPU OC applies to all.

## What the boot image contains

The prebuilt `boot.img` in [Releases](../../releases) contains:

- the Real-OC kernel (this source),
- **OrangeFox Recovery** (the NB1 keeps recovery inside the boot image; flashing this image keeps OrangeFox),
- **Magisk root** (the ramdisk is already Magisk-patched). You may still need to **install the Magisk app** to manage root.

---

## What's different from stock fuHKernel

### 1. Real 770 / 850 MHz GPU (Adreno 540)

| | fuHKernel (requested → **measured**) | Real OC (requested → **measured**) |
|---|---|---|
| Top GPU level | 850 → **710 MHz** | 850 → **850 MHz** |
| 2nd level | 770 → **670 MHz** | 770 → **770 MHz** |

**Why it was fake:** the GPU clock is GPU PLL0's even output, which is PLL ÷ 2. fuHKernel programmed the PLL at 1340/1420 MHz for its "770/850" entries, so the GPU really ran at 670/710 MHz. sysfs and overlays still showed 770/850.

**Fix:** PLL at 1540/1700 MHz for 770/850, PLL limit raised, and a proper GPU voltage (CPR) corner for each new step. Each new step has its own voltage boost and ceiling, and every per-corner table is extended consistently.

**Result (3DMark, Sling Shot Extreme, GPU score):**

| GPU cap | GPU score | GT1 fps | GT2 fps |
|---|---|---|---|
| 710 MHz | 6295 | 39.21 | 21.02 |
| 770 MHz | 6495 | 39.24 | 22.06 |
| 850 MHz | **7091 (+12.6%)** | 41.78 | 24.43 |

Sling Shot Extreme offscreen: GPU score ~4400 (old average) → **5109**.

All levels (850, 770, 710, 596 … 27 MHz) are selectable in any kernel manager. At 850 MHz the GPU also votes for the top DDR bandwidth level.

### 2. Real 4-core 2457.6 / 2592 MHz big cluster

| | fuHKernel | Real OC |
|---|---|---|
| "2592 MHz" with >1 core busy | stays at **2361.6 MHz** | **2592 MHz on all 4 big cores** |
| Big-cluster steps above stock | 2457.6 / 2553.6 / 2592, single-core only, same voltage as 2361.6 | 2457.6 / 2592, 4-core, own voltage corners |

**Why it was fake:** the CPU frequencies are run by Qualcomm's OSM hardware table. fuHKernel's top entries were flagged for **one active core only**, and they shared the 2361.6 MHz voltage corner. With more than one core busy, the hardware simply stayed at 2361.6 MHz. Measured with the hardware clock counter: requested 2592 → **2364 MHz**.

**Fix:**
- 4-core OSM entries for 2457.6 and 2592 MHz on two new CPRh voltage corners (31 and 32).
- The new corners get +40 mV / +100 mV over the 2361.6 MHz corner (both open-loop and closed-loop targets).
- The big-rail regulator limit goes back to Nokia's stock 1136 mV. fuHKernel capped it at 956 mV, below what 2592 MHz needs.
- **All stock frequencies keep fuHKernel's exact undervolted voltages.** The new corners are designed so that Qualcomm's voltage interpolation for the stock steps is unchanged.

**Result (Insomniac Benchmark, which is calibrated around Nokia 8 CPU performance):**

| Big max | Single-core | Multi-core |
|---|---|---|
| 2361.6 MHz (stock) | 191 | 804 |
| 2457.6 MHz | 198 (+3.7%) | 820 (+2.0%) |
| 2592 MHz | **209 (+9.4%)** | 829 (+3.1%) |

Single-core scales almost 1:1 with clock, which is what a real overclock looks like. Multi-core gains less because the little cores are unchanged and the phone hits power and thermal limits sooner. Expect higher temperatures at the OC steps (about 74 °C vs mid-60s in sustained load).

### 3. Boots at stock clocks

The kernel **boots capped at stock maximums: big 2361.6 MHz, little 1900.8 MHz**. The overclocked steps appear in `scaling_available_frequencies` but are only used once you raise `scaling_max_freq` (e.g. in a kernel manager).

- If you use a kernel manager's "apply on boot", it will override this cap.
- The caps are module parameters: `/sys/module/qcom_cpufreq/parameters/boot_max_big` and `boot_max_little` (kHz, 0 = no cap).

### 4. Unchanged from fuHKernel

- Little cluster, including fuHKernel's 2035.2/2112 MHz steps. These were already real, but they run at the stock-top voltage corner.
- fuHKernel's undervolt at all stock CPU and GPU frequencies.
- kcal and everything else.

### Memory (DDR) – not overclockable

DDR already runs at its maximum, **1804.8 MHz**. That was measured under GPU load; the advertised "1866 MHz" is the LPDDR4X rating. The DDR clock is owned by Qualcomm's RPM firmware, and its frequency plan and training live in signed boot firmware (XBL/RPM). It can't be raised from the kernel.

---

## Install

1. **Back up both boot slots** (see [`nb1/nb1_backup_boot.sh`](nb1/nb1_backup_boot.sh), run as root). Keep the images on your PC.
2. Check your active slot: `adb shell getprop ro.boot.slot_suffix`
3. Flash:
   ```
   adb reboot bootloader
   fastboot flash boot_a fuhkernel-nb1-realoc-boot.img
   fastboot reboot
   ```
4. Check:
   ```
   adb shell "su -c 'uname -v; dmesg | grep capped; cat /sys/devices/system/cpu/cpu4/cpufreq/scaling_available_frequencies'"
   ```
   You should see two `boot max capped` lines and a list ending in `2457600 2592000`.

**Recovery:** if a boot fails several times, the NB1 bootloader automatically falls back to the other slot. To get back: `adb reboot bootloader`, flash your backup (or a known-good image) to `boot_a`, then run `fastboot --set-active=a`. To reach fastboot from a hang, hold Power + Vol Down until the screen goes black, then keep holding Vol Down.

> `fastboot boot <image>` (RAM boot) does **not** work for Android on this phone. It hangs at "Powered by Android" even with stock images.

## Verifying real clocks yourself

Kernel managers and overlays show the *requested* frequency. To see the real one, read the hardware clock counter (debugfs, root):

```
adb push nb1/nb1_live_measure.sh /data/local/tmp/
adb shell "su -c 'sh /data/local/tmp/nb1_live_measure.sh 30'"
```

Start a benchmark first. The script prints requested vs **measured** GPU, big and little clocks, GPU busy %, GPU rail voltage and DDR clock every second.

---

## Building

See [`nb1/BUILD.md`](nb1/BUILD.md).

## Repository layout

- Kernel source: Linux 4.4.153, fuHKernel base. Linux's original README is now `README.linux`.
- `nb1/`: build notes, the boot image tool, and the measurement and backup scripts used to develop this fork.
- The changes themselves are two commits on top of fuHKernel's history:
  - `msm8998: make the 770/850 MHz GPU overclock real`
  - `msm8998: real 4-core 2457.6/2592 MHz big-cluster OC, boot at stock caps`

## License

GPLv2, like the Linux kernel (see `COPYING`).

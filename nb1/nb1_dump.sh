#!/system/bin/sh
# Nokia 8 (NB1, MSM8998) read-only mapping dump.
# Run as root:  adb push nb1_dump.sh /data/local/tmp/ && adb shell su -c "sh /data/local/tmp/nb1_dump.sh"
# Writes ONLY to /sdcard/nb1-dump/. Changes no setting, no partition.
O=/sdcard/nb1-dump; mkdir -p $O; L=$O/dump.txt; : > $L
s(){ echo "=== $1" >> $L; shift; sh -c "$*" >> $L 2>&1; echo >> $L; }
cats(){ for f in "$@"; do [ -f "$f" ] && { echo "--- $f"; cat "$f" 2>&1; }; done; }

s "identity" 'uname -a; cat /proc/version; cat /proc/cmdline'
s "props" 'getprop | grep -Ei "ro.build|ro.product|bootloader|baseband|slot_suffix|ro.boot|kernel|treble|vndk"'
s "partitions" 'ls -l /dev/block/bootdevice/by-name/ /dev/block/platform/*/by-name/ /dev/block/platform/*/*/by-name/ 2>/dev/null | grep -Ei "boot|dtbo|vendor|system|abl|xbl|tz|rpm"'
s "soc" 'cats /sys/devices/soc0/soc_id /sys/devices/soc0/revision /sys/devices/soc0/hw_platform /sys/devices/soc0/platform_version /sys/devices/soc0/raw_id'
s "kernel config present" 'ls -l /proc/config.gz'

# ---- CPU ----
for p in /sys/devices/system/cpu/cpufreq/policy*; do
  s "cpufreq $p" "cd $p && for f in affected_cpus scaling_driver scaling_governor cpuinfo_min_freq cpuinfo_max_freq scaling_min_freq scaling_max_freq scaling_cur_freq cpuinfo_cur_freq scaling_available_frequencies; do echo \"\$f: \$(cat \$f 2>&1)\"; done; echo time_in_state:; cat stats/time_in_state 2>&1"
done
s "cpu online / msm_performance" 'cat /sys/devices/system/cpu/online; ls /sys/module/ | grep -Ei "msm_perf|cpu_boost|cpu_input|osm|cpr|thermal|core_ctl"'
s "OSM / CPR debugfs listing" 'ls -R /sys/kernel/debug/osm* /sys/kernel/debug/clk-cpu-osm* 2>&1 | head -200; ls /sys/kernel/debug/ | grep -Ei "osm|cpr|regulator|clk|kgsl"'
s "CPR3/CPRh regulators" 'for d in /sys/kernel/debug/cpr3-regulator/*; do echo "## $d"; find $d -type f | while read f; do echo "$f: $(cat $f 2>/dev/null | head -c 400)"; done; done 2>&1 | head -800'
s "voltage / UV control nodes" 'find /sys -maxdepth 6 \( -iname "*volt*" -o -iname "*UV_mV*" -o -iname "*vdd_levels*" \) 2>/dev/null | grep -Ei "cpu|gpu|kgsl|apc|gfx" | head -50'

# ---- GPU ----
K=/sys/class/kgsl/kgsl-3d0
s "kgsl" "cd $K && for f in gpu_model gpuclk max_gpuclk gpu_available_frequencies max_pwrlevel min_pwrlevel thermal_pwrlevel default_pwrlevel num_pwrlevels gpubusy gpu_busy_percentage force_clk_on idle_timer; do echo \"\$f: \$(cat \$f 2>&1)\"; done; echo devfreq:; cd devfreq 2>/dev/null && for f in governor available_frequencies cur_freq min_freq max_freq; do echo \"\$f: \$(cat \$f 2>&1)\"; done; cat trans_stat 2>&1 | head -30"

# ---- clocks ----
s "clk debugfs (cpu/gpu related)" 'ls /sys/kernel/debug/clk/ 2>&1 | grep -Ei "gfx|gpu|gpll|osm|pwrcl|perfcl|cbf|l3|apc|measure|debug" | head -100'
s "clk rates + measure" 'for d in /sys/kernel/debug/clk/*; do n=$(basename $d); case $n in *gfx3d*|*gpu_pll*|*gpucc*|*pwrcl*|*perfcl*|*cbf*|*osm*) echo "## $n"; for f in clk_rate rate clk_measure measure clk_enable_count clk_prepare_count clk_parent list_rates clk_print_regs fmax_rates; do [ -e $d/$f ] && echo "$f: $(cat $d/$f 2>&1 | tr "\n" " " | head -c 600)"; done;; esac; done 2>&1 | head -600'
s "measure nodes anywhere in clk debugfs" 'find /sys/kernel/debug/clk -iname "*measure*" 2>/dev/null | head -50'

# ---- regulators ----
s "regulator summary" 'cat /sys/kernel/debug/regulator/regulator_summary 2>&1 | head -150'

# ---- thermal (context only) ----
s "thermal zones" 'for z in /sys/class/thermal/thermal_zone*; do echo "$(cat $z/type 2>/dev/null) $(cat $z/temp 2>/dev/null)"; done'
s "thermal-engine / msm_thermal" 'ps -A | grep -Ei "thermal|perfd|perf-hal"; ls /vendor/etc/ | grep -i thermal; ls /sys/module/msm_thermal/parameters 2>&1'

# ---- kernel log ----
s "dmesg cpu/gpu/clk/cpr" 'dmesg | grep -Ei "osm|cpr|kgsl|gfx3d|gpucc|gpu_pll|clk-cpu|speed.?bin|fmax|overclock|oc " | head -300'

# ---- blobs for offline analysis ----
cp /sys/firmware/fdt $O/live.dtb 2>/dev/null
zcat /proc/config.gz > $O/kernel.config 2>/dev/null
dmesg > $O/dmesg.txt 2>/dev/null
cd /proc/device-tree && find . -name "*freq*" -o -name "*speed*bin*" -o -name "*corner*" -o -name "*pwrlevel*" 2>/dev/null | head -500 > $O/dt_interesting_paths.txt
tar -czf $O/device-tree.tgz -C /proc device-tree 2>/dev/null

ls -l $O
echo "Done. Pull with: adb pull /sdcard/nb1-dump"

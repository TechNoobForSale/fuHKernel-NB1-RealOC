#!/system/bin/sh
# Empirical "is the OC real?" test. TEMPORARY sysfs writes only (scaling_max_freq,
# KGSL max_pwrlevel are restored at the end and reset on reboot anyway). Run as root.
# CPU: same fixed busy-loop on one big core, capped at stock max vs at OC max.
# If the OC were real, the OC run is ~ (OC/stock) faster: 2592/2361 = 9.8% faster.
P=/sys/devices/system/cpu/cpufreq/policy4
OLDMAX=$(cat $P/scaling_max_freq); OLDGOV=$(cat $P/scaling_governor)
echo performance > $P/scaling_governor 2>/dev/null
for f in $(cat $P/scaling_available_frequencies | tr ' ' '\n' | sort -n | tail -3); do
  echo $f > $P/scaling_max_freq; sleep 1
  t0=$(date +%s%N); taskset 80 sh -c 'i=0; while [ $i -lt 3000000 ]; do i=$((i+1)); done'; t1=$(date +%s%N)
  echo "cap=$f  cur=$(cat $P/scaling_cur_freq) cpuinfo_cur=$(cat $P/cpuinfo_cur_freq 2>/dev/null)  loop_ms=$(( (t1-t0)/1000000 ))"
done
echo $OLDMAX > $P/scaling_max_freq; echo $OLDGOV > $P/scaling_governor
# GPU: list every measure node the kernel exposes for gfx3d
for m in $(find /sys/kernel/debug/clk -iname "*measure*" 2>/dev/null | grep -Ei "gfx|gpu"); do echo "$m: $(cat $m)"; done
echo "Run a GPU benchmark now and, while it runs, in a second shell:"
echo "  while true; do cat /sys/class/kgsl/kgsl-3d0/gpuclk /sys/class/kgsl/kgsl-3d0/gpubusy; sleep 1; done"

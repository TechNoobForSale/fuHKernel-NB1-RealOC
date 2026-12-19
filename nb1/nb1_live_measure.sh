#!/system/bin/sh
# Read-only live sampler. Start a GPU benchmark/game FIRST, then run this as root.
# Every second for 30 s: requested vs MEASURED clocks (GPU, big, little) and live rail voltages.
K=/sys/class/kgsl/kgsl-3d0; C=/sys/kernel/debug/clk; R=/sys/kernel/debug/cpr3-regulator
echo "t gpu_req gpu_meas busy% | big_req big_meas | little_req little_meas | gfx_mV | ddr_meas  (CPU rail voltage is not visible in HW closed-loop)"
N=${1:-30}; for t in $(seq 1 $N); do
  g=$(cat $K/gpuclk); gm=$(cat $C/gpucc_gfx3d_clk/measure 2>/dev/null)
  b=$(cat $K/gpu_busy_percentage 2>/dev/null | tr -d ' %')
  br=$(cat $C/perfcl_clk/rate); bm=$(cat $C/perfcl_clk/measure)
  lr=$(cat $C/pwrcl_clk/rate); lm=$(cat $C/pwrcl_clk/measure)
  dm=$(cat $C/bimc_clk/measure 2>/dev/null)
  gv=$(cat $R/gfx/thread0/gfx_corner/current_corner/last_volt 2>/dev/null)
  av1=$(cat $R/apc1/thread0/apc1_perfcl_corner/current_corner/last_volt 2>/dev/null)
  av0=$(cat $R/apc0/thread0/apc0_pwrcl_corner/current_corner/last_volt 2>/dev/null)
  echo "$t $g $gm $b $br $bm $lr $lm $gv ${dm:-0}" | awk '{printf "%s %d %d %s | %d %d | %d %d | %d | %.1f\n",$1,$2/1e6,$3/1e6,$4,$5/1e6,$6/1e6,$7/1e6,$8/1e6,$9/1e3,$10/1e6}'
  sleep 1
done
echo "--- OPP voltage table (debugfs) cpu0 and cpu7 top entries:"
for c in cpu0 cpu7; do for o in $(ls -d /sys/kernel/debug/opp/$c/opp:* 2>/dev/null | tail -6); do echo "$o target=$(cat $o/u_volt_target 2>/dev/null)"; done; done

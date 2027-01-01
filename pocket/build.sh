#!/bin/sh
# Pocket Go in Analogue's frame, with the Pocket's real pins, through Quartus. What comes out is the file the Pocket loads: quartus/work/pocket/bitstream.rbf_r
# Usage: sh pocket/build.sh                 (about a quarter of an hour; Quartus must be there: quartus/setup.sh)
#        PHASE=2525 sh pocket/build.sh      how much later the memory chip's clock comes, in picoseconds
cd "$(dirname "$0")/.." || exit 1
VOL=${POCKET_VOLUME:-pocket-quartus}; A=pocket/analogue; W=$PWD/quartus/work/pocket
sh pocket/fetch.sh || exit 1
[ -s verilog/Frame.topEntity/pocket_frame.v ] || sh verilog.sh Frame || exit 1
F=$A/src/fpga; rm -rf "$W"; mkdir -p "$W/core"; cp -R $F/apf "$W/"; cp $F/core/core_bridge_cmd.v pocket/core_top.v pocket/clocks.v pocket/tape.vh "$W/core/"; cp pocket/pocket.sdc "$W/core/core_constraints.sdc"; cp pocket/memory.tcl pocket/slowest.tcl "$W/"
[ -z "$PHASE" ] || sed -i.old "s/DRAM_PHASE = \"[0-9]* ps\"/DRAM_PHASE = \"$PHASE ps\"/" "$W/core/clocks.v"
for v in Core Frame; do python3 -I tools/for_quartus.py verilog/$v.topEntity "$W/game"; done
# the pins and what is said about them come from Analogue's project, the rest is ours
{ grep -E "^set_location_assignment|^set_instance_assignment .*(IO_STANDARD|CURRENT_STRENGTH|OUTPUT_TERMINATION|WEAK_PULL_UP)" $F/ap_core.qsf
  grep -E "name (FAMILY|DEVICE|TOP_LEVEL_ENTITY|MIN_CORE_JUNCTION_TEMP|MAX_CORE_JUNCTION_TEMP|TIMING_ANALYZER_MULTICORNER_ANALYSIS|STRATIXV_CONFIGURATION_SCHEME|CRC_ERROR_OPEN_DRAIN|ERROR_CHECK_FREQUENCY_DIVISOR|ENABLE_OCT_DONE|USE_CONFIGURATION_DEVICE|GENERATE_RBF_FILE|OPTIMIZATION_MODE|OUTPUT_IO_TIMING[A-Z_]*) " $F/ap_core.qsf
  echo 'set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files
set_global_assignment -name NUM_PARALLEL_PROCESSORS 1
set_global_assignment -name SEARCH_PATH core
set_global_assignment -name QIP_FILE apf/apf.qip
set_global_assignment -name SDC_FILE core/core_constraints.sdc
set_instance_assignment -name FAST_OUTPUT_ENABLE_REGISTER ON -to dram_dq[*]
set_instance_assignment -name FAST_INPUT_REGISTER ON -to dram_dq[*]'
  # the memory reader's clock and the memory chip's: always the same two lines (pocket/clocks.v)
  for k in 0:10:3 1:9:0; do l=${k#*:}; echo "set_location_assignment CLKCTRL_G${l%:*} -to \"core_top:ic|clocks:our_clocks|altera_pll:pll|outclk_wire[${k%%:*}]~CLKENA0\""
    echo "set_location_assignment PLLOUTPUTCOUNTER_X54_Y${l#*:}_N1 -to \"core_top:ic|clocks:our_clocks|altera_pll:pll|general[${k%%:*}].gpll~PLL_OUTPUT_COUNTER\""; done
  for p in 'dram_a[*]' 'dram_ba[*]' dram_ras_n dram_cas_n dram_we_n 'dram_dq[*]'; do echo "set_instance_assignment -name FAST_OUTPUT_REGISTER ON -to $p"; done
  # the game's two memory chips share their wires, but not their pins, and those lie far apart: each pin gets a copy of the register in its own cell
  for k in 0 1; do for p in "a[*]" "dq[*]" adv_n ce0_n ce1_n oe_n we_n; do echo "set_instance_assignment -name FAST_OUTPUT_REGISTER ON -to cram${k}_$p"; done; echo "set_instance_assignment -name FAST_OUTPUT_ENABLE_REGISTER ON -to cram${k}_dq[*]"; done
  for f in core/core_top.v core/core_bridge_cmd.v core/clocks.v; do echo "set_global_assignment -name VERILOG_FILE $f"; done
  for f in "$W"/game/*.v; do echo "set_global_assignment -name VERILOG_FILE game/$(basename "$f")"; done; } > "$W/ap_core.qsf"
# Analogue's timing file already reads ours: naming it twice would count it twice
sed -i.old '/SDC_FILE core/d' "$W/ap_core.qsf"; echo 'PROJECT_REVISION = "ap_core"' > "$W/ap_core.qpf"; cd "$W" || exit 1
q() { docker run --rm --init --network none --platform linux/amd64 -v "$VOL":/opt/altera -v "$PWD":/work pocket-quartus-base "$@"; }
n=1; while :; do                                               # the first step is known to freeze now and then under Rosetta: a time limit, and up to 3 tries
  echo "step 1 of 4, reading the circuit (try $n)"; q timeout "${MAP_LIMIT:-2400}" quartus_map --parallel=1 ap_core > map.log 2>&1; r=$?
  [ $r = 0 ] && break; [ $r = 124 ] && [ $n -lt 3 ] && { n=$((n+1)); continue; }
  echo "step 1 failed ($r)"; grep -E "^Error" map.log | head; tail -3 map.log; exit 1; done
echo "step 2 of 4, placing it on the chip"; q quartus_fit ap_core > fit.log 2>&1 || { echo "step 2 failed:"; grep -E "^Error" fit.log | head; exit 1; }
echo "step 3 of 4, measuring its speed";    q quartus_sta ap_core > sta.log 2>&1 || { grep -E "^Error" sta.log | head; exit 1; }
q quartus_sta -t memory.tcl > memory.log 2>&1; grep -E "^MEMORY" memory.log | cut -c8-
q quartus_sta -t slowest.tcl > slowest.log 2>&1; grep -q "^SPARE" slowest.log || echo "NOT GOOD: what time each part has to spare was not measured"
echo "step 4 of 4, writing the file for the Pocket"; q quartus_asm ap_core > asm.log 2>&1 || { grep -E "^Error" asm.log | head; exit 1; }
grep -E "Logic utilization|Total registers|Total RAM Blocks|Total DSP Blocks|Total PLLs|Total pins" output_files/ap_core.fit.summary
awk -F';' '/Summary +;$/{t=$2} NF==5 && $3+0<0 && $2 !~ /Clock/ {split(t,w," "); print "NOT GOOD: " w[1] " chip at " w[3] ", " tolower(w[5]) " of" $2 "is short by" $3 "ns"; b=1} END{if(!b) print "no signal too late or too early, on a slow or a fast chip, at 0 and 85 degrees"}' output_files/ap_core.sta.rpt
{ grep -qE 'outclk_wire\[0\] .*GCLK10 ' output_files/ap_core.fit.rpt && grep -qE 'outclk_wire\[1\] .*GCLK9 ' output_files/ap_core.fit.rpt; } || echo "NOT GOOD: the memory's clocks do not run over their two lines"
grep -hE "^Warning.*(Ignored|unconstrained|332060|332174)" sta.log | sort -u | head
python3 ../../../tools/contents.py .
# the Pocket wants the bits of every byte the other way round
python3 -I -c "import sys; t=bytes(int(f'{i:08b}'[::-1],2) for i in range(256)); open('bitstream.rbf_r','wb').write(open('output_files/ap_core.rbf','rb').read().translate(t))" && ls -la bitstream.rbf_r | awk '{print $5, "bytes:", $9}' && python3 ../../../tools/room.py

#!/bin/sh
# The core in Analogue's frame, in a simulator that plays the Pocket: it hands over the file, holds Y and looks at the picture (test/tb_frame.v).
# Usage: sh pocket/simulate.sh folder [settings for the bench]      for example -GSPOIL=1; PHASE: how much later the memory chip's clock comes, in picoseconds
cd "$(dirname "$0")/.." || exit 1; sh pocket/fetch.sh || exit 1; D=$1; shift; A=pocket/analogue/src/fpga; P=$(sed -n 's/.*DRAM_PHASE = "\([0-9]*\) ps".*/\1/p' pocket/clocks.v); mkdir -p "$D"
verilator --binary --timing -Wno-fatal -Wno-WIDTH -O3 --x-assign fast -CFLAGS "-O3 -march=native" "+define+PHASE=${PHASE:-$P}" -Ipocket --top-module tb_frame "$@" --Mdir "$D/sim" \
  test/tb_frame.v test/clocks_model.v test/sdram_model.v pocket/core_top.v $A/core/core_bridge_cmd.v $A/apf/common.v ${GAME:-verilog/Frame.topEntity/*.v verilog/Core.topEntity/*.v} > "$D/sim.log" 2>&1 || { grep -A3 "%Error" "$D/sim.log" | head -20; exit 1; }
"$D/sim/Vtb_frame" "+out=$D/frame.raw" $ARGS

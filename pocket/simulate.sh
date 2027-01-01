#!/bin/sh
# The core in Analogue's frame, in a simulator that plays the Pocket: it hands over the file, holds Y and looks at the picture (test/tb_frame.v).
# Everything that the game tells the screen on the way goes into the folder too (told.txt), for tools/frame.py. V=folder: the Verilog from there
# Usage: sh pocket/simulate.sh folder [settings for the bench]      for example -GSPOIL=1; PHASE: how much later the memory chip's clock comes, in picoseconds; THREADS: on how many of this Mac's cores; ARGS: +script=file, what the player does
cd "$(dirname "$0")/.." || exit 1; sh pocket/fetch.sh || exit 1; D=$1; shift; A=pocket/analogue/src/fpga; P=$(sed -n 's/.*DRAM_PHASE = "\([0-9]*\) ps".*/\1/p' pocket/clocks.v); mkdir -p "$D"
# where the core and its screen are inside the Verilog: the bench listens there to what the game tells the screen
G=${V:-verilog}; C=$(sed -n 's/^ *pocket_core \(pocket_core_[A-Za-z0-9_]*\)$/\1/p' "$G/Frame.topEntity/pocket_frame.v"); S=$(sed -n 's/^ *Core_topEntity_theScreen \(Core_topEntity_theScreen_[A-Za-z0-9_]*\)$/\1/p' "$G/Core.topEntity/pocket_core.v")
[ -n "$C" ] && [ -n "$S" ] || { echo "the screen was not found in the Verilog"; exit 1; }
verilator --binary --timing -Wno-fatal -Wno-WIDTH -O3 --x-assign fast -CFLAGS "-O3 -march=native" "+define+PHASE=${PHASE:-$P}" "+define+CORE=dut.game.$C" "+define+SCREEN=dut.game.$C.$S" -Ipocket --threads "${THREADS:-1}" --top-module tb_frame "$@" --Mdir "$D/sim" \
  test/tb_frame.v test/clocks_model.v test/sdram_model.v test/maze_model.v pocket/core_top.v $A/core/core_bridge_cmd.v $A/apf/common.v ${GAME:-$G/Frame.topEntity/*.v $G/Core.topEntity/*.v} > "$D/sim.log" 2>&1 || { grep -A3 "%Error" "$D/sim.log" | head -20; exit 1; }
"$D/sim/Vtb_frame" "+out=$D/frame.raw" "+told=$D/told.txt" $ARGS

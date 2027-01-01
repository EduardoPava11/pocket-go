#!/bin/sh
# The game's circuit (machine, rules, the network's ear, the wires of its two memory chips) against its model: sh tools/maze.sh     V=folder sh tools/maze.sh: with the Verilog from there     sh tools/maze.sh quick: without KataGo
# Made-up players press the Pocket's buttons. After each one the screen, the corners and every word of the maze's memory and of the thoughts' must be the same. In the last two games KataGo itself answers, and every board
# that the circuit hands to it must be exactly KataGo's own picture of that board.
cd "$(dirname "$0")/.." || exit 1
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
verilator --cc --exe --build -j 6 -Wno-fatal -O3 --x-assign fast --x-initial fast -CFLAGS "-O3 -march=native" -MAKEFLAGS "OPT_FAST=-O3" --top-module console --Mdir "$T/v" "${V:-verilog}"/Console.topEntity/*.v "$PWD/test/console.cpp" -o out > "$T/log" 2>&1 || { grep -A3 "rror" "$T/log" | head -30; exit 1; }
for k in 200 220 240 260; do node tools/maze.mjs "$T/v/out" $k 6 100 > "$T/$k" 2>&1 & done; [ "$1" = quick ] && K= || { K="300 305"; for k in $K; do node tools/maze.mjs "$T/v/out" $k 1 60 0 network > "$T/$k" 2>&1 & done; }; wait
bad=0; for k in 200 220 240 260 $K; do if tail -1 "$T/$k" | grep -q "PASS$"; then echo "players from $k: as the model"; else bad=1; tail -5 "$T/$k"; fi; done
[ $bad = 0 ] && echo PASS || { echo FAIL; exit 1; }

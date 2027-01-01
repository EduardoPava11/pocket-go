#!/bin/sh
# The game's circuit (machine, rules, the network's ear, the maze's memory chip) against its model: sh tools/maze.sh
# Made-up players press the Pocket's buttons. After each one the screen, the corners and every word of the maze's memory must be the same. In the last two games KataGo itself answers, and every board
# that the circuit hands to it must be exactly KataGo's own picture of that board.
cd "$(dirname "$0")/.." || exit 1
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
verilator --cc --exe --build -j 6 -Wno-fatal -O3 --x-assign fast --x-initial fast -CFLAGS "-O3 -march=native" -MAKEFLAGS "OPT_FAST=-O3" --top-module console --Mdir "$T/v" verilog/Console.topEntity/*.v "$PWD/test/console.cpp" -o out > "$T/log" 2>&1 || { grep -A3 "rror" "$T/log" | head -30; exit 1; }
for k in 200 220 240 260; do node tools/maze.mjs "$T/v/out" $k 6 100 > "$T/$k" 2>&1 & done; node tools/maze.mjs "$T/v/out" 300 2 50 0 network > "$T/300" 2>&1 & wait
bad=0; for k in 200 220 240 260 300; do if tail -1 "$T/$k" | grep -q "PASS$"; then echo "players from $k: as the model"; else bad=1; tail -5 "$T/$k"; fi; done
[ $bad = 0 ] && echo PASS || { echo FAIL; exit 1; }

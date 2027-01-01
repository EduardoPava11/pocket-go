#!/bin/sh
# Play the full 19 x 19 game on this Mac, with the Pocket's screen and buttons: sh pocket.sh     (it opens in your browser; Ctrl C ends it)
# The game's circuit and the screen's run as they are, and the two memory chips of the game are as strict as the real ones. The network's numbers come from the same whole number arithmetic, worked out by this
# Mac's graphics chip, because the network circuit itself needs a minute a look here. Both give the same numbers: sh check.sh all
cd "$(dirname "$0")" || exit 1
G=dist-game; V=${V:-verilog}; C=$V/Console.topEntity; D=$V/Screens.topEntity
[ -s $C/console.v ] || sh verilog.sh Console || exit 1; [ -s $D/screens.v ] || sh verilog.sh Screens || exit 1
new=$(find $C $D game/pocket.cpp game/chip.h -newer $G/pocket 2>/dev/null | head -1)
if [ ! -x $G/pocket ] || [ -n "$new" ]; then echo "Building the simulator, once"; T=$(mktemp -d); R=$(verilator --getenv VERILATOR_ROOT)
  v() { verilator --cc --build -j 6 -Wno-fatal -O3 --x-assign fast --x-initial fast -CFLAGS "-O3 -march=native" -MAKEFLAGS "OPT_FAST=-O3" --top-module $1 --Mdir "$T/$1" $2/*.v > "$T/$1.log" 2>&1 || { grep -A3 "rror" "$T/$1.log" | head -20; exit 1; }; }
  v console $C & v screens $D & wait
  c++ -std=c++17 -O3 -march=native -I"$T/console" -I"$T/screens" -Igame -I"$R/include" -I"$R/include/vltstd" game/pocket.cpp "$T"/console/libVconsole.a "$T"/screens/libVscreens.a "$T"/console/libverilated.a -lpthread -o "$T/pocket" || exit 1
  mkdir -p $G && cp "$T/pocket" $G/new && mv -f $G/new $G/pocket; fi
[ "$1" = build ] || exec python3 game/pocket.py "${PORT:-8782}" ${1---open}

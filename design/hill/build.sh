#!/bin/sh
# The page to walk on the map of the game: sh design/hill/build.sh, then sh design/hill/build.sh open. What you see there is painted by the Verilog of the two screen circuits, in your browser.
cd "$(dirname "$0")/../.." || exit 1
O=dist-hill; H=verilog/Hill.topEntity; D=verilog/Display.topEntity
if [ "$1" = open ]; then (sleep 1; open "http://127.0.0.1:${PORT:-8784}/") & exec python3 -m http.server "${PORT:-8784}" --bind 127.0.0.1 --directory $O; fi
join() { cat $O/circuits.js design/hill/painter.js > $O/painter.js; }
# one file for the game's own scripts: the little server above drops connections when a page asks for many files at once
mkdir -p $O; cp design/hill/index.html $O/; for f in forks game cells hill session options; do cat design/forks/$f.js; echo; done > $O/game.js; rm -f $O/forks.js $O/cells.js $O/hill.js $O/session.js $O/options.js
[ -s $H/hill.v ] && [ $H/hill.v -nt src/Hill.hs ] || sh verilog.sh Hill || exit 1
[ -s $D/display.v ] && [ -z "$(find src/Display.hs src/Sides.hs src/Field.hs src/Letters.hs src/Influence.hs -newer $D/display.v)" ] || sh verilog.sh Display || exit 1
new=$(find "$H" "$D" design/hill/circuits.cpp test/hill.h -newer $O/circuits.wasm 2>/dev/null | head -1); [ -s $O/circuits.wasm ] && [ -z "$new" ] && { join; exit 0; }
T=$(mktemp -d); R=$(verilator --getenv VERILATOR_ROOT); mkdir "$T/o"
for m in "hill $H" "display $D"; do verilator --cc -Wno-fatal -O3 --x-assign fast --x-initial fast --top-module "${m%% *}" --Mdir "$T/${m%% *}" "${m#* }"/*.v > "$T/log" 2>&1 || { tail "$T/log"; exit 1; }; done
F="-O3 -fno-exceptions -I$T/hill -I$T/display -I$R/include -I$R/include/vltstd -DVERILATOR=1 -DVM_COVERAGE=0 -DVM_SC=0 -DVM_TRACE=0 -DVL_IGNORE_UNKNOWN_ARCH"
for f in design/hill/circuits.cpp "$T"/hill/*.cpp "$T"/display/*.cpp "$R/include/verilated.cpp" "$R/include/verilated_threads.cpp"; do emcc -std=c++17 $F -c "$f" -o "$T/o/$(basename "$f" .cpp).o" & done; emcc -O3 -c design/hill/alone.c -o "$T/o/alone.o" & wait
emcc -O3 -fno-exceptions "$T"/o/*.o -o $O/circuits.js -sMODULARIZE -sEXPORT_NAME=makeCircuits -sENVIRONMENT=web,worker,node -sALLOW_MEMORY_GROWTH -sEXPORTED_RUNTIME_METHODS=HEAPU32 > "$T/log" 2>&1 || { tail "$T/log"; exit 1; }
join; ls -la $O | awk 'NR>1 && $5>300 {print $5, $9}'

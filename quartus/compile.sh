#!/bin/sh
# Runs a circuit through Quartus for the Pocket's own chip and says how fast it can go and what it takes.
# Usage: sh compile.sh                  the whole 19 x 19 core: game, rules, screen, network and memory reader
#        sh compile.sh pocket_system    the network and the memory reader alone
#        sh compile.sh conv3x3          the machine with the multipliers alone
#        sh compile.sh quick3x3         the one for twice the clock, not in the game yet
cd "$(dirname "$0")" || exit 1
VOL=${POCKET_VOLUME:-pocket-quartus}
N=${1:-pocket_core}; V=; for f in ../verilog/*/"$N".v; do [ -f "$f" ] && V=$(dirname "$f") && break; done
[ -n "$V" ] || { echo "No Verilog for $N."; exit 1; }
# Every run gets a folder of its own, made fresh: work/<circuit>. The list of Verilog files is written here, so it is never out of date.
W="$PWD/work/$N"; mkdir -p "$W" && rm -rf "$W"/*.v "$W/db" "$W/incremental_db" "$W/output_files" && python3 -I ../tools/for_quartus.py "$V" "$W" && cp "$N".q* "$N.sdc" "$W" && cd "$W" || exit 1
{ echo; for f in *.v; do echo "set_global_assignment -name VERILOG_FILE $f"; done; } >> "$N.qsf"
q() { docker run --rm --init --network none --platform linux/amd64 -v "$VOL":/opt/altera -v "$PWD":/work pocket-quartus-base "$@"; }
# The first step is known to freeze now and then under Rosetta: one processor, a time limit, and up to 3 tries. The big circuits get more time.
case $N in pocket_*) L=2400;; *) L=600;; esac; case $N in quick*) H=148.5;; *) H=74.25;; esac
n=1; while :; do
  echo "step 1 of 3, reading the circuit (try $n)"; q timeout "${MAP_LIMIT:-$L}" quartus_map --parallel=1 "$N" > "$N.map.log" 2>&1; r=$?
  [ $r = 0 ] && break; [ $r = 137 ] && echo "Docker ran out of memory"; [ $r = 124 ] && [ $n -lt 3 ] && { n=$((n+1)); continue; }
  echo "step 1 failed ($r)"; grep -E "^Error" "$N.map.log" | head; tail -3 "$N.map.log"; exit 1; done
grep -hE "Logic utilization|Total registers|Total block memory|Total DSP|Total RAM" "output_files/$N.map.summary"      # what it asks for, whether or not it fits
echo "step 2 of 3, placing it on the chip";  q quartus_fit "$N" > "$N.fit.log" 2>&1 || { echo "step 2 failed ($?; 137 would mean out of memory):"; grep -E "^Error" "$N.fit.log" | head; exit 1; }
echo "step 3 of 3, measuring its speed";     q quartus_sta "$N" > "$N.sta.log" 2>&1 || { grep -E "^Error" "$N.sta.log" | head; exit 1; }
grep -E "Logic utilization|Total registers|Total RAM Blocks|Total DSP Blocks" "output_files/$N.fit.summary"
awk -F';' -v h=$H '/MHz/ && $4 ~ /clk/{gsub(/ /,""); n=($4 ~ /fast/) ? 111.375 : h; f=$2; sub(/MHz/,"",f); print $4 " can run at " f " MHz, needs " n ": " (f+0>=n ? "FAST ENOUGH" : "TOO SLOW")}' "output_files/$N.sta.rpt" | sort -u
# The top speed says nothing about signals that come too early, or about a chip that is cold: any slack below zero, in any of the four cases, is a fault.
awk -F';' '/Summary +;$/{t=$2} /^; clk/ && NF==5 && $3+0<0{n=split(t,w," "); print "NOT GOOD: " w[1] " chip at " w[3] ", " tolower(w[5]) " of" $2 "is short by" $3 "ns"; b=1} END{if(!b) print "no signal too late or too early, on a slow or a fast chip, at 0 and 85 degrees"}' "output_files/$N.sta.rpt"

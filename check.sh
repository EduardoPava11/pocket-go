#!/bin/sh
# Everything on real KataGo numbers, on the 19 x 19 board. Every number the circuits write must match exactly, every planted fault must be caught.
# Run: sh check.sh          (about five minutes)
#      sh check.sh all      (also three real boards through rules and network together, the game and the network wired together, the whole core in one circuit, two whole games with the buttons, and the core in Analogue's frame: about 20 minutes)
# The numbers come first, from tools/katago.py tape test/data19 and tools/rules.py.
cd "$(dirname "$0")" || exit 1
T=$(mktemp -d); N=verilog/Net.topEntity; Y=verilog/System.topEntity; K=verilog/Core.topEntity; U=verilog/Umpire.topEntity; D=test/data19
cabal build all -j -v0 2> "$T/build.log" || { grep -A12 error "$T/build.log"; exit 1; }
# Haskell to Verilog. The frame with the whole core first and alone, because it also makes every circuit inside it, in the same folders. Then the rest, side by side
sh verilog.sh Frame || exit 1; sh verilog.sh Both & ( sh verilog.sh Levels; sh verilog.sh Screen ) & wait
# name, word that must come out, test bench, folder with the Verilog, then settings for the test bench
sim() { n=$1; want=$2; tb=$3; v=$4; shift 4; case $tb in tb_system|tb_stop) x=test/sdram_model.v;; tb_net|tb_both) x=test/pictures_model.v;; *) x=;; esac
  verilator --binary --timing -Wno-fatal -O3 --x-assign fast "$@" --top-module "$tb" --Mdir "$T/$n" "test/$tb.v" $x "$v"/*.v > "$T/$n.log" 2>&1
  r=$("$T/$n/V$tb" $A 2>&1 | grep -E "in Verilog[:,]|^PASS|^FAIL" | tr '\n' ' ')
  case "$r" in *"$want"*) echo "ok   $n: $r";; *) echo "BAD  $n, wanted $want: $r"; touch "$T/bad";; esac; }
fault() { mkdir -p "$T/f_$1"; cp "$2"/*.v "$T/f_$1/"; f="$T/f_$1/$3"; sed "$4" "$2/$3" > "$f"; cmp -s "$2/$3" "$f" && { echo "BAD  fault $1 was not planted"; touch "$T/bad"; }; }
parts() { yosys -q -p "read_verilog $2/*.v; synth_intel_alm -family cyclonev -top $1; tee -o $T/$1.stat stat" > "$T/$1.ylog" 2>&1
  awk -v n="$1" '/MISTRAL_ALUT/{a+=$1} /MISTRAL_FF/{f+=$1} /MISTRAL_M10K/{m+=$1} /MISTRAL_MLAB/{l+=$1} /MISTRAL_MUL9/{d+=$1} /MISTRAL_MUL[12]/{e+=$1} END{printf "parts of %s: %d of 198 small multipliers and %d large, %d of 36,960 logic cells, %d of 73,920 registers, %d of 308 memory blocks, %d small memories\n",n,d,e,a,f,m,l; exit d+3*e>198 || m>308 || d==0}' "$T/$1.stat" || { echo "BAD  $1 does not fit"; touch "$T/bad"; }; }
fault board_edge $N net.v "s/\[11:7\] != 5'd18/[11:7] != 5'd17/"; fault rounding $N net.v "s/'sd131072/'sd131071/"; fault short_refresh $Y pocket_system.v "s/15'd11/15'd9/g"
fault crowded_rooms $N net.v "s/< 9'd4)/< 9'd5)/"              # a fifth channel is asked for while four are still waiting: it overwrites one
fault swapped_pair $Y pocket_system.v "s/? (c\$h_app_arg\[15 : 0\])/? (c\$h_app_arg[31 : 16])/"      # of every two numbers the first is stored twice
fault running_sum $N net.v "s/= o_0 + w_1/= o_0 - w_1/"
# the chip promises nothing about a small memory in the tick right after a writing: here that tick gives wrong numbers, and everything must still be right
hard() { python3 -I tools/harsh.py "$1" "$T/hard_$2" | grep -q "^[1-9]" || { echo "BAD  no small memories found in $1"; touch "$T/bad"; }; }
hard $U rules; hard $Y system; [ "$1" = all ] && hard verilog/Both.topEntity both
fault fresh "$T/hard_rules" umpire.v "s/pause <= (c.*;/pause <= 1'b0;/"      # the rules no longer stand still after a writing
lines() { wc -l < "$1" | tr -d ' '; }
fault ko $U umpire.v "s/((~ kin) \& /((1'b1) \& /"; fault ladder $U umpire.v "s/> 15'd25000/> 15'd8/"; fault few $U umpire.v "s/> 15'd25000/> 15'd5/"      # the last is no fault: KataGo's limit of tries, made small, to see it give up
fault given $U umpire.v "s/\(s_2\[[0-9]*:[0-9]*\]\) >= 4'd5/\1 >= 4'd6/"; fault two_kos $U umpire.v "s/> 3'd2) ? {6'd/>= 3'd0) ? {6'd/"
{ F=$(cat $K/*.v | shasum | cut -c1-40); [ "$(head -1 dist-game/parts 2>/dev/null)" = "$F" ] || { parts pocket_core $K > "$T/count"; grep -q BAD "$T/count" || { echo "$F"; cat "$T/count"; } > "$T/parts"; [ -s "$T/parts" ] && mkdir -p dist-game && mv "$T/parts" dist-game/parts || cat "$T/count"; }; tail -n +2 dist-game/parts 2>/dev/null; } &   # counted once for each Verilog: two minutes
# the rules, a line at a time
rules() { A="+file=$1" sim "$2" "$3" tb_umpire "$4" "-GSTEPS=$(lines "$1")"; }
rules $D/umpire.hex rules PASS "$T/hard_rules" & rules $D/kos.hex two_kos PASS "$T/hard_rules" & rules $D/given.hex stones_given PASS "$T/hard_rules" & rules $D/given.hex fault_fresh FAIL "$T/f_fresh" & rules $D/few.hex gives_up PASS "$T/f_few" &
rules $D/given.hex fault_given FAIL "$T/f_given" & rules $D/umpire.hex fault_ko FAIL "$T/f_ko" & rules $D/umpire.hex fault_ladder FAIL "$T/f_ladder" & rules $D/kos.hex fault_two_kos FAIL "$T/f_two_kos" &
# the network: a whole look with the real memory chip's timing, then its first layers with slow and dawdling memories
[ "$1" = all ] && sim rules_and_network PASS tb_both "$T/hard_both" "-GSTEPS=$(lines $D/both.hex)" &
sim every_number_of_a_look PASS tb_system "$T/hard_system" & sim stopped_at_any_moment PASS tb_stop $K & sim slow_tape PASS tb_net $N -GRATE=100 -GSTOP=1200000 & sim slow_pictures PASS tb_net $N -GLAZY=3000 -GSTOP=1200000 &
sim fault_board_edge FAIL tb_net "$T/f_board_edge" -GSTOP=300000 & sim fault_rounding FAIL tb_net "$T/f_rounding" -GSTOP=1200000 & sim fault_crowded_rooms FAIL tb_net "$T/f_crowded_rooms" -GSTOP=600000 &
sim fault_short_refresh FAIL tb_system "$T/f_short_refresh" -GSTOP=100000 & sim fault_swapped_pair FAIL tb_system "$T/f_swapped_pair" -GSTOP=600000 & sim fault_running_sum FAIL tb_net "$T/f_running_sum" -GSTOP=300000 &
fault levels verilog/Levels.topEntity levels.v "s/6'd48/6'd32/"; sim levels PASS tb_levels verilog/Levels.topEntity & sim fault_levels FAIL tb_levels "$T/f_levels" &
# the smaller screens: random boards drawn by the circuit, then read back out of the picture
screens() { for z in 160:144: 320:288:+define+BIG; do w=${z%%:*}; h=${z#*:}; d=${h#*:}; h=${h%%:*}; v=verilog/Screen.small160; [ $w = 320 ] && v=verilog/Screen.large320
    verilator --binary --timing -Wno-fatal -O3 $d -GW=$w -GH=$h "-GOUT=\"$T/s$w.pgm\"" --top-module tb_screen --Mdir "$T/screen$w" test/tb_screen.v $v/*.v > "$T/screen$w.log" 2>&1; done
  for k in 1 2 3; do python3 tools/screen.py random $k; for w in 160 320; do "$T/screen$w/Vtb_screen" > /dev/null; r=$(python3 tools/screen.py read "$T/s$w.pgm"); case "$r" in PASS*) echo "ok   screen: $r";; *) echo "BAD  screen: $r"; touch "$T/bad";; esac; done; done; }
# the full game: a made-up player presses the Pocket's buttons, every board and every picture is read back
export PYTHONDONTWRITEBYTECODE=1
full() { n=$1; want=$2; shift 2; r=$(python3 tools/console.py "$@" 2>&1 | tail -6 | tr '\n' ' '); case "$r" in *PASS*) g=PASS;; *) g=FAIL;; esac
  [ $g = $want ] && echo "ok   $n: $(echo "$r" | cut -c1-230)" || { echo "BAD  $n, wanted $want: $r"; touch "$T/bad"; }; }
harness() { d=$1; o=$2; src=$3; a=$4; b=$5; va=$6; vb=$7; mkdir -p "$d"; R=$(verilator --getenv VERILATOR_ROOT)      # two circuits and the C++ that joins them
  for z in "$a:$va" "$b:$vb"; do verilator --cc --build -j 3 -Wno-fatal -O3 --x-assign fast --x-initial fast -CFLAGS "-O3 -march=native" -MAKEFLAGS "OPT_FAST=-O3" --top-module ${z%%:*} --Mdir "$d/${z%%:*}" "${z#*:}"/*.v > "$d/${z%%:*}.log" 2>&1; done
  c++ -std=c++17 -O3 -march=native -I"$d/$a" -I"$d/$b" -I"$R/include" -I"$R/include/vltstd" $src "$d/$a/libV$a.a" "$d/$b/libV$b.a" "$d/$a/libverilated.a" -lpthread -o "$o" || touch "$T/bad"; }
G=verilog/Console.topEntity; S=verilog/Display.topEntity
fault land $G console.v "s/> 16'sd256/> 16'sd2560/"; fault walk $G console.v "s/c_8\[462:454\] - 9'd1/c_8[462:454] - 9'd2/"
fault count $G console.v "s/assign under = isB | isW;/assign under = 1'b0;/"; fault late $G console.v "s/assign p_4 = c_8\[395:386\]/assign p_4 = c_8[385:376]/"; fault full $G console.v "/isOver'/s/(c_8\[[0-9:]*\] == 9'd511)/1'b0/"
edge() { n=$1; want=$2; r=$(python3 tools/edges.py "$3" 2>&1 | tail -3 | tr '\n' ' '); case "$r" in *PASS*) g=PASS;; *) g=FAIL;; esac; [ $g = $want ] && echo "ok   $n: $(echo "$r" | cut -c1-200)" || { echo "BAD  $n, wanted $want: $r"; touch "$T/bad"; }; }
# the whole core in one circuit, from the memory chip's pins to the pixels, with rubbish in its memory when it is switched on: Y held, and the five moves must be the network's
core() { n=$1; want=$2; v=$3; verilator --binary --timing -Wno-fatal -O3 --x-assign fast --x-initial unique -CFLAGS "-O3 -march=native" --top-module tb_core --Mdir "$T/$n" test/tb_core.v test/sdram_model.v "$v"/*.v > "$T/$n.log" 2>&1
  "$T/$n/Vtb_core" +verilator+rand+reset+2 +verilator+seed+7 +out="$T/$n.raw" > "$T/$n.txt" 2>&1; r=$( { grep "Core in" "$T/$n.txt"; python3 tools/core.py "$T/$n.raw"; } 2>&1 | tail -4 | tr '\n' ' '); case "$r" in *"SUM FAIL"*) g=FAIL;; *" 0 rules broken"*PASS*) g=PASS;; *) g=FAIL;; esac
  [ $g = $want ] && echo "ok   $n: $r" || { echo "BAD  $n, wanted $want: $r"; touch "$T/bad"; }; }
{ sh pocket.sh build; edge late_press PASS late & edge full_list PASS full & full full_game_1 PASS 24 5 & full full_game_2 PASS 30 1 & [ "$1" = all ] && full whole_game PASS record 20 & [ "$1" = all ] && full runaway_game PASS record test/data19/runaway.json & wait; } &
[ "$1" = all ] && { harness "$T/h_count" "$T/p_count" game/pocket.cpp console display "$T/f_count" $S; POCKET="$T/p_count" full fault_count FAIL record test/data19/runaway.json; } &
{ harness "$T/h_land" "$T/p_land" game/pocket.cpp console display "$T/f_land" $S; POCKET="$T/p_land" full fault_land FAIL 14 1; } &
{ harness "$T/h_walk" "$T/p_walk" game/pocket.cpp console display "$T/f_walk" $S; POCKET="$T/p_walk" full fault_walk FAIL 14 1; } &
{ harness "$T/h_late" "$T/p_late" game/pocket.cpp console display "$T/f_late" $S; POCKET="$T/p_late" edge fault_late FAIL late; } &
{ harness "$T/h_full" "$T/p_full" game/pocket.cpp console display "$T/f_full" $S; POCKET="$T/p_full" edge fault_full FAIL full; } &
{ yosys -q -p "read_verilog verilog/Core.topEntity/*.v; hierarchy -top pocket_core; proc; flatten; opt_clean; tee -o $T/loops scc" > "$T/loops.log" 2>&1; if grep -q "Found 0 SCCs\.$" "$T/loops"; then echo "ok   no wire in the whole core runs in a circle"; else echo "BAD  wires that run in a circle: $(tail -1 "$T/loops")"; touch "$T/bad"; fi; } &
[ "$1" = all ] && python3 -I tools/for_quartus.py verilog/Core.topEntity "$T/ready" > /dev/null && hard "$T/ready" core && core whole_core PASS "$T/hard_core" &      # exactly the files Quartus gets, on harsh memories
[ "$1" = all ] && { harness "$T/h_join" "$T/joined" test/joined.cpp console net $G verilog/Net.topEntity; "$T/joined" > "$T/joined.out" 2> /dev/null; full game_and_network_joined PASS joined "$T/joined.out"; } &
# the same in Analogue's frame, with the test playing the Pocket: the file comes through the bridge, the memory chip hangs on slow wires (pocket/simulate.sh)
frame() { n=$1; read=$2; shift 2; sh pocket/simulate.sh "$T/$n" "$@" > "$T/$n.txt" 2>&1; case "$read" in PLAY*) python3 tools/core.py "$T/$n/frame.raw.1" >> "$T/$n.txt" 2>&1;; esac; [ "$read" = PLAY10 ] && python3 tools/core.py "$T/$n/frame.raw.5" >> "$T/$n.txt" 2>&1; python3 tools/frame.py "$T/$n/frame.raw" "$read" >> "$T/$n.txt" 2>&1
  r=$(grep -vE "^- |^ready|^the file" "$T/$n.txt" | tail -8 | tr '\n' ' '); case "$r" in *FAIL*) g=FAIL;; *" 0 picture rules broken"*" 0 rules broken"*PASS*) g=PASS;; *) g=FAIL;; esac; [ $g = PASS ] && echo "ok   $n: $r" || { echo "BAD  $n: $r"; touch "$T/bad"; }; }
[ "$1" = all ] && { sh pocket/fetch.sh; frame slow_wires PLAY10 -GSHOW=50 -GPLAY=10 -GOUT_PS=4900 -GIN_PS=1500 & frame fast_wires PLAY -GSHOW=50 -GPLAY=1 -GOUT_PS=1500 -GIN_PS=400 & frame wrong_file NETWORK -GSPOIL=1 -GSHOW=5 & frame bit_turned_over MEMORY -GSPOIL=2 -GSHOW=50 & wait; } &
screens & wait
[ -e "$T/bad" ] && { echo "SOMETHING IS WRONG"; exit 1; }; echo "ALL RIGHT"

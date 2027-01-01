#!/bin/sh
# Everything on real KataGo numbers, on the 19 x 19 board. Every number the circuits write must match exactly, every planted fault must be caught.
# Run: sh check.sh          (about ten minutes)
#      sh check.sh all      (also three real boards through rules and network together, the game and the network wired together, the whole core in one circuit, two whole games with the buttons, and the core in Analogue's frame: about 25 minutes)
# The numbers come first, from tools/katago.py tape test/data19 and tools/rules.py.
cd "$(dirname "$0")" || exit 1
T=$(mktemp -d); N=verilog/Net.topEntity; Y=verilog/System.topEntity; K=verilog/Core.topEntity; U=verilog/Umpire.topEntity; D=test/data19
cabal build all -j -v0 2> "$T/build.log" || { grep -A12 error "$T/build.log"; exit 1; }
# Haskell to Verilog. The frame with the whole core first and alone, because it also makes every circuit inside it, in the same folders. Then the rest, side by side
sh verilog.sh Frame || exit 1; sh verilog.sh Both & ( sh verilog.sh Levels; sh verilog.sh Screen; sh verilog.sh Diary ) & wait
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
fault ko $U umpire.v "s/((~ own) \& /((1'b1) \& /"; fault ladder $U umpire.v "s/> 15'd25000/> 15'd8/"; fault few $U umpire.v "s/> 15'd25000/> 15'd5/"      # the last is no fault: KataGo's limit of tries, made small, to see it give up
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
# what a test says of itself: its last word. A test that breaks off has said nothing, and that is never a fault caught
said() { case "$1" in *"PASS ") echo PASS;; *"FAIL ") echo FAIL;; *) echo "NOTHING, IT BROKE OFF";; esac; }
full() { n=$1; want=$2; shift 2; r=$(python3 tools/console.py "$@" 2>&1 | tail -6 | tr '\n' ' '); g=$(said "$r")
  [ "$g" = $want ] && echo "ok   $n: $(echo "$r" | cut -c1-230)" || { echo "BAD  $n, wanted $want: $r"; touch "$T/bad"; }; }
harness() { d=$1; o=$2; src=$3; a=$4; b=$5; va=$6; vb=$7; mkdir -p "$d"; R=$(verilator --getenv VERILATOR_ROOT)      # two circuits and the C++ that joins them
  for half in "$a:$va" "$b:$vb"; do verilator --cc --build -j 3 -Wno-fatal -O3 --x-assign fast --x-initial fast -CFLAGS "-O3 -march=native" -MAKEFLAGS "OPT_FAST=-O3" --top-module ${half%%:*} --Mdir "$d/${half%%:*}" "${half#*:}"/*.v > "$d/${half%%:*}.log" 2>&1; done
  c++ -std=c++17 -O3 -march=native -I"$d/$a" -I"$d/$b" -I"$R/include" -I"$R/include/vltstd" $src "$d/$a/libV$a.a" "$d/$b/libV$b.a" "$d/$a/libverilated.a" -lpthread -o "$o" || touch "$T/bad"; }
G=verilog/Console.topEntity; S=verilog/Display.topEntity
fault land $G console.v "s/> 16'sd256/> 16'sd2560/"; fault walk $G console.v "s/\(c\[[0-9:]*\]\) - 9'd1,/\1 - 9'd2,/"
fault count $G console.v "s/assign under = isB | isW;/assign under = 1'b0;/"; fault late $G console.v "s/assign m = c\[389:380\]/assign m = c[379:370]/"; fault full $G console.v "/isOver'/s/(c\[[0-9:]*\] == 9'd511)/1'b0/"
fault one_level $G console.v "s/seen_weaker\[10:10\] ? v_4/1'b0 ? v_4/"; fault weak_go $G console.v "s/= .c\$best'_case_scrut_0  ? p_0 /= 1'b0 ? p_0 /"      # the level changes nothing; the menu's GO is as weak as the level
# the forks: R leaves the line you are on; the cursor does not go to where the line goes on; the strip does not show the forks
fault lost_line $G console.v "s/(\(r_[0-9]*\) & (c\[428:428\] & (c/(\1 \& (1'b1 \& (c/"; fault still_cursor $G console.v "s/ask_seek_case_alt_1) ? seen/ask_seek_case_alt_1 \& 1'b0) ? seen/"; fault fork_mark $S display.v "s/ | c\$forks_app_arg_0)/)/"
# the network's second look at a board, as if the other side were to move, is for the colour of the land alone: here the game hears it too
fault second_heard $G console.v "s/assign b = c\[398:398\];/assign b = 1'b0;/"
# the colour: a sum that lies on a tie falls to one side, or an influence is rounded like an owner, so the two players are no longer opposites; the rim of a white stone is not the
# opposite of a black one's; the walk of the influence turns back a line before the edge, or is a step too short, or its mean always falls towards White, or it goes down or to the
# right where there is no line (on the tree of the forks most of them are missing)
L=verilog/Field.topEntity; fault tie $L field.v "s/((total + 20'sd127) >>> (64'sd8))/((total + 20'sd128) >>> (64'sd8))/"; fault lean $L field.v "s/(c\$g_case_Step < 20'sd0)) ? 20'sd128/(c\$g_case_Step < 20'sd0)) ? 20'sd127/"
fault rim $S display.v "s/\(w_[0-9]*\) ? -8'sd128 : 8'sd127/\1 ? -8'sd127 : 8'sd127/"
fault walk_edge $L field.v "s/(here\[13:9\] > 5'd1)/(here[13:9] > 5'd2)/"; fault walk_short $L field.v "s/now\[25:19\] != 7'd80/now[25:19] != 7'd79/"; fault walk_falls $L field.v "s/(\(s[_0-9]*\) + 18'sd3) : s/\1 : s/"
fault walk_through_right $L field.v "s/((here\[13:9\] != 5'd19) & (r[_0-9]* == 1'b1))/(here[13:9] != 5'd19)/"; fault walk_through_down $L field.v "s/((here\[18:14\] != 5'd19) & (dc[_0-9]* == 1'b1))/(here[18:14] != 5'd19)/"
# the game asks the tree while the network's answer is being written into it: one tick in thousands; the game does not wait for the tree's answer
fault busy_tree $G console.v "s/((~ (seen\[212:212\] & seen\[100:100\])) | saw) ?/(~ seen[212:212]) ?/"; fault hasty $G console.v "s/case_Hear = (~ seen\[100:100\]) ?/case_Hear = 1'b0 ?/"
forks() { n=$1; want=$2; r=$(python3 tools/forks.py $3 2>&1 | tail -4 | tr '\n' ' '); g=$(said "$r"); [ "$g" = $want ] && echo "ok   $n: $(echo "$r" | cut -c1-260)" || { echo "BAD  $n, wanted $want: $r"; touch "$T/bad"; }; }
colour() { n=$1; want=$2; shift 2; r=$(python3 tools/field.py "$@" 2>&1 | tail -4 | tr '\n' ' '); g=$(said "$r"); [ "$g" = $want ] && echo "ok   $n: $(echo "$r" | cut -c1-360)" || { echo "BAD  $n, wanted $want: $r"; touch "$T/bad"; }; }
edge() { n=$1; want=$2; r=$(python3 tools/edges.py "$3" 2>&1 | tail -3 | tr '\n' ' '); g=$(said "$r"); [ "$g" = $want ] && echo "ok   $n: $(echo "$r" | cut -c1-200)" || { echo "BAD  $n, wanted $want: $r"; touch "$T/bad"; }; }
# the whole core in one circuit, from the memory chip's pins to the pixels, with rubbish in its memory when it is switched on: Y held, and the five moves must be the network's
core() { n=$1; want=$2; v=$3; verilator --binary --timing -Wno-fatal -O3 --x-assign fast --x-initial unique -CFLAGS "-O3 -march=native" --top-module tb_core --Mdir "$T/$n" test/tb_core.v test/sdram_model.v "$v"/*.v > "$T/$n.log" 2>&1
  "$T/$n/Vtb_core" +verilator+rand+reset+2 +verilator+seed+7 +out="$T/$n.raw" > "$T/$n.txt" 2>&1; r=$( { grep "Core in" "$T/$n.txt"; python3 tools/core.py "$T/$n.raw"; } 2>&1 | tail -4 | tr '\n' ' '); case "$r" in *"SUM FAIL"*) g=FAIL;; *" 0 rules broken"*PASS*) g=PASS;; *) g=FAIL;; esac
  [ $g = $want ] && echo "ok   $n: $r" || { echo "BAD  $n, wanted $want: $r"; touch "$T/bad"; }; }
{ sh pocket.sh build; colour colours_of_a_living_game PASS game & edge late_press PASS late & edge levels_in_the_game PASS levels & edge full_list PASS full & full full_game_1 PASS 24 5 & full full_game_2 PASS 30 1 & forks forks_every_dot PASS & forks forks_no_room PASS room & forks buttons_at_any_moment PASS mash & forks buttons_at_every_tick PASS ticks & [ "$1" = all ] && full whole_game PASS record 20 & [ "$1" = all ] && full runaway_game PASS record test/data19/runaway.json & wait; } &
[ "$1" = all ] && { harness "$T/h_count" "$T/p_count" game/pocket.cpp console display "$T/f_count" $S; POCKET="$T/p_count" full fault_count FAIL record test/data19/runaway.json; } &
{ harness "$T/h_land" "$T/p_land" game/pocket.cpp console display "$T/f_land" $S; POCKET="$T/p_land" full fault_land FAIL 14 1; } &
{ harness "$T/h_walk" "$T/p_walk" game/pocket.cpp console display "$T/f_walk" $S; POCKET="$T/p_walk" full fault_walk FAIL 14 1; } &
{ harness "$T/h_late" "$T/p_late" game/pocket.cpp console display "$T/f_late" $S; POCKET="$T/p_late" edge fault_late FAIL late; } &
for z in one_level weak_go; do { harness "$T/h_$z" "$T/p_$z" game/pocket.cpp console display "$T/f_$z" $S; POCKET="$T/p_$z" edge fault_$z FAIL levels; } & done
{ harness "$T/h_lost" "$T/p_lost" game/pocket.cpp console display "$T/f_lost_line" $S; POCKET="$T/p_lost" forks fault_lost_line FAIL; } &
{ harness "$T/h_still" "$T/p_still" game/pocket.cpp console display "$T/f_still_cursor" $S; POCKET="$T/p_still" forks fault_still_cursor FAIL; } &
{ harness "$T/h_mark" "$T/p_mark" game/pocket.cpp console display $G "$T/f_fork_mark"; POCKET="$T/p_mark" forks fault_fork_mark FAIL; } &
{ harness "$T/h_busy" "$T/p_busy" game/pocket.cpp console display "$T/f_busy_tree" $S; POCKET="$T/p_busy" forks fault_busy_tree FAIL ticks; } &
{ harness "$T/h_second" "$T/p_second" game/pocket.cpp console display "$T/f_second_heard" $S; POCKET="$T/p_second" full fault_second_heard FAIL 24 5; } &
{ harness "$T/h_rim" "$T/p_rim" game/pocket.cpp console display $G "$T/f_rim"; POCKET="$T/p_rim" colour fault_rim FAIL game; } &
colour colour_of_the_land PASS & for z in tie lean walk_edge walk_short walk_falls walk_through_right walk_through_down; do FIELD="$T/f_$z" colour fault_$z FAIL & done
{ harness "$T/h_hasty" "$T/p_hasty" game/pocket.cpp console display "$T/f_hasty" $S; POCKET="$T/p_hasty" forks fault_hasty FAIL mash; } &
{ harness "$T/h_full" "$T/p_full" game/pocket.cpp console display "$T/f_full" $S; POCKET="$T/p_full" edge fault_full FAIL full; } &
{ yosys -q -p "read_verilog verilog/Core.topEntity/*.v; hierarchy -top pocket_core; proc; flatten; opt_clean; tee -o $T/loops scc" > "$T/loops.log" 2>&1; if grep -q "Found 0 SCCs\.$" "$T/loops"; then echo "ok   no wire in the whole core runs in a circle"; else echo "BAD  wires that run in a circle: $(tail -1 "$T/loops")"; touch "$T/bad"; fi; } &
[ "$1" = all ] && python3 -I tools/for_quartus.py verilog/Core.topEntity "$T/ready" > /dev/null && hard "$T/ready" core && core whole_core PASS "$T/hard_core" &      # exactly the files Quartus gets, on harsh memories
[ "$1" = all ] && { harness "$T/h_join" "$T/joined" test/joined.cpp console net $G verilog/Net.topEntity; "$T/joined" > "$T/joined.out" 2> /dev/null; full game_and_network_joined PASS joined "$T/joined.out"; } &
# the same in Analogue's frame, with the test playing the Pocket: the file comes through the bridge, the memory chip hangs on wires that take time (pocket/simulate.sh).
# There and back they take as long as Quartus says, with 0.1 to 0.3 ns of copper each way: 7.55 ns on the slowest chip, 2.3 ns on the quickest. With the memory's clock two
# steps too late or two too early the answers do not come in time, or are gone already. Then no look ends, and after 1.8 seconds the screen must say MEMORY FAULT
frame() { n=$1; read=$2; shift 2; sh pocket/simulate.sh "$T/$n" "$@" > "$T/$n.txt" 2>&1; python3 tools/frame.py "$T/$n/frame.raw" "$read" >> "$T/$n.txt" 2>&1
  r=$(grep -vE "^- |^ready|^the file" "$T/$n.txt" | tail -8 | tr '\n' ' '); case "$r" in *FAIL*) g=FAIL;; *" 0 picture rules broken"*" 0 rules broken"*PASS*) g=PASS;; *) g=FAIL;; esac; [ $g = PASS ] && echo "ok   $n: $r" || { echo "BAD  $n: $r"; touch "$T/bad"; }; }
[ "$1" = all ] && { sh pocket/fetch.sh; frame slow_wires PLAY10 -GSHOW=50 -GPLAY=10 -GOUT_PS=4900 -GIN_PS=2650 & frame fast_wires PLAY -GSHOW=50 -GPLAY=1 -GOUT_PS=1500 -GIN_PS=800 & frame wrong_file NETWORK -GSPOIL=1 -GSHOW=5 & frame bit_turned_over MEMORY -GSPOIL=2 -GSHOW=50 &
  { export PHASE=5050; frame fault_late_answers MEMORY -GSHOW=115 -GOUT_PS=4900 -GIN_PS=2650; } & { export PHASE=3928; frame fault_early_answers MEMORY -GSHOW=115 -GOUT_PS=1500 -GIN_PS=800; } & wait; } &
# the multiplying machine for twice the clock (src/Quick3x3.hs, not in the game yet): the same sums as the one in the game
{ r=$("$(cabal list-bin -v0 same-sums)" 2>&1 | tr '\n' ' '); [ "$(said "$r")" = PASS ] && echo "ok   $r" || { echo "BAD  same sums: $r"; touch "$T/bad"; }; } &
# the tree of moves alone, against a plain tree in Haskell, and fifteen faults in it
{ r=$(python3 tools/tree.py 2>&1 | tr '\n' ' '); [ "$(said "$r")" = PASS ] && echo "ok   $r" || { echo "BAD  tree of moves: $r"; touch "$T/bad"; }; } &
# the save (src/Diary.hs): what it does and tells must be, word for word, what the page's own save does (design/forks/save.js), on cards that are cut off, rotten or full, with a strict quick chip behind it
B=verilog/Diary.topEntity; b='c\$good_app_arg'
fault book_sum $B diary.v "s/16'b0001000000100001/16'b0001000000100011/"; fault book_point $B diary.v "s/(spot <= 9'd361)/1'b1/"; fault book_later $B diary.v "s/((${b}_3\[13 : 0\])) < t\[172:159\]/1'b1/"
fault book_nobody $B diary.v "s/((${b}_1\[14 : 13\]) != 2'b00)/1'b1/"; fault book_strange_bit $B diary.v "s/(( ${b}_1\[16-1\] ) == 1'b0)/1'b1/"; fault book_sound_copy $B diary.v "s/assign order = (c\$one \& (~ c\$two))/assign order = (1'b0)/"
fault book_one_copy $B diary.v "s/{1'b1,{(({c\$app_arg_9,/{1'b1,{(({1'b0,/"; fault book_old_number $B diary.v "s/t\[66:51\] + 16'b0000000000000001/t[66:51]/"; fault book_brief $B diary.v "s/(t_0 < 3'd6)/(t_0 < 3'd5)/"; fault book_early $B diary.v "s/assign c\$t_app_arg = t_0 == 3'd7/assign c\$t_app_arg = t_0 == 3'd5/"
book() { n=$1; want=$2; d="$T/b_$n"; mkdir -p "$d"; R=$(verilator --getenv VERILATOR_ROOT)
  verilator --cc --build -j 2 -Wno-fatal -O3 --x-assign fast --x-initial fast -CFLAGS -O2 --top-module diary --Mdir "$d/v" "$3"/*.v > "$d/log" 2>&1; c++ -std=c++17 -O2 -I"$d/v" -I"$R/include" -I"$R/include/vltstd" test/diary.cpp "$d/v/libVdiary.a" "$d/v/libverilated.a" -lpthread -o "$d/play" 2>> "$d/log"
  shift 3; r=$(node tools/diary.mjs "$d/play" "$d" "$@" 2>&1 | tail -3 | tr '\n' ' '); g=$(said "$r"); [ "$g" = "$want" ] && echo "ok   $n: $(echo "$r" | cut -c1-330)" || { echo "BAD  $n, wanted $want: $r"; touch "$T/bad"; }; }
book save PASS $B 0 60 & book save_with_16383_boards PASS $B 7 1 full & for z in sum point later nobody strange_bit sound_copy one_copy old_number brief early; do book fault_book_$z FAIL "$T/f_book_$z" 0 30 & done
screens & wait
[ -e "$T/bad" ] && { echo "SOMETHING IS WRONG"; exit 1; }; echo "ALL RIGHT"

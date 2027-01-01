#!/bin/sh
# Everything on real KataGo numbers, on the 19 x 19 board. Every number the circuits write must match exactly, every planted fault must be caught.
# Run: sh check.sh                   every part but the last two: about a quarter of an hour
#      sh check.sh screen save       only these
#   verilog    the Verilog in the folder is what the Haskell says today, and no wire of the core runs in a circle
#   network    a whole look with the big memory chip's real timing, slow memories, the Pocket stops us in the middle; and faults planted in it
#   rules      KataGo's own games, its ladders and when it gives one up, kos, stones given; the levels; and faults planted in them
#   game       the small machine with its program and its two memory chips against the model: made-up players, and KataGo itself. Also on memories as unkind as the chip's may be
#   screen     the board with its strips, the map, both on one screen, pixel for pixel; and whether the boards keep the axioms
#   save       the book with the saved game (src/Diary.hs). It is finished, but not wired up in the core yet
#   faults     one fault after the other in the program, in the circuits around it, in the strips and in the script that fills them: about an hour
#   pocket     the whole chip in Analogue's frame, in a simulator that plays the Pocket: several hours. Every kept picture is worked out anew and held to it, pixel for pixel
# The numbers come first, from tools/katago.py tape test/data19 and tools/rules.py.
cd "$(dirname "$0")" || exit 1
PARTS=${*:-verilog network rules game screen save}; has() { case " $PARTS " in *" $1 "*) return 0;; esac; return 1; }
T=$(mktemp -d); N=verilog/Net.topEntity; Y=verilog/System.topEntity; K=verilog/Core.topEntity; U=verilog/Umpire.topEntity; D=test/data19; export PYTHONDONTWRITEBYTECODE=1
ok() { echo "ok   $*"; }; bad() { echo "BAD  $*"; touch "$T/bad"; }
# what a test says of itself: its last word, but for the time it took. A test that breaks off has said nothing, and that is never a fault caught
said() { case "$(echo "$1" | sed 's/ [0-9.]* s *$/ /')" in *"PASS ") echo PASS;; *"FAIL ") echo FAIL;; *) echo "NOTHING, IT BROKE OFF";; esac; }
# name, word that must come out, how much of what it says is shown, and the test itself
ask() { n=$1; want=$2; much=$3; shift 3; r=$("$@" 2>&1 | tail -4 | tr '\n' ' '); [ "$(said "$r")" = "$want" ] && ok "$n: $(echo "$r" | cut -c1-"$much")" || bad "$n, wanted $want: $r"; }
# name, word that must come out, test bench, folder with the Verilog, then settings for the test bench
sim() { n=$1; want=$2; tb=$3; v=$4; shift 4; case $tb in tb_system) x=test/sdram_model.v;; tb_stop) x="test/sdram_model.v test/maze_model.v";; tb_net|tb_both) x=test/pictures_model.v;; *) x=;; esac
  verilator --binary --timing -Wno-fatal -O3 --x-assign fast "$@" --top-module "$tb" --Mdir "$T/$n" "test/$tb.v" $x "$v"/*.v > "$T/$n.log" 2>&1
  r=$("$T/$n/V$tb" $A 2>&1 | grep -E "in Verilog[:,]|^PASS|^FAIL" | tr '\n' ' ')
  case "$r" in *"$want"*) ok "$n: $r";; *) bad "$n, wanted $want: $r";; esac; }
fault() { mkdir -p "$T/f_$1"; cp "$2"/*.v "$T/f_$1/"; f="$T/f_$1/$3"; sed "$4" "$2/$3" > "$f"; cmp -s "$2/$3" "$f" && bad "fault $1 was not planted"; }
# the chip promises nothing about a small memory in the tick right after a writing: here that tick gives wrong numbers, and everything must still be right
hard() { python3 -I tools/harsh.py "$1" "$T/$2" | grep -q "^[1-9]" || bad "no small memories found in $1"; }

verilog_() {
  cabal build all -j -v0 2> "$T/build.log" || { grep -A12 error "$T/build.log"; bad "the Haskell does not build"; return; }
  OUT="$T/v" sh verilog.sh Frame > "$T/v.log" 2>&1 || { bad "the frame does not translate: $(tail -3 "$T/v.log")"; return; }      # the frame with the whole core also makes every circuit inside it
  for c in Frame Core Console Screens Display Hill Net System Umpire Levels; do diff -r -x clash-manifest.json "$T/v/$c.topEntity" "verilog/$c.topEntity" > "$T/diff" 2>&1 || { bad "verilog/$c.topEntity is not what the Haskell says: sh verilog.sh $c"; old=1; }; done
  [ -z "$old" ] && ok "the Verilog in the folder is what the Haskell says"
  # single wires, not bundles: one word can hold a question and the answer of the tick before, and that is no circle
  fault circle $K Core_topEntity_theGame.v "s/{1'b1,{3'b000,/{h[100:100],{3'b000,/"      # whether the rules are asked hangs on what they answer in the same tick
  circles loops $K & circles planted_loops "$T/f_circle" & wait; r=$(tail -1 "$T/loops" 2>/dev/null); f=$(tail -1 "$T/planted_loops" 2>/dev/null)
  [ "$r" = "Found 0 SCCs." ] && ok "no wire in the whole core runs in a circle" || bad "wires that run in a circle: $r $(grep -m1 ERROR "$T/loops.log")"
  case "$f" in "Found 0 SCCs."|"") bad "fault_circle, a planted circle was not found: $f";; *) ok "fault_circle: $f";; esac; }
circles() { yosys -q -p "read_verilog -unroll-limit 9999 $2/*.v; hierarchy -top pocket_core; proc; flatten; opt_clean; simplemap t:\$mux t:\$not t:\$and t:\$or t:\$xor t:\$logic_not t:\$logic_and t:\$logic_or t:\$eq t:\$ne t:\$reduce_or t:\$reduce_and t:\$reduce_bool; opt_clean; tee -o $T/$1 scc" > "$T/$1.log" 2>&1; }

network_() {
  hard $Y hard_system
  fault board_edge $N net.v "s/\[11:7\] != 5'd18/[11:7] != 5'd17/"; fault rounding $N net.v "s/'sd131072/'sd131071/"; fault short_refresh $Y pocket_system.v "s/15'd11/15'd9/g"
  fault crowded_rooms $N net.v "s/< 9'd4)/< 9'd5)/"              # a fifth channel is asked for while four are still waiting: it overwrites one
  fault swapped_pair $Y pocket_system.v "s/? (c\$h_app_arg\[15 : 0\])/? (c\$h_app_arg[31 : 16])/"      # of every two numbers the first is stored twice
  fault running_sum $N net.v "s/= o_0 + w_1/= o_0 - w_1/"
  # a whole look with the real memory chip's timing, then its first layers with slow and dawdling memories
  sim every_number_of_a_look PASS tb_system "$T/hard_system" & sim stopped_at_any_moment PASS tb_stop $K & sim slow_tape PASS tb_net $N -GRATE=100 -GSTOP=1200000 & sim slow_pictures PASS tb_net $N -GLAZY=3000 -GSTOP=1200000 & wait
  sim fault_board_edge FAIL tb_net "$T/f_board_edge" -GSTOP=300000 & sim fault_rounding FAIL tb_net "$T/f_rounding" -GSTOP=1200000 & sim fault_crowded_rooms FAIL tb_net "$T/f_crowded_rooms" -GSTOP=600000 &
  sim fault_short_refresh FAIL tb_system "$T/f_short_refresh" -GSTOP=100000 & sim fault_swapped_pair FAIL tb_system "$T/f_swapped_pair" -GSTOP=600000 & sim fault_running_sum FAIL tb_net "$T/f_running_sum" -GSTOP=300000 & wait
  ask multiplying_twice_as_fast PASS 300 "$(cabal list-bin -v0 same-sums)"; }      # src/Quick3x3.hs, not in the game yet: the same sums as the machine in the game

lines() { wc -l < "$1" | tr -d ' '; }
play_rules() { A="+file=$1" sim "$2" "$3" tb_umpire "$4" "-GSTEPS=$(lines "$1")"; }      # the rules, a line at a time
rules_() {
  hard $U hard_rules; fault fresh "$T/hard_rules" umpire.v "s/pause <= (c.*;/pause <= 1'b0;/"      # the rules no longer stand still after a writing
  fault ko $U umpire.v "s/((~ own) \& /((1'b1) \& /"; fault ladder $U umpire.v "s/> 15'd25000/> 15'd8/"; fault few $U umpire.v "s/> 15'd25000/> 15'd5/"      # the last is no fault: KataGo's limit of tries, made small, to see it give up
  fault given $U umpire.v "s/\(s_2\[[0-9]*:[0-9]*\]\) >= 4'd5/\1 >= 4'd6/"; fault two_kos $U umpire.v "s/> 3'd2) ? {6'd/>= 3'd0) ? {6'd/"; fault levels verilog/Levels.topEntity levels.v "s/6'd48/6'd32/"
  play_rules $D/umpire.hex rules PASS "$T/hard_rules" & play_rules $D/kos.hex two_kos PASS "$T/hard_rules" & play_rules $D/given.hex stones_given PASS "$T/hard_rules" & play_rules $D/few.hex gives_up PASS "$T/f_few" & sim levels PASS tb_levels verilog/Levels.topEntity & wait
  play_rules $D/given.hex fault_fresh FAIL "$T/f_fresh" & play_rules $D/given.hex fault_given FAIL "$T/f_given" & play_rules $D/umpire.hex fault_ko FAIL "$T/f_ko" & play_rules $D/umpire.hex fault_ladder FAIL "$T/f_ladder" & play_rules $D/kos.hex fault_two_kos FAIL "$T/f_two_kos" &
  sim fault_levels FAIL tb_levels "$T/f_levels" & wait; }

crowd() { for k in 0 1 2 3 4 5 6 7; do env ${2:+RING=$2} node tools/maze.mjs "$T/words.txt" $((k * 1000 + 50)) 25 250 > "$T/crowd_$1_$k" 2>&1 & done; wait; n=0; for k in 0 1 2 3 4 5 6 7; do tail -1 "$T/crowd_$1_$k" | grep -q "PASS$" && n=$((n + 1)); done; [ $n = 8 ] && echo "200 players, 250 buttons each: as the model PASS" || echo "$((8 - n)) of 8 groups are not FAIL"; }
game_() {
  hard verilog/Console.topEntity hard_game/Console.topEntity
  ask game_model PASS 200 node design/forks/test.mjs & ask both_memory_chips PASS 300 "$(cabal list-bin -v0 pages-test)" & { sh tools/words.sh . "$T/words.txt" 2> "$T/words.log" && ask program_alone PASS 200 crowd all && ask program_with_room_for_seven_thoughts PASS 200 crowd seven 7 || bad "the program does not translate"; } & wait
  ask game_on_unkind_memories PASS 300 env V="$T/hard_game" sh tools/maze.sh quick; ask game_with_katago PASS 300 sh tools/maze.sh; }

screen_() {
  hard verilog/Screens.topEntity hard_screens
  ask board_and_strips PASS 400 python3 tools/display.py & ask map_of_the_game PASS 300 python3 tools/hill.py & ask map_model PASS 300 node design/forks/hilltest.mjs & wait
  ask axioms PASS 300 python3 tools/axioms.py & SCREENS_V="$T/hard_screens" JOBS=3 ask both_on_one_screen PASS 300 python3 tools/screens.py & wait; }

# the save: what it does and tells must be, word for word, what its model does (design/forks/save.js), on cards that are cut off, rotten or full, with a strict quick chip behind it
book() { n=$1; want=$2; d="$T/b_$n"; mkdir -p "$d"; R=$(verilator --getenv VERILATOR_ROOT)
  verilator --cc --build -j 2 -Wno-fatal -O3 --x-assign fast --x-initial fast -CFLAGS -O2 --top-module diary --Mdir "$d/v" "$3"/*.v > "$d/log" 2>&1; c++ -std=c++17 -O2 -I"$d/v" -I"$R/include" -I"$R/include/vltstd" test/diary.cpp "$d/v/libVdiary.a" "$d/v/libverilated.a" -lpthread -o "$d/play" 2>> "$d/log"
  shift 3; ask "$n" "$want" 330 node tools/diary.mjs "$d/play" "$d" "$@"; }
save_() { B=verilog/Diary.topEntity; b='c\$good_app_arg'
  fault book_sum $B diary.v "s/16'b0001000000100001/16'b0001000000100011/"; fault book_point $B diary.v "s/(spot <= 9'd361)/1'b1/"; fault book_later $B diary.v "s/((${b}_3\[13 : 0\])) < t\[172:159\]/1'b1/"
  fault book_nobody $B diary.v "s/((${b}_1\[14 : 13\]) != 2'b00)/1'b1/"; fault book_strange_bit $B diary.v "s/(( ${b}_1\[16-1\] ) == 1'b0)/1'b1/"; fault book_sound_copy $B diary.v "s/assign order = (c\$one \& (~ c\$two))/assign order = (1'b0)/"
  fault book_one_copy $B diary.v "s/{1'b1,{(({c\$app_arg_9,/{1'b1,{(({1'b0,/"; fault book_old_number $B diary.v "s/t\[66:51\] + 16'b0000000000000001/t[66:51]/"; fault book_brief $B diary.v "s/(t_0 < 3'd6)/(t_0 < 3'd5)/"; fault book_early $B diary.v "s/assign c\$t_app_arg = t_0 == 3'd7/assign c\$t_app_arg = t_0 == 3'd5/"
  book save PASS $B 0 60 & book save_with_16383_boards PASS $B 7 1 full & wait; for z in sum point later nobody strange_bit; do book fault_book_$z FAIL "$T/f_book_$z" 0 30 & done; wait; for z in sound_copy one_copy old_number brief early; do book fault_book_$z FAIL "$T/f_book_$z" 0 30 & done; wait; }

faults_() { for z in axioms program circuits sides; do ask "faults_$z" PASS 100 node tools/faults.mjs $z; done; }

# The whole chip in Analogue's frame, with the test playing the Pocket: the file comes through the bridge, the memory chips hang on wires that take time (pocket/simulate.sh). There and back they take as long as Quartus says, with 0.1 to 0.3 ns
# of copper each way: 7.55 ns on the slowest chip, 2.3 ns on the quickest. The circuits are exactly the files Quartus gets, on unkind memories. With the memory's clock two steps too late or two too early the answers do not come in time, or are
# gone already. Then no look ends, and after 1.8 seconds the screen must say MEMORY FAULT
frame() { n=$1; read=$2; shift 2; sh pocket/simulate.sh "$T/$n" "$@" > "$T/$n.txt" 2>&1; python3 tools/frame.py "$T/$n" $read >> "$T/$n.txt" 2>&1
  r=$(grep -vE "^- |^ready|^the file" "$T/$n.txt" | tail -14 | tr '\n' ' '); case "$r" in *FAIL*) g=FAIL;; *" 0 picture rules broken; memory: "*" 0 rules broken; the maze's chip: "*" 0 rules broken; the thoughts': "*", 0; 0 times nobody or two were awake"*PASS*) g=PASS;; *) g=FAIL;; esac; [ $g = PASS ] && ok "$n: $r" || bad "$n: $r"; }
pocket_() { sh pocket/fetch.sh
  hard verilog/Both.topEntity hard_both; sim rules_and_network PASS tb_both "$T/hard_both" "-GSTEPS=$(lines $D/both.hex)" &      # three real boards through the rules and the network in one circuit
  ARGS="+script=test/play_a_stone.txt" frame slow_wires_a_stone "" -GOUT_PS=4900 -GIN_PS=2650 & ARGS="+script=test/play_ahead.txt" frame fast_wires_looking_ahead "" -GOUT_PS=1500 -GIN_PS=800 & ARGS="+script=test/play_stopped.txt" frame stopped_in_a_look "" -GWORDS=2000 &
  frame wrong_file NETWORK -GSPOIL=1 -GSHOW=5 & wait; frame bit_turned_over MEMORY -GSPOIL=2 -GSHOW=70 & { export PHASE=5050; frame fault_late_answers MEMORY -GSHOW=135 -GOUT_PS=4900 -GIN_PS=2650; } & { export PHASE=3928; frame fault_early_answers MEMORY -GSHOW=135 -GOUT_PS=1500 -GIN_PS=800; } & wait; }

for p in $PARTS; do case $p in verilog|network|rules|game|screen|save|faults|pocket) echo "$p:"; ${p}_;; *) bad "there is no part $p";; esac; done
[ -e "$T/bad" ] && { echo "SOMETHING IS WRONG"; exit 1; }; echo "ALL RIGHT"

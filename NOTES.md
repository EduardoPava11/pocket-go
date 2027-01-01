# Notes

The long version of the [README](README.md): what was built, how it was measured, and what each file is.

KataGo's neural network as a circuit for the Analogue Pocket. Haskell first (Clash), then Verilog, then assembly.

**New on 2026-12-31: the board, the maze and the menu are circuits.** What this page calls a drawing further down (`design/forks`) is now in Verilog, with these changes: the strip left of the board is your own way through the maze; the strip on the right is a ruler with the lead if Black moves next and if White does; every try ends in a full stone with its points; a door marks the last board on a lost way where you still had a real chance. A small machine with 20 bit words (`src/Walker.hs`) runs the program in `src/Steps.hs` and `src/Maze.hs`; the maze lies in the first PSRAM (`src/Pages.hs`, 12 ticks a word; the timing is from the data sheet of its sister chip, Alliance AS1C4M16PL-70BIN). In Quartus: 13,382 of 18,480 logic units, 273 of 308 memory blocks, every signal in time; that build had one fault, mended since, in how often a held button repeats. `sh tools/maze.sh` holds the circuit to its model after every button, and every board it hands to the network to KataGo's own picture of it. `python3 tools/display.py` holds the screen to its model, pixel by pixel. `sh check.sh`, the whole core in a simulator and the tools `console.py`, `edges.py`, `forks.py`, `core.py`, `frame.py` still speak of the circuits before that and have to be mended.

**Where it stood before:** the whole 19 x 19 core is one circuit (`src/Core.hs`): buttons, game, rules, screen, network and memory reader. On 2026-12-30 it went through Quartus, the chip maker's own program, and it fits and is fast enough: in Analogue's frame and with the Pocket's real pins it takes 12,761 of 18,480 logic units (ALMs, 69%), 251 of 308 memory blocks (81%), all 66 multiplier blocks, 18,114 of 73,920 registers. The main clock can run at 80.5 MHz and needs 74.25; the memory reader's at 137.8 and needs 111.375. No signal comes too late or too early, on a slow or a fast chip, at 0 and 85 degrees. The network's in-between pictures now lie in the Pocket's memory chip, beside the network itself, and come and go a channel at a time (`src/Pictures.hs`). In a simulator one look at the board takes 60.0 million ticks, 0.81 seconds (0.76 with the memory at 148.5 MHz, 0.69 with the pictures inside the chip), and the core draws the network's own five favourites on the screen. Never yet on a Pocket. With the search and the levels added (estimates) it would take about 76% of the logic and 87% of the memory blocks; 16 of those blocks are delay lines that can move into spare logic, which makes it 82%. The weights at work are kept in two sets of 1,584 registers that always hold the same; one set would do, about 4% of the logic, if room gets short.

**Why the memory runs at 111.375 MHz:** the memory chip answers at most 5.5 ns after its clock and holds the answer 2.5 ns; a command must stand 2.0 ns before the clock and 1.0 ns after. (Data sheet of the same family: Alliance AS4C16M32MSA-6, December 2017.) Between a slow and a fast Pocket chip the way out and back differs by more than 3 ns. At 148.5 MHz a tick is 6.7 ns, and then no place of the memory's clock suits both: 1.1 ns are missing. At 111.375 MHz a tick is 9.0 ns, and with the memory's clock 4.77 ns after ours every wire has at least 0.47 ns to spare (`pocket/pocket.sdc`, `pocket/memory.tcl`). A look takes 6% longer, because the network mostly waits for its multipliers, not for the memory. Not known: the length of the copper between the two chips; 0.1 to 0.3 ns each way is allowed for.

**What happens when the Pocket stops us:** its menu can stop and start the core at any moment. The network then finishes what it has the weights for, 1.3 ms at most in 480 stops. Only when the memory has been quiet does the game begin afresh, exactly between two pictures (`src/Frame.hs`). A fixed wait of 0.1 ms was not enough: in one stop of twelve the reader was still at work, and a new start could then leave a row of the memory chip open longer than it allows. The test found it. `test/tb_stop.v` stops the core 120 times, `test/tb_frame.v` eleven times.

**In a fresh copy from GitHub:** the Haskell, the Verilog and the tests of the rules are all there. Two test files are not, because of their size: `test/data19/net_tape.bin` (the network as the circuit reads it) and `net_writes.bin` (every number of a look). `python3 tools/katago.py tape test/data19` writes them again. The Python tools and the game on this Mac also need KataGo with its network from Homebrew, numpy and torch. KataGo's networks are the work of the KataGo project and are not in here; they come from katagotraining.org under their own licence.

**Play the full game:** `sh pocket.sh` opens the 19 x 19 game in your browser, with the Pocket's whole screen (800 x 720, in colour) and all its buttons. The game and the screen are the circuits. The network's numbers come from the same whole number arithmetic on this Mac's graphics chip, in under a second a move, because the network circuit itself needs more than a minute a look here. Both give the same numbers (`sh check.sh all`). Ctrl C ends it.

| Button | Key | |
|---|---|---|
| L, R | L, R | one move back, one on; hold to run. At a fork R goes along the way under the cursor, if you have put it there |
| B with L, R | B with L, R | back to the last fork; on to the next, or to the end |
| pad | arrows | the cursor; with B held, six points at a time |
| A | A | play a stone. On an old board it is a new way, or, where a way with that stone is there already, a step along it |
| B | B | tap: the cursor goes to the newest stone; closes the menu |
| X, Y | X, Y | hold: whose land it is; hold: the computer's five ideas |
| Select | S | at a fork: the cursor goes to the next way; with Y held: to the next of the five |
| Start | Return | menu: PASS, GO (the computer plays your move), NEW as Black, NEW as White, LEV (left and right: the computer's level, 1 to 9) |

**Play on a handheld:** `sh simulator.sh` opens a handheld in your browser (port 8783), played with the keyboard, the mouse or a controller. "The new design" is the draft that was made before `design/forks`; "The Verilog" is the game circuit itself, as it is today. "Real size" shows it as big as a real Pocket's screen (66 mm wide). Searched on 2026-12-30: no ready-made tool was found that plays another person's Pocket core in a live window; the part underneath, Verilator, is the ready-made one.

**What the Pocket's screen allows, and what we send** (Analogue's own pages): at most 800 x 720 in 24 bit colour, 47 to 61 pictures a second, a pixel clock of 1 to 50 MHz. We send 800 x 720 in 24 bit colour, 60.05 pictures a second at 37.125 MHz, so each of our pixels is 2 x 2 of the screen's 1600 x 1440. On the real screen a board point is 3.1 mm and the small letters 1.7 mm high. Not yet seen on a real Pocket.

**The design language.** Everything on the screen is made of three things, and each asks one question.

| | It asks | What it is |
|---|---|---|
| the board | where? | 19 x 19 points and the lines between them |
| the tree | what if? | every stone that was ever tried, and the way to it |
| the colour | whose? | blue and amber: who owns a place; green and rose: whose stones reach it (`src/Field.hs`) |

They share seven rules, so whoever can read one view can read the other:

1. One grid. A point, a stone and a number are 38 pixels wide, on the board, in the branching and beside them.
2. A line is a way. On the board all lines are there. In the branching only those that were played: a missing line is a wall.
3. Black and white are the two players and nothing else. Colour says whose a place is and nothing else. It decorates nothing, and it does not follow the levels.
4. A full stone lies on this board. A stone you can look through does not: it is still to come, or another branch, or an idea of the computer, the larger the more it likes it.
5. A number is points. On a stone: what that move gave away. Without a stone: the lead.
6. Four corners are you: the point under your thumb, the board you stand on in the branching, and beside the board the end of the scale where your side sits.
7. Swap the players, and every stone and every colour turns into its exact opposite.

**Two views, each on the whole screen** (`sh pocket.sh` plays the circuits; `sh design/forks.sh` the drawing that came before them). X changes from one to the other. The board is never shown small.

- The board takes the largest square, 720 x 720. The strip on its left looks back: the up to 19 moves that gave away most on the way here. The strip on its right looks ahead: the lead, where the game goes from here, and the branches of this board, up for Black, down for White.
- The branching is the whole game as a maze. From left to right runs its time; every row is one try. The board's own colour circuit paints it: blue and amber say who was ahead on a board, green and rose how the tries from there ended. So violet is a place where Black was ahead and lost all the same: a place to go back to. Only a try that your side has won runs out at the right edge. That is the way out.

**The buttons** are the Pocket's own: pad, A, B, X, Y, L, R, Select, Start. The pad moves you, A does it, B goes back, X shows the other view, Y asks the computer, L and R walk through the time of the game, Select is the menu, Start changes sides.

| | On the board | In the branching | In the menu |
|---|---|---|---|
| Pad | moves the corners | along your try; up and down to the others | chooses, changes |
| A | lays a stone, and the computer answers | to the board under the corners | takes it |
| B tapped | the corners to the newest stone | back to where you were | back |
| B held | with the pad six points at a time; with L and R to the last or next fork or mistake | bigger steps | |
| X | the branching | the board | |
| Y held | the computer's five ideas; the pad goes from one to the next | | |
| L, R | a move back, a move on; held they run | the same | |
| Select | the menu | the menu | back |
| Start | the other side | the other side | on the page NEW GAME: begins it |

The Analogue button between Select and Start stays the Pocket's own (sleep, its menu, its save states). A core can also give each button a name for the Pocket's own list of controls (`input.json`, up to 19 letters a name); `pocket/pack.py` leaves that empty until these buttons are in the circuit.

**One game, two sides, and the levels as a guide:**

- There is one game at a time, and it branches. Another stone on an old board is a new branch; nothing is ever lost. NEW GAME takes its place, and says so first.
- Start puts you on the other side, on any board. No stone moves; from then on the computer plays the side you have left. Every stone knows whose hand laid it, so the computer gives an answer of its own even where you have sat in its place, and it stays with an answer it has given. It never plays while you only walk through the game. The maze has other ways out from the other side.
- Measured: a board on which Black is 17 points behind, level 6 takes Black over against a made-up 10 kyu player. In 20 such games it was ahead again in 3 after 20 moves, in 8 after 60, in 15 after 100.
- The levels, 1 to 9, only say how strong the computer plays. A win opens the next one if every stone of your side was laid by you and every other one by the computer, and no stones were given. A loss closes nothing.
- HANDICAP: even, or 2 to 9 stones for Black, on the points KataGo's own `fixed_handicap` uses. White moves first, and gets half a point instead of 6.5.

**The save** is a diary: one line of 8 bytes for every board, in the order in which they were made, and a cover that says where you stand, on which side, against which level. The file holds it twice, 128 KB and 128 KB. What each bit means is written in `design/forks/save.js`.

- After a button the pieces of 512 bytes that have changed go to the card: first those of one copy, then those of the other. So whatever a power cut breaks, it breaks in one copy.
- Every line has its own check of 16 bits, over the number of the game too. When the game is switched on, a line that does not pass is read from the other copy, and mended. A line that passes by luck and asks for something impossible is refused by the rules. If lines are gone in both copies, the screen says so.
- `node design/forks/test.mjs save`: 198,946 power cuts, one in every piece that 300 made-up players wrote, with rubbish left in its place: no game was lost, at most the newest stone (1,174 times).
- `src/Diary.hs` is the same as a circuit, in the quick memory. It has to do and tell, word for word, what the page's save does, on 240 cards that were cut off, rotten, full of rubbish, or carried lines with a right check that cannot be; and on the whole file of 16,383 boards, which it opens in 43 ms. Ten faults planted in it are found. It takes 1,002 logic cells and one memory block (Yosys). It is not wired into the core yet: that needs the Pocket's save slot (`nonvolatile` in `data.json`: read at the start, written when the core ends) and its command 0184, which lets a core write at any moment. Never tried on a Pocket.
- Holding the one to the other found a hole in both: if no cover could be read, the new game got the number of the old one, and old lines could turn up in it. Now the old lines are wiped first.

**The map of the memories** (`src/Map.hs`). The sizes are Analogue's ([external hardware](https://www.analogue.co/developer/docs/external-hardware)).

| Memory | What lies there | Taken | Can it run full? |
|---|---|---|---|
| SDRAM, 64 MB | the network from the start; its pictures in the last 32nd | 28.4 MB, always | no, nothing there grows |
| first PSRAM, 16 MB | the maze: a page of 512 words for each board | 1 KB a board | after 16,383 boards. The longest of 24 measured sessions had 1,235 |
| second PSRAM, 16 MB | nothing yet | | |
| SRAM, 256 KB | the save, word for word as it lies on the card | all of it | no: there is a line for every page |
| in the chip, 385 KB | what is needed at the moment | 265 of 308 blocks (version 0.5.0) | no, it is dealt out when the chip is built |

- Two things in one place: an address is numbers side by side (board and word; copy, line and word), so no board can reach into the page of another.
- Things that do not fit: the map says what has to fit, and the compiler checks it. With a wrong number there is no circuit. The network's reader (`src/Sdram.hs`) takes its addresses from the map already; the maze and the save will.
- Something read before it was written: `node design/forks/test.mjs memory` fills the memory with rubbish and lets nobody read a word that was not written (40 made-up players, every step held to a plain tree).
- Full: the game makes no new board and says so. Nothing old is written over.
- In the circuit the maze lies in the first PSRAM as drawn here. Nothing is kept yet when it is switched off.

**What was measured for the buttons and the levels**, with the draft before this one (`sh design/draft.sh`, port 8783: plain software with the real network):

- `python3 design/draft/letters.py`: where the next stone lands and how many presses it takes, on games not used for choosing. Half of all stones land in one of four shapes round the stone just played: touching 22%, diagonal 13%, knight's move 8%, one-point jump 6%. Presses a stone: pad alone 7.4 (33 at worst); cursor on the computer's stone 4.1; and B held for six points 2.5; and the tap back 2.3 (6 at worst). With `all` it tries every big step from 3 to 9: the best saves 0.04 more, so six (star to star) stays. For looser players: 2.4 and 3.4.
- Guessing keys (eight likely points, changing with the board) were tried on the same 500 boards: 2.31 against 2.27 for the fixed buttons. No gain, so the buttons stay where they are.
- These games are KataGo's own and looser players made from it (`loose.py`), not people. For people:
- `design/draft/people.py` plays games as people of six ranks, 20 kyu to 5 dan, with KataGo's network of human play (`downloads/humanv0`, source and licence in its `SOURCE.md`; not in the game). 96 whole games, 17,083 boards, half of them against KataGo. `letters_people.py` and `skip.py` count on them; every point a person might choose is weighed by how likely it is.
- People: 41 of 100 stones land in the four shapes (20 kyu 36, 5 dan 44), not half. Presses a stone: the first game 8.0; the draft before 2.55; with the pad going over taken points 2.2 (20 kyu 2.3). For a thumb that never hits a diagonal: 3.2, now 2.8. Six is the best big step of 3 to 8.
- The count was compared with the draft's real buttons on 60 boards, 15,228 points: never more presses than counted.
- From any point to any other on an empty board (129,960 trips, real buttons): 4.1 presses, 7 at worst; one step at a time in four directions it is 12.7, 36 at worst; with B and no diagonals 5.5, 11 at worst. From the newest stone to every free point on 240 real boards: 3.4, 6 at worst.
- Levels: the computer adds some chance to how much it likes each move, so a move that stands out is still played; the more chance, the weaker. `match.py` plays whole games to the real end against the network of human play at a rank, `fit.py games1.json games2.json` turns 184 of them into ranks: chance 1.95 is about 20 kyu, 1.70 15 kyu, 1.58 10 kyu, 1.45 5 kyu (each within about two ranks), 1.3 1 dan, 1.2 6 dan (within about two); 2.4 and 3 are below 20 kyu; level 9 has no chance at all, and already chance 0.8 won 16 of 16 against 5 and 9 dan. These are ranks of a network that imitates people and does not read ahead. "One of its first n favourites" (`levels.py`) was dropped: late in the game it ruins its own land.
- `design/draft/moving.py`: the first count, on all 40 games.
- `design/draft/levels.py`: points the computer gives away a move when it picks among its first so many favourites: 9.1 (140), 7.1 (60), 5.5 (27), 4.0 (12), 2.9 (6), 2.4 (4), 1.8 (3), 1.0 (2), none (1). One look each, 48 boards.
- `node design/draft/test.mjs`: every button once, against the running draft.
- `node design/draft/play.mjs [games] [seed]`: whole games through the buttons only, then presses at random (`WILD=7000`), switched off and on again in the middle. Needs the draft running. It found two faults, both mended on 2026-12-30: the last steps could be lost when it was switched off (11 of 20 times), and as White the game never began if it was switched off before the computer's first stone.
- `python3 design/draft/score.py`: the margin against the official result of recorded games: 39 of 39 exact. Four whole games through the buttons (651 stones, levels 1, 1, 7, 9, both colours, 25 times switched off) ended with the board as KataGo's own program has it and the same winner; those were won by 240 points and more, and there its margin differs from ours by up to 2. Five more on the new network, with 0, 2, 4, 6 and 9 stones given: every board and every winner the same. In nine such runaway games the count is exact in six and 13 points off at worst. For that the count got one more rule: a point with a stone on it always belongs to somebody, so there the side the network leans to is enough; only an empty point can be nobody's. Without it the worst was 48.

**What it costs on the chip** (which has 36,960 logic cells and 308 memory blocks):

| | Logic cells | Memory blocks | In the save file |
|---|---|---|---|
| Stones given, 2 to 9 | 78, counted: 3,765 against 3,687 | 0 | half a byte |
| Nine levels | 220, counted (`src/Levels.hs`) | 1 | half a byte |
| The save | 1,002, counted (`src/Diary.hs`) | 1 | 256 KB, the whole file |

Stones given are in the rules' circuit and tested. The levels are wired in since 2026-12-30: the circuit listens to the first of the five sweeps that rank the moves, so it costs no time. The computer passes when the network likes passing best, whatever the level.

**The network with stones given:** its 8 bit numbers had been given room for even games only. With nine stones on the board they ran out of it: the count was 48 points off on average, 73 at worst. Now blocks 8 and 11 and the last step have more room, and the last step has a second curve for great leads, one instruction more on the tape and no change to the circuit. On 180 boards each: 1 point off with five stones (was 8), 1.5 with seven (was 21), 14 with nine (was 48). It plays the exact network's move 91% of the time in even games, as before, and 85% with nine stones (was 78%). Against KataGo's own program, on 1,191 boards of even games: its move 94.5% of the time (was 93.9%), 0.003 points lost a move (was 0.010). The limit that is left: when one side leads by more than 120 points the count is still far too low (93 points off on average, was 148), though the winner was right on all 255 such boards. `tools/uneven.py` played the 40 lopsided games this was measured on; half of them were kept for testing.

**Only 19 x 19.** The game has one board. The first small trials on 9 x 9 are set aside in `old9/`; nothing here uses them.

- `src/Conv3x3.hs`: the 3 x 3 machine, the one circuit KataGo's body uses 77 times.
- `src/Net.hs`: the machine that plays the whole network. It reads one long tape: instructions, curves and weights, in the order they are used.
- `src/Pictures.hs`: the waiting rooms for the pictures: two channels being read, two on their way, one being written, one being sent off. 6 memory blocks instead of 564.
- `src/Sdram.hs`: reads the tape from the Pocket's 64 MB memory chip, and carries the pictures to and from it in between. `src/System.hs`: network and reader together.
- `katago19.asm`: the 134 instructions on the tape, to read. This is the assembly of this machine.
- `src/Umpire.hs`: the rules of Go for any board, a line at a time, with ladders and the 22 pictures and 19 numbers the network wants. 3,765 logic cells on 19 x 19, with the stones given.
- `src/Both.hs`: those rules and the network in one circuit. While the network looks at a board, the rules prepare the next. It picks the network's favourite allowed move.
- `src/Console.hs`: the game itself: buttons, the list of moves, walking back and forward, the computer's turn, the five ideas, the count at the end. The rules are inside it.
- `src/Core.hs`: everything in one circuit, with the Pocket's memory pins on one side and the pixels on the other. `test/tb_core.v` runs it, `python3 tools/core.py` reads the picture.
- `src/Frame.hs`: what stands between the core and the Pocket: the network's file on its way into the memory chip, counted and summed; the buttons; the start; the picture's marks and colours; NETWORK FILE WRONG and MEMORY FAULT.
- `pocket/`: `core_top.v` (Analogue's template with the game in it), `clocks.v` (all clocks from the Pocket's 74.25 MHz), `tape.vh` (length and sum of the network's file), `pocket.sdc` (what the wires to the memory chip must keep), `sh pocket/build.sh` (Quartus with the real pins), `python3 pocket/pack.py` (the SD card), `sh pocket/simulate.sh` (the test below), `fetch.sh` (Analogue's own files, always the same version).
- `test/tb_frame.v`: plays the Pocket: wakes the core up, hands over the 27.7 MB through the bridge, opens the Pocket's menu, presses A, starts again; the memory chip hangs on wires that take time. `test/clocks_model.v` stands in for the clocks. `python3 tools/frame.py` reads the pictures.
- `src/Levels.hs`: how the computer plays weaker: some chance added to how much it likes each move.
- `src/Display.hs`: the full screen, 800 x 720. No picture is stored.
- `src/Field.hs`, `src/Influence.hs`: the colour space and the land; the influence of the stones, 81 walks along the lines. `python3 tools/field.py` holds them to whole numbers, pixel by pixel.
- `src/Map.hs`: the map of all memories, checked by the compiler. `src/Diary.hs`: the save. `tools/diary.mjs` and `test/diary.cpp` hold it to the save of `design/forks`.
- `game/pocket.cpp`, `game/pocket.py`, `game/pocket.html`: the Pocket on this Mac: they run the two circuits, pass the buttons in and show the picture. They know no Go.
- `src/Board.hs`: the one file that sets the board's size.
- `src/Shapes.hs`: stones, digits and letters. `src/Screen.hs`: the older, smaller screens, 160 x 144 and 320 x 288.
- `design/map.html`: the map of the full 19 x 19 game: what each part takes, where everything lives, the order of building.
- `verilog/`: what Clash makes from it. Never edit by hand.
- `sh verilog.sh Core`: Haskell to Verilog, for one circuit.
- `quartus/`: Quartus in Docker. `sh quartus/all.sh` waits for Altera's two files in Downloads (`QuartusLiteSetup-25.1std.0.1129-linux.run` and `cyclonev-25.1std.0.1129.qdz`, 3.2 GB together, a free Altera sign-in is needed), checks them against Altera's sums, installs them and runs the 19 x 19 core, first two parts of it, then the whole. Installed since 2026-12-30, in the Docker volume `pocket-quartus`. By hand: `sh quartus/compile.sh` (the whole core, about 14 minutes). It works in `quartus/work/`, says what the core takes and how fast it can run, and names every signal limit that is not met.
- `tools/for_quartus.py`: makes the Verilog ready for Quartus: plain names (Haskell's names crash it) and a note that puts the rules' 22 little memories into the chip's small memories. `tools/harsh.py`: makes those memories give wrong numbers in the tick right after a writing, because the chip promises nothing there and neither the simulator nor Quartus says so. The circuit must still be right.
- `python3 tools/katago.py tape test/data19`: writes the tape, three boards and every number the circuit must write (half a minute, 170 MB; needs KataGo's network from Homebrew). `python3 tools/katago.py measure`: does it still play like KataGo.
- `python3 tools/rules.py`: writes the tests for the rules. `python3 tools/ladders.py`, `python3 tools/against.py`: hold the ladders and the circuit's play to KataGo itself. `python3 tools/screen.py`: boards for the screen, and pictures of what it drew.
- `python3 tools/console.py 30 1`: a made-up player presses the buttons through a game; every board and every picture is read back. `python3 tools/console.py record 20`: a whole recorded game, to the last pass and the count.
- `python3 tools/edges.py late`: A pressed at 24 moments while the rules are busy. `python3 tools/edges.py full`: a game of 511 moves, all the list can hold. `python3 tools/edges.py levels`: levels chosen in the menu, 720 games; do the computer's stones fall as often as the formula says, and does GO still play the favourite. (Once with 19,200 games at levels 1, 3, 5 and 7: within 1.8 in 100 of the formula everywhere.)
- `sh check.sh`: about ten minutes (`all`: about 25), all on 19 x 19. The rules, two kos, giving up on a ladder, the stones given; a whole look with the memory chip's real timing, every number; the first layers with a slow tape and with pictures that dawdle; the full game with its buttons and pictures, a late press, a full list of moves; the levels, the screens, the colours, the tree of moves, the save, no wire that runs in a circle; 42 faults that must be caught (a few more with `all`); and what the whole core takes (Yosys, an estimate and too rosy: it said 55% where Quartus said more). `all` adds three real boards through rules and network together, the game circuit wired to the real network circuit, the whole core in one circuit, and two whole games.
- Play with the circuit in GHCi: `sh play.sh`, then for example `onBoard (Tag 0 8 True True)`

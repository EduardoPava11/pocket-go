# Notes

The long version of the [README](README.md): what was built, how it was measured, and what each file is.

KataGo's neural network as a circuit for the Analogue Pocket. Haskell first (Clash), then Verilog, then assembly.

**Where it stands, 2027-01-01.** The whole game is one circuit (`src/Core.hs`), with both of its views: the board with its two sides, and the map of the game, turn by turn. In it are the buttons, a small machine that runs the game's program, the rules of Go, the network, the screen, the reader of the big memory chip and the way to the game's own two. Quartus, the chip maker's own program, puts it into Analogue's frame with the Pocket's real pins: it takes 14,510 of 18,480 logic units (ALMs, 79%), 290 of 308 memory blocks (94%), all 66 multiplier blocks and 21,991 registers, and no signal comes too late or too early, on a slow or a fast chip, at 0 and 85 degrees. The main clock could run at 84.8 MHz and needs 74.25; the memory reader's at 142.4 and needs 111.375. What Quartus put into the eight memories that start with something in them is, word for word, what the Verilog says (`tools/contents.py`). In a simulator that plays the Pocket the whole chip is switched on, gets the network's file through the bridge, and is played with the buttons. Every picture that was kept was worked out anew by the models and is the same in every pixel, and no chip on the board had a rule broken. **It has never run on a real Pocket.**

Not in it yet:

- The save. It is finished as a circuit (`src/Diary.hs`), but not wired up: when the core ends, the game is gone.
- A search. The computer plays from a single look at each board, 0.81 seconds. While you think it reads ahead, and keeps what it has read.

What only a real Pocket can tell:

- How long the copper between the chips is. For the big memory chip 0.1 to 0.3 ns each way is allowed for, for the game's two chips 12 ns in all, and a read word has another 40 ns to spare (`tools/faults.mjs`: taken three ticks earlier it is still right, four ticks earlier it is not).
- What another core has left behind in the two smaller memory chips. They keep their settings as long as they have power. Almost all of them do not matter for the slow and simple way we read and write (data sheet of the sister chip, note 8). Only a core that had told them to refresh just a part of themselves, or to sleep deeply, could hurt. None is known.
- Whether the Pocket shows 800 x 720 pixel for pixel. Analogue's pages allow the size, and do not say how it gets onto the 1600 x 1440 of the screen.
- In which order the Pocket starts things, and how long it waits for an answer. The pages do not say; the bench tries the order of Analogue's own example.

Found on 2027-01-01, when all of the code was read again and everything was run again:

- With both of the game's memory chips on the same registers the wires to their pins came 0.36 ns too late, and on the quickest chip one signal inside the network came 0.016 ns too early. Now every pin has a register in its own cell, and the placing is asked for more room.
- Nobody had ever looked whether the program really arrives in the chip's memory. A simulator cannot tell: it reads the Verilog. It does arrive, and from now on every build is asked.
- No test had ever come to the last pages of the two chips through the circuit: a game would need 8,192 thoughts for it. `test/PagesTest.hs` writes each address together with the 24 that differ from it in one wire.
- The test of the joined screen looked at a pixel in only one of its two ticks. Now the colour has to stand in both.
- When the oldest thought makes room for its own answer, the model of the game tied that page to itself. The chip did not. The model was mended; new made-up players had found it, two of two hundred.

**Why the memory runs at 111.375 MHz:** the memory chip answers at most 5.5 ns after its clock and holds the answer 2.5 ns; a command must stand 2.0 ns before the clock and 1.0 ns after. (Data sheet of the same family: Alliance AS4C16M32MSA-6, December 2017.) Between a slow and a fast Pocket chip the way out and back differs by more than 3 ns. At 148.5 MHz a tick is 6.7 ns, and then no place of the memory's clock suits both: 1.1 ns are missing. At 111.375 MHz a tick is 9.0 ns, and with the memory's clock 4.77 ns after ours every wire has time to spare, 0.31 ns at the tightest in the chip of 2027-01-01 (`pocket/pocket.sdc`, `pocket/memory.tcl`). A look takes 6% longer, because the network mostly waits for its multipliers, not for the memory. Not known: the length of the copper between the two chips; 0.1 to 0.3 ns each way is allowed for.

**What happens when the Pocket stops us:** its menu can stop and start the core at any moment. The network then finishes what it has the weights for, 1.3 ms at most in 480 stops. Only when the memory has been quiet does the game begin afresh, exactly between two pictures (`src/Frame.hs`). A fixed wait of 0.1 ms was not enough: in one stop of twelve the reader was still at work, and a new start could then leave a row of the memory chip open longer than it allows. The test found it. `test/tb_stop.v` stops the core 60 times and starts it again, and `test/play_stopped.txt` stops the whole chip in the middle of a look.

**In a fresh copy from GitHub:** the Haskell, the Verilog and the tests of the rules are all there. Two test files are not, because of their size: `test/data19/net_tape.bin` (the network as the circuit reads it) and `net_writes.bin` (every number of a look). `python3 tools/katago.py tape test/data19` writes them again. The Python tools and the game on this Mac also need KataGo with its network from Homebrew, numpy and torch. KataGo's networks are the work of the KataGo project and are not in here; they come from katagotraining.org under their own licence.

**Play the full game:** `sh pocket.sh` opens the 19 x 19 game in your browser, with the Pocket's whole screen (800 x 720, in colour) and all its buttons. The game and the screen are the circuits, with two memory chips as strict as the real ones. The network's numbers come from the same whole number arithmetic on this Mac's graphics chip, in under a second a move, because the network circuit itself needs ten minutes a look here. Both give the same numbers (`sh check.sh network`). Ctrl C ends it. The keys: arrows for the pad, A, B, X, Y, L and R as they are called, S for Select, Return for Start. What they do stands below, under "The buttons".

**Play on a handheld:** `sh simulator.sh` opens a handheld in your browser (port 8783), played with the keyboard, the mouse or a controller. "The new design" is the draft that was made before `design/forks`; "The Verilog" is the game circuit itself, as it is today. "Real size" shows it as big as a real Pocket's screen (66 mm wide). Searched on 2026-12-30: no ready-made tool was found that plays another person's Pocket core in a live window; the part underneath, Verilator, is the ready-made one.

**What the Pocket's screen allows, and what we send** (Analogue's own pages): at most 800 x 720 in 24 bit colour, 47 to 61 pictures a second, a pixel clock of 1 to 50 MHz. We send 800 x 720 in 24 bit colour, 60.05 pictures a second at 37.125 MHz, so each of our pixels is 2 x 2 of the screen's 1600 x 1440. On the real screen a board point is 3.1 mm and the small letters 1.7 mm high. Not yet seen on a real Pocket.

**The design language.** It is set up from the bottom: axioms, the words of Go, one measure, and only then the screens. A form is never chosen; it is what the axioms leave. `python3 tools/axioms.py` asks the pictures that the screen's Verilog paints of recorded games whether they keep axioms 2 to 4, and reads nothing but their pixels.

| | Axiom | Where it comes from |
|---|---|---|
| 1 | Only Go. The screen says what the rules of Go speak of, all of it and nothing else | the rules in the wording of [Tromp and Taylor](https://tromp.github.io/go.html); [Mackinlay 1986](https://courses.ischool.berkeley.edu/i247/f05/readings/Mackinlay_APT_TOG86.pdf): a picture is a sentence, and it must say all the facts and only the facts |
| 2 | One thing, one sign. Every word has a sign of its own, and no sign means two things | the first axiom of [Suh's axiomatic design](https://web.mit.edu/axiom/www/introduction.shtml): every function has its own means |
| 3 | Same game, same picture. Another game, another picture: the screen can be read back | [Kindlmann and Scheidegger 2014](https://vis.cs.ucdavis.edu/vis2014papers/TVCG/papers/2181_20tvcg12-kindlmann-2346325.pdf), their first two principles |
| 4 | What the game does, the picture does. A turn more is a mark more and moves no other one; a turn back takes it off; change the players' colours, and every pixel turns into its opposite | the same, the third principle |
| 5 | The least. Of all the pictures that obey these four, the one with the fewest signs | Suh's second axiom: the least information |

These five are set since 2027-01-01. Two things carry them on the screen, and nothing else does: shapes and gradients. A shape is a fact: a stone, a line, a strip, a step of the map, the four corners. It is there or it is not, and it says who, where and when. A gradient is a measure: the land runs from one player's colour into the other's, the walls of the map from their colour into nothing. It says whose, and how surely.

The rules of Go speak of five things. Each has one sign:

| Word | It asks | Its sign |
|---|---|---|
| point | where? | a place on the 19 x 19 |
| player | who? | black or white, and nothing else is ever black or white |
| reach | whose? | colour: blue and amber for who owns a point, green and rose for whose stones reach it (`src/Field.hs`) |
| turn | when? | the order along a way or a strip |
| score | how much? | length; and a number where a length is hard to read |

Two more signs are not about Go but about you: four corners are where you are, and what you can look through is not on this board, or not yet.

One measure. 19 x 19 points are 361. In the largest square a line of the board gets 38 rows of pixels, 2 x 19. So the side of the board is 2 x 361 rows: two rows are one point, a row of the board is 19 points, and a strip beside it is as long as the board has points.

The sides (`src/Sides.hs`) follow. Beside the board there is no point, so nothing there can say where, and no colour can say whose. Player, turn and score are left, and a strip has one direction. So it is a row of lines in black and white, in the order of the turns, as thick as the score they moved: a barcode. Each strip is a player. What a turn costs them is a line in the other one's colour, for what one loses the other one wins; so one strip is cut deeper than the other by exactly the lead. In the 15 recorded tries these sums agree with the network's lead on every board, to the whole point. Of the 1,036 points that changed hands in the longest one, 1,000 did so on the turn of the one who lost them; the rest is the network changing its mind, never by more than 3 points at once.

Where the screens still break an axiom:

- The map says who leads twice, by the height of the way and by the colour of its walls (2).
- A number is points everywhere but on the stones of the map: there it is the turn (2).
- The newest stone on the board has a ring, a second sign for the turn (2).
- The computer's five ideas, before it has thought them through, differ in size by how much it likes them: a sign for something the rules do not know (1).
- When a player has lost more than 341 points, both strips move up by a whole row of the board (4). In the longest try that happens from turn 218 on.

**Two views, each on the whole screen** (`sh pocket.sh` plays the circuits; `sh design/hill/build.sh open` puts the circuit of the screen into a page of its own). X changes from one to the other. The board is never shown small.

- The board takes the largest square, 720 x 720. Beside it stand the two players and what every turn has cost them.
- The map is the whole game, seen from above and from the side (`src/Hill.hs`). A tile of 64 x 32 pixels is one turn, with its stone on it. The next turn of a try lies to the right and down; across from it lies the same turn of the other tries. The ground is as high as your lead. What you can see through is still to come, or a better stone that nobody has tried, with the points it is better by. Every tenth turn is a little darker. Only the piece of the map round you is drawn: 1,024 tiles, 32 turns by 32.
- Both are on one screen (`src/Screens.hs`). The beam goes over it once, both circuits answer for every pixel, and which one is seen changes only between two pictures.

**The buttons** are the Pocket's own: pad, A, B, X, Y, L, R, Select, Start. The pad moves you, A does it, B goes back, X shows the other view, Y asks the computer, L and R walk through the time of the game, Select is the menu, Start changes sides.

| | On the board | On the map | In the menu |
|---|---|---|---|
| Pad | moves the corners | left and right along your way, to the turns where something was decided; up and down to the same turn of another try, or onto a better stone that nobody has tried | chooses, changes |
| A | lays a stone, and the computer answers | to the board of the place where you stand | takes it |
| B tapped | the corners to the newest stone | back to where you came from | back |
| B held | with the pad six points at a time; with L and R to the last or the next turn where the game parts or a better stone hangs | the same with L and R | |
| X | the map | the board | |
| Y | tapped: the corners to the stone the computer likes best. Held: you look ahead, the five ideas and the board after the one under the corners; the pad goes from one to the next | to the next better stone | |
| L, R | a move back, a move on; held they run | the same | |
| Select | the menu | the menu | back |
| Start | the other side | the other side | on the page NEW GAME: begins it |

The Analogue button between Select and Start stays the Pocket's own (sleep, its menu, its save states). Each button has a name in the Pocket's own list of controls (`input.json`, written by `pocket/pack.py`).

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
| first PSRAM, 16 MB | the game with all its tries: a page of 512 words for each board. The last page is the map's own, a number for every turn | 1 KB a board | after 16,383 boards. The longest of 24 measured sessions had 1,235 |
| second PSRAM, 16 MB | what the computer has thought: the boards after its five ideas and its answers to them, a page each | 1 KB a thought | never: after 16,383 thoughts the oldest make room. Every thought names the board it belongs to, so an old one is never taken for a new one |
| SRAM, 256 KB | the save, word for word as it lies on the card | all of it | no: there is a line for every page |
| in the chip, 385 KB | what is needed at the moment | 290 of 308 blocks | no, it is dealt out when the chip is built |

- Two things in one place: an address is numbers side by side (board and word; copy, line and word), so no board can reach into the page of another.
- Things that do not fit: the map says what has to fit, and the compiler checks it. With a wrong number there is no circuit. The network's reader (`src/Sdram.hs`) takes its addresses from the map already; the maze and the save will.
- Something read before it was written: `node design/forks/test.mjs memory` fills the memory with rubbish and lets nobody read a word that was not written (40 made-up players, every step held to a plain tree).
- Full: the game makes no new board and says so. Nothing old is written over.
- In the circuit both PSRAMs are used as drawn here. The SRAM is not wired up yet: nothing is kept when the core ends.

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
- `src/Console.hs`: the game without its network and its screen: what the small machine may ask and tell, the rules, the order of the moves the network likes, the count at the end.
- `src/Walker.hs`, `src/Steps.hs`, `src/Maze.hs`: the small machine (20 bit words, 32 registers, three ticks a step), the language it is written in, and its program: what every button does, the game with all its tries, the reading ahead, and everything that is painted. 3,729 of 4,096 steps. `sh tools/words.sh . out.txt` writes the program out, and `tools/maze.mjs` can run it without the circuit.
- `src/Pages.hs`: the way to the game's two memory chips, 12 ticks a word. Timing from the data sheet of the sister chip, Alliance AS1C4M16PL-70BIN.
- `src/Core.hs`: everything in one circuit, with the memory chips' pins on one side and the pixels on the other.
- `src/Frame.hs`: what stands between the core and the Pocket: the network's file on its way into the memory chip, counted and summed; the buttons; the start; the picture's marks and colours; NETWORK FILE WRONG and MEMORY FAULT.
- `pocket/`: `core_top.v` (Analogue's template with the game in it), `clocks.v` (all clocks from the Pocket's 74.25 MHz), `tape.vh` (length and sum of the network's file), `pocket.sdc` (what the wires to the memory chip must keep), `sh pocket/build.sh` (Quartus with the real pins), `python3 pocket/pack.py` (the SD card), `sh pocket/simulate.sh` (the test below), `fetch.sh` (Analogue's own files, always the same version).
- `test/tb_frame.v`: plays the Pocket: wakes the core up, hands over the 27.7 MB through the bridge, opens the Pocket's menu, presses the buttons, stops the core and lets it go on; all three memory chips hang on wires that take time. What the player does stands in `test/play_*.txt`. `test/clocks_model.v` stands in for the clocks. While it runs it writes down, tick by tick, what the game tells the screen inside the chip. Out of that `python3 tools/frame.py` works out every kept picture anew, with the whole past of its colours; and `tools/framed.mjs` plays the same buttons on the model of the game, with KataGo's own numbers, and holds every word to it.
- `src/Levels.hs`: how the computer plays weaker: some chance added to how much it likes each move.
- `src/Display.hs`: the board and the menu, 800 x 720. `src/Sides.hs`: the two strips. `src/Hill.hs`: the map. `src/Screens.hs`: all of it on one screen. No picture is stored: every pixel is worked out while the beam is on its way to it. `tools/display.py`, `tools/hill.py` and `tools/screens.py` hold them to their models, pixel by pixel.
- `src/Field.hs`, `src/Influence.hs`: the colour space and the land; the influence of the stones, 81 walks along the lines. `tools/field.py` is their model in whole numbers.
- `src/Map.hs`: the map of all memories, checked by the compiler. `src/Diary.hs`: the save. `tools/diary.mjs` and `test/diary.cpp` hold it to the save of `design/forks`.
- `game/pocket.cpp`, `game/pocket.py`, `game/pocket.html`: the Pocket on this Mac: they run the two circuits, pass the buttons in and show the picture. They know no Go.
- `src/Board.hs`: the one file that sets the board's size.
- `src/Letters.hs`: the digits and letters of the full screen. `src/Shapes.hs`: those of the older, smaller screens (`src/Screen.hs`, 160 x 144 and 320 x 288, not in the chip), and of the two lines the frame can show.
- `design/map.html`: the map of the full 19 x 19 game: what each part takes, where everything lives, the order of building.
- `verilog/`: what Clash makes from it. Never edit by hand.
- `sh verilog.sh Core`: Haskell to Verilog, for one circuit.
- `quartus/`: Quartus in Docker. `sh quartus/all.sh` waits for Altera's two files in Downloads (`QuartusLiteSetup-25.1std.0.1129-linux.run` and `cyclonev-25.1std.0.1129.qdz`, 3.2 GB together, a free Altera sign-in is needed), checks them against Altera's sums, installs them and runs the 19 x 19 core, first two parts of it, then the whole. Installed since 2026-12-30, in the Docker volume `pocket-quartus`. By hand: `sh quartus/compile.sh` (the whole core, about 14 minutes). It works in `quartus/work/`, says what the core takes and how fast it can run, and names every signal limit that is not met.
- `tools/contents.py`: holds the lists that Quartus writes of the memories' starting contents to the Verilog. `pocket/build.sh` asks it at the end.
- `tools/for_quartus.py`: makes the Verilog ready for Quartus: plain names (Haskell's names crash it) and a note that puts the rules' 22 little memories into the chip's small memories. `tools/harsh.py`: makes those memories give wrong numbers in the tick right after a writing, because the chip promises nothing there and neither the simulator nor Quartus says so. The circuit must still be right.
- `python3 tools/katago.py tape test/data19`: writes the tape, three boards and every number the circuit must write (half a minute, 170 MB; needs KataGo's network from Homebrew). `python3 tools/katago.py measure`: does it still play like KataGo.
- `python3 tools/rules.py`: writes the tests for the rules. `python3 tools/ladders.py`, `python3 tools/against.py`: hold the ladders and the circuit's play to KataGo itself. `python3 tools/screen.py`: boards for the screen, and pictures of what it drew.
- `sh tools/maze.sh`: made-up players press the Pocket's buttons on the game's circuit, and after each one the screen's words, the corners and every word of both memory chips must be the model's (`design/forks/pocket.js`). In the last games KataGo itself answers, and every board that the circuit hands to it must be exactly KataGo's own picture of that board. `tools/maze.mjs` does the same with the program alone, two hundred players in a minute.
- `node tools/faults.mjs program` (or `circuits`, `sides`, `axioms`): plants one fault at a time, 66 in all, and sees whether the tests find it.
- Left over from the game before, and not used any more: `src/Tree.hs`, `tools/console.py`, `forks.py`, `edges.py`, `tree.py`, `core.py`, `pictures.py`, `test/TreeTest.hs`, `joined.cpp`, `field.cpp`, `tb_core.v`, `tb_screen.v`, `docs/maze.png`.
- `sh check.sh`: everything, in parts that also run alone (`sh check.sh screen`): is the Verilog what the Haskell says; the network, every number of a look, with slow memories, and stopped in the middle; the rules, ladders, kos, stones given, and the levels; the game against its model and against KataGo; the screen, pixel by pixel; the save. Two parts only run when they are named: `faults` (about an hour) and `pocket`, the whole chip in the simulated Pocket (several hours).
- Play with the circuit in GHCi: `sh play.sh`, then for example `onBoard (Tag 0 8 True True)`

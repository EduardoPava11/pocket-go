# Pocket Go

A full 19 x 19 game of Go for the Analogue Pocket, with KataGo's neural network as a circuit in the Pocket's own chip. No processor and no emulated console: buttons, rules, screen and network are one circuit, made only for the Pocket.

![A 19 x 19 board with the network's five ideas for the next stone](docs/screen.png)

*Painted by the screen circuit in a simulator, pixel for pixel: 800 x 720. Y is held: you look ahead. You see the five stones the network likes, and the land as it would be after the one in the corners. Blue and amber: who owns a place. Green and rose: whose stones reach it. Black and white are the players' alone. The two strips are the players; every line in them is a turn that gave points away, two rows of pixels a point.*

> **Where it stands: this is not a core you can install yet.** The circuit is right in simulation, and it fits and meets timing in Quartus. It has never run on a Pocket. What is missing is listed below, and help is welcome.

## What it does

- Plays a whole game of 19 x 19 Go: captures, ko, passing and the count at the end, by Japanese rules.
- KataGo's 18 block network (b18c384nbt) runs in whole numbers of 8 bits. On 1,191 boards it wants the same move as the original 94.5% of the time and gives up 0.003 points a move.
- One look at the board takes 0.81 seconds. The computer plays from a single look; a search comes next. While you think it reads ahead: the boards after its five ideas, and its own answers to them. Play one of them, and the answer is there at once.
- Keeps every way you try. Go back with L, play another stone, and the game branches: the old way stays. X shows the whole game as a map: every step is a turn, every branch a try, and the ground is as high as your lead. 16,383 boards a game.
- Shows the better stones that nobody has tried. They hang on the map like glass, with the points they are better by.
- Shows in colour whose land is whose, and beside the board what every turn has cost its player.
- Lets you change sides on any board, and gives Black 2 to 9 stones if you like.

The idea is that people get better at Go by going back and trying again.

![The same game as a map: every step is a turn, and where the way parts somebody tried another stone](docs/map.png)

*The same game from above and from the side, by the same screen circuit. You stand on turn 17. The way parts there, and again after turn 21. What you can see through lies ahead of you on this way.*

| Button | On the board | On the map |
|---|---|---|
| Pad | moves the four corners | left and right along your way, to the turns where something was decided; up and down to the same turn of another try |
| A | plays a stone. On an older board it makes a new way, and the old one stays | goes to the board of the place where you stand |
| B held | with the pad: six points at a time. With L, R: to the last or the next turn where the game parts | the same with L, R |
| B tapped | the corners go to the newest stone | back to where you came from |
| X | the map | the board |
| Y | the corners go to the stone the network likes best. Held: you look ahead, and the pad goes from one of the five ideas to the next | to the next better stone |
| L, R | one turn back, one on; hold to run | the same |
| Select | the menu: pass, the other side, and a new game with your side, the level and the stones given | the same |
| Start | the other side | the same |

## What it takes of the chip

Quartus Prime Lite 25.1, Cyclone V 5CEBA4F23C8, in Analogue's frame with the Pocket's real pins, 2027-01-01:

| | Used | The chip has |
|---|---|---|
| Logic (ALMs) | 14,510 (79%) | 18,480 |
| Memory blocks (M10K) | 290 (94%) | 308 |
| DSP blocks | 66 (100%), as 198 small multipliers | 66 |
| Main clock | up to 84.8 MHz | needs 74.25 |
| Memory reader | up to 142.4 MHz | needs 111.375 |

No signal comes too late or too early, on a slow and a fast chip, at 0 and 85 degrees. At 148.5 MHz the wires to the memory chip would not keep time.

The network's weights (27.7 MB) and its in-between pictures lie in the 64 MB SDRAM. The game with all its tries lies in one of the two 16 MB PSRAMs, 1 KB a board; what the computer has thought lies in the other. The SRAM is still free: it is for the save.

## Put it on a Pocket

**Not yet run on a real Pocket.** It passes its tests in a simulator that plays the Pocket's side, and Quartus with the Pocket's real pins.

```
sh pocket/build.sh                                                        # Quartus, about a quarter of an hour
python3 pocket/pack.py quartus/work/pocket/bitstream.rbf_r 0.6.0          # makes pocket/sd and a zip (needs numpy and pillow)
```

Then put it on the SD card, which here is called `POCKET`:

```
cp -RX pocket/sd/. /Volumes/POCKET/
```

This adds to the folders `Assets`, `Cores` and `Platforms` that are already there. Do not drag them over in the Finder: it can replace the old folders, with everything in them. On the Pocket: openFPGA, then Pocket Go. By Analogue's numbers the network's file takes about eight seconds to load.

The core checks what it was given. If the screen says **NETWORK FILE WRONG**, the file on the card is not whole: copy it again. If it says **MEMORY FAULT**, the network's numbers changed on their way to or from the memory chip: please open an issue, because that is the one thing a simulator cannot promise.

## Play it on a Mac

The game and the screen run as the real circuits, in Verilator, in your browser. The network's numbers come from the same whole number arithmetic on the Mac's graphics chip, because the simulated network circuit needs more than a minute a look.

```
brew install verilator katago
python3 -m venv .venv && . .venv/bin/activate && pip install numpy torch
sh pocket.sh
```

The keys are the arrows, A, B, X, Y, L, R, S for Select and Return for Start. The first start takes about a minute.

## How strong it is

Whole games against KataGo's network of human play, 16 for every level, 2026-12-30. That network plays in the style of a rank but does not read ahead, so take the ranks as about right, not exact.

| Level | Opponent | Won | So about |
|---|---|---|---|
| 1, 2 | 20 kyu | 0, 1 of 16 | below 20 kyu |
| 3 | 20 kyu | 7 of 16 | 20 kyu |
| 4 | 15 kyu | 11 of 16 | 15 kyu |
| 5 | 10 kyu | 5 of 16 | a little below 10 kyu |
| 6 | 5 kyu | 9 of 16 | 5 kyu |
| 7 | 1 dan | 7 of 16 | 1 dan |
| 8 | 5 dan | 10 of 16 | 5 dan |
| 9 | 9 dan, professional | 16, 16 of 16 | above that network's best |

Level 9 is the network's first choice, with nothing added. All nine are in the circuit (`src/Levels.hs`). It starts on level 1, a win opens the next one, and you choose it with NEW GAME in the menu. Only the computer's own moves get weaker: the five ideas are the network's best on every level.

## What is missing

1. A first run on a Pocket.
2. The search, so the computer looks several times before it moves.
3. Keeping the game. Today nothing is kept when the core ends, the level neither. The save is a circuit by now (`src/Diary.hs`) and tested, but it is not wired to the Pocket yet.

If you have made cores for the Pocket: the screen is sent as 800 x 720 at 60.05 Hz with a 37.125 MHz pixel clock. That is within Analogue's documents, but no published game at that size turned up. If you know how it behaves on the real screen, please open an issue.

## How it is made

Haskell first (Clash), then Verilog. `src/` holds the Haskell and `verilog/` what Clash makes of it, so you can read or build the Verilog without Haskell.

- `src/Core.hs`: everything in one circuit. `src/Net.hs` and `src/Conv3x3.hs`: the network. `src/Umpire.hs`: the rules and the ladders. `src/Console.hs`: the game. `src/Walker.hs`: a small machine, and `src/Maze.hs` its program: the buttons, the tries, the reading ahead, the menu. `src/Pages.hs`: the game's two memory chips. `src/Screens.hs`: the screen, with the board (`src/Display.hs`) and the map (`src/Hill.hs`). `src/Sdram.hs`: the network's memory.
- `katago19.asm`: the network as the 134 instructions the circuit plays.
- `sh check.sh`: every test but the longest two. `sh check.sh pocket`: the whole chip in a simulator that plays the Pocket, hours of it; every picture is held to the model pixel for pixel. 28,085,439 numbers of the network on three boards must match exactly, and every fault planted on purpose must be caught. It needs GHC 9.8.4, Clash 1.10.4, Verilator, Yosys and Node, and first the two big test files: `python3 tools/katago.py tape test/data19`.
- `src/Frame.hs` and `pocket/`: Analogue's frame around the core: pins, clocks, loading the file, the marks of the picture, packing for the SD card. Analogue's own files are fetched from Analogue ([core-template](https://github.com/open-fpga/core-template)), not kept here.
- `sh quartus/compile.sh`: the Quartus run without the frame, in Docker. Quartus itself comes from Altera: `quartus/setup.sh`.
- [NOTES.md](NOTES.md): the long version, with what was measured and how.

## Thanks

- [KataGo](https://github.com/lightvector/KataGo) by David J Wu and its contributors. Its networks are not in this repository; they come from [katagotraining.org](https://katagotraining.org/network_license/) under their own licence.
- [Clash](https://clash-lang.org), [Verilator](https://www.veripool.org/verilator/) and [Yosys](https://github.com/YosysHQ/yosys).
- Written together with Claude, Anthropic's AI.

## Licence

[MIT](LICENSE). KataGo's networks have [their own licence](https://katagotraining.org/network_license/).

`pocket/core_top.v` is built on Analogue's [core template](https://github.com/open-fpga/core-template), and the parts that come from it stay under Analogue's terms. The rest of Analogue's framework is not in this repository: `pocket/fetch.sh` fetches it.

This project is not connected to Analogue or to KataGo.

# Pocket Go

A full 19 x 19 game of Go for the Analogue Pocket, with KataGo's neural network as a circuit in the Pocket's own chip. No processor and no emulated console: buttons, rules, screen and network are one circuit, made only for the Pocket.

![A 19 x 19 board at move 201 with the network's five favourite moves marked](docs/screen.png)

*Drawn by the screen circuit in a simulator, pixel for pixel: 800 x 720, four shades.*

> **Where it stands: this is not a core you can install yet.** The circuit is right in simulation, and it fits and meets timing in Quartus. It has never run on a Pocket. What is missing is listed below, and help is welcome.

## What it does

- Plays a whole game of 19 x 19 Go: captures, ko, passing and the count at the end, by Japanese rules.
- KataGo's 18 block network (b18c384nbt) runs in whole numbers of 8 bits. On 1,191 boards it wants the same move as the original 94.5% of the time and gives up 0.003 points a move.
- One look at the board takes 0.76 seconds at 74.25 MHz. Today the computer plays from a single look; the search comes next.
- Shows the network's five favourite moves, whose land is whose, and the chance to win through the game. The idea is that people get familiar with Go, and better at it.

| Button | What it does |
|---|---|
| Pad | moves the cursor |
| A | plays a stone, on an older board too: the game goes on from there |
| B | back to the newest move |
| L, R | one move back, one forward; hold to run |
| X, Y (hold) | whose land it is; the network's five ideas |
| Select | the cursor jumps to the next idea |
| Start | menu: pass, let the computer play your move, new game as Black or White |

## What it takes of the chip

Quartus Prime Lite 25.1, Cyclone V 5CEBA4F23C8, 2026-12-30:

| | Used | The chip has |
|---|---|---|
| Logic (ALMs) | 12,345 (67%) | 18,480 |
| Memory blocks (M10K) | 249 (81%) | 308 |
| DSP blocks | 66 (100%), as 198 small multipliers | 66 |
| Main clock | up to 79.7 MHz | needs 74.25 |
| Memory reader | up to 159.1 MHz | needs 148.5 |

The network's weights (27.7 MB) and its in-between pictures lie in the 64 MB SDRAM. The two PSRAMs are still free.

## Play it on a Mac

The game and the screen run as the real circuits, in Verilator, in your browser. The network's numbers come from the same whole number arithmetic on the Mac's graphics chip, because the simulated network circuit needs more than a minute a look.

```
brew install verilator katago
python3 -m venv .venv && . .venv/bin/activate && pip install numpy torch
sh pocket.sh
```

The keys are the arrows, A, B, X, Y, L, R, S for Select and Return for Start. The first start takes about a minute.

## What is missing

1. Analogue's frame around the core: `core_top`, real pins, loading the network from the SD card into SDRAM, saves.
2. A first run on a Pocket.
3. The search, so the computer looks several times before it moves.
4. Two saved games, levels that open as you win, and a new menu. They exist as a playable draft (`sh design/draft.sh`), not yet in the circuit.

If you have made cores for the Pocket: the screen is sent as 800 x 720 at 60.05 Hz with a 37.125 MHz pixel clock. That is within Analogue's documents, but no published game at that size turned up. If you know how it behaves on the real screen, please open an issue.

## How it is made

Haskell first (Clash), then Verilog. `src/` holds the Haskell and `verilog/` what Clash makes of it, so you can read or build the Verilog without Haskell.

- `src/Core.hs`: everything in one circuit. `src/Net.hs` and `src/Conv3x3.hs`: the network. `src/Umpire.hs`: the rules and the ladders. `src/Console.hs`: the game. `src/Display.hs`: the screen. `src/Sdram.hs`: the memory.
- `katago19.asm`: the network as the 134 instructions the circuit plays.
- `sh check.sh all`: every test, about eight minutes. 28,085,439 numbers of the network on three boards must match exactly, and 17 faults planted on purpose must all be caught. It needs GHC 9.8.4, Clash 1.10.4, Verilator and Yosys, and first the two big test files: `python3 tools/katago.py tape test/data19`.
- `sh quartus/compile.sh`: the Quartus run, in Docker. Quartus itself comes from Altera: `quartus/setup.sh`.
- [NOTES.md](NOTES.md): the long version, with what was measured and how.

## Thanks

- [KataGo](https://github.com/lightvector/KataGo) by David J Wu and its contributors. Its networks are not in this repository; they come from [katagotraining.org](https://katagotraining.org/network_license/) under their own licence.
- [Clash](https://clash-lang.org), [Verilator](https://www.veripool.org/verilator/) and [Yosys](https://github.com/YosysHQ/yosys).
- Written together with Claude, Anthropic's AI.

## Licence

[MIT](LICENSE). KataGo's networks have [their own licence](https://katagotraining.org/network_license/).

This project is not connected to Analogue or to KataGo.

#!/bin/sh
# Play Go on a handheld, in your browser: sh simulator.sh      (Ctrl C ends it)
# It opens on the new design. "The Verilog" plays the circuit itself, as it is today. Arrow keys, A B X Y L R, S for Select, Return for Start, or a controller.
cd "$(dirname "$0")" && exec sh design/draft.sh ${1---open}

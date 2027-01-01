#!/bin/sh
# The words of the chip's program, for the emulator (tools/maze.mjs): sh tools/words.sh FOLDER OUT.txt     FOLDER: the project, or a copy of it with other sources
H="$(cd "$(dirname "$0")/.." && pwd)"; cd "$1" || exit 1; O=$(mktemp -d); trap 'rm -rf "$O"' EXIT
ghc-9.8 -v0 -O0 -isrc -XGHC2021 -XDataKinds -XDerivingStrategies -XDeriveAnyClass -XLambdaCase -XNoStarIsType -XTypeFamilies -XViewPatterns -XTemplateHaskell -XNoImplicitPrelude -fplugin GHC.TypeLits.Extra.Solver -fplugin GHC.TypeLits.Normalise -fplugin GHC.TypeLits.KnownNat.Solver \
  -Wno-all -outputdir "$O" -o "$O/list" "$H/tools/Words.hs" || exit 1
"$O/list" words > "$2"

#!/bin/sh
# Haskell to Verilog, into verilog/. Usage: sh verilog.sh Core     (it also makes every circuit inside it). OUT=folder sh verilog.sh Core puts it elsewhere
cd "$(dirname "$0")" || exit 1; T=$(mktemp -d)
cabal build exe:clash -v0 2>/dev/null
make() { $(cabal list-bin -v0 clash 2>/dev/null) --verilog -isrc -XGHC2021 -XDataKinds -XDerivingStrategies -XDeriveAnyClass -XLambdaCase -XNoStarIsType -XTypeFamilies \
  -XViewPatterns -XNoImplicitPrelude -XTemplateHaskell -fexpose-all-unfoldings -fno-worker-wrapper -fplugin GHC.TypeLits.Extra.Solver \
  -fplugin GHC.TypeLits.Normalise -fplugin GHC.TypeLits.KnownNat.Solver -Wno-orphans -outputdir "$T" -fclash-hdldir "${OUT:-verilog}" "$1" > "$T/log" 2>&1; }
# GHC on this Mac now and then cannot load its own object files ("Relocation target ... out of range"): a new start helps. Nothing else is tried twice.
make "$@" || { grep -q "Relocation target" "$T/log" && make "$@"; } || { tail -30 "$T/log"; exit 1; }

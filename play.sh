#!/bin/sh
# GHCi for circuits, with the 3 x 3 machine loaded. Leave with :q
cd "$(dirname "$0")" || exit 1
exec cabal run -v0 clashi -- -isrc -XDataKinds -XDerivingStrategies -XDeriveAnyClass -XNoStarIsType -XTypeFamilies \
  -XViewPatterns -XNoImplicitPrelude -XTemplateHaskell -fplugin GHC.TypeLits.Extra.Solver \
  -fplugin GHC.TypeLits.Normalise -fplugin GHC.TypeLits.KnownNat.Solver -Wno-orphans src/Conv3x3.hs

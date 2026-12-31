-- | The size of the board. The game is 19 x 19.
module Board where

import Clash.Prelude

type Side     = 19
type SumShift = 2                -- how many low bits the sums over the board lose, to fit 16

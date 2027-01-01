-- | How the computer plays weaker on a lower level: to how much the network likes each move it adds some chance, and plays the best sum.
--
-- The chance is minus the logarithm of minus the logarithm of a random number, so on every level a move is played as often as the
-- network's own liking says, evened out more on the lower ones. A move that stands out is still played. Level 9 adds nothing.
-- One point of the board a tick; the 19 x 19 answers go by in 361. The table fills one memory block, and no multiplier of the network is used.
module Levels where

import Clash.Prelude hiding (at)
import Conv3x3 (Pocket)
import Data.Maybe (isNothing)
import Parts (Value)

type Level = Unsigned 4                                               -- 1 to 9

-- | How much chance, in sixteenths. Measured in whole games against KataGo's human network: design/draft/match.py.
muchChance :: Level -> Unsigned 6
muchChance l = $(listToVecTH [0 :: Unsigned 6, 48, 38, 31, 27, 25, 23, 21, 19, 0, 0, 0, 0, 0, 0, 0]) !! l

data Best a = Best { at :: Maybe a, sum' :: Signed 17 } deriving stock (Generic, Show, Eq) deriving anyclass NFDataX

levels
  :: forall a dom. (HiddenClockResetEnable dom, NFDataX a)
  => Signal dom Level -> Signal dom Bool -> Signal dom (Maybe (a, Value)) -> Signal dom (Best a)    -- a new board; an allowed point and its liking, in 512ths; two ticks later the best so far
levels level new points = best
 where
  -- 31 bits that run through all their values in 29 seconds before they come round. Ten new ones a tick
  bits  = register (1 :: BitVector 31) ((\b -> slice d20 d0 b ++# (slice d30 d21 b `xor` slice d27 d18 b)) <$> bits)
  luck  = rom table (unpack . slice d9 d0 <$> bits) :: Signal dom (Signed 10)
  table = $(listToVecTH [ round (32 * negate (log (negate (log ((fromIntegral k + 0.5) / 1024 :: Double))))) :: Signed 10 | k <- [0 .. 1023 :: Int] ])   -- in 32nds: from -65 to 244
  -- a multiplier of plain logic: one copy for each of the six bits
  more  = register 0 ((\l t -> fold (+) (imap (\i b -> if b then resize t `shiftL` (5 - fromIntegral i) else 0) (unpack (pack (muchChance l)) :: Vec 6 Bool))) <$> level <*> luck) :: Signal dom (Signed 17)
  best  = register (Best Nothing 0) ((\b n p m -> let c = if n then Best Nothing 0 else b in case p of
              { Just (i, v) | s <- resize v + m, isNothing (at c) || s > sum' c -> Best (Just i) s; _ -> c }) <$> best <*> register False new <*> register Nothing points <*> more)

topEntity :: Clock Pocket -> Reset Pocket -> Signal Pocket Level -> Signal Pocket Bool -> Signal Pocket Bool -> Signal Pocket (Unsigned 9) -> Signal Pocket Value -> Signal Pocket (Bool, Unsigned 9)
topEntity clk rst l n ok i v = withClockResetEnable clk rst enableGen ((\b -> maybe (False, 0) (True,) (at b)) <$> levels l n ((\o a x -> if o then Just (a, x) else Nothing) <$> ok <*> i <*> v))
{-# ANN topEntity (Synthesize { t_name = "levels", t_inputs = [ PortName "clk", PortName "rst", PortName "level", PortName "start", PortName "allowed", PortName "spot", PortName "liking" ]
  , t_output = PortProduct "" [ PortName "found", PortName "best" ] }) #-}
{-# OPAQUE topEntity #-}

-- | The two sides of the screen: what every turn of this game has cost.
--
-- Beside the board there is no point, so nothing there can say where, and no colour can say whose. Of what the rules of Go know, the player, the turn and the score are left, and a strip has one direction. So it is a row of lines
-- in black and white, one turn under the other, as thick as the score it moved.
--
--   A strip is a player: you on the left, the computer on the right, each in the colour of its stones.
--   A turn that costs a player points cuts a line out of the strip, in the colour of the other one, who has them now. Two rows of pixels are one point. So the strip is as long as the board has points, 361, and a cut as high as
--   one row of the board is as many points as lie on that row, 19. The first row of every line is the gap to the one before.
--   Lines lie in the order of the turns and never move. What one player loses the other one wins: how much deeper one strip is cut than the other is the lead, always. Its number stands at the foot of the one who leads.
--   A line that is still to come in this try is half gone to grey.
--
-- No line is known here, only what every row of pixels is. Two pages, as with the places of the screen: one is shown, the other one written, and all of it.
module Sides where

import Clash.Prelude
import Field (Level)
import Parts (delays, ram)

-- | What a row is: 0 it tells nothing, and the places of the screen show; 1 the player's own; 2 a line; 3 a line that is still to come.
type Row = Unsigned 2
-- | Which row: of your strip 0, or of the computer's 1; and how far down.
type Which = (Bit, Unsigned 10)

-- | A pixel of a strip: on the side of the computer; or on the edge of the board, two pixels that no line cuts.
data Spot = Spot { inStrip, right, edge :: Bool } deriving stock (Generic, Show) deriving anyclass (NFDataX, BitPack)

-- | What a row shows there, over everything else. The edge of the computer's strip breathes while it thinks. "ink": how much of the pixel the pen of the number covers, in thirds; and is that number still to come.
tint :: Bool -> Bool -> Spot -> Row -> (Unsigned 2, Bool) -> Maybe Level
tint whiteYou breath (Spot on' r e) a (ink, pale)
  | not on' || a == 0 = Nothing
  | otherwise = Just (if whiteYou /= r then complement tone else tone)                                                        -- for a black strip. A white one is its exact opposite
 where
  tone | e         = if breath && r then grey else own
       | ink /= 0  = if pale then (case ink of { 1 -> 42; 2 -> 71; _ -> grey }) else case ink of { 1 -> 90; 2 -> -91; _ -> -15 }
       | otherwise = case a of { 2 -> -15; 3 -> grey; _ -> own }
  own = 14; grey = 99                                                                                                         -- five parts of the player's own, three of the other one's

-- | Which page is shown, the beam with what it is on, are you White, does the edge breathe, the pen three ticks after the beam, and the rows as they are written. Out, three ticks after the beam: the grey of this pixel.
sides :: HiddenClockResetEnable dom => Signal dom Bit -> Signal dom (Unsigned 10, Unsigned 10, Spot) -> Signal dom Bool -> Signal dom Bool -> Signal dom (Unsigned 2, Bool) -> Signal dom (Maybe (Which, Row)) -> Signal dom (Maybe Level)
sides page beam white breath pen rows = tint <$> white <*> breath <*> delays d3 (Spot False False False) ((\(_, _, s) -> s) <$> beam) <*> row <*> pen
 where
  -- the left half of a line looks at your strip, the right half at the other one: so a row is known long before its first pixel, but for the left edge of the screen, and there it is in time
  row = ram (SNat @4096) ((\p (x, y, _) -> bitCoerce (p, boolToBit (x >= 400), y)) <$> page <*> beam) ((\p m -> (\(w, a) -> (bitCoerce (complement p, w) :: Unsigned 12, a)) <$> m) <$> page <*> rows)

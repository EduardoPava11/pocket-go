-- | The screen of the 19 x 19 game, in the four shades of a Game Boy.
--
-- There is no picture in memory. While the screen is drawn, pixel by pixel, the circuit asks: which point of the board
-- is this, what lies on it, and which pixel of that shape is it? Four shades are exactly what Go needs:
-- 0 the white stones, 1 the wood, 2 the lines, 3 the black stones.
module Screen where

import Clash.Prelude
import qualified Prelude as P
import Conv3x3 (Pocket)
import Shapes

type Shade = Unsigned 2
type Px    = Unsigned 10

-- | How big everything is. A "square" is the room for one stone.
data Size = Size { width, height, lineTicks, frameLines, square, left', top', side, big :: Px } deriving stock (Generic, Show) deriving anyclass NFDataX

small, large :: Size
small = Size 160 144 375 275 7 5 5 145 1                       -- the Game Boy's own 160 x 144: each pixel is 10 x 10 on the Pocket
large = Size 320 288 625 330 15 1 1 292 2                      -- twice as fine: each pixel is 5 x 5 on the Pocket

data Scene = Scene
  { cursor, lastMove :: (Unsigned 5, Unsigned 5), whiteNext :: Bool
  , takenByBlack, takenByWhite :: Vec 3 (Unsigned 4)            -- three digits each
  , blackWins :: Unsigned 7 }                                   -- of 100
  deriving stock (Generic, Show) deriving anyclass NFDataX

data Beam = Beam { x, y :: Px, col, line :: Unsigned 5, inX, inY :: Px, spot :: Unsigned 9, first :: Unsigned 9 }
  deriving stock (Generic, Show) deriving anyclass NFDataX

-- | The beam goes to the next pixel. It counts board points as it goes, so nothing is ever divided.
step :: Size -> Beam -> Beam
step z b
  | x b + 1 /= lineTicks z = let b' = b { x = x b + 1 } in
      if x b' == left' z then b' { col = 0, inX = 0, spot = first b }
      else if inX b + 1 == square z then b' { col = if col b == 31 then 31 else col b + 1, inX = 0, spot = spot b + 1 } else b' { inX = inX b + 1 }
  | otherwise = let b' = b { x = 0, col = 31, inX = 0 } in
      if y b + 1 == frameLines z then b' { y = 0, line = 31, inY = 0, first = 0 }
      else let c = b' { y = y b + 1 } in
        if y c == top' z then c { line = 0, inY = 0, first = 0 }
        else if inY b + 1 == square z then c { line = if line b == 31 then 31 else line b + 1, inY = 0, first = if line b < 18 then first b + 19 else first b } else c { inY = inY b + 1 }

-- | The shade of one pixel.
shade :: Size -> Vec 16 (BitVector 32) -> Scene -> Beam -> Unsigned 2 -> Shade
shade z shape s b here
  | x b >= edge   = panel
  | not on        = 1
  | bracket       = 3
  | here == 1 && form /= 0 = if dot then 0 else 3
  | here == 2 && form == 2 = if dot then 3 else 0
  | here == 2 && form == 1 = 2
  | onLine        = 2
  | otherwise     = 1
 where
  edge = side z - 2 * big z
  on   = col b < 19 && line b < 19
  mid  = square z `shiftR` 1
  form = look shape (inX b) (inY b)
  look v i j = slice d1 d0 ((v !! j) `shiftR` (2 * fromIntegral i))
  star n = n == 3 || n == 9 || n == 15
  near a = a + big z >= mid && a <= mid + big z
  onLine = (inX b == mid && (line b /= 0 || inY b >= mid) && (line b /= 18 || inY b <= mid))
        || (inY b == mid && (col b /= 0 || inX b >= mid) && (col b /= 18 || inX b <= mid))
        || (star (col b) && star (line b) && near (inX b) && near (inY b))
  dot  = (col b, line b) == lastMove s && near (inX b) && near (inY b)
  far  = square z - 1
  -- the cursor: the four corners of the square
  bracket = (col b, line b) == cursor s && (inX b < big z || inX b > far - big z || inY b < big z || inY b > far - big z)
            && (inX b <= 2 * big z - 1 + (big z - 1) || inX b + 2 * big z + (big z - 1) > far) && (inY b <= 2 * big z - 1 + (big z - 1) || inY b + 2 * big z + (big z - 1) > far)
  -- the side: Black's stone and what Black took, White's below, and between them the chance to win
  u = x b - side z
  panel | Just v <- stoneAt (6 * big z) = if v == 0 then 1 else 3
        | Just v <- stoneAt (height z - 26 * big z) = if v == 0 then 1 else if v == 1 then 2 else 0
        | number (16 * big z) (takenByBlack s) || number (height z - 16 * big z) (takenByWhite s) = 3
        | u >= 3 * big z && u < 8 * big z && y b >= barTop && y b < barTop + bar = if y b < barTop + (if big z == 1 then resize wins else shiftL (resize wins) 1) then 3 else 0
        | mark        = 3
        | otherwise   = 1
  barTop = 31 * big z; bar = 75 * big z
  wins = (blackWins s `shiftR` 1) + (blackWins s `shiftR` 2) :: Unsigned 7
  stoneAt t | u >= 2 * big z && u < 2 * big z + square z && y b >= t && y b < t + square z = Just (look shape (u - 2 * big z) (y b - t))
            | otherwise = Nothing
  -- a small bar under the stone of the player to move
  mark = u >= 2 * big z && u < 2 * big z + square z && y b >= m && y b < m + big z where m = if whiteNext s then height z - 28 * big z - big z + 1 else 14 * big z
  number t v = y b >= t && y b < t + 5 * big z && u < 11 * big z && cell < 3 && dx < 3 && testBit ((glyphs !! (v !! cell)) `shiftR` (fromIntegral (3 * dy + dx))) 0
   where
    half w = if big z == 1 then w else w `shiftR` 1
    ux = half u; cell = resize (ux `shiftR` 2) :: Unsigned 3; dx = ux .&. 3; dy = half (y b - t)
  glyphs = $(listToVecTH (P.map (P.fromInteger :: Integer -> BitVector 15) digits))

screen :: HiddenClockResetEnable dom => Size -> Vec 16 (BitVector 32) -> Signal dom Scene -> Signal dom (Maybe (Unsigned 9, Unsigned 2)) -> (Signal dom Shade, Signal dom Bool, Signal dom Bool)
screen z shape scene put = (register 1 (shade z shape <$> scene <*> now <*> here), register False (seen <$> now), register False ((\b -> x b == 0 && y b == 0) <$> now))
 where
  b0 = Beam 0 0 31 31 0 0 0 0
  now = register b0 next; next = step z <$> now
  here = blockRamU NoClearOnReset (SNat @512) (spot <$> next) put
  seen b = x b < width z && y b < height z

type In  a = Signal Pocket a
type Out = Signal Pocket (Shade, Bool, Bool)
small160, large320 :: Clock Pocket -> Reset Pocket -> In Bool -> In (Unsigned 9) -> In (Unsigned 2) -> In (Unsigned 5, Unsigned 5) -> In (Unsigned 5, Unsigned 5) -> In Bool -> In (Vec 3 (Unsigned 4)) -> In (Vec 3 (Unsigned 4)) -> In (Unsigned 7) -> Out
small160 = wired small $(listToVecTH (P.map (P.fromInteger :: Integer -> BitVector 32) (stone 7)))
large320 = wired large $(listToVecTH (P.map (P.fromInteger :: Integer -> BitVector 32) (stone 15)))
wired z shape clk rst pv pa px c l w tb tw win = withClockResetEnable clk rst enableGen (bundle (screen z shape (Scene <$> c <*> l <*> w <*> tb <*> tw <*> win) ((\ok a v -> if ok then Just (a, v) else Nothing) <$> pv <*> pa <*> px)))
{-# INLINE wired #-}
{-# ANN small160 (Synthesize { t_name = "screen160", t_inputs = [ PortName "clk", PortName "rst", PortName "put", PortName "spot", PortName "stone", PortName "cursor", PortName "last", PortName "white_next", PortName "by_black", PortName "by_white", PortName "wins" ], t_output = PortProduct "" [ PortName "shade", PortName "seen", PortName "frame" ] }) #-}
{-# OPAQUE small160 #-}
{-# ANN large320 (Synthesize { t_name = "screen320", t_inputs = [ PortName "clk", PortName "rst", PortName "put", PortName "spot", PortName "stone", PortName "cursor", PortName "last", PortName "white_next", PortName "by_black", PortName "by_white", PortName "wins" ], t_output = PortProduct "" [ PortName "shade", PortName "seen", PortName "frame" ] }) #-}
{-# OPAQUE large320 #-}

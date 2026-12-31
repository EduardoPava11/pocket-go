-- | The whole screen of the Pocket: 800 x 720, the finest picture it takes, in four shades.
--
-- No picture is stored. For every pixel the circuit asks: which point of the board is this, what lies on it, and which
-- pixel of that shape is it? The board is 19 squares of 37 pixels, the full height. The strip beside it, 80 wide, shows the
-- stones taken, whose turn it is, and the game so far: a row for every move, black as wide as Black's chance to win.
module Display where

import Clash.Prelude
import qualified Prelude as P
import Conv3x3 (Pocket)
import Shapes

type Shade  = Unsigned 2                                     -- 0 lightest, 1 the wood, 2 the lines, 3 darkest
type Px     = Unsigned 10
type Letter = Unsigned 5                                     -- 0 to 9, then the letters in "Shapes"
type Word4  = Vec 4 Letter

-- | What lies on a point: a stone, and a mark. Marks: 1 Black's point, 2 White's point, 8 + n the number n.
data Point = Point { stoneOf :: Unsigned 2, markOf :: Unsigned 4 } deriving stock (Generic, Show) deriving anyclass (NFDataX, BitPack)

data Scene = Scene
  { cursor, lastMove :: (Unsigned 5, Unsigned 5), whiteNext, thinking :: Bool    -- line 31: nowhere
  , byBlack, byWhite :: Word4                                -- stones taken
  , movesShown, viewing :: Unsigned 9                        -- how many rows the game so far has, and which of them is on the board
  , wordsOn :: Bool, chosen :: Unsigned 4, says :: Vec 16 Word4 }   -- the menu or the result, in place of the game so far
  deriving stock (Generic, Show) deriving anyclass NFDataX

data Beam = Beam { x, y :: Px, col, line :: Unsigned 5, inX, inY :: Unsigned 6, spot, first :: Unsigned 9 }
  deriving stock (Generic, Show) deriving anyclass NFDataX

-- 840 x 736 ticks a frame: 60.05 frames a second at 37.125 MHz, half the chip's own clock
leftOf, topOf, strip :: Px
leftOf = 8; topOf = 8; strip = 716

-- | To the next pixel. It counts board points as it goes, so nothing is ever divided.
step :: Beam -> Beam
step b
  | x b /= 839 = let b' = b { x = x b + 1 } in
      if x b' == leftOf then b' { col = 0, inX = 0, spot = first b }
      else if inX b == 36 then b' { col = if col b == 31 then 31 else col b + 1, inX = 0, spot = spot b + 1 } else b' { inX = inX b + 1 }
  | otherwise = let b' = b { x = 0, col = 31, inX = 0 } in
      if y b == 735 then b' { y = 0, line = 31, inY = 0, first = 0 }
      else let c = b' { y = y b + 1 } in
        if y c == topOf then c { line = 0, inY = 0, first = 0 }
        else if inY b == 36 then c { line = if line b == 31 then 31 else line b + 1, inY = 0, first = if line b < 18 then first b + 19 else first b } else c { inY = inY b + 1 }

-- | The shade of one pixel, given what lies on its point and the row of the game so far.
shade :: Scene -> Unsigned 6 -> Beam -> Point -> Unsigned 7 -> Shade
shade s tick b here past = if x b >= strip - 2 then side else board
 where
  board
    | not on                            = 1
    | bracket                           = 3
    | stoneOf here /= 0                 = if form == 0 then ground else if near 6 && (isLast || marked) then other else stoneShade
    | marked && near 6                  = if near 5 && markOf here == 2 then 0 else 3
    | testBit (markOf here) 3 && disc   = if ink (resize (markOf here .&. 7)) (third (inX b - 11)) (third (inY b - 8)) && inX b >= 11 && inY b >= 8 then 0 else 2
    | otherwise                         = ground
  on       = col b < 19 && line b < 19
  marked   = markOf here == 1 || markOf here == 2
  other    = if stoneOf here == 1 then 0 else 3 :: Shade
  isLast   = (line b, col b) == lastMove s && diamond 7
  -- one stone for both: the light on a black one lies where the shadow of a white one does, turned round
  form     = if stoneOf here == 2 then look (36 - inX b) (36 - inY b) else look (inX b) (inY b)
  look :: Unsigned 6 -> Unsigned 6 -> Unsigned 2
  look i j = unpack (slice d1 d0 ((stones !! j) `shiftR` (2 * fromIntegral i))) :: Unsigned 2
  stones   = $(listToVecTH (P.map (P.fromInteger :: Integer -> BitVector 74) (bigStone 37)))
  stoneShade = if stoneOf here == 1 then (if form == 3 then 2 else 3) else case form of { 1 -> 3; 3 -> 1; _ -> 0 }
  from18 a = if a >= 18 then a - 18 else 18 - a
  dx = from18 (inX b); dy = from18 (inY b)
  near n    = dx <= n && dy <= n
  diamond n = dx + dy <= n
  disc      = form /= 0 && dx <= 14 && dy <= 14 && dx + dy <= 20
  star n    = n == 3 || n == 9 || n == 15
  ground
    | (dx == 0 && (line b /= 0 || inY b >= 18) && (line b /= 18 || inY b <= 18)) || (dy == 0 && (col b /= 0 || inX b >= 18) && (col b /= 18 || inX b <= 18)) = 2
    | dx <= 1 && (col b == 0 || col b == 18) && (line b /= 0 || inY b >= 17) && (line b /= 18 || inY b <= 19) = 2
    | dy <= 1 && (line b == 0 || line b == 18) && (col b /= 0 || inX b >= 17) && (col b /= 18 || inX b <= 19) = 2
    | star (col b) && star (line b) && diamond 5 && near 4 = 2
    | otherwise = 1
  -- the cursor: four thick corners round the square
  bracket = (line b, col b) == cursor s && (dx >= 15 || dy >= 15) && dx >= 9 && dy >= 9

  -- the strip
  u = x b - strip
  side
    | x b < strip || u >= 80            = 1
    | Just f <- stoneAt 8               = if f == 0 then 1 else if f == 3 then 2 else 3
    | Just f <- stoneAt 675             = case f of { 0 -> 1; 1 -> 3; 3 -> 1; _ -> 0 }
    | u >= 21 && u < 58 && ((not (whiteNext s) && y b >= 49 && y b < 54) || (whiteNext s && y b >= 666 && y b < 671)) = if thinking s && testBit (truncateB (u - resize tick) :: Unsigned 6) 3 then 1 else 3
    | rowsOf 62 21                      = if letter (byBlack s) (y b - 62) then 3 else 1
    | rowsOf 637 21                     = if letter (byWhite s) (y b - 637) then 3 else 1
    | not (rowsOf 98 516)               = 1
    | wordsOn s                         = if not (rowsOf 100 512) then 1 else let c = resize (wordRow :: Unsigned 5) == chosen s; i = inWord >= 5 && inWord < 26 && letter (says s !! wordRow) (resize inWord - 5) in if c then (if i then 0 else 3) else if i then 3 else 1
    | rowsOf 100 512 && u >= 2 && u < 78 = if now < movesShown s then (if u - 2 < resize past then (if now > viewing s then 2 else 3) else if now > viewing s then 1 else 0) else if u == 40 && testBit (y b) 2 then 2 else 1
    | otherwise                         = 2
  rowsOf t n = y b >= t && y b < t + n
  stoneAt t = if u >= 21 && u < 58 && rowsOf t 37 then Just (let i = resize (u - 21); j = resize (y b - t) in if t > 300 then look (36 - i) (36 - j) else look i j) else Nothing
  now     = rowNow s (y b)
  inStrip = y b - 100
  wordRow = truncateB (inStrip `shiftR` 5) :: Unsigned 5
  inWord  = truncateB inStrip :: Unsigned 5
  letter :: Word4 -> Px -> Bool
  letter w v = u >= 4 && u < 76 && ink (w !! cell) (third (resize inCell)) (third (resize v))
  (cell, inCell) = let v = u - 4 in if v < 18 then (0 :: Unsigned 2, v) else if v < 36 then (1, v - 18) else if v < 54 then (2, v - 36) else (3, v - 54)
  -- letters are 5 x 7 dots of 3 x 3 pixels
  ink :: Letter -> Unsigned 5 -> Unsigned 5 -> Bool
  ink g i j = i < 5 && j < 7 && testBit ((letters !! g) `shiftR` fromIntegral (5 * resize j + resize i :: Unsigned 7)) 0
  letters = $(listToVecTH (P.map (P.fromInteger :: Integer -> BitVector 35) alphabet))
  third :: Unsigned 6 -> Unsigned 5
  third a = thirds !! a
  thirds = $(listToVecTH [ P.fromIntegral (i `P.div` 3) :: Unsigned 5 | i <- [0 .. 63 :: Int] ])

-- | The game so far: four pixels a move at first, then two, then one, so 512 moves fit.
rowNow :: Scene -> Px -> Unsigned 9
rowNow s at = truncateB ((at - 100) `shiftR` (if movesShown s <= 128 then 2 else if movesShown s <= 256 then 1 else 0))

-- | "on" is true in the ticks where the picture moves on by a pixel: every second one on the chip, where a pixel takes two ticks.
display :: HiddenClockResetEnable dom => Signal dom Bool -> Signal dom Scene -> Signal dom (Maybe (Unsigned 9, Point)) -> Signal dom (Maybe (Unsigned 9, Unsigned 7)) -> (Signal dom Shade, Signal dom Bool, Signal dom Bool)
display on scene put chance = (register 1 (shade <$> scene <*> tick <*> now <*> here <*> past), register False (seen <$> now), register False (atStart <$> now))
 where
  now  = register (Beam 0 0 31 31 0 0 0 0) next; next = (\g b -> if g then step b else b) <$> on <*> now
  here = blockRamU NoClearOnReset (SNat @512) (spot <$> next) put
  past = blockRamU NoClearOnReset (SNat @512) (rowNow <$> scene <*> (y <$> next)) chance
  tick = register 0 ((\g t b -> if g && atStart b then t + 1 else t) <$> on <*> tick <*> now)
  seen b = x b < 800 && y b < 720
  atStart b = x b == 0 && y b == 0

type In a = Signal Pocket a
topEntity :: Clock Pocket -> Reset Pocket -> In Bool -> In (Unsigned 9) -> In Point -> In Bool -> In (Unsigned 9) -> In (Unsigned 7) -> In (Unsigned 5, Unsigned 5) -> In (Unsigned 5, Unsigned 5)
  -> In Bool -> In Bool -> In Word4 -> In Word4 -> In (Unsigned 9) -> In (Unsigned 9) -> In Bool -> In (Unsigned 4) -> In (Vec 16 Word4) -> Signal Pocket (Shade, Bool, Bool)
topEntity clk rst pv pa p cv ca c cur la w th bb bw n vw on ch sa = withClockResetEnable clk rst enableGen (bundle (display (pure True)
  (Scene <$> cur <*> la <*> w <*> th <*> bb <*> bw <*> n <*> vw <*> on <*> ch <*> sa) (maybe' <$> pv <*> pa <*> p) (maybe' <$> cv <*> ca <*> c)))
 where maybe' ok a v = if ok then Just (a, v) else Nothing
{-# ANN topEntity (Synthesize { t_name = "display", t_inputs = [ PortName "clk", PortName "rst", PortName "put", PortName "spot", PortName "point", PortName "past", PortName "past_move", PortName "past_chance", PortName "cursor", PortName "last"
  , PortName "white_next", PortName "thinking", PortName "by_black", PortName "by_white", PortName "moves", PortName "viewing", PortName "words_on", PortName "chosen", PortName "words" ], t_output = PortProduct "" [ PortName "shade", PortName "seen", PortName "frame" ] }) #-}
{-# OPAQUE topEntity #-}

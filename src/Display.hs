-- | The whole screen of the Pocket: 800 x 720, the finest picture it takes.
--
-- No picture is stored. The screen is 21 x 19 places of one word each, 20 bits: what stands on this point, and which lines go on from it? The 19 columns in the middle are the
-- 19 x 19 points, in the largest square there is, 38 pixels from line to line. The first and the last column are the strips beside it. Whether those words say the board, the maze of
-- all that was tried, or the menu: this circuit does not know. It asks for every pixel which place it is in, how far it is from the middle of it, and what that makes it.
--
-- Three things make up all pictures, and each has one meaning everywhere.
--   A line is a way: here one can go on. Where there is none, there is a wall. Your own way is strong.
--   A stone that is full stands here. One that you can look through is still to come. Its number is points.
--   A colour says whose ("Field"): stones shine along the lines, on the board as in the maze. Black and white are the players' alone.
-- Four corners are you.
module Display where

import Clash.Prelude
import qualified Prelude as P
import Conv3x3 (Pocket)
import Field (Colour, Level, Over (..), Under (..), field, shine)
import Parts (delays, ram)
import Shapes (letters, slim)

type Px   = Unsigned 10
type Spot = (Unsigned 5, Unsigned 5)                         -- a place: its row, 0 to 18, and its column, 0 to 20: 0 and 20 are the strips. Row 31: nowhere

-- | A place, 20 bits, the first one on top.
data Place = Place
  { on' :: Unsigned 2                                        -- the ground: 0 the land of this point, 1 Black leads, 2 nobody does, 3 White leads
  , what :: Unsigned 2                                       -- 0 nothing, 1 a black stone, 2 a white one, 3 a letter
  , veil :: Unsigned 2                                       -- 0 it is there; 1 it is still to come; 2 the same, fainter
  , tens, ones :: Unsigned 4                                 -- its number. Tens 10: a smaller stone without one, by its ones. Tens 11: the newest stone. With nothing there, ones 1: a star point, 2: nobody has been here yet. A letter has both
  , across, along :: Bool                                    -- its lines to the left and right, or up and down, are strong
  , left, right, up, down :: Bool }                          -- where lines go on
  deriving stock (Generic, Show) deriving anyclass (NFDataX, BitPack)

data Scene = Scene
  { you, when :: Spot                                        -- the places with four corners: where you are, and when
  , whiteYou, thinking :: Bool }                             -- your colour; the computer thinks: the stone of the next move breathes
  deriving stock (Generic, Show) deriving anyclass (NFDataX, BitPack)

-- | What is painted. A page is written while the other one is shown, and all of it. "turn" shows it with the next picture, together with what "Scene" says then; or (False) only that.
data Paint = Paint
  { puts :: Maybe (Spot, Place)
  , lands :: Maybe (Unsigned 9, (Level, Level))              -- whose a point is, counted along the lines: with the side to move next, and if the other one were
  , heard :: Maybe (Unsigned 5, Unsigned 5)                  -- all 361 have been told: their news comes from this point
  , turn :: Maybe Bool }
  deriving stock (Generic, Show) deriving anyclass NFDataX

nothing' :: Paint
nothing' = Paint Nothing Nothing Nothing Nothing

type Off = Signed 6
-- | The pixel: where on the screen, in which place, and how far from the middle of it. The two pixels between the square and a strip are the wall round the board; they belong to the square's place.
data Beam = Beam { x, y :: Px, row, col :: Unsigned 5, i, j :: Off, wall :: Bool, first :: Unsigned 9 } deriving stock (Generic, Show) deriving anyclass NFDataX

-- 840 x 736 ticks a frame: 60.05 frames a second at 37.125 MHz, half the chip's own clock
-- | To the next pixel. It counts places as it goes, so nothing is ever divided.
step :: Beam -> Beam
step b
  | x b == 839 = let c = b { x = 0, col = 0, i = -18, wall = False } in
      if y b == 735 then c { y = 0, row = 0, j = -18, first = 0 }
      else if j b == 18 then c { y = y b + 1, row = satSucc SatBound (row b), j = -19, first = first b + 21 }
      else c { y = y b + 1, j = j b + 1 }
  | x b == 36  = n { col = 1, i = -21, wall = True }
  | x b == 38  = n { i = -19, wall = False }
  | x b == 760 = n { i = 19, wall = True }
  | x b == 762 = n { col = 20, i = -18, wall = False }
  | i b == 18 && col b /= 20 = n { col = col b + 1, i = -19 }
  | otherwise  = n { i = satSucc SatBound (i b) }
 where n = b { x = x b + 1 }

-- | Three ticks from a place to what a pixel of it shows. First the squares of the distances
data One = One { p1 :: Place, i1, j1 :: Off, ii, jj, aa, bb :: Unsigned 10, wall1, mine :: Bool } deriving stock (Generic, Show) deriving anyclass NFDataX
-- | then the distance from the middle, and which dot of which digit or letter this is
data Two = Two { p2 :: Place, i2, j2 :: Off, far, lit :: Unsigned 10, wall2, mine2 :: Bool, digit :: Unsigned 4, dot :: Unsigned 5, letter :: Unsigned 6, dot' :: Unsigned 6 } deriving stock (Generic, Show) deriving anyclass NFDataX
-- | and what is there.
data Three = Three { p3 :: Place, line, inside, rim, light, written, spelt, ring, corner, edge, dark :: Bool } deriving stock (Generic, Show) deriving anyclass NFDataX

squares :: Off -> Unsigned 10
squares = asyncRom $(listToVecTH [ P.fromIntegral (v * v) :: Unsigned 10 | k <- [0 .. 63 :: Int], let v = if k > 31 then k - 64 else k ]) . (bitCoerce :: Off -> Unsigned 6)

one :: Spot -> Spot -> Bool -> Beam -> Place -> One
one u w breath b p = One { p1 = if breath && col b == 20 && veil p == 1 then p { veil = 2 } else p, i1 = i b, j1 = j b, ii = squares (i b), jj = squares (j b), aa = squares (i b + tilt), bb = squares (j b + tilt), wall1 = wall b, mine = not (wall b) && (here u || here w) }
 where here s = s == (row b, col b)
       tilt = if what p == 2 then 3 else -3                  -- the light on a black stone lies where the shadow of a white one does, turned round

two :: One -> Two
two o = Two { p2 = p, i2 = i1 o, j2 = j1 o, far = ii o + jj o, lit = aa o + bb o, wall2 = wall1 o, mine2 = mine o
            , digit = if left' then tens p else ones p, dot = if fits 12 u && fits 21 v then third v `shiftL` 2 + third u else 31
            , letter = truncateB (bitCoerce (tens p, ones p) :: Unsigned 8), dot' = if fits 20 s && fits 28 t then let r = resize (quarter t) in r `shiftL` 2 + r + resize (quarter s) else 63 }
 where
  p = p1 o; double = tens p /= 0; left' = double && i1 o < 0
  -- digits are 4 x 7 dots of three pixels, letters 5 x 7 of four
  u = i1 o + (if left' then 13 else if double then -2 else 6); v = j1 o + 10
  s = i1 o + 10; t = j1 o + 14
  fits n a = a >= 0 && a < n
  third a = asyncRom $(listToVecTH [ P.fromIntegral (k `P.div` 3) :: Unsigned 5 | k <- [0 .. 31 :: Int] ]) (truncateB (bitCoerce a :: Unsigned 6) :: Unsigned 5)
  quarter a = truncateB (bitCoerce (a `shiftR` 2) :: Unsigned 6) :: Unsigned 3

three :: Two -> Three
three o = Three
  { p3 = p, line = (left p && a <= 0 || right p && a >= 0) && thin (across p) b || (up p && b <= 0 || down p && b >= 0) && thin (along p) a || what p == 0 && tens p == 0 && (ones p == 1 && d <= 17 || ones p == 2 && d <= 2)
  , inside = d <= outer, rim = d > 282, light = d <= 196 && lit o > 240, edge = d > inner
  , written = tens p < 10 && dot o /= 31 && testBit (asyncRom digits (digit o)) (fromIntegral (dot o)), spelt = dot' o /= 63 && testBit (asyncRom glyphs (letter o)) (fromIntegral (dot' o))
  , ring = tens p == 11 && d > 42 && d <= 90
  , corner = mine2 o && a' <= 18 && b' <= 18 && (a' >= 14 || b' >= 14) && a' >= 9 && b' >= 9
  , dark = wall2 o && not (if a < 0 then left p else right p) || mine2 o && a' <= 17 && b' <= 17 && (a' >= 15 || b' >= 15) && a' >= 10 && b' >= 10 }
 where
  p = p2 o; a = i2 o; b = j2 o; d = far o; a' = abs a; b' = abs b
  thin strong v = v == 0 || strong && (v == 1 || v == -1)
  -- five sizes: 37 pixels, 31, 25, 19, 13. A stone that is still to come has an edge of its own
  (outer, inner) = if tens p /= 10 then (331, 256) else case ones p of { 0 -> (331, 256); 1 -> (231, 169); 2 -> (148, 100); 3 -> (84, 49); _ -> (38, 16) } :: (Unsigned 10, Unsigned 10)
  digits = $(listToVecTH (P.map (P.fromInteger :: Integer -> BitVector 28) (P.take 16 (slim P.++ P.repeat 0))))
  glyphs = $(listToVecTH (P.map (P.fromInteger :: Integer -> BitVector 35) letters))

-- | Which wall this is, who you are, and what the pixel shows.
tone :: Bool -> Bool -> Three -> (Under, Over)
tone isWall me t
  | isWall        = if dark t then (Under 2 True, Clear) else (Under 0 (line t), Clear)
  | corner t      = (land, Grey (body (if dark t then me else not me)))
  | what p == 3   = (land, if spelt t then (if veil p == 0 then Grey (body me) else Veil (veil p == 2) me) else Clear)
  | what p == 0 || not (inside t) = (land, Clear)
  | ring t || number = (land, Grey (body (not white)))
  | veil p /= 0   = (land, if edge t then Grey (body white) else Veil (veil p == 2) white)
  | otherwise     = (land, Grey (let l = if rim t then 127 else if light t then 84 else 14 in if white then complement l else l))
 where
  p = p3 t; white = what p == 2; land = Under (on' p) (line t)
  number = written t && (tens p /= 0 || ones p /= 0)
  body w = if w then -15 else 14 :: Level

-- | "on" is true in the ticks where the picture moves on by a pixel: every second one, because a pixel takes two ticks. "skip": straight to the last line, only for a simulator
-- that needs no picture. Out: the colour of a pixel, is it on the screen, is it the first; and is a painted page still waiting to be shown: until then nobody may paint.
display :: forall dom. HiddenClockResetEnable dom => Signal dom Bool -> Signal dom Bool -> Signal dom Scene -> Signal dom Paint -> (Signal dom Colour, Signal dom Bool, Signal dom Bool, Signal dom Bool)
display skip on told' paint = (shine shows ground', late d6 (seen <$> now), late d6 (atStart <$> now), (/= Nothing) <$> waits)
 where
  now  = register (Beam 0 0 0 0 (-18) (-18) False 0) next; next = (\k g b -> if k then b { x = 839, y = 719 } else if g then step b else b) <$> skip <*> on <*> now
  -- two pages: one is shown, the other one painted. They change places between two pictures
  page  = register (0 :: Bit) (mux turns (complement <$> page) page)
  waits = register Nothing ((\w t s -> case t of { Just p -> Just (p || w == Just True); _ -> if s then Nothing else w }) <$> waits <*> (turn <$> paint) <*> over')
  over' = (\g b -> g && x b == 839 && y b == 735) <$> on <*> now
  turns = (\w s -> s && w == Just True) <$> waits <*> over'
  scene = regEn (Scene (31, 0) (31, 0) False False) ((\w s -> s && w /= Nothing) <$> waits <*> over') told'
  spot b = first b + resize (col b) :: Unsigned 9
  told  = register Nothing (puts <$> paint)
  here  = unpack <$> ram (SNat @1024) (bitCoerce <$> bundle (page', spot <$> next)) ((\g m -> fmap (\((r, c), v) -> (bitCoerce (complement g, resize r * 21 + resize c :: Unsigned 9), pack v)) m) <$> page <*> told) :: Signal dom Place
  page' = mux turns (complement <$> page) page
  -- what a pixel shows
  s1 = register' (one . you <$> scene <*> (when <$> scene) <*> ((&&) . thinking <$> scene <*> beat) <*> now <*> here)
  s2 = register' (two <$> s1)
  s3 = register' (three <$> s2)
  shows = register (Under 0 False, Clear) (tone <$> register' (wall2 <$> s2) <*> (whiteYou <$> scene) <*> s3)
  beat = (\t -> testBit (t :: Unsigned 5) 4) <$> tick; tick = register 0 ((\g t b -> if g && atStart b then t + 1 else t) <$> on <*> tick <*> now)
  -- the stones that are there shine along the lines, on the board and in the maze: the land hears of them as they are painted
  stones = fmap (\((r, c), v) -> (resize r * 19 + resize c - 1 :: Unsigned 9, (if veil v == 0 && what v /= 3 then what v else 0, (boolToBit (right v), boolToBit (down v))))) . inSquare <$> told
  inSquare m = case m of { Just ((_, c), _) | c == 0 || c == 20 -> Nothing; _ -> m }
  ground' = field on (x <$> now) (y <$> now) stones (lands <$> paint) (heard <$> paint)
  late :: SNat n -> Signal dom Bool -> Signal dom Bool
  late n = delays n False
  register' :: NFDataX a => Signal dom a -> Signal dom a
  register' = delay (deepErrorX "the first ticks")
  seen b = x b < 800 && y b < 720
  atStart b = x b == 0 && y b == 0

type In a = Signal Pocket a
topEntity :: Clock Pocket -> Reset Pocket -> In Bool -> In Bool -> In Bool -> In Spot -> In Place -> In Bool -> In (Unsigned 9) -> In (Level, Level) -> In Bool -> In (Unsigned 5, Unsigned 5) -> In Bool -> In Bool -> In Scene -> Signal Pocket (Colour, Bool, Bool, Bool)
topEntity clk rst skip moves pv ps p lv la l hv h tv t s = withClockResetEnable clk rst enableGen (bundle (display skip moves s (Paint <$> (maybe' <$> pv <*> ((,) <$> ps <*> p)) <*> (maybe' <$> lv <*> ((,) <$> la <*> l)) <*> (maybe' <$> hv <*> h) <*> (maybe' <$> tv <*> t))))
 where maybe' ok a = if ok then Just a else Nothing
{-# ANN topEntity (Synthesize { t_name = "display", t_inputs = [ PortName "clk", PortName "rst", PortName "skip", PortName "on", PortName "put", PortName "spot", PortName "place", PortName "land", PortName "point", PortName "levels"
  , PortName "heard", PortName "source", PortName "turn", PortName "with_page", PortName "scene" ], t_output = PortProduct "" [ PortName "rgb", PortName "seen", PortName "first", PortName "waits" ] }) #-}
{-# OPAQUE topEntity #-}

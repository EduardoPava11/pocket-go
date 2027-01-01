-- | The whole screen of the Pocket: 800 x 720, the finest picture it takes.
--
-- No picture is stored. The screen is 21 x 19 places of one word each, 20 bits: what stands on this point, and which lines go on from it? The 19 columns in the middle are the
-- 19 x 19 points, in the largest square there is, 38 pixels from line to line. The first and the last column are the strips beside it. Whether those words say the board, the maze of
-- all that was tried, or the menu: this circuit does not know. It asks for every pixel which place it is in, how far it is from the middle of it, and what that makes it.
-- Beside the board the strips tell the game instead: what every turn has cost ("Sides"). Of their places only the numbers are left.
--
-- Four things make up all pictures, and each has one meaning everywhere.
--   A line is a way: here one can go on. A room shows it from the inside: where no line goes on there is a wall, and where none goes at all there is rock.
--   A stone that is full stands here. One that you can look through is still to come. Its number is points.
--   A colour says whose ("Field"): stones shine along the lines, on the board as in the maze.
--   Black and white are the players' alone: the rock has the computer's tone, the walls that you have cut into it have yours.
-- Four corners are you.
module Display where

import Clash.Prelude
import Clash.Prelude.ROM.Blob (MemBlob, memBlobTH, romBlob)
import qualified Prelude as P
import Conv3x3 (Pocket)
import Field (Colour, Level, Over (..), Under (..), field, shine)
import qualified Letters
import Parts (delays, ram)
import qualified Sides
import Sides (sides)

type Px   = Unsigned 10
type Spot = (Unsigned 5, Unsigned 5)                         -- a place: its row, 0 to 18, and its column, 0 to 20: 0 and 20 are the strips. Row 31: nowhere

-- | A place, 20 bits, the first one on top.
data Place = Place
  { on' :: Unsigned 2                                        -- the ground: 0 the land of this point, 1 Black leads, 2 nobody does, 3 White leads
  , what :: Unsigned 2                                       -- 0 nothing, 1 a black stone, 2 a white one, 3 a letter
  , veil :: Unsigned 2                                       -- 0 it is there; 1 it is still to come; 2 the same, fainter
  , tens, ones :: Unsigned 4                                 -- its number. Tens 10: a smaller stone without one, by its ones. Tens 11: the newest stone. A letter has both. With nothing there, ones 1: a star point; and in a room the tens say where your thread runs, like the lines
  , room, free' :: Bool                                      -- it is a room, or rock
  , left, right, up, down :: Bool }                          -- where lines go on
  deriving stock (Generic, Show) deriving anyclass (NFDataX, BitPack)

data Scene = Scene
  { you, when :: Spot                                        -- the places with four corners: where you are, and when
  , whiteYou, thinking :: Bool }                             -- your colour; the computer thinks: its side breathes
  deriving stock (Generic, Show) deriving anyclass (NFDataX, BitPack)

-- | What is painted. A page is written while the other one is shown, and all of it. "turn" shows it with the next picture, together with what "Scene" says then; or (False) only that.
data Paint = Paint
  { puts :: Maybe (Spot, Place)
  , lands :: Maybe (Unsigned 9, (Level, Level))              -- whose a point is, counted along the lines: with the side to move next, and if the other one were
  , heard :: Maybe (Unsigned 5, Unsigned 5)                  -- all 361 have been told: their news comes from this point
  , turn :: Maybe Bool
  , cut :: Maybe (Sides.Which, Sides.Row) }                  -- a row of pixels of a strip. It belongs to the page, as the places do
  deriving stock (Generic, Show) deriving anyclass NFDataX

nothing' :: Paint
nothing' = Paint Nothing Nothing Nothing Nothing Nothing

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
-- | then the distance from the middle, and which pixel of a digit or a letter this is, while its row comes out of a memory
data Two = Two { p2 :: Place, i2, j2 :: Off, far, lit :: Unsigned 10, wall2, mine2 :: Bool, digitAt :: Unsigned 4, letterAt :: Unsigned 5 } deriving stock (Generic, Show) deriving anyclass NFDataX
-- | and what is there. The pen covers a pixel by no, one, two or three thirds.
data Three = Three { p3 :: Place, line, inside, rim, light, ring, corner, edge, dark, rock, shut :: Bool, written, spelt :: Unsigned 2 } deriving stock (Generic, Show) deriving anyclass NFDataX

squares :: Off -> Unsigned 10
squares = asyncRom $(listToVecTH [ P.fromIntegral (v * v) :: Unsigned 10 | k <- [0 .. 63 :: Int], let v = if k > 31 then k - 64 else k ]) . (bitCoerce :: Off -> Unsigned 6)

one :: Spot -> Spot -> Bool -> Beam -> Place -> One
one u w breath b p = One { p1 = if breath && col b == 20 && veil p == 1 then p { veil = 2 } else p, i1 = i b, j1 = j b, ii = squares (i b), jj = squares (j b), aa = squares (i b + tilt), bb = squares (j b + tilt), wall1 = wall b, mine = not (wall b) && (here u || here w) }
 where here s = s == (row b, col b)
       tilt = if what p == 2 then 3 else -3                  -- the light on a black stone lies where the shadow of a white one does, turned round

-- | The rows of the digits and of the letters ("Letters"): 32 each, and those above and below a digit are empty.
digitRows :: MemBlob 512 20
digitRows = $(memBlobTH Nothing (P.map P.fromInteger (P.take 512 (Letters.digits P.++ P.repeat 0)) :: [BitVector 20]))
letterRows :: MemBlob 1024 40
letterRows = $(memBlobTH Nothing (P.map P.fromInteger (P.take 1024 (Letters.letters P.++ P.repeat 0)) :: [BitVector 40]))
-- | Which row this pixel needs.
digitRow :: One -> Unsigned 9
digitRow o = bitCoerce (if tens (p1 o) /= 0 && i1 o < 0 then tens (p1 o) else ones (p1 o), rowHere o)
letterRow :: One -> Unsigned 10
letterRow o = bitCoerce (truncateB (pack (tens (p1 o), ones (p1 o))) :: BitVector 5, rowHere o)
rowHere :: One -> Unsigned 5
rowHere o = truncateB (bitCoerce (j1 o + 16) :: Unsigned 6)

two :: One -> Two
two o = Two { p2 = p, i2 = i1 o, j2 = j1 o, far = ii o + jj o, lit = aa o + bb o, wall2 = wall1 o, mine2 = mine o
            , digitAt = if fits 10 u then resize' u else 15, letterAt = if fits 20 s && j1 o >= -16 && j1 o < 16 && not (wall1 o) then resize' s else 31 }
 where
  p = p1 o; double = tens p /= 0
  -- a digit is ten pixels wide, two stand beside each other with two pixels between them; a letter is twenty
  u = i1 o + (if not double then 5 else if i1 o < 0 then 11 else -1); s = i1 o + 10
  fits n a = a >= 0 && a < n
  resize' :: KnownNat n => Off -> Unsigned n
  resize' a = resize (bitCoerce a :: Unsigned 6)

three :: Two -> BitVector 20 -> BitVector 40 -> Three
three o digit letter = Three
  { p3 = p, line = (toLeft && a <= 0 || toRight && a >= 0) && thin b || (toUp && b <= 0 || toDown && b >= 0) && thin a || not (room p) && what p == 0 && tens p == 0 && ones p == 1 && d <= 17
  , inside = d <= outer, rim = d > 282, light = d <= 196 && lit o > 240, edge = d > inner
  , written = if tens p >= 10 || tens p == 0 && ones p == 0 then 0 else (unpack digit :: Vec 10 (Unsigned 2)) `at` (9 - digitAt o), spelt = (unpack letter :: Vec 20 (Unsigned 2)) `at` (19 - letterAt o)
  , ring = tens p == 11 && d > 42 && d <= 90
  , corner = mine2 o && a' <= 18 && b' <= 18 && (a' >= 14 || b' >= 14) && a' >= 9 && b' >= 9
  , dark = wall2 o && not (if a < 0 then left p else right p) || mine2 o && a' <= 17 && b' <= 17 && (a' >= 15 || b' >= 15) && a' >= 10 && b' >= 10
  , rock = not (left p || right p || up p || down p), shut = l && not (left p) || r && not (right p) || u && not (up p) || w && not (down p) || (l || r) && (u || w) }
 where
  p = p2 o; a = i2 o; b = j2 o; d = far o; a' = abs a; b' = abs b
  -- on the board the lines go on to the neighbours; in a room only your thread is drawn, and it is stronger
  (toLeft, toRight, toUp, toDown) = if room p then (if what p == 0 then unpack (pack (tens p)) else (False, False, False, False)) else (left p, right p, up p, down p)
  thin v = v == 0 || room p && (v == 1 || v == -1)
  -- the walls of a room, three pixels, and its corners always stand
  l = a < -16; r = a > 15; u = b < -16; w = b > 15
  v `at` n = if resize n < (fromIntegral (length v) :: Unsigned 6) then v !! n else 0
  -- five sizes: 37 pixels, 31, 25, 19, 13. A stone that is still to come has an edge of its own
  (outer, inner) = if tens p /= 10 then (331, 256) else case ones p of { 0 -> (331, 256); 1 -> (231, 169); 2 -> (148, 100); 3 -> (84, 49); _ -> (38, 16) } :: (Unsigned 10, Unsigned 10)

-- | Is this the frame round the board, who are you, and what does the pixel show.
tone :: Bool -> Bool -> Three -> (Under, Over)
tone isWall me t
  | isWall && not (room p) = if dark t then (Under 2 True, Clear) else (Under 0 (line t), Clear)
  | corner t      = (land, Grey (body (if dark t then me else not me)))
  | what p == 3   = (land, letter (if veil p == 0 || spelt t == 0 then spelt t else spelt t - 1))
  | what p == 0 || not (inside t) = (land, if not (room p) then Clear else if rock t then Grey (if me then 82 else -83) else if shut t then Grey (if me then -61 else 60) else Clear)
  | ring t        = (land, Grey (body (not white)))
  | written t /= 0 = (land, Grey (let l = case written t of { 1 -> 90; 2 -> -91; _ -> -15 } in if white then complement l else l))
  | veil p /= 0   = (land, if edge t then Grey (body white) else Veil (veil p == 2) white)
  | otherwise     = (land, Grey (let l = if rim t then 127 else if light t then 84 else 14 in if white then complement l else l))
 where
  p = p3 t; white = what p == 2; land = Under (on' p) (line t)
  -- the edges of a letter let the land through
  letter n = case n of { 0 -> Clear; 1 -> Veil True me; 2 -> Veil (veil p == 2) me; _ -> Grey (body me) }
  body w = if w then -15 else 14 :: Level

-- | "on" is true in the ticks where the picture moves on by a pixel: every second one, because a pixel takes two ticks. "skip": straight to the last line, only for a simulator
-- that needs no picture. Out: the colour of a pixel, is it on the screen, is it the first; and is a painted page still waiting to be shown: until then nobody may paint.
display :: forall dom. HiddenClockResetEnable dom => Signal dom Bool -> Signal dom Bool -> Signal dom Scene -> Signal dom Paint -> (Signal dom Colour, Signal dom Bool, Signal dom Bool, Signal dom Bool)
display skip on told' paint = let (rgb, s, f, w, _) = flat skip on told' paint in (rgb, s, f, w)

-- | The same, and what the other view has to know ("Screens"): where the beam is, which page is shown, and whether in this tick what was told last becomes true.
flat :: forall dom. HiddenClockResetEnable dom => Signal dom Bool -> Signal dom Bool -> Signal dom Scene -> Signal dom Paint
     -> (Signal dom Colour, Signal dom Bool, Signal dom Bool, Signal dom Bool, (Signal dom (Px, Px), Signal dom Bit, Signal dom Bool))
flat skip on told' paint = (shine shows ground', late d6 (seen <$> now), late d6 (atStart <$> now), (/= Nothing) <$> waits, ((\b -> (x b, y b)) <$> now, page, takes))
 where
  now  = register (Beam 0 0 0 0 (-18) (-18) False 0) next; next = (\k g b -> if k then b { x = 839, y = 719 } else if g then step b else b) <$> skip <*> on <*> now
  -- two pages: one is shown, the other one painted. They change places between two pictures, as soon as the last line is over: the map looks ahead
  page  = register (0 :: Bit) (mux turns (complement <$> page) page)
  waits = register Nothing ((\w t s -> case t of { Just p -> Just (p || w == Just True); _ -> if s then Nothing else w }) <$> waits <*> (turn <$> paint) <*> over')
  over' = (\g b -> g && x b == 839 && y b == 720) <$> on <*> now
  takes = (\w s -> s && w /= Nothing) <$> waits <*> over'
  turns = (\w s -> s && w == Just True) <$> waits <*> over'
  scene = regEn (Scene (31, 0) (31, 0) False False) takes told'
  spot b = first b + resize (col b) :: Unsigned 9
  told  = register Nothing (puts <$> paint)
  here  = unpack <$> ram (SNat @1024) (bitCoerce <$> bundle (page', spot <$> next)) ((\g m -> fmap (\((r, c), v) -> (bitCoerce (complement g, resize r * 21 + resize c :: Unsigned 9), pack v)) m) <$> page <*> told) :: Signal dom Place
  page' = mux turns (complement <$> page) page
  -- what a pixel shows
  s1 = register' (one . you <$> scene <*> (when <$> scene) <*> breath <*> now <*> here)
  s2 = register' (two <$> s1)
  s3 = register' (three <$> s2 <*> romBlob digitRows (digitRow <$> s1) <*> romBlob letterRows (letterRow <$> s1))
  beside = sides page ((\b -> (x b, y b, Sides.Spot (wall b || col b == 0 || col b == 20) (x b >= 400) (wall b))) <$> now) (whiteYou <$> scene) breath ((\t -> (written t, veil (p3 t) /= 0)) <$> s3) (cut <$> paint)
  shows = register (Under 0 False, Clear) ((\s t -> maybe t ((Under 0 False,) . Grey) s) <$> beside <*> (tone <$> register' (wall2 <$> s2) <*> (whiteYou <$> scene) <*> s3))
  breath = (&&) . thinking <$> scene <*> beat; beat = (\t -> testBit (t :: Unsigned 5) 4) <$> tick; tick = register 0 ((\g t b -> if g && atStart b then t + 1 else t) <$> on <*> tick <*> now)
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
topEntity :: Clock Pocket -> Reset Pocket -> In Bool -> In Bool -> In Bool -> In Spot -> In Place -> In Bool -> In (Unsigned 9) -> In (Level, Level) -> In Bool -> In (Unsigned 5, Unsigned 5) -> In Bool -> In Bool -> In Scene -> In Bool -> In Sides.Which -> In Sides.Row -> Signal Pocket (Colour, Bool, Bool, Bool)
topEntity clk rst skip moves pv ps p lv la l hv h tv t s cv w c = withClockResetEnable clk rst enableGen (bundle (display skip moves s (Paint <$> (maybe' <$> pv <*> ((,) <$> ps <*> p)) <*> (maybe' <$> lv <*> ((,) <$> la <*> l)) <*> (maybe' <$> hv <*> h) <*> (maybe' <$> tv <*> t) <*> (maybe' <$> cv <*> ((,) <$> w <*> c)))))
 where maybe' ok a = if ok then Just a else Nothing
{-# ANN topEntity (Synthesize { t_name = "display", t_inputs = [ PortName "clk", PortName "rst", PortName "skip", PortName "on", PortName "put", PortName "spot", PortName "place", PortName "land", PortName "point", PortName "levels"
  , PortName "heard", PortName "source", PortName "turn", PortName "with_page", PortName "scene", PortName "cut", PortName "where", PortName "row" ], t_output = PortProduct "" [ PortName "rgb", PortName "seen", PortName "first", PortName "waits" ] }) #-}
{-# OPAQUE topEntity #-}

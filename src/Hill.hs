-- | The map of the game, turn by turn: 800 x 720, seen from above and from the side.
--
-- The floor is made of tiles, 64 pixels wide and 32 high, and a tile is a turn. Along one edge of the floor the turns follow each other; along the other one lie the tries, so a row of
-- tiles is the same turn in all of them. Up is who leads. On the way of your game lie its stones in the order in which they were played, each with its number, as in every record of a game.
--
-- No picture is stored here either. There are 32 x 32 tiles of one word each ("Tile"). The screen is cut into 26 strips of 32 pixels, half a tile, and while the beam crosses one of
-- them, 64 ticks, all tiles that can be seen in the next one are laid over each other, one a tick, from the back to the front. In a strip every edge of a tile goes up or down by one
-- pixel in two, so 32 comparisons with fixed numbers say which pixels a tile covers, and nothing is ever multiplied. Nor is the number of a turn stored: it follows from where the tile lies.
--
-- Four things, as on the board:
--   A stone that is full lies on the board where you are. One that you can look through is still to come.
--   A colour says whose: a wall has, at every height, the colour of that lead. The lines on it are those of the ruler; the strong one is an even game.
--   Glass has your colour. On it lies a better stone that nobody has tried, as much higher than the one that was played as it is better. Its number is those points.
--   The arrow is you.
module Hill where

import Clash.Prelude hiding (high, low)
import Clash.Prelude.ROM.Blob (MemBlob, memBlobTH, romBlob)
import qualified Prelude as P
import Conv3x3 (Pocket)
import Field (Colour)
import qualified Letters
import Parts (ram)

type Px  = Unsigned 10
type Row = Signed 12                                          -- rows of pixels under the back corner of a tile

-- | A tile, 30 bits, the first one on top.
data Tile = Tile
  { solid, near :: Bool                                       -- a turn that was played. Else there is no ground: a better stone hangs in the air. Near: nothing in front hides it
  , high :: Signed 9                                          -- the height of the ground in pixels, from an even game
  , stone :: Unsigned 2                                       -- what lies on it: 1 a black stone, 2 a white one
  , veil :: Bool                                              -- you can look through it
  , better :: Unsigned 6                                      -- what hangs: it is so many points better than what was played
  , glass :: Unsigned 8                                       -- and so many pixels higher
  , here, free2 :: Bool }                                     -- you are here
  deriving stock (Generic, Show) deriving anyclass (NFDataX, BitPack)

-- | A tile's place: its column, 0 to 31, and half of how far to the front it is, 0 to 63: in an even column that is even, in an odd one odd.
type Spot = Unsigned 10

type Digit = Unsigned 4                                       -- 10 is a plus, 11 nothing

data View = View
  { first :: Vec 3 Digit                                      -- the turn of the tile in column 0 and row 0. It may lie before the game begins: 995 is five turns before the start
  , across :: Unsigned 5                                      -- the middle of column c is at x = 32 c - across
  , camera :: Px                                              -- the back corner of a tile is at y = 16 front - high - camera
  , white :: Bool                                             -- you are White: everything is the opposite
  , bob :: Unsigned 2 }                                       -- the arrow moves a little
  deriving stock (Generic, Show, Eq) deriving anyclass (NFDataX, BitPack)

-- | What a strip remembers of a pixel: which tile, is it there at all, is it the wall of it, does it stay whatever comes in front; and what lies over it: 1, 2, 3 the wall, the top and the edges of glass, from 8 on a stone.
data Dot = Dot { front :: Unsigned 6, there, wall, stays :: Bool, over :: Unsigned 4 } deriving stock (Generic, Show) deriving anyclass (NFDataX, BitPack)

-- | How far an edge that begins in this row has come into the strip: 0 not at all, 17 all the way.
enter :: Row -> Unsigned 5
enter r | r < 0 = 0 | r > 15 = 17 | otherwise = truncateB (bitCoerce r :: Unsigned 12) + 1

-- | The pixels of a strip, counted from the outer corner of the tile: those on the tile or under it, and those on its wall or under that.
tops, walls :: Unsigned 5 -> Vec 32 Bool
tops e  = map (e >) $(listToVecTH [ P.fromIntegral ((32 - m) `P.div` 2) :: Unsigned 5 | m <- [0 .. 31 :: Int] ])
walls e = map (e >) $(listToVecTH [ P.fromIntegral ((m + 1) `P.div` 2) :: Unsigned 5 | m <- [0 .. 31 :: Int] ])

-- | Half the width of what lies on a tile, row by row, first of its top and then of all of it: a stone, and from row 34 on the arrow before it.
shape :: Unsigned 6 -> (Unsigned 5, Unsigned 5)
shape = asyncRom $(listToVecTH (P.zip
  [0, 3, 9, 12, 14, 16, 17, 18, 18, 19, 19, 19, 19, 18, 18, 17, 16, 14, 12, 9, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
  [0, 3, 9, 12, 14, 16, 17, 18, 18, 19, 19, 19, 19, 19, 19, 19, 19, 19, 18, 18, 17, 16, 14, 12, 9, 3, 0, 0, 0, 0, 0, 0] P.++ P.replicate 2 (0, 0)
  P.++ [ (P.fromIntegral (if p < 18 then max 0 (p - 2) else 0), P.fromIntegral (p + 1)) | p <- [0 .. 19 :: Int] ] P.++ P.replicate 10 (0, 0) :: [(Unsigned 5, Unsigned 5)]))

-- | The digits on the stones ("Letters"), 16 rows of eight pixels each, and after the plus there is nothing.
digitRows :: MemBlob 256 16
digitRows = $(memBlobTH Nothing (P.map P.fromInteger (P.take 256 (Letters.small P.++ P.repeat 0)) :: [BitVector 16]))

-- | The tens and the ones of a number.
tensOnes :: Unsigned 6 -> (Digit, Digit)
tensOnes = asyncRom $(listToVecTH [ (P.fromIntegral (n `P.div` 10), P.fromIntegral (n `P.mod` 10)) :: (Unsigned 4, Unsigned 4) | n <- [0 .. 63 :: Int] ])

-- | Two digits and one more; and is that more than a digit?
plus :: Digit -> Digit -> Bool -> (Digit, Bool)
plus a b more = if s > 9 then (truncateB (s - 10), True) else (truncateB s, False) where s = resize a + resize b + (if more then 1 else 0) :: Unsigned 5

-- | Whose a height is, as an owner on the board, and is there a line of the ruler: 1 a fine one, 2 the strong one. From -256 to 255.
levels :: MemBlob 512 10
levels = $(memBlobTH Nothing (let
    lines' = [0, 3, 7, 12, 18, 25, 33, 42, 52, 63] :: [Double]
    points z = let k = z / 18; i = min 8 (P.floor k) :: Int in lines' P.!! i + (lines' P.!! (i + 1) - lines' P.!! i) * (k - P.fromIntegral i)
    level z = if z >= 0 then P.round (127 * P.tanh (points (P.fromIntegral z + 0.5) / 9)) else -1 - level (-1 - z) :: Int
    mark z = if z == 0 || z == -1 then 2 else if z `P.mod` 18 == 0 then 1 else 0 :: Int
  in [ pack (P.fromIntegral (level (wrap a)) :: Signed 8, P.fromIntegral (mark (wrap a)) :: Unsigned 2) | a <- [0 .. 511], let wrap i = if i > 255 then i - 512 else i :: Int ] :: [BitVector 10]))

-- | From one tone to another, by so many sixteenths, out of adders.
blend :: Unsigned 8 -> Unsigned 5 -> Unsigned 8 -> Unsigned 8
blend b k a = truncateB (bitCoerce (resize (bitCoerce (resize a :: Unsigned 9) :: Signed 9) + (part `shiftR` 4)) :: Unsigned 15)
 where
  gap  = bitCoerce (resize b :: Unsigned 9) - bitCoerce (resize a :: Unsigned 9) :: Signed 9
  part = fold (+) (imap (\i on -> if on then resize gap `shiftL` (4 - fromIntegral i) else 0) (bitCoerce k :: Vec 5 Bool)) :: Signed 15

type Tone = Vec 3 (Unsigned 8)

-- | The colours of the board's own space, for an owner whose stones shine half as strongly.
colour :: Signed 8 -> Signed 8 -> Tone
colour o f = map clip ((127 - o' - f') :> (127 - (o' `shiftR` 1) + f') :> (128 + o') :> Nil)
 where o' = resize o :: Signed 11; f' = resize f
       clip v | v < 0 = 0 | v > 255 = 255 | otherwise = truncateB (bitCoerce v :: Unsigned 11) :: Unsigned 8

-- | A tile on its way into a strip: how many rows this line lies under the back corner of its ground and under that of its top; and of the two digits that its half needs the one in the middle and the other one.
-- A number of two digits has its middle between them, every other one in the middle of a digit.
data Lay = Lay { strip :: Unsigned 5, to :: Unsigned 6, tile :: Tile, low, lowTop :: Row, inner, outer :: Digit, two :: Bool } deriving stock (Generic, Show) deriving anyclass NFDataX
-- | What decides about the 32 pixels, as small numbers,
data Edges = Edges { to6 :: Unsigned 6, right6, near6, hasGround, hangs :: Bool, eTop, eTop', eWall, eWall', eBase, eFoot, top6, body6 :: Unsigned 5, code6 :: (Unsigned 4, Unsigned 4), two6 :: Bool }
  deriving stock (Generic, Show) deriving anyclass NFDataX
-- | pixel by pixel, counted from the outer corner of the tile; only the digits from the left
data Parts = Parts { to7 :: Unsigned 6, right7, near7 :: Bool, ground, clear, edge, side, top7, body7 :: Vec 32 Bool, ink :: Vec 32 (Unsigned 2), code7 :: (Unsigned 4, Unsigned 4) } deriving stock (Generic, Show) deriving anyclass NFDataX
-- | and what is laid: is there ground, is that the wall, is there something over it, is the tile near.
data Stroke = Stroke { lays, onWall, draws, close :: Bool, what :: Unsigned 4 } deriving stock (Generic, Show) deriving anyclass NFDataX

-- | In strip s: the right half of a tile, or the left half of the one in the next column?
isRight :: Unsigned 5 -> Unsigned 6 -> Bool
isRight s d = lsb s == lsb d

row :: KnownNat n => Unsigned n -> Row
row a = bitCoerce (resize a :: Unsigned 12)

-- | A tile, and which turn it is.
lay :: (Unsigned 5, Unsigned 6, Row, Tile) -> (Digit, Digit, Digit) -> Lay
lay (s, d, r, t) (h, n, o) = Lay { strip = s, to = d, tile = t, low = r, lowTop = if solid t then r else r + row (glass t), two = a == 11 && b /= 11
                                 , inner = if stone t == 0 then 11 else if a /= 11 then b else if right || b == 11 then c else b, outer = if stone t == 0 || a == 11 then 11 else if right then c else a }
 where
  right = isRight s d
  (tens, ones) = tensOnes (better t)
  (a, b, c) | not (solid t) = if tens == 0 then (11, 10, ones) else (10, tens, ones)
            | otherwise     = if h /= 0 then (h, n, o) else if n /= 0 then (11, n, o) else (11, 11, o)

-- | The row of a digit that this line needs.
digit :: (Lay -> Digit) -> Lay -> Unsigned 8
digit which l = bitCoerce (if r >= 0 && r < 16 then which l else 11, truncateB (bitCoerce r :: Unsigned 12) :: Unsigned 4) where r = lowTop l - 3

edges :: View -> Lay -> Edges
edges v l = Edges
  { to6 = to l, right6 = isRight (strip l) (to l), near6 = near t, hasGround = solid t && low l < 160, hangs = not (solid t) && glass t /= 0, eTop = enter r, eTop' = enter (r - 1), eWall = enter (r - 16), eWall' = enter (r - 17)
  , eBase = enter (low l - 16), eFoot = enter (low l - 15), top6 = fst widths, body6 = snd widths, code6 = if arrow then (9, 11) else (bitCoerce (True, veil t, pale, True), bitCoerce (True, veil t, pale, False)), two6 = two l }
 where
  t = tile l; r = lowTop l; arrow = r >= 32
  i = if arrow then r - row (bob v) else r
  widths = if i >= 0 && i < 64 && (if arrow then here t else stone t /= 0) then shape (truncateB (bitCoerce i :: Unsigned 12)) else (0, 0)
  pale = (stone t == 2) /= white v

parts :: Edges -> BitVector 16 -> BitVector 16 -> Parts
parts e i o = Parts
  { to7 = to6 e, right7 = right6 e, near7 = near6 e, ground = map (&& hasGround e) g, clear = zipWith (\a b -> a && not b && hangs e) g (walls (eBase e)), side = h
  , edge = zipWith (||) (zipWith (||) (ends g (tops (eTop' e))) (ends h (walls (eWall' e)))) (zipWith (||) (walls (eFoot e)) ((True :> repeat False) `both` h `either'` ((repeat False :< True) `both` h)))
  , top7 = within (top6 e), body7 = within (body6 e), code7 = code6 e
  , ink = if right6 e then (if two6 e then pens i ++ repeat 0 else drop (SNat @4) (pens i) ++ pens o) ++ repeat 0 else repeat 0 ++ (if two6 e then (repeat 0 :: Vec 4 (Unsigned 2)) ++ pens i else pens o ++ take (SNat @4) (pens i)) }
 where
  g = tops (eTop e); h = walls (eWall e)
  ends = zipWith (\now before -> now && not before)
  both = zipWith (&&); either' = zipWith (||)
  within n = map (< n) $(listToVecTH [31, 30 .. 0 :: Unsigned 5])
  pens b = reverse (unpack b) :: Vec 8 (Unsigned 2)

strokes :: Parts -> Vec 32 Stroke
strokes p = zipWith one (zip (zip3 (turned (ground p)) (turned (side p)) (turned (clear p))) (zip3 (turned (edge p)) (turned (top7 p)) (turned (body7 p)))) (ink p)
 where
  turned v = if right7 p then reverse v else v
  -- of a better stone only the stone itself and the arrow are near: through its glass one sees the stone that was played
  one ((g, s, c), (e, t, b)) n = Stroke { lays = g, onWall = s, draws = b || c, close = near7 p && (b || not c)
    , what = if t then (if n == 0 then fst (code7 p) else pen n) else if b then snd (code7 p) else if e then 3 else if s then 1 else 2 }
  -- white ink on a black stone, black on a white one. Where the pen covers a pixel only in part it has the tones of the stones' sides
  pen n = bitCoerce (True, False, testBit (fst (code7 p)) 1 /= (n >= 2), n == 3)

-- | On: the picture goes on by a pixel, every second tick. The beam. Which page is shown, and how. A tile for the other page. Out: the colour of a pixel, six ticks after the beam came to it.
hill :: forall dom. HiddenClockResetEnable dom => Signal dom Bool -> Signal dom (Px, Px) -> Signal dom Bit -> Signal dom View -> Signal dom (Maybe (Spot, Tile)) -> Signal dom Colour
hill on beam page view put = output
 where
  reg :: NFDataX a => Signal dom a -> Signal dom a
  reg = delay (deepErrorX "the first ticks")
  ahead :: Px -> (Px, Px) -> (Px, Px)                         -- the beam, some pixels from now
  ahead n (x, y) = let a = x + n in if a >= 840 then (a - 840, if y == 735 then 0 else y + 1) else (a, y)

  -- 1. THE TILES. A strip and a little more before the beam: which tile is laid now, and how far under it lies this line?
  s1 = reg ((\o v b -> let (x, y) = ahead (39 + resize (across v)) b in (unpack (slice d9 d5 x) :: Unsigned 5, bitCoerce (slice d4 d0 x, o) :: Unsigned 6, y)) <$> on <*> view <*> beam)
  s2 = reg ((\(s, d, y) v -> (s, d, resize y + resize (camera v) :: Unsigned 11)) <$> s1 <*> view)
  -- which turn that is: so many after the first one
  n2 = reg ((\(s, d, _) -> truncateB ((resize s + resize d + 1 :: Unsigned 7) `shiftR` 1) :: Unsigned 6) <$> s1)
  n3 = reg ((\v n -> let (t, o) = tensOnes n; (o', more) = plus (first v !! (2 :: Int)) o False in (first v !! (0 :: Int), first v !! (1 :: Int), t, o', more)) <$> view <*> n2)
  n4 = reg ((\(h, n, t, o, more) -> let (t', more') = plus n t more in (fst (plus h 0 more'), t', o)) <$> n3)
  tile3 = unpack <$> ram (SNat @2048) ((\p (s, d, _) -> bitCoerce (p, if isRight s d then s else s + 1, slice d5 d1 d)) <$> page <*> s2) ((\p -> fmap (\(a, t) -> (bitCoerce (complement p, a), pack t))) <$> page <*> put) :: Signal dom Tile
  s3 = reg ((\(s, d, y) -> (s, d, row y - row d `shiftL` 4 :: Row)) <$> s2)
  s4 = reg ((\(s, d, b) t -> (s, d, b + resize (high t), t)) <$> s3 <*> tile3)
  s5 = reg (lay <$> s4 <*> n4)
  s6 = reg (edges <$> view <*> s5)
  s7 = reg (parts <$> s6 <*> romBlob digitRows (digit inner <$> s5) <*> romBlob digitRows (digit outer <$> s5))
  s8 = reg (strokes <$> s7)
  to8 = reg (reg (reg ((\l -> (strip l, to l)) <$> s5)))

  -- 2. THE STRIP. The tiles are laid over each other; when the next strip begins, this one is shown
  strips = reg (laid <$> to8 <*> s8 <*> strips) :: Signal dom (Vec 32 Dot)
  laid (_, d) ss old = zipWith (\s o -> one s (if d == 0 then Dot { front = front o, there = False, wall = False, stays = False, over = 0 } else o)) ss old
   where one s b = let free = close s || not (stays b); g = lays s && free; w = draws s && free in
           Dot { front = if g then d else front b, there = g || there b, wall = if g then onWall s else wall b, stays = if g || w then close s && (w || not (onWall s)) else stays b, over = if w then what s else if g then 0 else over b }
  shown = regEn (deepErrorX "no strip yet") ((\(s, d) -> d == 0 && s /= 0) <$> to8) strips
  -- how high those tiles are, and is it a tenth turn: of four strips, because one is still shown while the next but one begins
  high2 = ram (SNat @256) ((\(s, d) _ -> bitCoerce (truncateB s :: Unsigned 2, front d)) <$> ((\(s, _, _, d) -> (s, d)) <$> p1) <*> on) ((\(s, d, _) t (_, _, _, o, _) -> Just (bitCoerce (truncateB s :: Unsigned 2, d), (high t, o == 0))) <$> s3 <*> tile3 <*> n3)

  -- 3. THE PIXEL: what it shows, for Black. White sees the opposite
  u1 = reg ((\v b -> let (x, y) = ahead 3 b; a = x + resize (across v) in (unpack (slice d9 d5 a) :: Unsigned 5, unpack (slice d4 d0 a) :: Unsigned 5, y)) <$> view <*> beam)
  p1 = reg ((\(s, i, y) ds -> (s, i, y, ds !! i)) <$> u1 <*> shown)
  p2 = reg ((\v (s, i, y, d) -> let r = isRight s (front d) in (r, if r then complement i else i, row y + row (camera v) - 16 - row (front d) `shiftL` 4 :: Row, d)) <$> view <*> p1)
  p3 = reg ((\(r, m, b, d) (h, tenth) -> (r, m, b - row (m `shiftR` 1), h, tenth, d)) <$> p2 <*> high2)
  p4 = reg ((\(r, m, b, h, tenth, d) -> let deep = b + resize h in (r, truncateB (bitCoerce (max 0 deep `shiftR` 3) :: Unsigned 12) :: Unsigned 5, deep + row m, tenth, d)) <$> p3)
  level4 = unpack <$> romBlob levels ((\(_, _, b, h, _, d) -> pack (if wall d then truncateB (min 255 (max (-256) (complement b))) else h :: Signed 9)) <$> p3) :: Signal dom (Signed 8, Unsigned 2)
  -- a wall is darker, and where it has a line; the ground has a line between two turns, and every tenth turn is darker
  p5 = reg ((\(r, k, start, tenth, d) (o, line) -> (o, (o `shiftR` 1) - (o `shiftR` 5), if wall d then (if r then 4 else 8) + 2 * resize line else if there d then (if start == 0 && not r then 5 else 0) + (if tenth then 3 else 0) else 0, if wall d then fade k else 0, there d, over d)) <$> p4 <*> level4)
  p6 = reg ((\(o, f, dark, far, t, v) -> (if t then colour o f else repeat 173, dark, far, v)) <$> p5)
  p7 = reg ((\(c, dark, far, v) -> (map (blend 60 dark) c, far, v)) <$> p6)
  p8 = reg ((\(c, far, v) -> (map (blend 173 far) c, v)) <$> p7)
  p9 = reg ((\(c, v) -> (zipWith (\m -> blend m (case v of { 2 -> 7; 3 -> 12; 1 -> 5; _ -> 0 })) (0 :> 131 :> 240 :> Nil) c, v)) <$> p8)
  p10 = reg ((\(c, v) -> map (blend (case slice d1 d0 v of { 0 -> 70; 1 -> 14; 2 -> 185; _ -> 241 }) (if v >= 12 then 8 else if v >= 8 then 16 else 0)) c) <$> p9)
  output = reg ((\v c -> (if white v then complement else id) (pack c)) <$> view <*> p10)
  fade k = $(listToVecTH ([0, 0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 11, 13, 14, 15] P.++ P.replicate 16 16 :: [Unsigned 5])) !! k

type In a = Signal Pocket a
-- | The hill alone. The beam, the page and the tiles come from outside, as they will from the screen (src/Display.hs).
topEntity :: Clock Pocket -> Reset Pocket -> In Bool -> In Px -> In Px -> In Bit -> In View -> In Bool -> In Spot -> In Tile -> In Colour
topEntity clk rst on x y page view ok a t = withClockResetEnable clk rst enableGen (hill on (bundle (x, y)) page view ((\o i q -> if o then Just (i, q) else Nothing) <$> ok <*> a <*> t))
{-# ANN topEntity (Synthesize { t_name = "hill", t_inputs = [ PortName "clk", PortName "rst", PortName "on", PortName "x", PortName "y", PortName "page", PortName "view", PortName "put", PortName "spot", PortName "tile" ]
  , t_output = PortName "rgb" }) #-}
{-# OPAQUE topEntity #-}

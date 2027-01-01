-- | The colour space of the game, and the land that runs through it.
--
-- The eye has three pairs of opposites, and Go has three. Here each of Go's has one of the eye's:
--
--   the stones         black and white    only the players have them, nothing else on the screen
--   what they own      blue and amber     whose will the point be? The network says it, after reading the whole board
--   their influence    green and rose     what the stones alone promise, along the lines of the board ("Influence")
--
-- The colours of the screen are a cube of light: red, green and blue, eight bits each. Grey, in its middle, is nobody's. With the owner o and the influence f of a
-- place, both from 1 (all Black's) to -1 (all White's), and all lights from -1 to 1:
--
--   red = -o - f        green = -o/2 + f        blue = o        (a light that can go no further stays at its end)
--
-- That is the whole colour space: three sums. It goes all the way round the circle of colours, and every colour says how a player stands to a place. Where
-- the land and the stones on it agree it is azure, or orange. Where they do not, it is violet: Black's, though White's stones shine there; or lime: White's,
-- though Black's do. Those stones are dead, or the promise does not hold. Black and white never come out of it.
--
-- The opposite of a colour is the one with every bit turned over, and so are the two players: swap them, and every bit of every pixel of the land turns over,
-- always (tools/field.py asks the circuit). For that no number may lie on a tie. An owner's number u stands for u + 1/2, and the weights of the curve
-- between the points add up to 255, an odd number. An influence can be exactly nothing, so its numbers stand for themselves and are always cut towards nothing.
--
-- The network may read a board twice: as it is, and as if the other side were to move. Where both agree, the owner is decided and stands still. Where they
-- do not, the place goes to the one who moves first, and its colour swings between the two.
module Field where

import Clash.Prelude
import qualified Prelude as P
import Influence (Power, Spot, influence)
import Parts (Value, ram)
import Shapes (curveAt)

type Px     = Unsigned 10
type Level  = Signed 8                                       -- an owner: 127 surely Black's, -128 surely White's. An influence: 127 to -127
type Land   = (Level, Level)                                 -- the owner of a pixel, and the influence there
type Colour = BitVector 24

-- | What a pixel shows. Under everything lies the land there, or one of three plain grounds: 1 where Black leads, 2 where nobody does, 3 where White leads. A line is what lies under it, half as light.
data Under = Under { ground :: Unsigned 2, deep :: Bool } deriving stock (Generic, Show) deriving anyclass (NFDataX, BitPack)
-- | And over it nothing; a grey, from 0, black, to -1, white; or something of a player that is still to come: five parts of eight are the player's, or, fainter, three.
data Over = Clear | Grey Level | Veil { faint, ofWhite :: Bool } deriving stock (Generic, Show) deriving anyclass (NFDataX, BitPack)

-- | The colour space.
space :: Land -> Vec 3 (Unsigned 8)
space (o, f) = light (127 - wide o - wide f) :> light (127 - wide (o `shiftR` 1) + wide f) :> light (128 + wide o) :> Nil
 where
  wide = resize :: Level -> Signed 10
  light v = if v < 0 then 0 else if v > 255 then 255 else truncateB (bitCoerce v :: Unsigned 10)

-- | The colour of a pixel, two ticks later.
shine :: HiddenClockResetEnable dom => Signal dom (Under, Over) -> Signal dom Land -> Signal dom Colour
shine tone here = register 0 (above <$> register Clear (snd <$> tone) <*> register (repeat 0) (below . fst <$> tone <*> here))
 where
  below u l = (if deep u then (`shiftR` 1) else id) <$> (case ground u of { 0 -> space l; 1 -> repeat 82; 2 -> repeat 127; _ -> repeat 173 })
  above o c = case o of { Clear -> pack c; Grey a -> pack (a, a, a); Veil f w -> pack (through f w <$> c) }
  -- the opposite of every mixture is the mixture of the opposites, to the last bit
  through :: Bool -> Bool -> Unsigned 8 -> Unsigned 8
  through f w c = truncateB ((resize c + resize c `shiftL` (if f then 2 else 1) + (if f then (if w then 726 else 46) else if w then 1208 else 74) :: Unsigned 11) `shiftR` 3)

-- | A small multiplier of plain logic: the network keeps all the built-in ones.
by :: Signed 12 -> Unsigned 8 -> Signed 20
by a w = ((part 0 + part 1) + (part 2 + part 3)) + ((part 4 + part 5) + (part 6 + part 7))
 where part i = if testBit w i then resize a `shiftL` i else 0

-- | Which of the two is worked on: the owner, or the influence.
type IsInfluence = Bool

-- | Sums of products, back to the size of the numbers: for both a sum turned over gives a number turned over, each in its own way.
back :: IsInfluence -> Signed 20 -> Signed 12
back f s = truncateB ((s + (if f && s < 0 then 128 else 127)) `shiftR` 8)

curve :: Vec 38 (Vec 4 (Unsigned 8))
curve = map unpack $(listToVecTH (P.map (P.fromInteger . P.foldl (\n w -> n * 256 + w) 0) curveAt :: [BitVector 32]))

-- | How surely a point belongs to somebody, from the network's number for it: 256 there means three to one.
sure :: Vec 256 (Unsigned 7)
sure = $(listToVecTH [ round (127 * tanh ((8 * fromIntegral i + 4) * atanh 0.5 / 256 :: Double)) :: Unsigned 7 | i <- [0 .. 255 :: Int] ])

-- | A quarter of a swing, in 64 steps.
swing :: Vec 64 (Unsigned 7)
swing = $(listToVecTH [ round (127 * sin ((fromIntegral i + 0.5) * pi / 128 :: Double)) :: Unsigned 7 | i <- [0 .. 63 :: Int] ])

-- | A place on the board, across or down: which square, and which of its 38 pixels.
type Square = (Unsigned 5, Unsigned 6)
further :: Square -> Square
further (c, i) | c == 18 && i == 37 = (c, i) | i == 37 = (c + 1, 0) | otherwise = (c, i + 1)
-- | A point is the 20th pixel of its square: is the pixel at the point or past it, and where is it between two points?
between :: Unsigned 6 -> (Bool, Unsigned 6)
between i = if i >= 19 then (True, i - 19) else (False, i + 19)

-- | A point of the board, once for its owner and once for its influence: where it stands, in sixteenths of a level, how fast it moves, and, for the owner, the two
-- readings that draw it.
type Moving = (Signed 13, Signed 10, Level, Level)

-- | The land under the pixel at x, y. It is there four ticks after the picture has moved on to that pixel, and stays for the pixel's two ticks.
field
  :: forall dom. HiddenClockResetEnable dom
  => Signal dom Bool                                         -- the picture moves on by a pixel at the end of this tick: every second one
  -> Signal dom Px -> Signal dom Px                          -- 840 places in a line, 736 lines
  -> Signal dom (Maybe (Unsigned 9, Spot))                   -- the game puts a stone on a point, or nothing, and says which lines go on from it
  -> Signal dom (Maybe (Unsigned 9, (Level, Level)))         -- a point, and whose it is: with the side to move next, and if the other side were next. Until that is known, twice the same
  -> Signal dom (Maybe (Unsigned 5, Unsigned 5))             -- all 361 have been heard and count from now on: line and column of the point their news comes from
  -> Signal dom Land
field on x y puts hears heard = here
 where
  begins l = (\o x' y' -> o && x' == 0 && l y') <$> on <*> x <*> y

  -- 1. THE EAR: the numbers go to one half of a small memory, while the owners still live on the other half. When the game says that the board in view has
  -- been read, the halves change places, and the news starts on its way from the newest stone
  comes = maybe False (const True) <$> heard
  half = register False (xor <$> half <*> comes)
  news = ram (SNat @1024) (bitCoerce <$> bundle (not <$> half, point <$> now)) (register Nothing ((\b -> fmap (\(p, l) -> (bitCoerce (b, p) :: Unsigned 10, l))) <$> half <*> hears)) :: Signal dom (Level, Level)
  from = regEn (9, 9) comes (maybe (9, 9) (\(l, c) -> if l > 18 then (9, 9) else (l, c)) <$> heard)

  -- 2. THE INFLUENCE of the stones asks nobody: it is worked out anew for every picture, while its first lines are drawn. A new stone shines in the next one
  power = influence (begins (== 1)) puts (point <$> now) :: Signal dom Power

  -- 3. THE MOVING: once a picture, below its last line, every point is drawn to its goal like a spring, first all owners, then all influences. News of the owners
  -- travels 0.58 points in a picture: it is at the furthest corner after 45 of them, and one look at the board takes 48, so no reading cuts off the one before
  frame = begins (== 720)
  (age, reach) = unbundle (register (127, 16129) ((\c f (a, r) -> if c then (0, 0) else if f && a /= 127 then (a + 1, r + resize a * 2 + 1) else (a, r)) <$> comes <*> frame <*> bundle (age, reach))) :: (Signal dom (Unsigned 7), Signal dom (Unsigned 14))
  beat = register (0 :: Unsigned 8) ((\c f b -> if c then 0 else if f then b + 1 else b) <$> comes <*> frame <*> beat)
  first = register 0 ((\b -> let s = 128 + resize (asyncRom swing (let i = truncateB b :: Unsigned 6 in if testBit b 6 then complement i else i)) in if testBit b 7 then complement s else s) <$> beat) :: Signal dom (Unsigned 8)
  now = register (Step False False 0 0 0 0) (onward <$> frame <*> now)
  onward f s
    | f              = Step True False 0 0 0 0
    | not (runs s)   = s
    | beatOf s /= 7  = s { beatOf = beatOf s + 1 }
    | point s /= 360 = s { point = point s + 1, line = if column s == 18 then line s + 1 else line s, column = if column s == 18 then 0 else column s + 1, beatOf = 0 }
    | isInf s        = s { runs = False }
    | otherwise      = Step True True 0 0 0 0
  arrives = register False ((\s (l, c) a r -> let { d p q = if p > q then p - q else q - p; far = square (d (line s) l) + square (d (column s) c) } in a < 64 && resize far * 3 <= r) <$> now <*> from <*> age <*> reach)
  held = ram (SNat @1024) (mux (runs <$> now) (spotOf <$> now) scan) ((\old s v' (u, _, _, _) (a, b) -> if runs s && beatOf s == 7 then Just (spotOf s, if old then (u + resize v', v', a, b) else (0, 0, 0, 0)) else Nothing) <$> begun <*> now <*> speed <*> held <*> goals) :: Signal dom Moving
  spotOf s = bitCoerce (isInf s, point s) :: Unsigned 10
  -- switched on, or begun anew: the memory holds what lay there before. The first round makes it all nobody's ground, and until then the land is grey
  begun = register False ((\b s -> b || runs s && isInf s && point s == 360 && beatOf s == 7) <$> begun <*> now)
  goals = register (0, 0) ((\s (_, _, a, b) n t -> if isInf s then (0, 0) else if t then n else (a, b)) <$> now <*> held <*> news <*> arrives)
  -- an influence counts for what it has been worth in whole games: its square, and 15 sixteenths of that (tools/influence.py)
  strong = register (0, 0) ((\p -> let { m = bitCoerce (resize (abs p) :: Signed 16) :: Unsigned 16; big = truncateB (min 2047 (m `shiftR` 3)) :: Unsigned 11; w = truncateB (min 255 (m `shiftR` 6)) :: Unsigned 8; s = unpack (0 ++# pack big) :: Signed 12 }
                                          in (if p < 0 then negate s else s, w - w `shiftR` 4)) <$> power)
  parts = register (0, 0) ((\s (a, b) w (m, n) -> let (p, q) = if isInf s then (m, n) else (stretch a, w) in (p `by` q, stretch b `by` complement w)) <$> now <*> goals <*> first <*> strong)
  goal  = register 0 ((\s (p, q) -> back (isInf s) (if isInf s then p else p + q)) <$> now <*> parts)
  pulls = register (0, 0) ((\g (u, v, _, _) -> (part (`shiftR` 5) (resize g - resize u :: Signed 14), part (\s -> (s `shiftL` 2 + s) `shiftR` 5) (resize v :: Signed 14))) <$> goal <*> held)
  speed = register 0 ((\(p, d) (_, v, _, _) -> truncateB (max (-511) (min 511 (resize v + p - d))) :: Signed 10) <$> pulls <*> held)
  -- the same part of a number whatever its sign, and never nothing: so the land comes to rest exactly on its goal
  part f v | v == 0 = 0 | v < 0 = negate (max 1 (f (negate v))) | otherwise = max 1 (f v)
  stretch l = unpack (pack l ++# slice d6 d3 l) :: Signed 12

  -- 4. THE CURVE DOWN: while a line is drawn, the 19 numbers of the next one are made for both, each from four points above and below
  prepares = begins (\y' -> y' == 735 || y' < 719)
  below = regEn (0, 0) prepares ((\y' b -> if y' == 735 then (0, 1) else further b) <$> y <*> below) :: Signal dom Square
  walk = register (False, 0, False, 0) (along <$> prepares <*> walk) :: Signal dom (Bool, Unsigned 5, IsInfluence, Unsigned 2)
  along p (r, c, f, j)
    | p         = (True, 0, False, 0)
    | not r     = (r, c, f, j)
    | j /= 3    = (True, c, f, j + 1)
    | not f     = (True, c, True, 0)
    | c == 18   = (False, 0, False, 0)
    | otherwise = (True, c + 1, False, 0)
  scan = register 0 ((\(l, i) (_, c, f, j) -> let { q = resize (bitCoerce (0 :: Unsigned 2, l) :: Signed 7) + bitCoerce (0 :: Unsigned 5, j) - (if fst (between i) then 1 else 2) :: Signed 7; r = resize (bitCoerce (max 0 (min 18 q)) :: Unsigned 7) :: Unsigned 9 } in bitCoerce (f, r `shiftL` 4 + r `shiftL` 1 + r + resize c)) <$> below <*> walk) :: Signal dom (Unsigned 10)
  weight = register 0 (register 0 ((\(_, i) (_, _, _, j) -> asyncRom curve (snd (between i)) !! j) <$> below <*> walk)) :: Signal dom (Unsigned 8)
  walk2 = register (False, 0, False, 0) (register (False, 0, False, 0) walk)                                -- the point is there two ticks later
  walk3 = register (False, 0, False, 0) walk2                                                                -- its part in the sum one more
  walk4 = register (False, 0, False, 0) walk3                                                                -- and the sum itself
  part' = register 0 ((\(_, _, f, _) (u, _, _, _) w -> shown f u `by` w) <$> walk2 <*> held <*> weight)
  shown f u = (if f && c < 0 then c + 3 else c) `shiftR` 2 where c = truncateB (max (if f then -2047 else -2048) (min 2047 u)) :: Signed 12
  total = register 0 ((\(_, _, _, j) s p -> if j == 0 then p else s + p) <$> walk3 <*> total <*> part')
  owner = regEn 0 ((\(_, _, f, j) -> j == 3 && not f) <$> walk4) (back False <$> total)
  down = ram (SNat @64) (bitCoerce <$> bundle (bankOf <$> x <*> y, next)) ((\(r, c, f, j) t o y' -> if r && j == 3 && f then Just (bitCoerce (not (testBit y' 0), c) :: Unsigned 6, (o, back True t)) else Nothing) <$> walk4 <*> total <*> owner <*> y) :: Signal dom (Signed 12, Signed 12)
  bankOf x' y' = testBit y' 0 /= (x' >= 800)                                      -- right of the picture the next line's numbers are fetched already

  -- 5. THE CURVE ACROSS: every pixel from the four numbers around it. A pixel has two ticks, and the four multipliers use both: the owner first, then the influence
  across = regEn (0, 0) on ((\x' a -> if x' < 39 || x' == 839 then (0, 0) else further a) <$> x <*> across) :: Signal dom Square
  fetch = (\o x' (_, i) -> o && (x' >= 801 && x' <= 804 || x' >= 39 && x' < 800 && i == 18)) <$> on <*> x <*> across
  next = register (0 :: Unsigned 5) ((\o f x' n -> if o && x' == 800 then 0 else if f && x' /= 801 && x' /= 802 then min 18 (n + 1) else n) <$> on <*> fetch <*> x <*> next)
  four = regEn (repeat (0, 0)) fetch ((<<+) <$> four <*> down) :: Signal dom (Vec 4 (Signed 12, Signed 12))
  weights = register (repeat 0) ((\(_, i) -> asyncRom curve (snd (between i))) <$> across)
  still = register (repeat (0, 0)) four
  owners = register False (register False on); summed = register False owners; both = register False summed
  product i = register 0 ((\o f w -> (if o then fst (f !! i) else snd (f !! i)) `by` (w !! i)) <$> owners <*> still <*> weights) :: Signal dom (Signed 20)
  sums = (\a b c d -> (a + b) + (c + d)) <$> product (0 :: Index 4) <*> product 1 <*> product 2 <*> product 3
  finest f s = truncateB ((s + (if not f then 127 else if s < 0 then 512 else 511)) `shiftR` 10) :: Level
  mine = regEn 0 summed (finest False <$> sums)
  here = regEn (0, 0) both ((\ok o s -> if ok then (o, finest True s) else (0, 0)) <$> begun <*> mine <*> sums)

-- | From the network's number for a point to a level: how surely it belongs to the side to move.
surely :: Value -> Level
surely v = if v < 0 then complement l else l
 where
  a = pack (if v < 0 then complement v else v)
  l = unpack (0 ++# pack (asyncRom sure (if slice d14 d11 a /= 0 then 255 else unpack (slice d10 d3 a) :: Unsigned 8)))

data Step = Step { runs :: Bool, isInf :: IsInfluence, point :: Unsigned 9, line, column :: Unsigned 5, beatOf :: Unsigned 3 } deriving stock (Generic, Show) deriving anyclass NFDataX

square :: Unsigned 5 -> Unsigned 10
square v = asyncRom $(listToVecTH [ fromIntegral (i * i) :: Unsigned 10 | i <- [0 .. 31 :: Int] ]) v

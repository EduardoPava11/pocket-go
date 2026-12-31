-- | The 3 x 3 machine: the one circuit KataGo's body uses 77 times.
--
-- Each tick it takes one point of the board, from 22 channels at once, and does 22 x 9 = 198
-- multiplications, which is every small multiplier the Pocket's chip has.
-- One pass is the 81 points of the board. 192 channels need 9 passes (22 x 9 = 198, 6 lanes idle).
--
-- Rules for whoever feeds it:
--   * the 81 points of a pass arrive back to back, row by row; a gap is allowed only between passes;
--   * the 198 weights of a pass arrive 3 at a time (66 ticks), and are complete by the tick
--     the tenth point after the pass's first one arrives. They may start once the pass before has
--     taken its own.
module Conv3x3 where

import Clash.Prelude
import Board

createDomain vIntelSystem{vName = "Pocket", vPeriod = hzToPeriod 74_250_000}

type Points = Side * Side
type Lanes  = 22                -- channels taken together
type Pixel  = Signed 9          -- an 8 bit input with its zero taken away
type Weight = Signed 8
type Total  = Signed 27         -- 1,728 products of 256 x 128 at most: 26 bits and a sign

-- | What travels beside each point.
data Tag = Tag { row :: Index Side, col :: Index Side, opens :: Bool, closes :: Bool }
  deriving stock (Generic, Show, Eq)
  deriving anyclass (NFDataX)

-- | Where the next point stands on the board.
step :: (Index Side, Index Side) -> Bool -> (Index Side, Index Side)
step rc False = rc
step (r, c) True
  | c /= maxBound = (r, c + 1)
  | r /= maxBound = (r + 1, 0)
  | otherwise     = (0, 0)

-- | The last points of one channel, two lines and three more, hold the whole neighbourhood of the point a line and one back.
type Walk = 2 * Side + 3
around :: Vec Walk Pixel -> Vec 9 Pixel
around line = map (\back -> line !! (back :: Index Walk)) (s + s + 2 :> s + s + 1 :> s + s :> s + 2 :> s + 1 :> s :> 2 :> 1 :> 0 :> Nil) where s = natToNum @Side

-- | A neighbour off the board counts as nothing.
onBoard :: Tag -> Vec 9 Bool
onBoard t = concatMap (\r -> map (r &&) cs) rs
 where
  rs = (row t /= 0) :> True :> (row t /= maxBound) :> Nil
  cs = (col t /= 0) :> True :> (col t /= maxBound) :> Nil

conv3x3
  :: HiddenClockResetEnable dom
  => Signal dom (Maybe (Bool, Bool, Vec Lanes Pixel))  -- first pass?, last pass?, one point
  -> Signal dom (Maybe (Vec 3 Weight))                 -- the next pass's weights
  -> Signal dom (Maybe (Index Points, Total))          -- the finished sums, point by point
conv3x3 points = fst . machine (SNat @66) points (pure Nothing)

-- | The 3 x 3 machine, which can also do 1 x 1 layers at full speed: then each multiplier takes one of
-- 198 channels at a single point, instead of one of 9 neighbours of 22 channels. Never both at once.
-- It also tells when it takes the waiting weights, so that the next ones can come.
machine
  :: forall n m dom. (HiddenClockResetEnable dom, KnownNat n, KnownNat m, 1 <= n, n * m ~ Lanes * 9)
  => SNat n                                            -- a set of 198 weights comes in n parts
  -> Signal dom (Maybe (Bool, Bool, Vec Lanes Pixel))
  -> Signal dom (Maybe (Bool, Bool, Vec Lanes (Vec 9 Pixel)))
  -> Signal dom (Maybe (Vec m Weight))
  -> (Signal dom (Maybe (Index Points, Total)), Signal dom Bool)
machine SNat points wides loads = (out, swap)
 where
  -- the points walk down a line, one line a channel
  place  = register (0, 0) (step <$> place <*> ((||) <$> (isJust' <$> points) <*> (isJust' <$> wides)))
  tagIn  = (\(r, c) -> fmap (\(a, b, _) -> Tag r c a b)) <$> place <*> points
  pixIn  = maybe (repeat 0) (\(_, _, p) -> p) <$> points
  line   = register (repeat (repeat 0)) ((\l p -> zipWith (+>>) p l) <$> line <*> pixIn)
  tagW   = (\(r, c) -> fmap (\(a, b, _) -> Tag r c a b)) <$> place <*> wides
  centre = (\w l -> if isJust' w then w else l) <$> tagW <*> delayN' (SNat @(Side + 2)) tagIn

  -- weights wait in a shadow, and step in when a new pass reaches the centre
  shadow = regMaybe' (repeat (repeat 0) :: Vec n (Vec m Weight)) ((\s -> fmap (s <<+)) <$> shadow <*> loads)
  swap   = maybe False (\t -> row t == 0 && col t == 0) <$> centre
  held   = register (repeat 0) ((\s h w -> if s then concat w else h) <$> swap <*> held <*> shadow)
  weight = (\s h w -> unconcatI (if s then concat w else h)) <$> swap <*> held <*> shadow

  -- 198 products, then the sums, a register after every step
  masked  = register (repeat (repeat 0)) ((\w t l -> maybe (mask t l) (\(_, _, p) -> p) w) <$> wides <*> centre <*> line)
  weight' = register (repeat (repeat 0)) weight :: Signal dom (Vec Lanes (Vec 9 Weight))
  prods   = register (repeat (repeat 0)) (zipWith (zipWith mul) <$> masked <*> weight')
  threes  = register (repeat (repeat 0)) (map (map (fold (+) . map extend') . unconcat d3) <$> prods)
  lanes   = register (repeat 0) (map (fold (+)) <$> threes)
  pairs   = register (repeat 0) (map (fold (+)) . unconcat d2 <$> lanes) :: Signal dom (Vec 11 Total)
  whole   = register 0 (fold (+) <$> pairs)
  tag     = delayN' d6 centre

  -- one running sum for each point of the board
  spot    = maybe 0 pointOf <$> tag
  soon    = maybe 0 pointOf <$> delayN' d5 centre
  old     = blockRam (replicate (SNat @Points) 0) soon write
  new     = (\t o w -> if maybe False opens t then w else o + w) <$> tag <*> old <*> whole
  write   = (\t i n -> (i, n) <$ t) <$> tag <*> spot <*> new
  out     = register Nothing ((\t w -> if maybe False closes t then w else Nothing) <$> tag <*> write)

  mask t  = map (zipWith (\on p -> if on then p else 0) (maybe (repeat False) onBoard t) . around)

isJust' :: Maybe a -> Bool
isJust' = maybe False (const True)

pointOf :: Tag -> Index Points
pointOf t = bitCoerce ((if side9 then r `shiftL` 3 + r else r `shiftL` 4 + r `shiftL` 1 + r) + c)      -- 9 r + c or 19 r + c with no multiplier: those are all taken
 where
  side9 = natToNum @Side == (9 :: Int)
  r = resize (bitCoerce (row t) :: Unsigned (CLog 2 Side)) :: Unsigned (CLog 2 Points)
  c = resize (bitCoerce (col t) :: Unsigned (CLog 2 Side)) :: Unsigned (CLog 2 Points)

extend' :: Signed 17 -> Total
extend' = resize

-- | A chain of n registers for the tags.
delayN' :: HiddenClockResetEnable dom => SNat n -> Signal dom (Maybe Tag) -> Signal dom (Maybe Tag)
delayN' n = last . iterate (addSNat n d1) (register Nothing)

regMaybe' :: (HiddenClockResetEnable dom, NFDataX a) => a -> Signal dom (Maybe a) -> Signal dom a
regMaybe' = regMaybe

-- | The same machine with plain wires, for Verilog.
topEntity
  :: "clk" ::: Clock Pocket -> "rst" ::: Reset Pocket
  -> "point_valid" ::: Signal Pocket Bool -> "first_pass" ::: Signal Pocket Bool -> "last_pass" ::: Signal Pocket Bool
  -> "pixels" ::: Signal Pocket (Vec Lanes Pixel)
  -> "weight_valid" ::: Signal Pocket Bool -> "weights" ::: Signal Pocket (Vec 3 Weight)
  -> "" ::: Signal Pocket ("sum_valid" ::: Bool, "sum_point" ::: Index Points, "sum" ::: Total)
topEntity clk rst v a b p wv w = withClockResetEnable clk rst enableGen $
  maybe (False, 0, 0) (\(i, s) -> (True, i, s)) <$> conv3x3 pts wts
 where
  pts = (\ok f l x -> if ok then Just (f, l, x) else Nothing) <$> v <*> a <*> b <*> p
  wts = (\ok x -> if ok then Just x else Nothing) <$> wv <*> w
{-# ANN topEntity (Synthesize
  { t_name = "conv3x3"
  , t_inputs = [ PortName "clk", PortName "rst", PortName "point_valid", PortName "first_pass", PortName "last_pass"
               , PortName "pixels", PortName "weight_valid", PortName "weights" ]
  , t_output = PortProduct "" [PortName "sum_valid", PortName "sum_point", PortName "sum"] }) #-}
{-# OPAQUE topEntity #-}

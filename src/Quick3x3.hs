-- | The 3 x 3 machine for twice the clock, 148.5 MHz. The same sums as src/Conv3x3.hs, two ticks later (test/SameSums.hs). Not in the game yet: points and
-- weights would have to come twice as fast too. Alone on the Pocket's chip Quartus gives it 149.6 MHz, just enough, and the machine in the game 129.
--
-- Two things make it quick. Every sum is as wide as it can get and no wider, and nobody counts that by hand: three numbers of k bits make one of k + 2, says
-- the type of "three", and a chain whose widths do not fit does not compile. And there is a register behind every step, the running sums too.
module Quick3x3 where

import Clash.Prelude
import Board
import Conv3x3 (Lanes, Pixel, Points, Tag (..), Total, Weight, around, delayN', isJust', onBoard, pointOf, regMaybe', step)

createDomain vIntelSystem{vName = "Twice", vPeriod = hzToPeriod 148_500_000}

-- | Three numbers added: never more than two bits wider.
three :: KnownNat k => Vec 3 (Signed k) -> Signed (k + 2)
three (a :> b :> c :> Nil) = resize a + resize b + resize c

conv3x3
  :: HiddenClockResetEnable dom
  => Signal dom (Maybe (Bool, Bool, Vec Lanes Pixel)) -> Signal dom (Maybe (Vec 3 Weight)) -> Signal dom (Maybe (Index Points, Total))
conv3x3 points = fst . machine (SNat @66) points (pure Nothing)

-- | What goes in and comes out is explained in src/Conv3x3.hs.
machine
  :: forall n m dom. (HiddenClockResetEnable dom, KnownNat n, KnownNat m, 1 <= n, n * m ~ Lanes * 9)
  => SNat n
  -> Signal dom (Maybe (Bool, Bool, Vec Lanes Pixel))
  -> Signal dom (Maybe (Bool, Bool, Vec Lanes (Vec 9 Pixel)))
  -> Signal dom (Maybe (Vec m Weight))
  -> (Signal dom (Maybe (Index Points, Total)), Signal dom Bool)
machine SNat points wides loads = (out, swap)
 where
  -- the points, and the weights beside them
  place  = register (0, 0) (step <$> place <*> ((||) <$> (isJust' <$> points) <*> (isJust' <$> wides)))
  tagIn  = (\(r, c) -> fmap (\(a, b, _) -> Tag r c a b)) <$> place <*> points
  pixIn  = maybe (repeat 0) (\(_, _, p) -> p) <$> points
  line   = register (repeat (repeat 0)) ((\l p -> zipWith (+>>) p l) <$> line <*> pixIn)
  tagW   = (\(r, c) -> fmap (\(a, b, _) -> Tag r c a b)) <$> place <*> wides
  centre = (\w l -> if isJust' w then w else l) <$> tagW <*> delayN' (SNat @(Side + 2)) tagIn
  shadow = regMaybe' (repeat (repeat 0) :: Vec n (Vec m Weight)) ((\s -> fmap (s <<+)) <$> shadow <*> loads)
  swap   = maybe False (\t -> row t == 0 && col t == 0) <$> centre
  held   = register (repeat 0) ((\s h w -> if s then concat w else h) <$> swap <*> held <*> shadow)
  weight = (\s h w -> unconcatI (if s then concat w else h)) <$> swap <*> held <*> shadow

  -- 198 products, and by threes down to one sum: 17, 19, 21, 23, 25 and 27 bits
  masked  = register (repeat (repeat 0)) ((\w t l -> maybe (mask t l) (\(_, _, p) -> p) w) <$> wides <*> centre <*> line)
  weight' = register (repeat (repeat 0)) weight :: Signal dom (Vec Lanes (Vec 9 Weight))
  prods   = register (repeat (repeat 0)) (zipWith (zipWith mul) <$> masked <*> weight')
  threes  = register (repeat (repeat 0)) (map (map three . unconcat d3) <$> prods)
  lanes   = register (repeat 0) (map three <$> threes)
  eight   = register (repeat 0) (map three . unconcat d3 . (++ (0 :> 0 :> Nil)) <$> lanes)
  thirds  = register (repeat 0) (map three . unconcat d3 . (++ (0 :> Nil)) <$> eight)
  whole   = register 0 (three <$> thirds) :: Signal dom Total
  tag     = delayN' d7 centre

  -- one running sum for each point of the board: read, add and write in ticks of their own
  soon    = maybe 0 pointOf <$> delayN' d5 centre
  old     = register 0 (blockRam (replicate (SNat @Points) 0) soon write)
  new     = register 0 ((\t o w -> if maybe False opens t then w else o + w) <$> tag <*> old <*> whole)
  tag'    = register Nothing tag
  write   = (\t i n -> (i, n) <$ t) <$> tag' <*> register 0 (maybe 0 pointOf <$> tag) <*> new
  out     = register Nothing ((\t w -> if maybe False closes t then w else Nothing) <$> tag' <*> write)

  mask t  = map (zipWith (\on p -> if on then p else 0) (maybe (repeat False) onBoard t) . around)

-- | The same machine with plain wires, for Verilog.
topEntity
  :: "clk" ::: Clock Twice -> "rst" ::: Reset Twice
  -> "point_valid" ::: Signal Twice Bool -> "first_pass" ::: Signal Twice Bool -> "last_pass" ::: Signal Twice Bool
  -> "pixels" ::: Signal Twice (Vec Lanes Pixel)
  -> "weight_valid" ::: Signal Twice Bool -> "weights" ::: Signal Twice (Vec 3 Weight)
  -> "" ::: Signal Twice ("sum_valid" ::: Bool, "sum_point" ::: Index Points, "sum" ::: Total)
topEntity clk rst v a b p wv w = withClockResetEnable clk rst enableGen $
  maybe (False, 0, 0) (\(i, s) -> (True, i, s)) <$> conv3x3 pts wts
 where
  pts = (\ok f l x -> if ok then Just (f, l, x) else Nothing) <$> v <*> a <*> b <*> p
  wts = (\ok x -> if ok then Just x else Nothing) <$> wv <*> w
{-# ANN topEntity (Synthesize
  { t_name = "quick3x3"
  , t_inputs = [ PortName "clk", PortName "rst", PortName "point_valid", PortName "first_pass", PortName "last_pass"
               , PortName "pixels", PortName "weight_valid", PortName "weights" ]
  , t_output = PortProduct "" [PortName "sum_valid", PortName "sum_point", PortName "sum"] }) #-}
{-# OPAQUE topEntity #-}

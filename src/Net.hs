{-# LANGUAGE MultiWayIf #-}
-- | All of KataGo's network, for the board in "Board": one machine that plays a tape.
--
-- The tape is one long line of 48 bit words, read once from start to end for every look at a board. It holds
-- the instructions (our small assembly), each followed by exactly what it needs, in the order it needs it:
--
--   word 0, word 1       the instruction
--   curve half:          one word a channel (gain 20 bits, offset 28 bits), then the curve (256 words, 4 entries each)
--   run half:            one word an output channel (ratio 18 bits), then the weights (33 words of 6 for each pass)
--
-- The machine knows nothing about KataGo. It asks for the next word with "pull" and waits when none is there.
--
-- The pictures it works on are too large for the chip: they lie in the memory chip too, and come and go a channel
-- at a time ("Pictures"). Here is only what one layer reads, 198 channels twice, and the numbers of the whole board.
module Net where

import Clash.Prelude
import Board
import Conv3x3
import Parts
import Pictures

type Banks = 6                               -- answers are named by bank and row: channel 6 x n + bank, row n x points + point
type Couples = 99                            -- channels are read two at a time: 2 x 99 = 198, one page of the machine's input
type XRows = 64 * Points                      -- picture X: 384 channels
type Row   = Unsigned (CLog 2 XRows)
type Sum   = Signed (16 + SumShift)           -- a sum over the board
type Word48 = BitVector 48

-- | Pictures X (384 channels), M and T (198) in the memory chip, and V: a number a channel for the whole board, in our chip.
data Pic = X | M | T | V deriving stock (Generic, Show, Eq) deriving anyclass (NFDataX, BitPack)

data Ins = Ins
  { curves, runs, halts, pools, wide, adds :: Bool
  , source, target :: Pic, to :: Row, passes :: Unsigned 4 }
  deriving stock (Generic, Show) deriving anyclass (NFDataX, BitPack)          -- 29 bits on 19 x 19, the top of word 0

data Size = Size { channels, outs :: Channel, sets :: Unsigned 11, fromSix, toSix :: Unsigned 6 }      -- the last two: its first channel to read and to write, in sixes
  deriving stock (Generic, Show) deriving anyclass (NFDataX, BitPack)          -- 41 bits, the top of word 1

data Phase = Idle | Word0 | Word1 | Gains | Table | Ratios | Curve | Run | Drain | Done
  deriving stock (Generic, Show, Eq) deriving anyclass NFDataX

data S = S
  { phase :: Phase, ins :: Ins, size :: Size, count :: Unsigned 9
  , opening :: Bool                                          -- the first instruction reads the position itself, not a picture
  , used, asked', got :: Channel                             -- channels read through the curve, asked for, and come
  , second :: Bool, couple :: Index Couples, point :: Index Points
  , out :: Channel, pass :: Unsigned 4 }
  deriving stock (Generic, Show) deriving anyclass NFDataX

-- | What the control sees in a tick: go, the word taken from the tape, whether the next weights wait ready, whether its
-- wish for a channel was sent, whether a channel has come, and which rooms still wait to be written away.
data Sees = Sees { go' :: Bool, word' :: Maybe Word48, ready' , sentWish, came :: Bool, rooms :: Vec 2 Bool }
  deriving stock (Generic, Show) deriving anyclass NFDataX

-- | One tick of the control.
next :: S -> Sees -> S
next s0 i = case (phase s, word' i) of
  (Idle, _)           -> if go' i then (to' Word0) { opening = True } else s
  (Word0, Just 0)     -> s                                                      -- an empty word, to fill up the tape
  (Word0, Just w)     -> let x = unpack (truncateB (w `shiftR` natToNum @(48 - BitSize Ins))) in (to' (if halts x then Done else Word1)) { ins = x }
  (Word1, Just w)     -> (to' (if curves (ins s) then Gains else Ratios)) { size = unpack (truncateB (w `shiftR` natToNum @(48 - BitSize Size))) }
  (Gains, Just _)     -> counted (channels (size s)) Table
  (Table, Just _)     -> counted 256 (if runs (ins s) then Ratios else Curve)
  (Ratios, Just _)    -> counted (outs (size s)) (if curves (ins s) then Curve else Run)
  (Curve, _)
    | not (reads' s0)                           -> s
    | point s /= maxBound                       -> s { point = point s + 1 }
    | used s + 2 < channels (size s)            -> s { point = 0, used = used s + 2, couple = if couple s == maxBound then 0 else couple s + 1, second = second s || couple s == maxBound }
    | runs (ins s)                              -> to' Run
    | otherwise                                 -> to' Drain
  (Run, _)
    | not (works s0 i)                          -> s
    | point s /= maxBound                       -> s { point = point s + 1 }
    | pass s + 1 /= passes (ins s)              -> s { point = 0, pass = pass s + 1 }
    | out s + 1 /= outs (size s)                -> s { point = 0, pass = 0, out = out s + 1 }
    | otherwise                                 -> to' Drain
  (Drain, _) | count s /= 60                    -> s { count = count s + 1 }    -- the last answers are still on their way
             | or (rooms i)                     -> s                            -- and are written away, before anybody reads them
             | otherwise                        -> (to' Word0) { opening = False }
  (Done, _)           -> if go' i then (to' Word0) { opening = True } else s    -- the next look: the tape goes on
  _                   -> s
 where
  s = s0 { asked' = asked' s0 + (if sentWish i then 1 else 0), got = got s0 + (if came i then 1 else 0) }
  to' p = s { phase = p, count = 0, used = 0, asked' = 0, got = 0, second = False, couple = 0, point = 0, out = 0, pass = 0 }
  counted n p = if count s + 1 == n then to' p else s { count = count s + 1 }

-- | A point goes through the curve in this tick. Only at the first point of two channels can it wait: until both are here.
reads' :: S -> Bool
reads' s = phase s == Curve && (point s /= 0 || inside s || got s >= channels (size s) || got s >= used s + 2)

-- | Is what the curve reads in our chip already?
inside :: S -> Bool
inside s = opening s || source (ins s) == V

-- | A point goes into the machine in this tick. At the first point of a pass it may wait: for the weights, and where answers
-- will come out, for a room to put them in and for the channel they are added to.
works :: S -> Sees -> Bool
works s i = phase s == Run && (point s /= 0 || ready' i && (pass s + 1 /= passes (ins s) || not (rooms i !! (truncateB (out s) :: Unsigned 1)) && (not (adds (ins s)) || got s > out s)))

-- | The channel wanted next from the memory chip: at most four are on their way or waiting. Given: how many answers' channels are finished.
wishes :: S -> Channel -> Maybe Home
wishes s ended
  | phase s == Curve, not (inside s), asked' s < channels (size s), asked' s - used s < 4  = Just (pack' (source (ins s)), sixes (fromSix (size s)) + asked' s)
  | phase s == Run, adds (ins s), asked' s < outs (size s), asked' s - ended < 4           = Just (pack' (target (ins s)), sixes (toSix (size s)) + asked' s)
  | otherwise = Nothing

pack' :: Pic -> Unsigned 2
pack' = bitCoerce

sixes :: Unsigned 6 -> Channel
sixes n = (resize n `shiftL` 2) + (resize n `shiftL` 1)

pointRow :: Index Points -> Row
pointRow i = resize (bitCoerce i :: Unsigned (CLog 2 Points))

points :: Row
points = natToNum @Points

-- | Where a point of a page lies in the machine's input memory.
inputAt :: Bool -> Index Points -> Unsigned (CLog 2 (2 * Points))
inputAt later i = (if later then natToNum @Points else 0) + resize (bitCoerce i :: Unsigned (CLog 2 Points))

type Place = (Pic, Index Banks, Row, Value)

-- | What the memory chip's side gives: the tape's next word, if it is there; whether the line of orders is full; a word of a channel that was asked for.
data Memory dom = Memory (Signal dom (Maybe Word48)) (Signal dom Bool) (Signal dom (Maybe Pair))
type Asks dom = (Signal dom Bool, Signal dom (Maybe Order))      -- the tape's word is taken now; an order for the pictures

net
  :: forall dom. HiddenClockResetEnable dom
  => Signal dom Bool                         -- go
  -> Signal dom (Maybe Place)                -- the position, put in M (22 planes) and V (19 numbers) before go
  -> Memory dom
  -> ( Asks dom
     , Signal dom (Maybe Place)              -- everything it writes to the pictures
     , Signal dom Bool )                     -- done: the answers stand in T
net go poke (Memory tape full back) = ((pull, orders), writes, is Done)
 where
  s     = register (S Idle (unpack 0) (unpack 0) 0 False 0 0 0 False 0 0 0 0) (next <$> s <*> sees)
  sees  = Sees <$> go <*> word <*> ready <*> sent <*> landed <*> waiting
  i     = ins <$> s
  is p  = (== p) . phase <$> s
  word  = (\p w -> if p then w else Nothing) <$> pull <*> tape
  taking p = (\b w -> if b then w else Nothing) <$> is p <*> word
  isIn p = p `elem` (Word0 :> Word1 :> Gains :> Table :> Ratios :> Nil)
  pull  = (\st w -> isIn (phase st) || w) <$> s <*> wants

  -- WEIGHTS: the next set is fetched as soon as the last one was taken
  filled  = register (0 :: Unsigned 6) ((\n t g -> if t then 0 else if g then n + 1 else n) <$> filled <*> taken <*> gotSet)
  owed    = register (0 :: Unsigned 11) (owe <$> owed <*> s <*> word <*> filled <*> gotSet)
  owe n st w f g | phase st == Word1, Just _ <- w = 0
                 | leaves st w                    = sets (size st)
                 | g && f == 32                   = n - 1
                 | otherwise                      = n
  leaves st w = phase st == Ratios && maybe False (const True) w && count st + 1 == outs (size st)
  ready   = (== 33) <$> filled
  wants   = (\n f st -> n /= 0 && f /= 33 && not (isIn (phase st))) <$> owed <*> filled <*> s
  gotSet  = (\w t -> w && isJust' t) <$> wants <*> tape
  weights = (\w g -> if g then fmap bitCoerce w else Nothing) <$> tape <*> gotSet :: Signal dom (Maybe (Vec 6 Weight))

  -- CURVE: two channels at once, picture -> gain and offset -> table -> the machine's input
  busy    = reads' <$> s
  half' :: Channel -> Unsigned 8
  half' n = truncateB (n `shiftR` 1)
  mine l n = testBit n 0 == (l == (1 :: Index 2))
  gainOf :: Index 2 -> Signal dom (Signed 20, Signed 28)
  gainOf l = ram (SNat @192) (half' . used <$> s) ((\st w -> if mine l (count st) then (\x -> (half' (count st), bitCoerce x)) <$> w else Nothing) <$> s <*> taking Gains)
  curveOf :: Index 2 -> Signal dom Pixel
  curveOf l = (\four low -> four !! low) <$> ram (SNat @256) (fst . cut <$> spot) table <*> register 0 (snd . cut <$> spot)
   where
    g    = gainOf l
    spot = register 0 ((\a o -> clampT ((a + resize o) `shiftR` 16)) <$> times (resize . (!! l) <$> picked) (fst <$> g) <*> delays d2 0 (snd <$> g))
  cut :: Unsigned 10 -> (Unsigned 8, Unsigned 2)
  cut     = bitCoerce
  table   = (\st w -> (\x -> (truncateB (count st), bitCoerce (slice d35 d0 x))) <$> w) <$> s <*> taking Table :: Signal dom (Maybe (Unsigned 8, Vec 4 Pixel))
  curved  = bundle (map curveOf indicesI) :: Signal dom (Vec 2 Pixel)
  busy5   = delays d5 False busy
  curved6 = register (repeat 0) curved
  address = delays d6 0 ((\st -> inputAt (second st) (point st)) <$> s)
  couple6 = register (repeat False) ((\b c -> map (\j -> b && c == j) indicesI) <$> busy5 <*> delays d5 0 (couple <$> s)) :: Signal dom (Vec Couples Bool)
  inputs  = bundle (concatMap (\j -> map (column j) indicesI) (indicesI :: Vec Couples (Index Couples))) :: Signal dom (Vec 198 Pixel)
  column :: Index Couples -> Index 2 -> Signal dom Pixel
  column j l = ram (SNat @(2 * Points)) ((\st -> inputAt (wide (ins st) && pass st /= 0) (point st)) <$> s)
                 ((\on a x -> if on !! j then Just (a, x !! l) else Nothing) <$> couple6 <*> address <*> curved6)

  -- THE POSITION, 22 pictures of 0 and 1, until the first instruction has read them. Bank and row together are the place
  stone :: Index 2 -> Signal dom Value
  stone l = (\b -> if b == high then 1 else 0) <$> ram (SNat @(16 * Points)) ((\st -> let (r', b) = threes (half' (used st)) in place4 (r' + pointRow (point st)) b) <$> s)
              ((\k -> case k of { Just (M, b, r', x) | mine l (bankOf b) -> Just (place4 r' (bankOf b `shiftR` 1), lsb x); _ -> Nothing }) <$> poke)
  bankOf :: Index Banks -> Channel
  bankOf b = resize (bitCoerce b :: Unsigned 3)
  place4 :: Row -> Channel -> Unsigned (CLog 2 (16 * Points))
  place4 r' b = resize r' `shiftL` 2 .|. resize b
  threes :: Unsigned 8 -> (Row, Channel)                    -- a couple of the 22 pictures: 3 couples to a row
  threes n | n < 3 = (0, resize n) | n < 6 = (points, resize (n - 3)) | n < 9 = (2 * points, resize (n - 6)) | otherwise = (3 * points, resize (n - 9))

  -- POOL: the sum and the largest over the board, for every channel the curve hands out. Sums are V's first 66 numbers, the largest the next 66
  first5  = delays d5 False ((== 0) . point <$> s)
  last5   = delays d5 False ((== maxBound) . point <$> s)
  ends    = register False ((\b l x -> b && l && pools x) <$> busy5 <*> last5 <*> i)
  whose   = delays d6 0 (half' . used <$> s)
  boardOf :: Index 2 -> Signal dom Value
  boardOf l = ram (SNat @66) (seven . half' . used <$> s) (put <$> ends <*> sums' <*> register False ends <*> register 0 most <*> whose <*> register 0 whose <*> poke)
   where
    q     = (!! l) <$> curved
    sums' = register 0 ((\b f a x -> if | not b -> a | f -> resize x | otherwise -> a + resize x) <$> busy5 <*> first5 <*> sums' <*> q) :: Signal dom Sum
    most  = register 0 ((\b f a x -> if | not b -> a | f -> resize x | otherwise -> max a (resize x)) <$> busy5 <*> first5 <*> most <*> q) :: Signal dom Value
    put e a e' m n n' k | e  = Just (seven n, truncateB (a `shiftR` natToNum @SumShift))
                        | e' = Just (seven n' + 33, m)
                        | Just (V, b, r', x) <- k, mine l (bankOf b) = Just ((truncateB r' `shiftL` 1) + truncateB r' + resize (bankOf b `shiftR` 1), x)
                        | otherwise = Nothing
  seven :: Unsigned 8 -> Unsigned 7
  seven = truncateB

  -- RUN: 22 channels with their neighbours, or 198 channels at one point
  going   = register Nothing ((\st r -> if works st r
              then Just (pass st == 0, pass st + 1 == passes (ins st), pass st, wide (ins st)) else Nothing) <$> s <*> sees)
  near    = (\r w -> case r of { Just (a, b, p, False) -> Just (a, b, (unconcatI w :: Vec 9 (Vec 22 Pixel)) !! p); _ -> Nothing }) <$> going <*> inputs
  across  = (\r w -> case r of { Just (a, b, _, True)  -> Just (a, b, transpose (unconcatI w :: Vec 9 (Vec 22 Pixel))); _ -> Nothing }) <$> going <*> inputs
  (sums, taken) = machine (SNat @33) near across weights

  -- the answers: times this channel's ratio, rounded, added, kept inside 16 bits
  begin   = is Word1
  channel = register (0 :: Index Banks, 0 :: Row, 0 :: Channel) nextCh
  nextCh  = (\b x c@(k, r, n) y -> if b then (0, to x, 0) else case y of
              { Just (i', _) | i' == maxBound -> (if k == maxBound then 0 else k + 1, if k == maxBound then r + points else r, n + 1); _ -> c }) <$> begin <*> i <*> channel <*> sums
  ratio   = ram (SNat @512) ((\(_, _, n) -> n) <$> nextCh) ((\st w -> (\x -> (count st, unpack (slice d17 d0 x))) <$> w) <$> s <*> taking Ratios) :: Signal dom (Unsigned 18)
  answer  = register 0 ((\p -> resize ((p + 131072) `shiftR` 18)) <$> times (maybe 0 (resize . snd) <$> sums) ((\r -> bitCoerce (0 :: Unsigned 2, r)) <$> ratio)) :: Signal dom (Signed 28)
  place'  = delays d3 Nothing ((\(k, r', n) y -> (\(at, _) -> (k, r' + pointRow at, n, bitCoerce at :: Spot')) <$> y) <$> channel <*> sums)
  before  = delays d2 0 ((\x n p -> if adds x then p !! (truncateB n :: Unsigned 1) else 0) <$> i <*> register 0 ((\(_, _, n) -> n) <$> channel) <*> numbers)
  written = register Nothing ((\p r' v -> (, satTo16 (r' + resize v)) <$> p) <$> place' <*> answer <*> before)
  writes  = (\x w -> (\((k, at, _, _), v) -> (target x, k, at, v)) <$> w) <$> i <*> written

  -- THE PICTURES, in the memory chip. The curve reads its source; the answers are added to what stands there, and written away
  (orders, sent, landed, waiting, numbers) = pictures (wishes <$> s <*> ((\(_, _, n) -> n) <$> channel)) (got <$> s) look
    (fmap (\((_, _, n, at), v) -> (testBit n 0, at, v)) <$> written) (register Nothing closes') full back
  closes' = (\st w -> case w of { Just ((_, _, n, at), _) | at == natToNum @(Points - 1) -> Just (testBit n 0, (pack' (target (ins st)), sixes (toSix (size st)) + n)); _ -> Nothing }) <$> s <*> written
  look    = (\st (_, _, n) y -> if phase st == Curve then (testBit (used st) 1, bitCoerce (point st)) else (testBit n 1, maybe 0 (bitCoerce . fst) y)) <$> s <*> channel <*> sums
  chosen  = register (False, False) ((\st -> (opening st, source (ins st) == V)) <$> s)
  picked  = (\(o, v) a b c -> if | o -> a | v -> b | otherwise -> c) <$> chosen <*> bundle (map stone indicesI) <*> bundle (map boardOf indicesI) <*> numbers

-- | The machine with plain wires, for Verilog.
topEntity
  :: Clock Pocket -> Reset Pocket -> Signal Pocket Bool
  -> Signal Pocket Bool -> Signal Pocket Pic -> Signal Pocket (Index Banks) -> Signal Pocket Row -> Signal Pocket Value
  -> Signal Pocket Bool -> Signal Pocket Word48 -> Signal Pocket Bool -> Signal Pocket Bool -> Signal Pocket Pair
  -> Signal Pocket ((Bool, Bool, Pic, Index Banks, Row, Value, Bool), (Bool, Order))
topEntity clk rst go pv pp pb pr px tv t fu bv b' = withClockResetEnable clk rst enableGen $
  let ((u, o), w, d) = net go ((\ok a b c x -> if ok then Just (a, b, c, x) else Nothing) <$> pv <*> pp <*> pb <*> pr <*> px)
                         (Memory (some <$> tv <*> t) fu (some <$> bv <*> b'))
      some ok x = if ok then Just x else Nothing
      flat a b c = case b of { Just (p, k, r, x) -> (a, True, p, k, r, x, c); Nothing -> (a, False, X, 0, 0, 0, c) }
  in (\a b c x -> (flat a b c, maybe (False, 0) (True,) x)) <$> u <*> w <*> d <*> o
{-# ANN topEntity (Synthesize
  { t_name = "net"
  , t_inputs = [ PortName "clk", PortName "rst", PortName "go", PortName "poke_valid", PortName "poke_pic", PortName "poke_bank"
               , PortName "poke_row", PortName "poke_value", PortName "tape_valid", PortName "tape", PortName "order_full", PortName "back_valid", PortName "back" ]
  , t_output = PortProduct "" [ PortProduct "" [ PortName "pull", PortName "write_valid", PortName "write_pic", PortName "write_bank"
                              , PortName "write_row", PortName "write_value", PortName "done" ], PortProduct "" [ PortName "order_valid", PortName "order" ] ] }) #-}
{-# OPAQUE topEntity #-}

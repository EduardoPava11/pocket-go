-- | Reads the KataGo tape from the Pocket's 64 MB memory chip (AS4C32M16MSA-6), straight ahead and round again, and in
-- between it fetches and stores the network's pictures there, a whole channel at a time ("Pictures").
--
-- The tape lies at the start of the chip, the pictures in its last 32nd: a channel is half a row, 512 places (src/Map.hs).
--
-- It runs at 111.375 MHz, half again as fast as the machine: one tick is 8.979 ns. At 148.5 MHz the wires to the chip fail, on a slow or on a
-- fast FPGA (pocket/pocket.sdc). The waiting times are still counted for 148.5 MHz, so that they are right at both speeds. They are from the data sheet of
-- the same family (AS4C16M32MSA-6, Dec 2017): open 18 ns, close 18 ns, row open at least 48 ns, refresh 80 ns,
-- after a write 15 ns, 8,192 refreshes in 64 ms. Answers come 3 ticks after they are asked for, 8 at a time.
module Sdram where

import Clash.Prelude hiding (at)
import qualified Map
import Pictures (Backs, Order, Pair, Pairs)

createDomain vIntelSystem{vName = "Fast", vPeriod = hzToPeriod 111_375_000}

type Half    = BitVector 16
type Address = Unsigned 25                       -- in halves of 16 bits: row 13, bank 2, column 10

data Cmd = Nop | OpenRow | ReadCol | WriteCol | CloseAll | Refresh | Mode
  deriving stock (Generic, Show, Eq) deriving anyclass NFDataX

data Todo = Start | Wake (Index 3) | SetMode | SetMore | Choose | Reading | WriteHi | WriteLo | Closing | Taking | Taken | Giving
  deriving stock (Generic, Show, Eq) deriving anyclass NFDataX

data R = R { todo :: Todo, rest :: Unsigned 15, at, onward :: Address, fresh, ended :: Bool, held :: Unsigned 7, timer :: Unsigned 11, due :: Bool
           , home :: BitVector 11, step :: Unsigned 9 }                                     -- the picture and channel at work, and how far it is
  deriving stock (Generic, Show) deriving anyclass NFDataX

-- | What goes to the chip in one tick.
data Pins = Pins { cmd :: Cmd, bank :: Unsigned 2, line :: Unsigned 13, dout :: Half, drive :: Bool }
  deriving stock (Generic, Show) deriving anyclass NFDataX

quiet :: Pins
quiet = Pins Nop 0 0 0 False

rowOfA :: Address -> (Unsigned 13, Unsigned 2, Unsigned 10)
rowOfA = bitCoerce

-- | What a tick asks from the chip's data wires: eight numbers of the tape, or of a channel.
data Asked = Nothing' | ForTape | ForPicture deriving stock (Generic, Show, Eq) deriving anyclass NFDataX

-- | One tick. Given: may it play, how long is the tape, something to store, whether the queue handed out a word, and the next order for the pictures.
-- Back: the wires, what was asked for, the thing is stored, the order is taken.
tick :: R -> (Bool, Address, Maybe (Unsigned 24, BitVector 32), Bool, Maybe Order) -> (R, (Pins, Asked, Bool, Bool))
tick r (play, len, store, popped, order) = (r'' { held = held r'' - (if popped then 3 else 0) }, (pins, reads, stored, took))
 where
  (r', pins, reads, stored, took)
    | rest r /= 0 = (r { rest = rest r - 1 }, quiet, Nothing', False, False)
    | otherwise   = act
  lapse = timer r' == 824
  -- where the tape goes on after the next eight. Worked out a tick ahead: two readings lie at least 8 ticks apart
  on    = at r + 8
  r''   = r' { timer = if lapse then 0 else timer r' + 1, due = due r' || lapse, onward = if on >= len then 0 else on }
  room  = held r <= 88                                           -- 96 halves in the queue, 8 come at a time
  go t w = r { todo = t, rest = w }
  plain s p = (s, p, Nothing', False, False)
  -- a channel's place, as the map of the memories has it (src/Map.hs)
  spotOf :: BitVector 11 -> Unsigned 9 -> (Unsigned 13, Unsigned 2, Unsigned 10)
  spotOf h p = rowOfA (Map.picture h p)
  (prow, pbk, pcol) = spotOf (home r) (step r)
  (row, bk, col) = rowOfA (at r)
  (srow, sbk, scol) = rowOfA (maybe 0 (\(a, _) -> bitCoerce (a, 0 :: Bit)) store)
  value = maybe 0 snd store
  act = case todo r of
    Start    -> plain (go (Wake 2) 2) quiet { cmd = CloseAll, line = 1024 }
    Wake n   -> plain (go (if n == 0 then SetMode else Wake (n - 1)) 11) quiet { cmd = Refresh }
    SetMode  -> plain (go SetMore 2) quiet { cmd = Mode, line = 0b01000110011 }          -- 8 at a time, 3 ticks later, writes one by one
    SetMore  -> plain (go Choose 2) quiet { cmd = Mode, bank = 2 }
    Choose
      | due r                -> plain (go Choose 11) { due = False } quiet { cmd = Refresh }
      | Just _ <- store      -> plain (go WriteHi 2) quiet { cmd = OpenRow, bank = sbk, line = srow }
      | Just o <- order, msb o == high, not (play && held r <= 48)      -- the tape's queue comes first when it runs low
                             -> let h = slice d10 d0 o; (hrow, hbk, _) = spotOf h 0
                                in ((go (if testBit o 11 then Giving else Taking) 2) { home = h, step = 0 }, quiet { cmd = OpenRow, bank = hbk, line = hrow }, Nothing', False, True)
      | play && room         -> plain (go Reading 2) { fresh = True, ended = False } quiet { cmd = OpenRow, bank = bk, line = row }
      | otherwise            -> plain r quiet
    Reading
      | fresh r || (room && not (due r || ended r || stores))
                             -> ( (go Reading 7) { fresh = False, at = onward r, held = held r + 8, ended = onward r == 0 || col == 1016 }
                                , quiet { cmd = ReadCol, bank = bk, line = resize col }, ForTape, False, False )
      | due r || ended r || stores -> plain (go Choose 2) quiet { cmd = CloseAll, line = 1024 }
      | otherwise            -> plain r quiet
    WriteHi  -> plain (go WriteLo 0) quiet { cmd = WriteCol, bank = sbk, line = resize scol, dout = slice d31 d16 value, drive = True }
    WriteLo  -> (go Closing 3, quiet { cmd = WriteCol, bank = sbk, line = resize scol + 1, dout = slice d15 d0 value, drive = True }, Nothing', True, False)
    Closing  -> plain (go Choose 2) quiet { cmd = CloseAll, line = 1024 }
    -- a channel to fetch: eight numbers at a time, without a gap
    Taking   -> ((go (if step r == natToNum @(2 * Backs - 8) then Taken else Taking) 7) { step = step r + 8 }, quiet { cmd = ReadCol, bank = pbk, line = resize pcol }, ForPicture, False, False)
    Taken    -> plain (go Choose 2) quiet { cmd = CloseAll, line = 1024 }
    -- a channel to store: a number a tick, as fast as they come
    Giving   -> case order of
      Just o -> let odd' = testBit (step r) 0
                in ((if step r == natToNum @(2 * Pairs - 1) then go Closing 3 else r) { step = step r + 1 }
                   , quiet { cmd = WriteCol, bank = pbk, line = resize pcol, dout = if odd' then slice d15 d0 o else slice d31 d16 o, drive = True }, Nothing', False, odd')
      _      -> plain r quiet
  stores = case store of { Just _ -> True; _ -> False }

-- | The reader. It gives the tape in words of 48 bits, whenever the other side has room, and carries out the orders for the pictures.
reader
  :: forall dom. HiddenClockResetEnable dom
  => Signal dom Bool -> Signal dom Address -> Signal dom (Maybe (Unsigned 24, BitVector 32))
  -> Signal dom Half                                 -- from the chip
  -> Signal dom Bool                                 -- the other side is full
  -> Signal dom (Maybe Order)                        -- the next order, if there is one
  -> ( Signal dom Pins, Signal dom (Maybe (BitVector 48)), Signal dom Bool      -- to the chip, the tape, stored
     , Signal dom Bool, Signal dom (Maybe Pair) )    -- the order is taken; a word of a channel that was asked for
reader play len store din full orders = (register quiet pins, word, stored, took, back)
 where
  (pins, reads, stored, took) = unbundle (mealy tick (R Start 29999 0 0 False False 0 0 False 0 0) (bundle (play, len, store, popped, orders)))
  -- the wish is in the registers at the pins two ticks later, the answer 3 ticks after that, and in our register one more
  comes   = eight ForTape
  eight k = (\a n -> a || n /= 0) <$> arrives <*> left
   where
    arrives = last (iterate d7 (register False) ((== k) <$> reads))
    left    = register (0 :: Unsigned 3) ((\a n -> if a then 7 else if n /= 0 then n - 1 else 0) <$> arrives <*> left)
  -- a channel's numbers leave two at a time
  comesP  = eight ForPicture
  second  = register False ((/=) <$> comesP <*> second)
  firstP  = regEn (0 :: Half) comesP dq
  back    = register Nothing ((\c o a b -> if c && o then Just (a ++# b) else Nothing) <$> comesP <*> second <*> firstP <*> dq)
  dq      = register 0 din
  third   = regEn (0 :: Index 3) comes ((\t -> if t == 2 then 0 else t + 1) <$> third)
  early   = regEn (0 :: BitVector 32) comes ((\e d -> truncateB (e ++# d)) <$> early <*> dq)
  put     = (\c t e d -> if c && t == 2 then Just (e ++# d) else Nothing) <$> comes <*> third <*> early <*> dq
  wp      = register (0 :: Unsigned 6) ((\p w -> case w of { Just _ -> p + 1; _ -> p }) <$> wp <*> put)
  rp      = register (0 :: Unsigned 6) ((\p g -> if g then p + 1 else p) <$> rp <*> popped)
  -- a word is seen a tick after it was stored: the chip promises nothing about a small memory in the tick right after the writing
  there   = register 0 wp
  popped  = (\w q f -> w /= q && not f) <$> there <*> rp <*> full
  low     = truncateB :: Unsigned 6 -> Unsigned 5
  store'  = asyncRam (SNat @32) (low <$> rp) ((\p w -> (low p,) <$> w) <$> wp <*> put)
  word    = (\g w -> if g then Just w else Nothing) <$> popped <*> store'

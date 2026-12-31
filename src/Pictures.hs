{-# LANGUAGE MultiWayIf #-}
-- | The network's pictures, kept in the Pocket's memory chip beside the tape. Only small waiting rooms are in our chip.
--
-- A picture is up to 384 channels, a channel is one number for each point of the board. Everything here moves one whole
-- channel at a time, point after point: the memory chip is quick in long straight runs and slow in jumps.
--
--   reading:   a channel is asked for, comes back as words of two numbers, and waits in one of four rooms
--   writing:   the machine fills one of two rooms; a full room is sent off while the other one fills
--
-- Orders leave in one line, a command and, for a channel to write, its numbers right behind it. So what is asked for
-- after something was written always brings the new numbers.
module Pictures where

import Clash.Prelude hiding (words)
import Board
import Conv3x3 (Points)
import Parts

type Channel = Unsigned 9
type Order   = BitVector 33                       -- top bit 1: a command (write or read, picture, channel). 0: two numbers to write
type Pair    = BitVector 32                       -- two numbers, the even point on top
type Pairs   = (Points + 1) `Div` 2               -- a channel to write: 181 words on 19 x 19
type Backs   = ((Points + 7) `Div` 8) * 4         -- a channel that comes back, in bursts of 8 numbers: 184 words
type Spot'   = Unsigned (CLog 2 Points)           -- a point
type Home    = (Unsigned 2, Channel)              -- a picture and a channel: where a channel lives in the memory chip

command :: Bool -> Home -> Order
command writes home = 1 ++# (0 :: BitVector 20) ++# pack writes ++# pack home

-- | The rooms' addresses: which of two rooms, then the pair of points.
roomAt :: Bool -> Spot' -> Spot'
roomAt later p = (if later then bit (natToNum @(CLog 2 Points) - 1) else 0) .|. (p `shiftR` 1)

data Pump = Pump { full' :: Vec 2 (Maybe Home), room :: Bool, step' :: Unsigned 8 } deriving stock (Generic, Show) deriving anyclass NFDataX

pictures
  :: forall dom. HiddenClockResetEnable dom
  => Signal dom (Maybe Home)                      -- a channel to read, while it is wanted
  -> Signal dom Channel                           -- how many channels came so far in this instruction
  -> Signal dom (Bool, Spot')                     -- look at this room, at this point
  -> Signal dom (Maybe (Bool, Spot', Value))      -- a number to write: into which room, at which point
  -> Signal dom (Maybe (Bool, Home))              -- that room is full, and this is where it goes
  -> Signal dom Bool -> Signal dom (Maybe Pair)   -- the line of orders is full; a word came back
  -> ( Signal dom (Maybe Order)                   -- to the memory
     , Signal dom Bool, Signal dom Bool           -- the wish was sent; a whole channel has come
     , Signal dom (Vec 2 Bool)                    -- which rooms are still waiting to be sent off
     , Signal dom (Vec 2 Value) )                 -- the numbers looked at, one tick later: of an even and of an odd channel
pictures wish came look put close full back = (order, asked, landed, waiting, numbers)
 where
  -- WRITING. A full room goes first: its command, then its numbers
  pump    = register (Pump (repeat Nothing) False 0) pump'
  pump'   = turn <$> pump <*> close <*> full
  turn p c f = let q = case c of { Just (r, home) -> p { full' = replace (fromEnum r) (Just home) (full' p) }; _ -> p }
                   busy = isIt (full' p !! fromEnum (room p)) in
    if | not busy         -> q { room = if isIt (full' p !! fromEnum (not (room p))) then not (room p) else room p }
       | f                -> q
       | step' p == natToNum @Pairs -> q { step' = 0, full' = replace (fromEnum (room p)) Nothing (full' q) }
       | otherwise        -> q { step' = step' p + 1 }
  isIt = maybe False (const True)
  half k = ram (SNat @(2 ^ CLog 2 Points)) ((\p -> roomAt (room p) (resize (step' p - 1) `shiftL` 1)) <$> pump')
               ((\w -> case w of { Just (r, at, v) | testBit at 0 == k -> Just (roomAt r at, v); _ -> Nothing }) <$> put) :: Signal dom Value
  waiting = map isIt . full' <$> pump
  sending = (\p -> isIt (full' p !! fromEnum (room p))) <$> pump

  order   = (\p s f a b w -> if | f -> Nothing
                                | s, step' p == 0 -> command True <$> (full' p !! fromEnum (room p))
                                | s -> Just (0 ++# pack a ++# pack b)
                                | otherwise -> command False <$> w) <$> pump <*> sending <*> full <*> half False <*> half True <*> wish
  asked   = (\s f w -> not s && not f && isIt w) <$> sending <*> full <*> wish

  -- READING. The channels come back in the order they were asked for
  word    = register (0 :: Index Backs) ((\n b -> if isIt b then (if n == maxBound then 0 else n + 1) else n) <$> word <*> back)
  landed  = (\n b -> isIt b && n == maxBound) <$> word <*> back
  store odd' = ram (SNat @(2 ^ CLog 2 Points)) (uncurry roomAt <$> look)
                 ((\n c b -> if testBit c 0 == odd' then (roomAt (testBit c 1) (resize (bitCoerce n :: Unsigned (CLog 2 Backs)) `shiftL` 1),) <$> b else Nothing) <$> word <*> came <*> back) :: Signal dom Pair
  second  = register False ((`testBit` 0) . snd <$> look)
  pick s w = let (a, b) = unpack w in if s then b else a :: Value
  numbers = (\s a b -> pick s a :> pick s b :> Nil) <$> second <*> store False <*> store True

-- | The way to the chip that holds the maze: 8 million words of 16 bits, a page of 512 for every board ("Map"). It is one of the two 16 MB chips that the Pocket gives a core besides the big one.
--
-- The chip has two halves, each with an enable of its own, and never are both awake. The low part of the address goes over the same wires as the words, first the one, then the other. We ask without
-- its clock, the simplest way it has: a word takes at most 70 ns from the moment the address stands, and writing one as long (AS1C8M16PL-70BIN; the numbers are those of its smaller sister, AS1C4M16PL-70BIN,
-- revision 1.0, tables 13 and 15). A tick is 13.5 ns, and out of our chip and back in again it is no more than two of them. So a word takes twelve ticks, all told, and nothing is ever hurried:
--
--   ticks 1 and 2    the address stands, and the chip takes it in
--   tick 3           it still stands
--   read:   from tick 4 the wires are the chip's, from tick 5 it may speak, and at the end of tick 10 its word is taken
--   write:  from tick 4 to 10 the word stands on the wires, and in the ticks 4 to 9 it is written
--   tick 11          the chip rests, for longer than it needs to let go of the wires
module Pages where

import Clash.Prelude
import Map (Board)

-- | The chip's wires: the high part of the address; what we put on the shared ones, and whether we do; and those that mean something when they are low: take the address, first half, second half, speak, write.
data Wires = Wires { upper :: Unsigned 6, says :: BitVector 16, speaks, takeAddress, half0, half1, answer, write :: Bool } deriving stock (Generic, Show) deriving anyclass NFDataX

resting :: Wires
resting = Wires 0 0 False False False False False False

data At = At { tick :: Unsigned 4, board :: Board, word :: Unsigned 9, text :: Maybe (BitVector 16) } deriving stock (Generic, Show) deriving anyclass NFDataX

pages
  :: forall dom. HiddenClockResetEnable dom
  => Signal dom (Maybe (Board, Unsigned 9, Maybe (BitVector 16)))     -- a word to read or to write; the next one only when this one is done
  -> Signal dom (BitVector 16)                                         -- the shared wires, as the chip drives them
  -> (Signal dom (Maybe (BitVector 16)), Signal dom Wires)             -- done, and what was read
pages ask wire = (register Nothing (done <$> now <*> heard), register resting (wires <$> now))
 where
  now = register (At 0 0 0 Nothing) (onward <$> ask <*> now)
  onward q s = case q of { Just (b, w, t) -> At 1 b w t; _ -> if tick s == 0 then s else if tick s == 12 then s { tick = 0 } else s { tick = tick s + 1 } }
  -- the wires come out of registers, a tick later; and what comes in is caught in one too
  heard = register 0 wire
  done s h = if tick s == 12 then Just h else Nothing
  wires s
    | tick s == 0 || tick s >= 11 = resting
    | otherwise = Wires { upper = truncateB (resize (board s) `shiftR` 7 :: Unsigned 14), says = if t <= 3 then pack (truncateB (board s) :: Unsigned 7, word s) else maybe 0 id (text s), speaks = t <= 3 || writes
                        , takeAddress = t <= 2, half0 = not second, half1 = second, answer = not writes && t >= 5, write = writes && t >= 4 && t <= 9 }
   where t = tick s; writes = maybe False (const True) (text s); second = testBit (board s) 13

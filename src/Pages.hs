-- | The way to the two chips of 16 MB that the Pocket gives a core besides the big one: 8 million words of 16 bits each, a page of 512 for every board ("Map"). The first one holds the maze, the second one what the computer has thought.
--
-- A chip has two halves, each with an enable of its own, and of the four never are two awake. Address, words and marks go to both chips at once: the one that sleeps does not hear them. Only what they say comes in by wires of its own. The low part of the address goes over the same wires as the words, first the one, then the other. We ask without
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
import Map (Page)

-- | The chips' wires: the high part of the address; what we put on the shared ones, and whether we do; and those that mean something when they are low: take the address, the halves of the first chip and of the second, speak, write.
data Wires = Wires { upper :: Unsigned 6, says :: BitVector 16, speaks, takeAddress, half0, half1, half2, half3, answer, write :: Bool } deriving stock (Generic, Show) deriving anyclass NFDataX

resting :: Wires
resting = Wires 0 0 False False False False False False False False

data At = At { tick :: Unsigned 4, page :: Page, word :: Unsigned 9, text :: Maybe (BitVector 16) } deriving stock (Generic, Show) deriving anyclass NFDataX

pages
  :: forall dom. HiddenClockResetEnable dom
  => Signal dom (Maybe (Page, Unsigned 9, Maybe (BitVector 16)))      -- a word to read or to write; the next one only when this one is done
  -> Signal dom (BitVector 16) -> Signal dom (BitVector 16)            -- the shared wires, as the first chip drives them, and as the second one does
  -> (Signal dom (Maybe (BitVector 16)), Signal dom Wires)             -- done, and what was read
pages ask first second = (register Nothing (done <$> now <*> register 0 first <*> register 0 second), register resting (wires <$> now))
 where
  now = register (At 0 0 0 Nothing) (onward <$> ask <*> now)
  onward q s = case q of { Just (b, w, t) -> At 1 b w t; _ -> if tick s == 0 then s else if tick s == 12 then s { tick = 0 } else s { tick = tick s + 1 } }
  -- the wires come out of registers, a tick later; and what comes in is caught in one too
  done s a b = if tick s == 12 then Just (if testBit (page s) 14 then b else a) else Nothing
  wires s
    | tick s == 0 || tick s >= 11 = resting
    | otherwise = Wires { upper = truncateB (page s `shiftR` 7), says = if t <= 3 then pack (truncateB (page s) :: Unsigned 7, word s) else maybe 0 id (text s), speaks = t <= 3 || writes
                        , takeAddress = t <= 2, half0 = half == 0, half1 = half == 1, half2 = half == 2, half3 = half == 3, answer = not writes && t >= 5, write = writes && t >= 4 && t <= 9 }
   where t = tick s; writes = maybe False (const True) (text s); half = truncateB (page s `shiftR` 13) :: Unsigned 2

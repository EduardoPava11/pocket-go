-- | What stands between our core and the Pocket: the network's file on its way into the memory chip, the buttons, a new start
-- when the player asks the Pocket for one, and the picture with the marks the Pocket's screen needs.
--
-- The network is checked twice, by the sum of all its numbers: once as it comes from the card, and again in every look as it
-- comes out of the memory chip. If a sum is wrong, or a look does not end, the game does not go on quietly: the screen says so.
--
-- "Host" is the clock of Analogue's side (clk_74a). It runs as fast as ours, but not in step with it.
module Frame where

import qualified Prelude as P
import Clash.Explicit.Reset (resetSynchronizer)
import Clash.Explicit.Signal (unsafeSynchronizer)
import Clash.Explicit.Synchronizer (dualFlipFlopSynchronizer)
import Clash.Prelude
import Conv3x3 (Pocket)
import qualified Core
import Field (Colour)
import qualified Pages
import Sdram (Address, Fast, Half)
import Shapes (sentence)
import System (Wires)

createDomain vIntelSystem{vName = "Host", vPeriod = hzToPeriod 74_250_000}

-- | Two lines of text, for what may go wrong. A dot is 4 x 4 pixels.
type Said = BitVector 108
said :: Vec 16 Said
said = $(listToVecTH (P.map (P.fromInteger :: Integer -> BitVector 108) (sentence 18 "NETWORK FILE WRONG" P.++ sentence 18 "   MEMORY FAULT   ")))

data Trouble = Fine | WrongFile | BadMemory deriving stock (Generic, Show, Eq) deriving anyclass NFDataX

-- | The picture for the Pocket's screen: 24 bits of colour, inside the picture, a new picture begins, a new line begins.
type Video = (BitVector 24, Bool, Bool, Bool)
-- | Where the picture is: the place in the line, the line, the second half of the place.
type Place = (Unsigned 10, Unsigned 10, Bool)

-- | 840 x 736 places. The mark for a new picture comes 11 lines before it, the mark for a new line 20 places before the line, never both at once,
-- and outside the picture all colours are zero: the Pocket reads other things there.
video :: HiddenClockResetEnable dom => Signal dom Trouble -> Signal dom (Colour, Bool, Bool) -> (Signal dom Place, Signal dom Video)
video trouble pixel = (now, register (0, False, False, False) (draw <$> now <*> trouble <*> pixel <*> line))
 where
  begins = isRising False ((\(_, _, f) -> f) <$> pixel)
  now    = mux begins (pure (0, 0, False)) (register (0 :: Unsigned 10, 0 :: Unsigned 10, False) (on <$> now))
  on (h, v, half) | not half = (h, v, True) | h /= 839 = (h + 1, v, False) | v /= 735 = (0, v + 1, False) | otherwise = (0, 0, False)
  line   = register 0 ((\(_, v, _) t -> said !! (unpack (pack (t == BadMemory) ++# slice d4 d2 (v - 344)) :: Unsigned 4)) <$> now <*> trouble)
  draw (h, v, _) t (rgb, seen, _) l = (if seen then colour else 0, seen, v == 725 && h == 810, h == 820)
   where
    colour = if t == Fine then rgb else if dot then 0x0e0e0e else 0x7f7f7f
    dot    = v >= 344 && v < 372 && h >= 184 && h < 616 && testBit l (fromIntegral ((h - 184) `shiftR` 2))

topEntity
  :: Clock Host -> Clock Pocket -> Clock Fast -> Signal Host Bool                       -- the last: our clocks run
  -> Signal Host Bool -> Signal Host (BitVector 32) -> Signal Host (BitVector 32)       -- Analogue's bridge writes: where, what
  -> Signal Host Bool -> Signal Host Bool -> Signal Host Bool                           -- the game may run; all files are here; the Pocket's own menu is open
  -> Signal Host (BitVector 16)                                                         -- the buttons
  -> Signal Pocket Address -> Signal Pocket (Unsigned 32)                               -- how long the network's file must be, in 16 bit numbers, and their sum
  -> Signal Pocket (BitVector 16) -> Signal Pocket (BitVector 16) -> Signal Fast Half   -- what the memory chips say: the maze's, the thoughts', the network's
  -> (Signal Host Bool, Signal Pocket Video, Signal Pocket Pages.Wires, Signal Fast Wires)      -- ready for files; the picture; the wires of the game's two chips, and of the network's
topEntity host clk fast locked wr addr word runs complete menu keys len total maze maze2 din = (ready, picture, mazePins, pins)
 where
  off :: Reset Host
  off   = resetSynchronizer host (unsafeFromActiveLow locked)
  offP  = resetSynchronizer clk  (unsafeFromActiveLow (unsafeSynchronizer host clk locked))
  over :: NFDataX a => a -> Signal Host a -> Signal Pocket a
  over z = dualFlipFlopSynchronizer host clk offP enableGen z

  -- the memory chip needs 0.2 ms to wake up. Only half a millisecond after the clocks are steady we call ourselves ready
  ready = withClockResetEnable host off enableGen (let n = register (0 :: Unsigned 16) ((\i -> if i == 37125 then i else i + 1) <$> n) in register False ((== 37125) <$> n))

  -- a word of the file crosses to our clock: it is held, and a flag turns over. The next one comes 88 ticks later at the earliest
  (held, flag) = withClockResetEnable host off enableGen
    ( let mine = (\w a -> w && slice d31 d28 a == 0) <$> wr <*> addr
      in (regEn (0, 0) mine ((\a d -> (unpack (slice d25 d2 a), d)) <$> addr <*> word), let f = register False (xor <$> mine <*> f) in f) )
  flag' = over False flag
  held' = unsafeSynchronizer host clk held :: Signal Pocket (Unsigned 24, BitVector 32)

  -- everything below runs on our clock
  inP :: forall a. (HiddenClockResetEnable Pocket => a) -> a
  inP x = withClockResetEnable clk offP enableGen x
  came  = inP (register False ((/=) <$> flag' <*> register False flag'))
  -- the file's length and sum. The word for place 0 begins a new count
  one   = inP (register Nothing ((\n (a, d) -> if n then Just (a == 0, resize (unpack (slice d31 d16 d) :: Unsigned 16) + resize (unpack (slice d15 d0 d) :: Unsigned 16) :: Unsigned 17) else Nothing) <$> came <*> held'))
  count = inP (regMaybe (0 :: Unsigned 24, 0 :: Unsigned 32) ((\o (n, s) -> fmap (\(b, x) -> if b then (1, resize x) else (n + 1, s + resize x)) o) <$> one <*> count))
  right = inP (register False ((\(n, s) l t -> shiftL (resize n) 1 == l && s == t) <$> count <*> len <*> total))
  alive = inP (register False ((&&) <$> over False runs <*> over False complete))
  -- The Pocket lets us run: the game and the memory reader begin afresh. What lies in the memory chip stays. First, without new weights, the network
  -- finishes what it has begun, and the reader comes to rest and leaves no row of the chip open (1.3 ms at most, test/tb_stop.v). Then the restart, 64 ticks
  -- at the very end of a picture: the game's first picture begins just where the next one is due, and the screen notices nothing.
  phase = inP (register (0 :: Index 3) (turn <$> alive <*> over' calm <*> place <*> phase))
  turn a c p n | not a = 0 | (n == 0 && c && p == (806, 735, True)) || (n == 1 && p == (838, 735, True)) = n + 1 | otherwise = n
  again = inP (register True ((== 1) <$> phase))
  -- at rest: no row was opened for 4,095 ticks of the memory
  calm  = withClockResetEnable fast rstF enableGen
    ( let n = register (0 :: Unsigned 12) ((\(_, _, r, c, w, _, _) i -> if (r, c, w) == (0, 1, 1) then 0 else if i == maxBound then i else i + 1) <$> pins <*> n) in register False ((== maxBound) <$> n) )
  over' = dualFlipFlopSynchronizer fast clk offP enableGen False
  rst   = unsafeFromActiveHigh again
  rstF  = resetSynchronizer fast (unsafeFromActiveHigh (unsafeSynchronizer clk fast again))
  bad   = withClockResetEnable clk rst enableGen (let b = register False ((\was (o, s) t -> was || (o && s /= t)) <$> b <*> sums <*> total) in b)
  press = over 0 (withClockResetEnable host off enableGen (register 0 ((\m k -> if m then 0 else k) <$> menu <*> keys)))
  trouble = inP (register Fine ((\a r b -> if a && not r then WrongFile else if b then BadMemory else Fine) <$> alive <*> right <*> bad))
  (place, picture) = inP (video trouble pixels)
  (pixels, sums, mazePins, pins) = Core.topEntity clk fast rst rstF press came (fst <$> held') (snd <$> held') (inP (register False ((\a r n -> a && r && n == 2) <$> alive <*> right <*> phase))) len maze maze2 din
{-# ANN topEntity (Synthesize
  { t_name = "pocket_frame"
  , t_inputs = [ PortName "clk_host", PortName "clk", PortName "clk_fast", PortName "locked", PortName "bridge_wr", PortName "bridge_addr", PortName "bridge_wr_data"
               , PortName "runs", PortName "complete", PortName "in_menu", PortName "keys", PortName "tape_len", PortName "tape_sum", PortName "maze_dq_in", PortName "maze2_dq_in", PortName "dram_dq_in" ]
  , t_output = PortProduct "" [ PortName "ready", PortProduct "" [ PortName "rgb", PortName "de", PortName "vs", PortName "hs" ]
                              , PortProduct "maze" [ PortName "a", PortName "dq_out", PortName "dq_drive", PortName "adv", PortName "ce0", PortName "ce1", PortName "ce2", PortName "ce3", PortName "oe", PortName "we" ]
                              , PortProduct "" [ PortName "dram_a", PortName "dram_ba", PortName "dram_ras_n", PortName "dram_cas_n", PortName "dram_we_n", PortName "dram_dq_out", PortName "dram_dq_drive" ] ] }) #-}
{-# OPAQUE topEntity #-}

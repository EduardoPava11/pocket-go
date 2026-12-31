-- | The machine and its memory together: the tape comes from the Pocket's own memory chip.
module System where

import Clash.Explicit.Synchronizer (asyncFIFOSynchronizer, dualFlipFlopSynchronizer)
import Clash.Explicit.Signal (unsafeSynchronizer)
import Clash.Prelude
import Conv3x3 (Pocket)
import Parts (Value)
import Net hiding (topEntity)
import Sdram

-- | Any machine that eats the tape, with the memory chip that holds it and the machine's pictures.
feed
  :: Clock Pocket -> Clock Fast -> Reset Pocket -> Reset Fast
  -> (Memory Pocket -> (Asks Pocket, a))
  -> Signal Pocket (Maybe (Unsigned 24, BitVector 32))      -- filling the memory, 32 bits at a time, as the Pocket hands them over.
                                                            -- Not in the first 0.3 ms (the chip wakes up), and at most one in 12 ticks
  -> Signal Pocket Bool -> Signal Pocket Address            -- the memory is filled: play; and how long the tape is
  -> Signal Fast Half
  -> (a, Signal Fast Wires)
feed clk fast rst rstF eater fill play len din = (result, atPins)
 where
  -- one more register for every wire, right at its pin: nothing may stand between it and the memory chip
  atPins = withClockResetEnable fast rstF enableGen (register (wires quiet) (wires <$> pins))
  ((pull, orders), result) = eater (Memory tape crowded back)
  (pins, words48, stored, took, backs) = withClockResetEnable fast rstF enableGen (reader playF lenF store din full order)
  -- the tape crosses to the machine
  (next48, none, full) = asyncFIFOSynchronizer d4 fast clk rstF rst enableGen enableGen ((\p e -> p && not e) <$> pull <*> none) words48
  tape = (\e w -> if e then Nothing else Just w) <$> none <*> next48
  -- the orders for the pictures cross to the memory, and what was asked for comes back
  (order', idle, crowded) = asyncFIFOSynchronizer d4 clk fast rst rstF enableGen enableGen took orders
  order = (\e o -> if e then Nothing else Just o) <$> idle <*> order'
  (back', dry, _) = asyncFIFOSynchronizer d4 fast clk rstF rst enableGen enableGen (not <$> dry) backs
  back = (\e w -> if e then Nothing else Just w) <$> dry <*> back'
  -- the filling crosses to the memory
  (head', empty, _) = asyncFIFOSynchronizer d4 clk fast rst rstF enableGen enableGen stored fill
  store = (\e x -> if e then Nothing else Just x) <$> empty <*> head'
  playF = dualFlipFlopSynchronizer clk fast rstF enableGen False play
  lenF  = unsafeSynchronizer clk fast len                                       -- it never changes while playing

-- | The memory chip's wires, as it names them.
type Wires = (Unsigned 13, Unsigned 2, Bit, Bit, Bit, Half, Bool)
wires :: Pins -> Wires
wires p = let (ras, cas, we) = code (cmd p) in (line p, bank p, ras, cas, we, dout p, drive p) 
 where
  code c = case c of { Nop -> (1, 1, 1); OpenRow -> (0, 1, 1); ReadCol -> (1, 0, 1); WriteCol -> (1, 0, 0); CloseAll -> (0, 1, 0); Refresh -> (0, 0, 1); Mode -> (0, 0, 0) }

topEntity
  :: Clock Pocket -> Clock Fast -> Reset Pocket -> Reset Fast -> Signal Pocket Bool
  -> Signal Pocket Bool -> Signal Pocket Pic -> Signal Pocket (Index Banks) -> Signal Pocket Row -> Signal Pocket Value
  -> Signal Pocket Bool -> Signal Pocket (Unsigned 24) -> Signal Pocket (BitVector 32) -> Signal Pocket Bool -> Signal Pocket Address
  -> Signal Fast Half
  -> ( Signal Pocket (Bool, Pic, Index Banks, Row, Value, Bool), Signal Fast (Unsigned 13, Unsigned 2, Bit, Bit, Bit, Half, Bool) )
topEntity clk fast rst rstF go pv pp pb pr px fv fa fd play len din = (flat <$> w <*> d, pins)
 where
  ((w, d), pins) = feed clk fast rst rstF (\m -> let (u, a, b) = withClockResetEnable clk rst enableGen (net go poke m) in (u, (a, b)))
                     ((\ok a x -> if ok then Just (a, x) else Nothing) <$> fv <*> fa <*> fd) play len din
  poke = (\ok a b c x -> if ok then Just (a, b, c, x) else Nothing) <$> pv <*> pp <*> pb <*> pr <*> px
  flat b c = case b of { Just (p, k, r, x) -> (True, p, k, r, x, c); Nothing -> (False, X, 0, 0, 0, c) }
{-# ANN topEntity (Synthesize
  { t_name = "pocket_system"
  , t_inputs = [ PortName "clk", PortName "clk_fast", PortName "rst", PortName "rst_fast", PortName "go", PortName "poke_valid", PortName "poke_pic"
               , PortName "poke_bank", PortName "poke_row", PortName "poke_value", PortName "fill_valid", PortName "fill_addr", PortName "fill_data"
               , PortName "play", PortName "tape_len", PortName "dram_dq_in" ]
  , t_output = PortProduct "" [ PortProduct "" [ PortName "write_valid", PortName "write_pic", PortName "write_bank", PortName "write_row", PortName "write_value", PortName "done" ]
                              , PortProduct "" [ PortName "dram_a", PortName "dram_ba", PortName "dram_ras_n", PortName "dram_cas_n", PortName "dram_we_n", PortName "dram_dq_out", PortName "dram_dq_drive" ] ] }) #-}
{-# OPAQUE topEntity #-}

-- | The whole core in one circuit: the buttons and the memory chip on one side, the picture on the other, and in between
-- the game, the rules, KataGo's network, the screen and the memory reader. This is what the chip gets.
--
-- Around it there is still only the Pocket's own frame: its clocks, its buttons' wires, and its way of handing over files.
module Core where

import Clash.Prelude
import Conv3x3 (Pocket)
import Console (game, paints, pasts)
import Display (Shade, display)
import Net (Asks, Memory, Pic (..), net)
import Sdram
import System (feed, wires)

core
  :: Clock Pocket -> Clock Fast -> Reset Pocket -> Reset Fast
  -> Signal Pocket (BitVector 16)                                    -- the Pocket's buttons
  -> Signal Pocket (Maybe (Unsigned 24, BitVector 32)) -> Signal Pocket Bool -> Signal Pocket Address -> Signal Fast Half
  -> (Signal Pocket (Shade, Bool, Bool), Signal Fast Pins)          -- a pixel every second tick: its shade, is it on the screen, is it the first
core clk fast rst rstF buttons = feed clk fast rst rstF (withClockResetEnable clk rst enableGen inside)
 where
  inside :: HiddenClockResetEnable Pocket => Memory Pocket -> (Asks Pocket, Signal Pocket (Shade, Bool, Bool))
  inside memory = (pull, bundle (shade, seen, first))
   where
    (put, look, scene, does, _, _) = game buttons (isRising False first) writes done
    (pull, writes, done)  = net (register False (register False look)) (fmap (\(b, r, v, picture) -> (if picture then M else V, b, r, v)) <$> put) memory
    (shade, seen, first)  = display (register False (not <$> half)) scene (paints <$> does) (pasts <$> does)
    half = register False (not <$> half)

topEntity
  :: Clock Pocket -> Clock Fast -> Reset Pocket -> Reset Fast -> Signal Pocket (BitVector 16)
  -> Signal Pocket Bool -> Signal Pocket (Unsigned 24) -> Signal Pocket (BitVector 32) -> Signal Pocket Bool -> Signal Pocket Address -> Signal Fast Half
  -> (Signal Pocket (Shade, Bool, Bool), Signal Fast (Unsigned 13, Unsigned 2, Bit, Bit, Bit, Half, Bool))
topEntity clk fast rst rstF buttons fv fa fd play len din = wires' (core clk fast rst rstF buttons ((\ok a x -> if ok then Just (a, x) else Nothing) <$> fv <*> fa <*> fd) play len din)
 where wires' (p, q) = (p, wires <$> q)
{-# ANN topEntity (Synthesize
  { t_name = "pocket_core"
  , t_inputs = [ PortName "clk", PortName "clk_fast", PortName "rst", PortName "rst_fast", PortName "buttons"
               , PortName "fill_valid", PortName "fill_addr", PortName "fill_data", PortName "play", PortName "tape_len", PortName "dram_dq_in" ]
  , t_output = PortProduct "" [ PortProduct "" [ PortName "shade", PortName "seen", PortName "first" ]
                              , PortProduct "" [ PortName "dram_a", PortName "dram_ba", PortName "dram_ras_n", PortName "dram_cas_n", PortName "dram_we_n", PortName "dram_dq_out", PortName "dram_dq_drive" ] ] }) #-}
{-# OPAQUE topEntity #-}

-- | The whole core in one circuit: the buttons and the memory chip on one side, the picture on the other, and in between
-- the game, the rules, KataGo's network, the screen and the memory reader. This is what the chip gets.
--
-- Around it comes the Pocket's own frame ("Frame"): its clocks, its buttons' wires, and its way of handing over files.
module Core where

import Clash.Prelude
import Conv3x3 (Pocket)
import Console (game, paints, pasts)
import Display (Shade, display)
import Net (Asks, Memory (..), Pic (..), net)
import Sdram
import System (Wires, feed)

core
  :: Clock Pocket -> Clock Fast -> Reset Pocket -> Reset Fast
  -> Signal Pocket (BitVector 16)                                    -- the Pocket's buttons
  -> Signal Pocket (Maybe (Unsigned 24, BitVector 32)) -> Signal Pocket Bool -> Signal Pocket Address -> Signal Fast Half
  -> ((Signal Pocket (Shade, Bool, Bool), Signal Pocket (Maybe (Unsigned 32))), Signal Fast Wires)
     -- a pixel every second tick: its shade, is it on the screen, is it the first; after every look the sum of what was read; the memory chip's wires
core clk fast rst rstF buttons fill play len = feed clk fast rst rstF (withClockResetEnable clk rst enableGen inside) fill play len
 where
  inside :: HiddenClockResetEnable Pocket => Memory Pocket -> (Asks Pocket, (Signal Pocket (Shade, Bool, Bool), Signal Pocket (Maybe (Unsigned 32))))
  inside memory@(Memory tape _ _) = (pull, (bundle (shade, seen, first), added done ((\p w -> if p then w else Nothing) <$> fst pull <*> tape)))
   where
    (put, look, scene, does, _, _) = game buttons (isRising False first) writes done
    (pull, writes, done)  = net (register False (register False look)) (fmap (\(b, r, v, picture) -> (if picture then M else V, b, r, v)) <$> put) memory
    (shade, seen, first)  = display (register False (not <$> half)) scene (paints <$> does) (pasts <$> does)
    half = register False (not <$> half)

-- | The sum of all numbers of 16 bits on the tape, as the network takes them, once for every look, when the look is over. It must be the sum of what
-- was put into the memory. The tape ends with empty words, which the network only takes when the next look begins: they are nothing, so they change nothing.
added :: HiddenClockResetEnable dom => Signal dom Bool -> Signal dom (Maybe (BitVector 48)) -> Signal dom (Maybe (Unsigned 32))
added done taken = register Nothing (snd <$> onto)
 where
  three = register Nothing (fmap (\w -> let (a, b, c) = unpack w :: (Unsigned 16, Unsigned 16, Unsigned 16) in resize a + resize b + resize c :: Unsigned 18) <$> taken)
  so    = register (False, 0 :: Unsigned 32) (fst <$> onto)
  onto  = (\(some, s) t end -> let s' = s + maybe 0 resize t in if end then ((False, 0), if some then Just s' else Nothing) else ((some || maybe False (const True) t, s'), Nothing))
            <$> so <*> three <*> isRising False (register False done)

topEntity
  :: Clock Pocket -> Clock Fast -> Reset Pocket -> Reset Fast -> Signal Pocket (BitVector 16)
  -> Signal Pocket Bool -> Signal Pocket (Unsigned 24) -> Signal Pocket (BitVector 32) -> Signal Pocket Bool -> Signal Pocket Address -> Signal Fast Half
  -> (Signal Pocket (Shade, Bool, Bool), Signal Pocket (Bool, Unsigned 32), Signal Fast Wires)
topEntity clk fast rst rstF buttons fv fa fd play len din = flat (core clk fast rst rstF buttons ((\ok a x -> if ok then Just (a, x) else Nothing) <$> fv <*> fa <*> fd) play len din)
 where flat ((p, s), q) = (p, maybe (False, 0) (True,) <$> s, q)
{-# ANN topEntity (Synthesize
  { t_name = "pocket_core"
  , t_inputs = [ PortName "clk", PortName "clk_fast", PortName "rst", PortName "rst_fast", PortName "buttons"
               , PortName "fill_valid", PortName "fill_addr", PortName "fill_data", PortName "play", PortName "tape_len", PortName "dram_dq_in" ]
  , t_output = PortProduct "" [ PortProduct "" [ PortName "shade", PortName "seen", PortName "first" ], PortProduct "" [ PortName "look_over", PortName "look_sum" ]
                              , PortProduct "" [ PortName "dram_a", PortName "dram_ba", PortName "dram_ras_n", PortName "dram_cas_n", PortName "dram_we_n", PortName "dram_dq_out", PortName "dram_dq_drive" ] ] }) #-}
{-# OPAQUE topEntity #-}

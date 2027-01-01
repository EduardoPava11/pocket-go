-- | The whole core in one circuit: the buttons and the memory chips on one side, the picture on the other, and in between
-- the game with its maze, the rules, KataGo's network, the screen and the memory reader. This is what the chip gets.
--
-- Around it comes the Pocket's own frame ("Frame"): its clocks, its buttons' wires, and its way of handing over files.
module Core where

import Clash.Prelude
import Conv3x3 (Pocket)
import Console (game)
import Field (Colour)
import Net (Asks, Memory (..), Pic (..), Place, net)
import qualified Pages
import Screens (Paint, Told, screens)
import Umpire (Out3)
import Sdram
import System (Wires, feed)

core
  :: Clock Pocket -> Clock Fast -> Reset Pocket -> Reset Fast
  -> Signal Pocket (BitVector 16)                                    -- the Pocket's buttons
  -> Signal Pocket (Maybe (Unsigned 24, BitVector 32)) -> Signal Pocket Bool -> Signal Pocket Address -> Signal Pocket (BitVector 16, BitVector 16) -> Signal Fast Half
  -> ((Signal Pocket (Colour, Bool, Bool), Signal Pocket (Maybe (Unsigned 32)), Signal Pocket Pages.Wires), Signal Fast Wires)
     -- a pixel every second tick: its colour, is it on the screen, is it the first; after every look the sum of what was read, and 0 if a look does not end; the wires of the game's two chips; those of the network's chip
core clk fast rst rstF buttons fill play len maze = feed clk fast rst rstF (withClockResetEnable clk rst enableGen inside) fill play len
 where
  inside :: HiddenClockResetEnable Pocket => Memory Pocket -> (Asks Pocket, (Signal Pocket (Colour, Bool, Bool), Signal Pocket (Maybe (Unsigned 32)), Signal Pocket Pages.Wires))
  inside memory@(Memory tape _ _) = (pull, (bundle (rgb, seen, first), (\e s -> if e then Just 0 else s) <$> endless go done play <*> added done ((\p w -> if p then w else Nothing) <$> fst pull <*> tape), wires))
   where
    go = register False (register False look)
    (put, look, told, paint, wires) = theGame buttons (isRising False first) writes done showing maze
    (pull, writes, done)  = theNetwork go (fmap (\(b, r, v, picture) -> (if picture then M else V, b, r, v)) <$> put) memory
    (rgb, seen, first, showing) = theScreen (register False (not <$> half)) told paint
    half = register False (not <$> half)

-- The parts, each a module of its own in the Verilog, and inside the game its machine and the rules. So Quartus says what every one of them takes.
type In a = Signal Pocket a
theGame :: HiddenClockResetEnable Pocket => In (BitVector 16) -> In Bool -> In (Maybe Place) -> In Bool -> In Bool -> In (BitVector 16, BitVector 16) -> (In (Maybe Out3), In Bool, In Told, In Paint, In Pages.Wires)
theGame buttons frame writes done showing maze = let (put, look, told, paint, wires, _) = game buttons frame writes done showing (fst <$> maze) (snd <$> maze) in (put, look, told, paint, wires)
{-# OPAQUE theGame #-}
theNetwork :: HiddenClockResetEnable Pocket => In Bool -> In (Maybe Place) -> Memory Pocket -> (Asks Pocket, In (Maybe Place), In Bool)
theNetwork = net
{-# OPAQUE theNetwork #-}
theScreen :: HiddenClockResetEnable Pocket => In Bool -> In Told -> In Paint -> (In Colour, In Bool, In Bool, In Bool)
theScreen = screens (pure False)
{-# OPAQUE theScreen #-}

-- | The sum of all numbers of 16 bits on the tape, as the network takes them, once for every look, when the look is over. It must be the sum of what
-- was put into the memory. The tape ends with empty words, which the network only takes when the next look begins: they are nothing, so they change nothing.
added :: HiddenClockResetEnable dom => Signal dom Bool -> Signal dom (Maybe (BitVector 48)) -> Signal dom (Maybe (Unsigned 32))
added done taken = register Nothing (snd <$> onto)
 where
  three = register Nothing (fmap (\w -> let (a, b, c) = unpack w :: (Unsigned 16, Unsigned 16, Unsigned 16) in resize a + resize b + resize c :: Unsigned 18) <$> taken)
  so    = register (False, 0 :: Unsigned 32) (fst <$> onto)
  onto  = (\(some, s) t end -> let s' = s + maybe 0 resize t in if end then ((False, 0), if some then Just s' else Nothing) else ((some || maybe False (const True) t, s'), Nothing))
            <$> so <*> three <*> isRising False (register False done)

-- | Does a look go on for ever? A wrong word from the memory chip can leave the network waiting for numbers that never come. Then no look ends, nobody adds up,
-- and the screen would show a quiet board. A look takes 60 million ticks: after 134 million (1.8 seconds) this says so. While the Pocket stops us it does not count.
endless :: HiddenClockResetEnable dom => Signal dom Bool -> Signal dom Bool -> Signal dom Bool -> Signal dom Bool
endless go done runs = tooLong <$> ticks
 where
  begun = register False ((||) <$> begun <*> go)
  ticks = register (0 :: Unsigned 28) ((\n b d r -> if not b || d then 0 else if r && not (tooLong n) then n + 1 else n) <$> ticks <*> begun <*> done <*> runs)
  tooLong n = testBit n 27

topEntity
  :: Clock Pocket -> Clock Fast -> Reset Pocket -> Reset Fast -> Signal Pocket (BitVector 16)
  -> Signal Pocket Bool -> Signal Pocket (Unsigned 24) -> Signal Pocket (BitVector 32) -> Signal Pocket Bool -> Signal Pocket Address -> Signal Pocket (BitVector 16) -> Signal Pocket (BitVector 16) -> Signal Fast Half
  -> (Signal Pocket (Colour, Bool, Bool), Signal Pocket (Bool, Unsigned 32), Signal Pocket Pages.Wires, Signal Fast Wires)
topEntity clk fast rst rstF buttons fv fa fd play len maze maze2 din = flat (core clk fast rst rstF buttons ((\ok a x -> if ok then Just (a, x) else Nothing) <$> fv <*> fa <*> fd) play len (bundle (maze, maze2)) din)
 where flat ((p, s, m), q) = (p, maybe (False, 0) (True,) <$> s, m, q)
{-# ANN topEntity (Synthesize
  { t_name = "pocket_core"
  , t_inputs = [ PortName "clk", PortName "clk_fast", PortName "rst", PortName "rst_fast", PortName "buttons"
               , PortName "fill_valid", PortName "fill_addr", PortName "fill_data", PortName "play", PortName "tape_len", PortName "maze_dq_in", PortName "maze2_dq_in", PortName "dram_dq_in" ]
  , t_output = PortProduct "" [ PortProduct "" [ PortName "rgb", PortName "seen", PortName "first" ], PortProduct "" [ PortName "look_over", PortName "look_sum" ]
                              , PortProduct "maze" [ PortName "a", PortName "dq_out", PortName "dq_drive", PortName "adv", PortName "ce0", PortName "ce1", PortName "ce2", PortName "ce3", PortName "oe", PortName "we" ]
                              , PortProduct "" [ PortName "dram_a", PortName "dram_ba", PortName "dram_ras_n", PortName "dram_cas_n", PortName "dram_we_n", PortName "dram_dq_out", PortName "dram_dq_drive" ] ] }) #-}
{-# OPAQUE topEntity #-}

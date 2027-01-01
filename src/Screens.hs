-- | The two views of the game on one screen: the board with its two sides, and the menu ("Display"); and the map of the game, turn by turn ("Hill").
--
-- One beam goes over the screen, and both circuits answer for every pixel, each after six ticks. Which of them is seen is said with the page, like everything else about a picture: so the views change between two pictures, and never
-- is one shown that is not finished.
module Screens where

import Clash.Prelude
import Conv3x3 (Pocket)
import Display (Scene (..), flat)
import qualified Display
import Field (Colour)
import Hill (Tile, View (..), hill)
import qualified Hill

-- | What is told beside the page, and becomes true with the next turn of it: the board's corners and seats; is the map seen; and how it is looked at.
data Told = Told { board :: Scene, onMap :: Bool, view :: View } deriving stock (Generic, Show) deriving anyclass NFDataX

untold :: Told
untold = Told (Scene (31, 0) (31, 0) False False) False (View (repeat 0) 0 0 False 0)

-- | What is painted on the page that is not shown: a piece of the board's view, or a tile of the map.
data Paint = Paint { piece :: Display.Paint, tile :: Maybe (Hill.Spot, Tile) } deriving stock (Generic, Show) deriving anyclass NFDataX

nothing' :: Paint
nothing' = Paint Display.nothing' Nothing

-- | The first two as in "Display": straight to the last line, for a simulator; and the picture goes on by a pixel, every second tick. Out: the colour of a pixel, is it on the screen, is it the first; is a page still waiting to be shown.
screens :: HiddenClockResetEnable dom => Signal dom Bool -> Signal dom Bool -> Signal dom Told -> Signal dom Paint -> (Signal dom Colour, Signal dom Bool, Signal dom Bool, Signal dom Bool)
screens skip on told paint = (mux (onMap <$> now) mountains plain, seen, first, waits)
 where
  (plain, seen, first, waits, (beam, page, takes)) = flat skip on (board <$> told) (piece <$> paint)
  now = regEn untold takes told
  mountains = hill on beam page (view <$> now) (tile <$> paint)

type In a = Signal Pocket a
topEntity :: Clock Pocket -> Reset Pocket -> In Bool -> In Bool -> In (Bool, Display.Spot, Display.Place) -> In (Bool, Unsigned 9, (Signed 8, Signed 8)) -> In (Bool, (Unsigned 5, Unsigned 5)) -> In (Bool, Bool) -> In (Bool, (Bit, Unsigned 10), Unsigned 2) -> In (Bool, Hill.Spot, Tile)
          -> In Scene -> In Bool -> In View -> Signal Pocket (Colour, Bool, Bool, Bool)
topEntity clk rst skip moves p l h t c m s on v = withClockResetEnable clk rst enableGen (bundle (screens skip moves (Told <$> s <*> on <*> v)
  (Paint <$> (Display.Paint <$> (three <$> p) <*> (three <$> l) <*> (two <$> h) <*> (two <$> t) <*> (three <$> c)) <*> (three <$> m))))
 where three (ok, a, b) = if ok then Just (a, b) else Nothing
       two (ok, a) = if ok then Just a else Nothing
{-# ANN topEntity (Synthesize { t_name = "screens"
  , t_inputs = [ PortName "clk", PortName "rst", PortName "skip", PortName "on", PortProduct "" [ PortName "put", PortName "spot", PortName "place" ], PortProduct "" [ PortName "land", PortName "point", PortName "levels" ]
               , PortProduct "" [ PortName "heard", PortName "source" ], PortProduct "" [ PortName "turn", PortName "with_page" ], PortProduct "" [ PortName "cut", PortName "where", PortName "row" ]
               , PortProduct "" [ PortName "lays", PortName "floor", PortName "tile" ], PortName "scene", PortName "on_map", PortName "view" ]
  , t_output = PortProduct "" [ PortName "rgb", PortName "seen", PortName "first", PortName "waits" ] }) #-}
{-# OPAQUE topEntity #-}

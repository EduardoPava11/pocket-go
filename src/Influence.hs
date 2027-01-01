-- | Influence: what the stones alone promise, along the lines of the board.
--
-- Somebody stands on an empty point and walks along the lines, at every crossing into one of the directions, all of them alike, until they meet a stone.
-- Whose is it? The influence of a point is the chance that it is Black's, less the chance that it is White's. At the edge a step out leads back to where
-- it was. A walk ends after 81 steps: that far it gets nine lines, from the middle of the board to its edge.
--
-- Nobody throws dice here. With one step more, the chance of a point is the mean of its neighbours' chances, and a stone's own never changes. So the board
-- runs 81 times through one small window, a point a tick, and every time each empty point takes the mean of its four neighbours: additions and a shift.
--
-- Which lines are there is told point by point, with the stones: does one go on to the right, and does one go down? On the board of the game all of them do. On the
-- tree of the forks, laid on the same 19 x 19 points, only those that were played: there the walk goes from fork to fork, and what it meets first is the end of a try.
-- So one circuit paints both, and the tree has the colours of the board.
--
-- Is that Go? tools/influence.py asks 96 whole games who owns a point in the end. No other length of the walk tells it better by more than half a hundredth, and it tells
-- it better than the nearest stone does, or the rule of 1969 (Zobrist). It knows no weak stones and no dead ones: that is what the network is for, and where
-- the two do not agree there is something to see.
module Influence where

import Clash.Prelude
import Parts (ram)

type Power = Signed 16                                       -- 16384: every walk ends at a black stone; -16384: at a white one
type Stone = Unsigned 2                                      -- 1 Black, 2 White, anything else: nobody stands here
type Lines = (Bit, Bit)                                      -- does a line go on to the right, and does one go down? On the board of the game all of them do, on the tree only those that were played
type Spot  = (Stone, Lines)

data Pass = Pass { runs :: Bool, passes :: Unsigned 7, row, col :: Unsigned 5, place :: Unsigned 9 } deriving stock (Generic, Show) deriving anyclass NFDataX

influence
  :: forall dom. HiddenClockResetEnable dom
  => Signal dom Bool                                         -- begin: once a picture. It is over 32,403 ticks later
  -> Signal dom (Maybe (Unsigned 9, Spot))                   -- the game puts a stone on a point, or nothing, and says which lines go on from it
  -> Signal dom (Unsigned 9)                                 -- a point somebody asks for, while the window rests
  -> Signal dom Power                                        -- its influence, a tick later
influence begin puts asks = snd <$> cell
 where
  -- the board, as the game puts it there, point by point. Until that has happened once it holds rubbish
  whole  = register False ((\w p -> w || maybe False ((== 360) . fst) p) <$> whole <*> puts)
  stone  = ram (SNat @512) (place <$> now) puts :: Signal dom Spot
  cell   = ram (SNat @512) (mux (runs <$> now) (place <$> now) asks) new :: Signal dom (Spot, Power)
  now    = register (Pass False 0 0 0 0) (onward <$> ((&&) <$> begin <*> whole) <*> now)
  onward b s
    | b            = Pass True 0 0 0 0
    | not (runs s) = s
    | col s /= 19  = s { col = col s + 1, place = place s + 1 }                 -- a row has a 20th place, and the board a 20th row: there the last points come out of the window
    | row s /= 19  = s { col = 0, row = row s + 1 }
    | otherwise    = Pass (passes s /= 80) (passes s + 1) 0 0 0
  -- a tick later the point is there: in the first pass from the board, then as the pass before has left it
  here   = register (Pass False 0 0 0 0) now
  comes  = (\s b c -> if passes s == 0 then (b, pole (fst b)) else c) <$> here <*> stone <*> cell
  pole b = case b of { 1 -> 16384; 2 -> -16384; _ -> 0 }

  -- the window: the point that comes, the one above it and the one above that; and the three to the left of them. In its middle: the point above left
  middle = asyncRam (SNat @32) (col <$> here) ((\s c -> if runs s then Just (col s, c) else Nothing) <$> here <*> comes) :: Signal dom (Spot, Power)
  upper  = asyncRam (SNat @32) (col <$> here) ((\s ((_, (_, d)), c) -> if runs s then Just (col s, (d, c)) else Nothing) <$> here <*> middle) :: Signal dom (Bit, Power)
  below  = register 0 (snd <$> comes); above = register (0, 0) upper; centre = register ((0, (0, 0)), 0) middle; before = register (0, 0) ((\((_, (r, _)), c) -> (r, c)) <$> centre)
  -- outside the board there is nobody to ask, and where no line goes nobody can walk: the walk stays where it was
  sides  = register (0, 0) ((\s (du, u) d (rl, l) r ((_, (rc, dc)), c) -> let at' ok v = resize (if ok then v else c) :: Signed 17 in (at' (row s > 1 && du == 1) u + at' (row s /= 19 && dc == 1) d, at' (col s > 1 && rl == 1) l + at' (col s /= 19 && rc == 1) r))
             <$> here <*> above <*> below <*> before <*> (snd <$> middle) <*> centre)
  goes   = register Nothing ((\s (b, _) q -> if runs s && row s /= 0 && col s /= 0 then Just (q, b) else Nothing) <$> here <*> centre <*> out)
  out    = register (0 :: Unsigned 9) ((\s q -> if not (runs s) || row s == 0 then 0 else if col s /= 0 then q + 1 else q) <$> here <*> out)
  new    = (\g (v, h) -> fmap (\(q, w@(b, _)) -> (q, (w, if b == 1 || b == 2 then pole b else mean (resize v + resize h)))) g) <$> goes <*> sides
  -- cut towards nothing, for Black and White alike: so the board with the stones swapped has exactly the opposite influence
  mean :: Signed 18 -> Power
  mean s = truncateB ((if s < 0 then s + 3 else s) `shiftR` 2)

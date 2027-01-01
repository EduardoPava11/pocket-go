-- | The game as a tree. L goes to the board before, R to the board after, and another stone on an old board is one more way on from it.
-- Nothing is thrown away.
--
-- A board is a number: 0 is the start, and every stone that was not played there before makes the next number. For each board the memory holds
--   by      the move that made it
--   beside  the next way on from the same board: the ways on from one board stand in a ring, in the order they were played
--   way     the way on that was taken last from here; 0: nobody went on from here yet
--   sight   Black's chance to win, as the network saw it. Until it has looked, a board has the chance of the board before
-- and for the line you are on, from the start through your board to its end, which board and which move comes at every step.
--
-- A new board always has the highest number. So a ring only ever goes up, but for the one step from its last way back to its first.
-- And everything here is once round a ring or once along a line, a board a tick. test/TreeTest.hs holds it to a plain tree.
module Tree where

import Clash.Prelude hiding (at, last, many, some)
import Parts (ram)

type Node  = Unsigned 10                         -- 1,024 boards a game
type Step  = Unsigned 9                          -- how many moves were played: a place on the line
type Sight = Unsigned 6                          -- Black's chance, in pixels of the screen
type Move  = (Unsigned 5, Unsigned 5)            -- line and column
type Nr    = Unsigned 4                          -- the first way, the second, ... The fifteenth and all after it are 15. A pass has none: it is not on the board
type Spot9 = Unsigned 9                          -- a point, counted along the lines

pass :: Move
pass = (31, 31)

-- | An even game: half of the 56 pixels.
even' :: Sight
even' = 28

data Ask
  = Fresh                                        -- a new game: only the start
  | Arrive Step                                  -- so many moves of the line are on the board now: which ways go on from here?
  | Follow Move                                  -- the way with this move is the line from now on, if there is one
  | Grow Move                                    -- a new way from here; the line takes it, and ends there
  | Turn Move                                    -- which stone comes after the way with this move? From anywhere else: the first
  | Fork Bool                                    -- where is the last fork before this board; or (True) the next after it?
  | Saw Sight                                    -- the network has seen this board
  deriving stock (Generic, Show, Eq) deriving anyclass NFDataX

-- | What the tree tells. All but the first is right when it is free, and only then.
data Told = Told
  { free, found, many, crowded :: Bool           -- nothing to do; Follow found its way; more than one way goes on from here; no room for a new board
  , end, there :: Step                           -- how many moves the line has; the fork that was asked for: the end of the line if there is none
  , turned :: Move }                             -- the way that was asked for
  deriving stock (Generic, Show, Eq) deriving anyclass NFDataX

data Doing = Free | Wipe | Here | Ways | Ring | Mark | Hunt | Stone | Lay | Tail | Link | Seek | Sought
  deriving stock (Generic, Show, Eq) deriving anyclass NFDataX

data T = T
  { doing :: Doing, count :: Unsigned 11
  , node, first, last :: Node, at, ends :: Step, some, forked, hit :: Bool, mine :: Sight             -- this board: its first and last way on, its place on the line
  , now :: Node, step :: Step, nr :: Nr, move :: Move, onward, turning :: Bool, was :: Sight }        -- the walk: the board it looks at, and its place
  deriving stock (Generic, Show) deriving anyclass NFDataX

start :: T
start = T { doing = Free, count = 1, node = 0, first = 0, last = 0, at = 0, ends = 0, some = False, forked = False, hit = False, mine = even'
          , now = 0, step = 0, nr = 0, move = pass, onward = False, turning = False, was = even' }

-- | What the memory shows: the four things about the board "now", and the line at "step".
data Sees = Sees { by :: Move, beside, way :: Node, sight :: Sight, onLine :: (Node, Move) } deriving stock (Generic, Show) deriving anyclass NFDataX

data Writes = Writes
  { toBy :: Maybe (Node, Move), toBeside, toWay :: Maybe (Node, Node), toSight :: Maybe (Node, Sight), toLine :: Maybe (Step, (Node, Move))
  , toMark :: Maybe (Spot9, (Node, Nr))          -- the ways, on the points of the board where they go
  , toRow :: Maybe (Step, (Sight, Bool)) }       -- the game beside the board: at every step the chance, and is it a fork
  deriving stock (Generic, Show) deriving anyclass NFDataX

none :: Writes
none = Writes Nothing Nothing Nothing Nothing Nothing Nothing Nothing

spotOf :: Move -> Spot9
spotOf (l, c) = (y `shiftL` 4) + (y `shiftL` 1) + y + resize c where y = resize l

-- | One tick.
tick :: T -> (Maybe Ask, Sees) -> (T, Writes)
tick t (ask, see) = case doing t of
  Free -> case ask of
    Nothing         -> quiet t
    Just Fresh      -> (start { doing = Wipe }, none { toWay = Just (0, 0), toSight = Just (0, even'), toLine = Just (0, (0, pass)), toRow = Just (0, (even', False)) })
    Just (Arrive d) -> quiet t { doing = Here, step = d }
    Just (Follow m) -> quiet (hunt m) { turning = False }
    Just (Turn m)   -> quiet (hunt m) { turning = True }
    Just (Grow m)   -> let born = truncateB (count t) in
      ( t { doing = Link, now = born }
      , none { toBy = Just (born, m), toBeside = Just (born, if some t then first t else born), toWay = Just (born, 0), toSight = Just (born, mine t)
             , toLine = Just (at t + 1, (born, m)), toRow = Just (at t, (mine t, some t)) } )
    Just (Saw v)    -> (t { mine = v }, none { toSight = Just (node t, v), toRow = Just (at t, (v, forked t)) })
    -- a board is a fork if the way on from it that the line takes does not stand alone in its ring
    Just (Fork on)
      | on, after > resize (ends t) -> quiet t { step = ends t }
      | on                          -> quiet t { doing = Seek, step = truncateB after, onward = True }
      | at t == 0                   -> quiet t { step = 0 }
      | otherwise                   -> quiet t { doing = Seek, step = at t, onward = False }
  Wipe                              -> (t { doing = if step t == 511 then Free else Wipe, step = step t + 1 }, none { toMark = Just (step t, (0, 0)) })

  -- ARRIVE: which board is this, and what goes on from it
  Here                              -> let n = fst (onLine see) in quiet t { doing = Ways, node = n, now = n, at = step t }
  Ways
    | way see == 0                  -> quiet r { doing = Free, some = False }
    | otherwise                     -> quiet r { doing = Ring, some = True, now = way see }
    where r = t { mine = sight see, forked = False }
  Ring
    | beside see > now t            -> quiet t { now = beside see }
    | otherwise                     -> quiet t { doing = Mark, first = beside see, last = now t, forked = beside see /= now t, now = beside see, nr = 1 }
  Mark                              -> ( if now t == last t then t { doing = Free } else t { now = beside see, nr = if by see == pass then nr t else satSucc SatBound (nr t) }
                                       , if by see == pass then none else none { toMark = Just (spotOf (by see), (node t, nr t)) } )

  -- FOLLOW and TURN: round the ring, until the move is found
  Hunt
    | by see == move t, turning t   -> quiet t { doing = Stone, now = beside see }
    | by see == move t              -> (t { doing = Lay, hit = True, step = at t + 1, was = mine t }, none { toWay = Just (node t, now t) })
    | now t == last t               -> quiet t { doing = if turning t then Stone else Free, now = first t }
    | otherwise                     -> quiet t { now = beside see }
  -- the cursor cannot go to a pass: on to the way after it
  Stone                             -> quiet t { doing = Free, now = if by see == pass then beside see else now t }
  -- the line from here on: always the way taken last. That a step is a fork shows one step later
  Lay                               -> ( if way see == 0 then u { doing = Tail } else u { now = way see, step = step t + 1 }
                                       , none { toLine = Just (step t, (now t, by see)), toRow = Just (step t - 1, (was t, beside see /= now t)) } )
    where u = t { was = sight see, ends = step t }
  Tail                              -> (t { doing = Free }, none { toRow = Just (step t, (was t, False)) })

  Link                              -> ( t { doing = Free, count = count t + 1, ends = at t + 1 }
                                       , none { toBeside = if some t then Just (last t, now t) else Nothing, toWay = Just (node t, now t), toRow = Just (at t + 1, (mine t, False)) } )

  -- FORK: along the line, backward or onward
  Seek                              -> quiet t { doing = Sought, now = fst (onLine see) }
  Sought
    | beside see /= now t           -> quiet t { doing = Free, step = step t - 1 }
    | onward t, step t == ends t    -> quiet t { doing = Free }
    | not (onward t), step t == 1   -> quiet t { doing = Free, step = 0 }
    | otherwise                     -> quiet t { doing = Seek, step = if onward t then step t + 1 else step t - 1 }
 where
  quiet s = (s, none)
  hunt m = if some t then t { doing = Hunt, now = first t, move = m, hit = False } else t { hit = False }
  after = resize (at t) + 2 :: Unsigned 10

-- | Where the memory is read in a tick: it shows it in the next one. So the next state says where. While the tree is free, others may look at the line.
looks :: Step -> T -> (Node, Step)
looks peek t' = (now t', if doing t' == Free then peek else step t')

tells :: T -> Sees -> Told
tells t see = Told (doing t == Free) (hit t) (forked t) (count t == 1024) (ends t) (step t) (by see)

-- | The tree with its memory: five blocks of the chip, and one for the ways on the board.
tree
  :: forall dom. HiddenClockResetEnable dom
  => Signal dom (Maybe Ask) -> Signal dom Step -> Signal dom Spot9        -- what is asked; a step of the line to look at; a point of the board to look at
  -> ( Signal dom Told
     , Signal dom Move                                                    -- the move at that step, a tick later
     , Signal dom Nr                                                      -- the way that goes to that point from this board, a tick later; 0: none
     , Signal dom (Maybe (Step, (Sight, Bool))) )                         -- for the picture of the game beside the board
tree ask peek spot = (tells <$> t <*> see, snd . onLine <$> see, wayAt <$> t <*> marks, toRow <$> w)
 where
  t = register start t'
  (t', w) = unbundle (tick <$> t <*> bundle (ask, see))
  (walk, along) = unbundle (looks <$> peek <*> t')
  see = Sees <$> board toBy <*> board toBeside <*> board toWay <*> board toSight <*> ram (SNat @512) along (toLine <$> w)
  board :: NFDataX a => (Writes -> Maybe (Node, a)) -> Signal dom a
  board f = ram (SNat @1024) walk (f <$> w)
  marks = ram (SNat @512) spot (toMark <$> w)
  wayAt s (n, k) = if n == node s then k else 0
{-# OPAQUE tree #-}

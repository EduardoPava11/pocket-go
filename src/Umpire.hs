-- | The rules of Go for a board of any size, one line of the board a tick.
--
-- Working on all points at once would be quicker, but it grows with the board: 361 points would not fit the chip.
-- Here a set of points lives in a small memory, a line in each place, and everything is made of three walks over lines:
--   GROW   from one stone to its whole group: down the board, up the board, until a walk changes nothing
--   AIR    the free points beside a group, counted up to four, and where the first two are
--   MARK   write the group into (or out of) the sets that need it
-- The same walks play a move, find what is taken, sort all groups by their free points, and read the ladders.
-- Ladders are played out on the real board and taken back again. A step on the pile is only: which point, on which
-- sides something was taken, and was it a ko. What was taken is grown back from the empty points it left.
module Umpire where

import Clash.Prelude hiding (at, many)
import Board
import Conv3x3 (Pocket)
import Parts (ram)

type Line = BitVector Side
type Y    = Unsigned 5
data Spot = Spot { row :: Y, col :: Line } deriving stock (Generic, Show, Eq) deriving anyclass (NFDataX, BitPack)      -- a line, and one bit in it

nowhere :: Spot
nowhere = Spot 0 0

bottom :: Y
bottom = natToNum @(Side - 1)

lowest, others, sides :: Line -> Line
lowest s = s .&. negate s
others s = s .&. (s - 1)
sides s  = s `shiftL` 1 .|. s `shiftR` 1

-- | All of every run of the mask that holds a seed. A sum does it: a seed's carry runs up to the end of its run.
fill :: Line -> Line -> Line
fill mask seeds = up mask s .|. turn (up (turn mask) (turn s))
 where
  s = seeds .&. mask
  up m q = m .&. (complement (m + q) .|. q)
  turn :: Line -> Line
  turn = pack . reverse . (unpack :: Line -> Vec Side Bit)

-- | How many, but never more than four.
upTo4 :: Line -> Unsigned 3
upTo4 a = if n > 4 then 4 else resize n where n = fromIntegral (popCount a) :: Unsigned 5

data Colour = Black | White deriving stock (Generic, Show, Eq) deriving anyclass (NFDataX, BitPack)
other :: Colour -> Colour
other c = if c == Black then White else Black

data Ground = On Colour | Empty deriving stock (Generic, Show, Eq) deriving anyclass NFDataX      -- where a group may grow

-- | Orders. ShowOther: the same board as if the other side were to move, with no moves before it.
data Do = NewGame Given | Play (Maybe Spot) | Hurry (Maybe Spot) | Show | ShowOther deriving stock (Generic, Show, Eq) deriving anyclass NFDataX

-- | How many stones Black is given at the start: none, or two to nine. Then White moves first, for half a point instead of 6.5.
type Given = Unsigned 4

-- | One line of the given stones, where KataGo's own fixed_handicap puts them: the corners, then the middles of the sides, then the centre.
givenAt :: Given -> Y -> Line
givenAt n l
  | l == near   = on (n >= 3) near .|. on (n >= 8) half .|. on (n >= 2) far
  | l == half   = on (n >= 6) near .|. on (n >= 5 && testBit n 0) half .|. on (n >= 6) far
  | l == far    = on (n >= 2) near .|. on (n >= 8) half .|. on (n >= 4) far
  | otherwise   = 0
 where
  near = if natToNum @Side == (9 :: Int) then 2 else 3; half = natToNum @(Div Side 2); far = bottom - near :: Y
  on b c = if b then 1 `shiftL` fromIntegral c else 0

-- | What was last tried from a board in a ladder.
data Tried = None | First | Second | Taking deriving stock (Generic, Show, Eq) deriving anyclass (NFDataX, BitPack)

-- | One step of a ladder, as it lies on the pile: 27 bits.
data Played = Played { placed :: Place', sidesTaken :: Vec 4 Bool, wasKo :: Bool, how :: Tried, hunterAt :: Place' }
  deriving stock (Generic, Show) deriving anyclass (NFDataX, BitPack)
type Place' = (Unsigned 5, Unsigned 5)

place' :: Spot -> Place'
place' (Spot l c) = (l, fold max (imap (\i b -> if b then fromIntegral i else 0) (reverse (unpack c :: Vec Side Bool))))
spot' :: Place' -> Spot
spot' (l, c) = Spot l (1 `shiftL` fromIntegral c)

-- | The places of the machine. GrowOn and AirOn are the walks; "after" says where they return to.
data At
  = Ready | Ask | Wipe | GrowOn | GrowSum | AirOn | AirSum
  | Lay | Around | Beside | Taken | Remove | Breath | Breathed | Judged | Lift          -- play a move, or take it back
  | Settle | Seek | Sorted | ToMark | Mark                                              -- every group, by its free points
  | Enter | Runner | Keep | Weigh | Look | Looked | Chaser | Chased | Store             -- ladders
  | Kos | KosSeen | KoSide | KoBeside | KoGrown | KoJudge | KoFill | KoAir | KoLift     -- two kos at once
  | Drop | Back | Restore | Restored | Refill | Undone | Caught | ToLost | MarkLost | StartsA | StartsB
  | Allow | Load | Point | Numbers
  deriving stock (Generic, Show, Eq) deriving anyclass NFDataX

data R = R
  { at, after :: At, y :: Y
  -- the game
  , next :: Colour, ko :: Spot, recent :: Vec 5 (Maybe Spot), extra :: Signed 8, over :: Bool, newest :: Index 3, clean :: Bool, given :: Given
  -- the walks
  , ground :: Ground, second, early, fresh, down, changed, turned, breathes, twin, knew :: Bool, seed :: Spot, before, land, had, shore :: Line
  , lo, hi, lo2, hi2 :: Y, enough, airs :: Unsigned 3, airA, airB :: Spot
  -- a move being played
  , real, hasty, near, kin :: Bool, who :: Colour, point :: Spot, side :: Index 4, took :: Vec 4 Bool, many :: Unsigned 2, lastTaken, koNew :: Spot
  -- the group being read
  , stone :: Spot, colour :: Colour, two :: Bool, depth :: Unsigned 10, tries :: Unsigned 15, koNow :: Spot
  , libs :: Unsigned 3, libA, libB, chaser :: Spot, tried :: Tried, giveUp, caught, goodA, goodB, kos :: Bool, koOn :: Bool, weak :: Unsigned 2
  -- the pictures
  , plane :: Index 22, spotsLeft :: Index Side, bits :: Line, number :: Index 19, bank :: Index 6, toRow :: Row, asIf :: Bool }
  deriving stock (Generic, Show) deriving anyclass NFDataX

type Row   = Unsigned (CLog 2 (64 * Side * Side))
type Out3  = (Index 6, Row, Signed 16, Bool)        -- bank, row, value; a picture (else a number)

start :: R
start = R { at = Ready, after = Ready, y = 0, next = Black, ko = nowhere, recent = repeat Nothing, extra = 0, over = False, newest = 0, clean = False, given = 0
  , ground = Empty, second = False, early = False, fresh = False, down = False, changed = False, turned = False, breathes = False, twin = False, knew = False, seed = nowhere, before = 0, land = 0, had = 0, shore = 0
  , lo = 0, hi = 0, lo2 = 0, hi2 = 0, enough = 0, airs = 0, airA = nowhere, airB = nowhere
  , real = False, hasty = False, near = False, kin = False, who = Black, point = nowhere, side = 0, took = repeat False, many = 0, lastTaken = nowhere, koNew = nowhere
  , stone = nowhere, colour = Black, two = False, depth = 0, tries = 0, koNow = nowhere
  , libs = 0, libA = nowhere, libB = nowhere, chaser = nowhere, tried = None, giveUp = False, caught = False, goodA = False, goodB = False, kos = False, koOn = False, weak = 0
  , plane = 0, spotsLeft = 0, bits = 0, number = 0, bank = 0, toRow = 0, asIf = False }

-- | Three neighbouring lines of a set: above, here, below.
data Lines = Lines { above, here, below :: Line } deriving stock (Generic, Show) deriving anyclass NFDataX
beside :: Lines -> Line
beside l = sides (here l) .|. above l .|. below l
both :: (Line -> Line -> Line) -> Lines -> Lines -> Lines
both f (Lines a b c) (Lines d e g) = Lines (f a d) (f b e) (f c g)

-- | What the machine sees in a tick: all sets at the line y.
data See = See { blacks, whites, groups, groups2, ones :: Lines, rests, twos, threes, onBlack, onWhite, allows :: Line, losts :: Vec 3 Line, top :: Played }
  deriving stock (Generic, Show) deriving anyclass NFDataX

-- | What it writes in a tick, all at the line y.
data Write = Write
  { toBlack, toWhite, toGroup, toGroup2, toOne, toTwo, toThree, toRest, toOnBlack, toOnWhite, toAllow :: Maybe Line, toLost :: Vec 3 (Maybe Line)
  , toPile :: Maybe Played, put :: Maybe Out3, sent, refused :: Bool } deriving stock (Generic, Show) deriving anyclass NFDataX

none :: Write
none = Write Nothing Nothing Nothing Nothing Nothing Nothing Nothing Nothing Nothing Nothing Nothing (repeat Nothing) Nothing Nothing False False

umpire :: R -> (Maybe Do, Y, See) -> (R, Write)
umpire r (ask, peek, see) = case at r of
  Ready -> case ask of
    Just (NewGame n)     -> quiet start { at = Wipe, clean = True, given = n, next = if n == 0 then Black else White, extra = if n == 0 then 0 else resize (bitCoerce n :: Signed 4) .&. 15 - 6 }
    Just (Play Nothing)  -> quiet r { at = Wipe, y = 0, next = other (next r), ko = nowhere, recent = Just nowhere +>> recent r, over = passed (head (recent r)), newest = later }
    Just (Play (Just p)) -> quiet r { at = Ask, y = row p, point = p, who = next r, real = True, hasty = False }
    -- a move from the list of a game that is being replayed: only the stones and the ko. The last three moves must be played in full
    Just (Hurry Nothing)  -> quiet r { next = other (next r), ko = nowhere, recent = Just nowhere +>> recent r, over = passed (head (recent r)) }
    Just (Hurry (Just p)) -> quiet r { at = Lay, y = row p, point = p, who = next r, real = True, hasty = True }
    Just Show            -> quiet r { at = Load, y = 0, plane = 0, bank = 0, toRow = 0, asIf = False }
    Just ShowOther       -> quiet r { at = Load, y = 0, plane = 0, bank = 0, toRow = 0, asIf = True }
    Nothing              -> quiet r { y = peek }
  Ask
    | (here black .|. here white) .&. dot /= 0 || point r == ko r -> (r { at = Ready }, none { refused = True })
    | otherwise          -> quiet r { at = Lay }
  Wipe -> (stepTo Seek r, none { toBlack = stones <$ zero, toWhite = zero, toOne = Just 0, toTwo = Just 0, toThree = Just 0, toOnBlack = Just 0, toOnWhite = Just 0
                               , toRest = Just (if clean r then stones else here black .|. here white)
                               , toLost = imap (\i _ -> if clean r || i == newest r then Just 0 else Nothing) (repeat ()) })
   where zero = if clean r then Just 0 else Nothing; stones = givenAt (given r) (y r)

  -- GROW: from the seed down the board, up again, until a walk changes nothing. Two ticks a line: first look at the line, then fill it
  GrowOn ->
    let known = not (fresh r) && y r >= low && y r <= high
        was   = if known then here (if second r then two' else one') else 0
    in quiet r { at = GrowSum, knew = known, had = was, before = if fresh r then col (seed r) else was .|. before r, shore = beside free
               , land = case ground r of { On Black -> here black; On White -> here white; Empty -> here free } }
  GrowSum ->
    let known = knew r; was = had r
        full  = fill (land r) (before r)
        idle  = not (fresh r) && not known && full == 0
        low' = if fresh r then y r else if idle then low else min low (y r)
        high' = if fresh r then y r else if idle then high else max high (y r)
        air  = breathes r || full .&. shore r /= 0
        diff = changed r || (not (fresh r) && full /= was)
        r1   = (if second r then r { lo2 = low', hi2 = high' } else r { lo = low', hi = high' }) { fresh = False, breathes = air }
        r2 | early r && air = r1 { at = after r }
           | idle || y r == (if down r then bottom else 0) =
               if turned r && not diff then r1 { at = after r } else r1 { at = GrowOn, down = not (down r), y = if down r then high' else low', before = 0, changed = False, turned = True }
           | otherwise = r1 { at = GrowOn, y = if down r then y r + 1 else y r - 1, before = full, changed = diff }
        w = Just full                                                 -- outside the group's lines nobody looks
    in (r2, if second r then none { toGroup2 = w } else none { toGroup = w })

  -- AIR: the free points beside the group, line by line. Two ticks a line, first find them, then count them: in one tick this was the slowest wire on the chip
  AirOn ->
    let g    = if second r then two' else one'
        a    = here free .&. beside g
        firsts = if y r < row (chaser r) then maxBound else if y r == row (chaser r) then col (chaser r) - 1 else 0
        dup  = twin r || (second r && here two' .&. beside one' .&. firsts /= 0)
    in quiet r { at = AirSum, before = a, twin = dup }
  AirSum ->
    let a    = before r
        a2   = others a
        n    = airs r + upTo4 a
        n'   = if n > 4 then 4 else n
        r1   = r { airs = n', airA = if airs r == 0 && a /= 0 then Spot (y r) (lowest a) else airA r
                 , airB = if airs r == 0 && a2 /= 0 then Spot (y r) (lowest a2) else if airs r == 1 && a /= 0 then Spot (y r) (lowest a) else airB r }
    in quiet (if n' >= enough r || y r == bottom || y r > high then r1 { at = after r } else r1 { at = AirOn, y = y r + 1 })

  -- PLAY: put the stone down, take what has no air left, then see whether the stone itself breathes
  Lay      -> (r { at = Around, side = 0, took = repeat False, many = 0, koNew = nowhere }, ours (here mine .|. dot))
  -- what lies beside the stone is read in one tick and acted on in the next: to choose the next line in the tick that reads this one was the slowest wire on the chip
  Around   -> quiet r { at = Beside, near = neighbour theirs }
  Beside
    | near r              -> quiet (grow True (On (other (who r))) True (nextTo (side r)) Taken r)
    | otherwise           -> quiet (nextSide Breath r { at = Around })
  Taken
    | breathes r          -> quiet (nextSide Breath r { at = Around, y = row (point r) })
    | otherwise           -> quiet r { at = Remove, y = lo2 r, took = replace (side r) True (took r) }
  Remove   ->
    let gone = here two'; n = many r + (if gone == 0 then 0 else if others gone == 0 then 1 else 2)
        r1 = r { many = if many r >= 2 || n >= 2 then 2 else n, lastTaken = Spot (y r) (lowest gone) }
    in (if y r == hi2 r then nextSide Breath r1 { at = Around, y = row (point r) } else r1 { y = y r + 1 }, foes (here theirs .&. complement gone))
  Breath   ->
    let airy = map (\s -> neighbourAt s free) indicesI :: Vec 4 Bool
        own  = beside mine .&. dot /= 0
    in quiet r { at = Breathed, near = pack airy /= 0, kin = own, koNew = if many r == 1 && not own && popCount (pack airy) == 1 then lastTaken r else nowhere }
  Breathed
    | near r              -> quiet r { at = if real r then Settle else Store }
    | kin r               -> quiet (grow True (On (who r)) True (point r) Judged r)
    | otherwise           -> quiet r { at = Lift, after = Judged }
  Judged
    | breathes r          -> quiet r { at = if real r then Settle else Store }
    | otherwise           -> quiet r { at = Lift, y = row (point r), after = Judged }
  Lift     -> (r { at = case after r of { Judged -> if real r then Ready else Weigh; a -> a } }, (ours (here mine .&. complement dot)) { refused = after r == Judged && real r })
  Settle   -> quiet r { at = if hasty r then Ready else Wipe, y = 0, next = other (next r), ko = koNew r, recent = Just (point r) +>> recent r, over = False, newest = if hasty r then newest r else later
                      , extra = if next r == Black then extra r + 1 else extra r - 1 }

  -- SORT: every group once, by its free points; a group with one or two is read for a ladder at once
  Seek
    | rests see /= 0      -> let s = lowest (rests see); c = if s .&. here black /= 0 then Black else White
                             in quiet (grow False (On c) False (Spot (y r) s) Sorted r { stone = Spot (y r) s, colour = c })
    | otherwise           -> quiet (stepTo Allow r)
  Sorted   -> quiet (air' False 4 ToMark r)
  ToMark   -> quiet r { at = Mark, y = lo r, libs = airs r, libA = airA r, libB = airB r }
  Mark     ->
    let g = here one'
        r1 | y r /= hi r = r { y = y r + 1 }
           | libs r == 1 || libs r == 2 = r { at = Weigh, two = libs r == 2, depth = 0, tries = 0, koNow = ko r, tried = None, giveUp = False, goodA = False, goodB = False, kos = False }
           | otherwise   = r { at = Seek, y = row (stone r) }
    in (r1, none { toRest = Just (rests see .&. complement g), toOne = joined 1 (here (ones see)) g, toTwo = joined 2 (twos see) g, toThree = joined 3 (threes see) g })

  -- LADDERS: a board to judge
  Enter    -> quiet (grow False (On (colour r)) False (stone r) Runner r)
  Runner   -> quiet (air' False 3 Keep r)
  Keep     -> quiet r { at = Weigh, libs = airs r, libA = airA r, libB = airB r, kos = False }
  Weigh
    | not (root r) && deep          -> say True
    | runs r, libs r >= 2           -> say False
    | runs r, isAt (koNow r), depth r > 1 -> say False
    | runs r                        -> quiet (case tried r of
        None   -> try libA First
        First  -> r { at = Look, y = if lo r == 0 then 0 else lo r - 1 }
        _      -> r { at = Look, y = row (chaser r) })
    | not (root r), libs r <= 1     -> say True
    | not (root r), libs r >= 3     -> say False
    | not (root r), tried r == None, not (kos r) -> quiet r { at = Kos, y = row (libA r), point = libA r, koOn = False }
    | otherwise                     -> case tried r of
        None  | libA r == koNow r   -> quiet r { tried = First }
              | otherwise           -> quiet (try libA First)
        First | libB r == koNow r   -> quiet r { tried = Second }
              | otherwise           -> quiet (try libB Second)
        _                           -> say False
  -- groups of the hunter beside the runner that can be taken: each once, at its first stone
  Look     ->
    let f = free; l = here f `shiftL` 1; g = here f `shiftR` 1; airy2 = (l .&. g) .|. (above f .&. below f) .|. ((l .|. g) .&. (above f .|. below f))
        rest = if tried r == Taking && y r == row (chaser r) then complement (col (chaser r) .|. (col (chaser r) - 1)) else maxBound
    in quiet r { at = Looked, before = beside one' .&. here (stonesOf (other (colour r))) .&. complement airy2 .&. rest }
  Looked   ->
    let c = before r
    in if c /= 0 then quiet (grow True (On (other (colour r))) False (Spot (y r) (lowest c)) Chaser r { chaser = Spot (y r) (lowest c), tried = Taking })
       else if y r == bottom || y r > hi r then say True else quiet r { at = Look, y = y r + 1 }
  Chaser   -> quiet (air' True 2 Chased r)
  Chased
    | airs r /= 1 || twin r         -> quiet r { at = Look, y = row (chaser r) }
    | kos r                         -> quiet r { at = Weigh, tried = None }              -- it can be taken: no double ko after all
    | airA r == libA r              -> quiet r { at = Look, y = row (chaser r) }
    | otherwise                     -> quiet (try airA Taking)
  Store    ->
    let t = if root r then 0 else tries r + 1
        r1 = r { depth = depth r + 1, tries = t, koNow = koNew r, tried = None }
    in (if t > 25000 then r1 { at = Drop, giveUp = True, caught = False } else r1 { at = Enter }
       , none { toPile = Just (Played (place' (point r)) (took r) (isAt (koNew r)) (tried r) (place' (chaser r))) })

  -- are both free points kos the hunter can take, with nothing that gives the runner air? Then it is caught.
  Kos      -> quiet r { at = KosSeen, near = beside free .&. dot /= 0 || beside (stonesOf (other (colour r))) .&. dot /= 0 }
  KosSeen                                                                               -- only the runner's stones around the point
    | near r                        -> quiet r { at = Weigh, kos = True }
    | not (koOn r)                  -> quiet r { at = Kos, koOn = True, point = libB r, y = row (libB r) }
    | otherwise                     -> quiet r { at = KoSide, side = 0, weak = 0 }                              -- first the second point, then the first
  KoSide   -> quiet r { at = KoBeside, near = neighbour (stonesOf (colour r)) }
  KoBeside                                                                              -- exactly one lone stone may be taken there
    | near r                        -> quiet (grow True (On (colour r)) False (nextTo (side r)) KoGrown r)
    | otherwise                     -> quiet (nextSide' KoFill r { at = KoSide })
  KoGrown  -> quiet (air' True 2 KoJudge r { twin = False })
  KoJudge
    | y r /= lo2 r                  -> quiet r { y = lo2 r }
    | airs r /= 1                   -> quiet (nextSide' KoFill r { at = KoSide, y = row (point r) })
    | lo2 r /= hi2 r || others (here two') /= 0 || weak r /= 0 -> quiet r { at = Weigh, kos = True }
    | otherwise                     -> quiet (nextSide' KoFill r { at = KoSide, y = row (point r), weak = 1 })
  KoFill                                                                                -- what if the runner joins there?
    | weak r /= 1                   -> quiet r { at = Weigh, kos = True }
    | otherwise                     -> (grow True (On (colour r)) False (point r) KoAir r { who = colour r }, writeTo (colour r) (here (stonesOf (colour r)) .|. dot))
  KoAir    -> quiet (air' True 3 KoLift r)
  KoLift
    | y r /= row (point r)          -> quiet r { y = row (point r) }
    | otherwise                     -> ( if airs r > 2 then r { at = Weigh, kos = True }
                                         else if koOn r then r { koOn = False, at = KoSide, side = 0, weak = 0, point = libA r, y = row (libA r) }
                                         else r { at = Look, kos = True, tried = First, y = if lo r == 0 then 0 else lo r - 1 }
                                       , writeTo (colour r) (here (stonesOf (colour r)) .&. complement dot))

  -- BACK: a verdict goes one board back, and the board with it
  Drop     -> quiet r { at = Back }                                                     -- the pile needs a tick to show what was just laid on it
  Back
    | depth r == 0                  -> quiet r { at = Caught }
    | otherwise                     -> let p = top see; d = depth r - 1; r1 = r { depth = d } in
        quiet r1 { at = Restore, point = spot' (placed p), y = fst (placed p), took = sidesTaken p, tried = how p, chaser = spot' (hunterAt p), who = turnOf r1, side = 0 }
  Restore
    | took r !! side r              -> quiet (grow True Empty False (nextTo (side r)) Restored r)
    | side r == 3                   -> quiet r { at = Lift, after = Undone }
    | otherwise                     -> quiet r { side = side r + 1 }
  Restored -> quiet r { at = Refill, y = lo2 r }
  Refill   -> (if y r == hi2 r then (if side r == 3 then r { at = Lift, after = Undone, y = row (point r) } else r { at = Restore, side = side r + 1, y = row (point r) })
               else r { y = y r + 1 }, foes (here theirs .|. here two'))
  Undone   ->
    let p = top see; r1 = r { koNow = if depth r == 0 then ko r else if wasKo p then nextTo' (spot' (placed p)) (firstOf (sidesTaken p)) else nowhere }
    in if root r then quiet r1 { at = Enter, giveUp = False, goodA = goodA r || (caught r && tried r == First), goodB = goodB r || (caught r && tried r == Second) }
       else if giveUp r || caught r /= runs r then quiet r1 { at = Back } else quiet r1 { at = Enter }
  Caught
    | if two r then goodA r || goodB r else caught r -> quiet (grow False (On (colour r)) False (stone r) ToLost r)
    | otherwise                     -> quiet r { at = Seek, y = row (stone r) }
  ToLost   -> quiet r { at = MarkLost, y = lo r }
  MarkLost -> ( if y r /= hi r then r { y = y r + 1 } else if two r then r { at = StartsA, y = row (libA r) } else r { at = Seek, y = row (stone r) }
              , none { toLost = replace (newest r) (Just (losts see !! newest r .|. here one')) (repeat Nothing) })
  StartsA  -> (r { at = StartsB, y = row (libB r) }, if goodA r then starts (col (libA r)) else none)
  StartsB  -> (r { at = Seek, y = row (stone r) }, if goodB r then starts (col (libB r)) else none)

  -- where a stone may go: a free point, not the ko, that breathes, or joins a group with more air, or takes something
  Allow    ->
    let m = stonesOf (next r); t = stonesOf (other (next r)); o = ones see
        a = here free .&. complement (if row (ko r) == y r then col (ko r) else 0) .&. (beside free .|. beside (both (\p q -> p .&. complement q) m o) .|. beside (both (.&.) t o))
    in (stepTo Ready r { clean = False }, none { toAllow = Just a })

  -- SHOW: the 22 pictures and the 19 numbers for the network
  Load     -> quiet r { at = Point, bits = picture, spotsLeft = maxBound }
  Point    ->
    let r1 = r { bits = bits r `shiftR` 1, toRow = toRow r + 1, spotsLeft = if spotsLeft r == 0 then 0 else spotsLeft r - 1 }
        r2 | spotsLeft r /= 0 = r1
           | y r /= bottom    = r1 { at = Load, y = y r + 1 }
           | plane r == maxBound = r1 { at = Numbers, number = 0, bank = 0, toRow = 0 }
           | bank r == maxBound  = r1 { at = Load, y = 0, plane = plane r + 1, bank = 0 }
           | otherwise        = r1 { at = Load, y = 0, plane = plane r + 1, bank = bank r + 1, toRow = toRow r - natToNum @(Side * Side - 1) }
    in (r2, none { put = Just (bank r, toRow r, if testBit (bits r) 0 then 1 else 0, True) })
  Numbers  ->
    let end = number r == maxBound; b = bank r == maxBound
    in (r { number = if end then 0 else number r + 1, bank = if b then 0 else bank r + 1, toRow = if b then toRow r + 1 else toRow r, at = if end then Ready else Numbers }
       , none { put = Just (bank r, toRow r, figure (number r), False), sent = end })
 where
  quiet s = (s, none)
  say v = quiet r { at = Back, caught = v }
  stepTo n s = if y s == bottom then s { at = n, y = 0 } else s { y = y s + 1 }
  black = blacks see; white = whites see
  stonesOf c = if c == Black then black else white
  mine = stonesOf (who r); theirs = stonesOf (other (who r))
  -- free points; there are none off the board
  free = Lines (if y r == 0 then 0 else complement (above black .|. above white)) (complement (here black .|. here white)) (if y r == bottom then 0 else complement (below black .|. below white))
  one' = within (lo r) (hi r) (groups see); two' = within (lo2 r) (hi2 r) (groups2 see)
  within a b (Lines u h d) = Lines (if y r > a && y r - 1 <= b then u else 0) (if y r >= a && y r <= b then h else 0) (if y r + 1 >= a && y r < b then d else 0)
  low = if second r then lo2 r else lo r; high = if second r then hi2 r else hi r
  dot = col (point r)
  ours, foes :: Line -> Write
  ours = writeTo (who r); foes = writeTo (other (who r))
  writeTo c l = if c == Black then none { toBlack = Just l } else none { toWhite = Just l }
  starts c = if colour r == Black then none { toOnBlack = Just (onBlack see .|. c) } else none { toOnWhite = Just (onWhite see .|. c) }
  joined k old g = if libs r == k then Just (old .|. g) else Nothing
  grow s g e from n x = x { at = GrowOn, after = n, second = s, ground = g, early = e, seed = from, y = row from, fresh = True, down = True, before = 0, changed = False, turned = False, breathes = False }
  air' s n next' x = let l = if s then lo2 x else lo x in x { at = AirOn, after = next', second = s, enough = n, airs = 0, twin = False, y = if l == 0 then 0 else l - 1 }
  -- the four sides of the point being played: above, left, right, below
  nextTo = nextTo' (point r)
  nextTo' (Spot l c) s = case s of { 0 -> Spot (l - 1) c; 1 -> Spot l (c `shiftR` 1); 2 -> Spot l (c `shiftL` 1); _ -> Spot (l + 1) c }
  neighbour = neighbourAt (side r)
  neighbourAt :: Index 4 -> Lines -> Bool
  neighbourAt s l = case s of { 0 -> y r /= 0 && above l .&. dot /= 0; 1 -> here l .&. (dot `shiftR` 1) /= 0; 2 -> here l .&. (dot `shiftL` 1) /= 0; _ -> y r /= bottom && below l .&. dot /= 0 }
  nextSide n x  = if side r == 3 then x { at = n } else x { side = side r + 1 }
  nextSide' = nextSide
  firstOf :: Vec 4 Bool -> Index 4
  firstOf v = if v !! (0 :: Index 4) then 0 else if v !! (1 :: Index 4) then 1 else if v !! (2 :: Index 4) then 2 else 3
  -- ladders: who is to play, and where we stand
  runs x = testBit (depth x) 0 == two x
  turnOf x = if runs x then colour x else other (colour x)
  root x = two x && depth x == 0
  deep = depth r - (if two r then 1 else 0) >= natToNum @(Div (Side * Side * 3) 2)
  isAt s = col s /= 0
  try from t = let p = from r in r { at = Lay, y = row p, point = p, who = turnOf r, real = False, tried = t }
  passed = maybe False ((== 0) . col)
  later = if newest r == maxBound then 0 else newest r + 1
  ago :: Index 3 -> Index 3
  ago k = let n = newest r in case k of { 0 -> n; 1 -> if n == 0 then 2 else n - 1; _ -> if n == 2 then 0 else n + 1 }
  picture = case plane r of
    0 -> maxBound; 1 -> here (stonesOf mover); 2 -> here (stonesOf (other mover)); 3 -> here (ones see); 4 -> twos see; 5 -> threes see
    6 | not (asIf r) -> onLine (ko r)
    14 -> losts see !! ago 0; 15 -> losts see !! ago 1; 16 -> losts see !! ago 2
    17 -> if mover == White then onBlack see else onWhite see
    p | p >= 9 && p <= 13 && not (asIf r) -> maybe 0 onLine (recent r !! (p - 9))
      | otherwise -> 0
  onLine s = if row s == y r then col s else 0
  mover = if asIf r then other (next r) else next r
  figure :: Index 19 -> Signed 16                       -- 4096 is one
  figure k
    | k <= 4 = if passed (recent r !! k) && not (asIf r) then 4096 else 0
    | k == 5 = let v = komi (extra r) in if mover == White then v else negate v
    | k == 9 || k == 10 = 4096
    | k == 14 = if passed (head (recent r)) && not (asIf r) then 4096 else 0
    | otherwise = 0

-- | 6.5 points for White, and one more for every stone Black has played beyond White's, in twenties of a point, times 4096.
komi :: Signed 8 -> Signed 16
komi e = asyncRom $(listToVecTH [ fromInteger ((512 * (13 + 2 * k) * 2 + 5) `div` 10) :: Signed 16 | k <- [-32 .. 95 :: Integer] ]) (truncateB (bitCoerce (e + 32) :: Unsigned 8) :: Unsigned 7)

-- | What others may see: the game's few numbers, and the line they peek at.
data Shown = Shown { ready, isOver :: Bool, toMove :: Colour, lineBlack, lineWhite, lineAllowed, lineKo :: Line } deriving stock (Generic, Show) deriving anyclass NFDataX

judge :: HiddenClockResetEnable dom => Signal dom (Maybe Do) -> Signal dom Y -> (Signal dom Shown, Signal dom (Maybe Out3), Signal dom Bool, Signal dom Bool, Signal dom (Maybe (Y, Line)))
judge ask peek = (shown <$> pause <*> s <*> see, put <$> w, sent <$> w, refused <$> w, kept <$> pause <*> s <*> see)
 where
  s = regEn start (not <$> pause) s'
  (s', w') = unbundle (umpire <$> s <*> bundle (ask, peek, see))
  -- The chip promises nothing about a small memory in the tick right after a writing. So after every writing the machine stands still for one tick.
  -- tools/harsh.py makes that tick give wrong numbers, to prove that nobody looks.
  pause = register False (wrote <$> w)
  w = (\p v -> if p then none else v) <$> pause <*> w'
  wrote v = any' (toLost v) || any' (toBlack v :> toWhite v :> toGroup v :> toGroup2 v :> toOne v :> toTwo v :> toThree v :> toRest v :> toOnBlack v :> toOnWhite v :> toAllow v :> Nil)
  any' :: KnownNat n => Vec (n + 1) (Maybe Line) -> Bool
  any' = fold (||) . map (\m -> case m of { Just _ -> True; _ -> False })
  line = y <$> s
  keep f = asyncRam (SNat @32) line ((\l v -> (l,) <$> f v) <$> line <*> w)
  keep3 f = Lines <$> look' (subtract 1) <*> look' id <*> look' (+ 1) where look' g = asyncRam (SNat @32) (g <$> line) ((\l v -> (l,) <$> f v) <$> line <*> w)
  see = See <$> keep3 toBlack <*> keep3 toWhite <*> keep3 toGroup <*> keep3 toGroup2 <*> keep3 toOne <*> keep toRest <*> keep toTwo <*> keep toThree
            <*> keep toOnBlack <*> keep toOnWhite <*> keep toAllow <*> bundle (map (\i -> keep ((!! i) . toLost)) indicesI) <*> pile
  pile = ram (SNat @1024) ((\x -> if depth x == 0 then 0 else depth x - 1) <$> s) ((\x v -> (depth x,) <$> toPile v) <$> s <*> w)
  kept p x v = if not p && at x == Load && plane x == 0 then Just (y x, allows v) else Nothing            -- where a stone could go on the board being shown
  shown p x v = Shown (at x == Ready && not p) (over x) (next x) (here (blacks v)) (here (whites v)) (allows v) (if row (ko x) == y x then col (ko x) else 0)

topEntity
  :: Clock Pocket -> Reset Pocket -> Signal Pocket (Unsigned 2) -> Signal Pocket Bool -> Signal Pocket (Unsigned 5) -> Signal Pocket (Unsigned 5) -> Signal Pocket Y
  -> Signal Pocket (Bool, Bool, Bool, Bool, Line, Line, Line, Line, (Bool, Index 6, Row, Signed 16, Bool))
topEntity clk rst what pass l c peek = withClockResetEnable clk rst enableGen (told (judge (command <$> what <*> pass <*> l <*> c) peek))
 where
  told (s, p, done, no, _) = out <$> s <*> p <*> done <*> no
  command w q a b = case w of { 1 -> Just (NewGame (truncateB a)); 2 -> Just (Play (if q then Nothing else Just (spot' (a, b)))); 3 -> Just (if q then ShowOther else Show); _ -> Nothing }
  out x v d n = (ready x, d, n, toMove x == White, lineBlack x, lineWhite x, lineAllowed x, lineKo x, maybe (False, 0, 0, 0, False) (\(a, b, e, f) -> (True, a, b, e, f)) v)
{-# ANN topEntity (Synthesize
  { t_name = "umpire"
  , t_inputs = [ PortName "clk", PortName "rst", PortName "what", PortName "pass", PortName "to_line", PortName "to_col", PortName "peek" ]
  , t_output = PortProduct "" [ PortName "ready", PortName "sent", PortName "refused", PortName "white_next", PortName "black", PortName "white", PortName "allowed", PortName "ko"
                              , PortProduct "" [ PortName "put", PortName "bank", PortName "row", PortName "value", PortName "picture" ] ] }) #-}
{-# OPAQUE topEntity #-}

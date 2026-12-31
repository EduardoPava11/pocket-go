{-# LANGUAGE MultiWayIf #-}
-- | The game itself: the Pocket's buttons on one side, the screen on the other, the rules inside and the network beside it.
--
-- Pad: the cursor. A: play. L: one move back, R: one move forward, hold to run. X held: whose land is whose. Y held: the
-- five moves the computer likes. Select: the cursor jumps to the next of those five. B: to the newest move. Start: the menu.
-- The game is a list of moves. A board from the past is made by playing that list again, so there is one way to make a board.
module Console where

import Clash.Prelude hiding (at, many)
import qualified Prelude as P
import Board
import Conv3x3 (Pocket, Points)
import Display hiding (topEntity, look, step)
import Net (Pic (..), Row, points)
import qualified Net (Place)
import Parts
import Shapes (lift')
import Umpire hiding (topEntity, Row, start, both, side)

type Turn = Unsigned 9                                                                  -- a move's number in the game
data Move = Pass | At Place' deriving stock (Generic, Show, Eq) deriving anyclass (NFDataX, BitPack)

data Job  = Rest | Fetch | Sent | Wait deriving stock (Generic, Show, Eq) deriving anyclass NFDataX
data Look = Unseen | Asked | Ranking (Index 5) | Known deriving stock (Generic, Show, Eq) deriving anyclass NFDataX
data Want = Nothing' | Put Place' | GivePass | Go | Anew Colour deriving stock (Generic, Show, Eq) deriving anyclass NFDataX

-- | A sweep over the board, 22 ticks a line, again and again: it paints the screen, counts the stones and ranks the moves.
data Sweep = Sweep
  { sLine, sCol :: Unsigned 5, sWait :: Unsigned 2, sSpot :: Turn, sBlack, sWhite, sAllowed :: Line, sRank :: Maybe (Index 5)
  , blacksOn, whitesOn, landB, landW :: Unsigned 9, bestAt :: Maybe Place', bestNo, lastNo :: Turn, bestV, lastV :: Value }
  deriving stock (Generic, Show) deriving anyclass NFDataX

data C = C
  { job :: Job, goal, board, total :: Turn, aMove, isNew :: Bool, moving :: Move, newest' :: Maybe Move
  , you :: Colour, force :: Bool, look :: Look, netFree :: Bool, still :: Unsigned 4, want :: Want
  , at' :: Place', menu :: Maybe (Unsigned 2), held :: Vec 6 (Unsigned 5), old :: BitVector 16, flash :: Unsigned 5, notice :: Unsigned 7, no :: Bool
  , ideas :: Vec 5 (Maybe Place'), firstV :: Value, nextIdea :: Index 5, playedB, playedW, onB, onW, ownB, ownW :: Unsigned 9, px :: Unsigned 7, sweep :: Sweep }
  deriving stock (Generic, Show) deriving anyclass NFDataX

data Seen = Seen { shown' :: Shown, refusal, tock, netDone :: Bool, keys :: BitVector 16, listed :: Move, likes, owns, passes :: Value, winning :: Unsigned 10 }
  deriving stock (Generic, Show) deriving anyclass NFDataX
data Does = Does { asks :: Maybe Do, lists :: Maybe (Turn, Move), pasts :: Maybe (Turn, Unsigned 7), paints :: Maybe (Unsigned 9, Display.Point) } deriving stock (Generic, Show) deriving anyclass NFDataX

begin :: C
begin = C { job = Rest, goal = 0, board = 0, total = 0, aMove = False, isNew = False, newest' = Nothing, you = Black, force = False, look = Unseen, netFree = True, still = 0, want = Anew Black      -- switched on or reset: first the rules clear their board, whatever lies in their memory
  , at' = (natToNum @(Div Side 2), natToNum @(Div Side 2)), menu = Nothing, held = repeat 0, old = 0, flash = 0, notice = 0, no = False, ideas = repeat Nothing, firstV = 0, nextIdea = 0
  , playedB = 0, playedW = 0, onB = 0, onW = 0, ownB = 0, ownW = 0, px = 38, sweep = sweep0 }
sweep0 :: Sweep
sweep0 = Sweep 0 0 0 0 0 0 0 Nothing 0 0 0 0 Nothing 0 0 0 0

lastCol :: Unsigned 5
lastCol = natToNum @(Side - 1)

console :: C -> Seen -> (C, Does)
console c0 i = (c3, Does ask list past paint)
 where
  s = shown' i; isOver' = (isOver s || full) && ready s                                     -- two passes, or no room for another move
  now = keys i
  key k = testBit now k; hit k = key k && not (testBit (old c0) k)
  -- 1. THE BUTTONS, once a frame. The pad, L and R repeat while they are held
  held' = zipWith (\k n -> if key k then (if n == 17 then 14 else n + 1) else 0) (0 :> 1 :> 2 :> 3 :> 8 :> 9 :> Nil) (held c0)
  fires = zipWith (\k n -> key k && (n == 0 || n == 17)) (0 :> 1 :> 2 :> 3 :> 8 :> 9 :> Nil) (held c0) :: Vec 6 Bool
  up :> down :> left :> right :> l :> r :> Nil = fires
  theirs = toMove s /= you c0 && board c0 == total c0 && not isOver'                     -- the computer is to move
  c1 | not (tock i) = c0
     | otherwise    = pressed c0 { held = held', old = now, still = if l || r then 0 else satSucc SatBound (still c0), flash = satPred SatBound (flash c0), notice = satPred SatBound (notice c0) }
  pressed c
    | Just m <- menu c = if
        | hit 15 || hit 5 -> c { menu = Nothing }
        | up              -> c { menu = Just (m - 1) }
        | down            -> c { menu = Just (m + 1) }
        | hit 4           -> c { menu = Nothing, want = case m of { 0 -> if theirs then Nothing' else GivePass; 1 -> Go; 2 -> Anew Black; _ -> Anew White } }
        | otherwise       -> c
    | hit 15            = c { menu = Just 0 }
    | l && goal c /= 0  = c { goal = goal c - 1, want = Nothing' }
    | r && goal c /= total c = c { goal = goal c + 1, want = Nothing' }
    | hit 5             = c { goal = total c }
    | hit 4             = if theirs then c else c { want = Put (at' c) }                      -- the point where A was pressed, even if the pad moves on before the rules are free
    | hit 14, Known <- look c = c { nextIdea = if nextIdea c == 4 then 0 else nextIdea c + 1, at' = maybe (at' c) id (ideas c !! nextIdea c) }
    | otherwise         = let (y', x') = at' c in c { at' = ( if up && y' /= 0 then y' - 1 else if down && y' /= lastCol then y' + 1 else y', if left && x' /= 0 then x' - 1 else if right && x' /= lastCol then x' + 1 else x') }

  -- 2. THE GAME: one order to the rules at a time
  full = board c0 == maxBound
  best' = case head (ideas c0) of { Just p | firstV c0 >= passes i -> At p; _ -> Pass }
  spotOf m = case m of { Pass -> Nothing; At p -> Just (spot' p) }
  play m = (c1 { job = Sent, aMove = True, isNew = True, moving = m, no = False, want = Nothing', force = False }, Just (Play (spotOf m)))
  (c2, ask) = case job c0 of
    Rest | not (ready s)            -> (c1, Nothing)
         | Anew who <- want c0      -> (c1 { job = Sent, goal = 0, board = 0, total = 0, you = who, want = Nothing', look = Unseen, newest' = Nothing, playedB = 0, playedW = 0, aMove = False, force = False, px = 38 }, Just (NewGame 0))
         | goal c0 < board c0       -> (c1 { job = Sent, board = 0, look = Unseen, newest' = Nothing, playedB = 0, playedW = 0, aMove = False }, Just (NewGame 0))
         | goal c0 > board c0       -> (c1 { job = Fetch }, Nothing)
         | Put p <- want c0, not isOver'              -> play (At p)
         | GivePass <- want c0, not isOver' -> play Pass
         | Go <- want c0            -> (c1 { force = not isOver', total = if isOver' then total c0 else board c0, want = Nothing' }, Nothing)
         | want c0 /= Nothing'      -> (c1 { want = Nothing' }, Nothing)
         | Known <- look c0, theirs || force c0, not isOver' -> let (d, o) = play best' in (d { notice = if best' == Pass then 90 else 0 }, o)
         | Unseen <- look c0, netFree c0, still c0 == maxBound || theirs || force c0 || board c0 == 0 -> (c1 { job = Sent, look = Asked, netFree = False, aMove = False }, Just Show)
         | otherwise                -> (c1, Nothing)
    Fetch                           -> (c1 { job = Sent, aMove = True, isNew = False, moving = listed i, no = False }, Just ((if goal c0 - board c0 > 3 then Hurry else Play) (spotOf (listed i))))
    Sent                            -> (c1 { job = Wait, no = refusal i }, Nothing)             -- a taken point is refused at once
    Wait | not (ready s)            -> (c1 { no = no c0 || refusal i }, Nothing)
         | not (aMove c0)          -> (c1 { job = Rest }, Nothing)
         | no c0 || refusal i       -> (c1 { job = Rest, flash = 24 }, Nothing)
         | otherwise                -> let n = board c0 + 1; stone = case moving c0 of { At _ -> 1; _ -> 0 }; byBlack' = toMove s == White in
             (c1 { job = Rest, board = n, goal = if isNew c0 then n else goal c1, total = if isNew c0 then n else total c0, look = Unseen, newest' = Just (moving c0)
                 , playedB = if byBlack' then playedB c0 + stone else playedB c0, playedW = if byBlack' then playedW c0 else playedW c0 + stone, nextIdea = 0 }, Nothing)
  done' = job c0 == Wait && ready s && aMove c0 && isNew c0 && not (no c0 || refusal i)
  list = if done' then Just (board c0, moving c0) else Nothing

  -- 3. THE NETWORK'S ANSWER belongs to the board it was asked about, or to none
  c3 = c2 { sweep = sw', onB = if endOk then blacksOn sw1 else onB c2, onW = if endOk then whitesOn sw1 else onW c2
          , ownB = if endOk then landB sw1 else ownB c2, ownW = if endOk then landW sw1 else ownW c2
          , netFree = netFree c2 || netDone i
          , look = case look c2 of { Asked | netDone i -> Ranking 0; Ranking k | ranked, look c0 == Ranking k -> if k == 4 then Known else Ranking (k + 1); v -> v }
          , ideas = case sRank (sweep c0) of { Just k | ranked -> replace k (bestAt sw1) (ideas c2); _ -> ideas c2 }
          , firstV = if ranked && sRank (sweep c0) == Just 0 then bestV sw1 else firstV c2
          , px = if ranked then pxNow else px c2 }
  pxNow = let w = if toMove s == White then 1000 - winning i else winning i; v = resize w :: Unsigned 16 in resize ((v `shiftL` 5 + v `shiftL` 3 - v) `shiftR` 9) :: Unsigned 7
  ranked = endOk && maybe False (const True) (sRank (sweep c0))
  past | endOk, Just 4 <- sRank (sweep c0) = Just (board c0, pxNow)
       | done'                             = Just (board c0 + 1, px c0)                   -- until the network has looked, the last chance stands
       | otherwise                         = Nothing

  -- 4. THE SWEEP
  sw = sweep c0
  steady = job c0 == Rest && ready s
  lastOne = sLine sw == lastCol && sCol sw == lastCol && sWait sw == 2
  endOk = steady && lastOne
  sw' | not steady      = sweep0
      | sWait sw == 0   = sw { sWait = 1, sRank = if sLine sw == 0 then (case look c0 of { Ranking k -> Just k; _ -> Nothing }) else sRank sw }
      | sWait sw == 1   = sw { sWait = 2, sBlack = lineBlack s, sWhite = lineWhite s, sAllowed = lineAllowed s }
      | lastOne         = let b = sw1 in sweep0 { lastNo = if ranked then bestNo b else 0, lastV = if ranked then bestV b else 0 }
      | sCol sw == lastCol = sw1 { sLine = sLine sw + 1, sCol = 0, sWait = 0, sSpot = sSpot sw + 1 }
      | otherwise       = sw1 { sCol = sCol sw + 1, sSpot = sSpot sw + 1 }
  bit' v = testBit v (fromIntegral (sCol sw))
  isB = bit' (sBlack sw); isW = bit' (sWhite sw)
  here' = (sLine sw, sCol sw)
  mine = owns i > 256; other' = owns i < -256; whiteNow = toMove s == White
  isLandB = if whiteNow then other' else mine; isLandW = if whiteNow then mine else other'
  -- the count: a point with a stone on it always belongs to somebody, so there the side the network leans to is enough. An empty point can be nobody's
  leans = owns i > 0; leansBack = owns i < 0; under = isB || isW
  countB = if under then (if whiteNow then leansBack else leans) else isLandB; countW = if under then (if whiteNow then leans else leansBack) else isLandW
  ranking = maybe False (const True) (sRank sw)
  after = sRank sw == Just 0 || likes i < lastV sw || (likes i == lastV sw && sSpot sw > lastNo sw)
  better = ranking && bit' (sAllowed sw) && after && (bestAt sw == Nothing || likes i > bestV sw)
  one b = if b then 1 else 0
  sw1 = sw { blacksOn = blacksOn sw + one isB, whitesOn = whitesOn sw + one isW, landB = landB sw + one countB, landW = landW sw + one countW
           , bestAt = if better then Just here' else bestAt sw, bestV = if better then likes i else bestV sw, bestNo = if better then sSpot sw else bestNo sw }
  known = look c0 == Known
  paint = if steady && sWait sw == 2 then Just (sSpot sw, Display.Point (if isB then 1 else if isW then 2 else 0) mark) else Nothing
  mark | known && (key 6 || isOver') = if isLandB && not isB then 1 else if isLandW && not isW then 2 else 0
       | known && key 7              = maybe 0 (\k -> 9 + resize (bitCoerce k :: Unsigned 3)) (findIndex (== Just here') (ideas c0))
       | otherwise                   = 0

-- | What the screen is told.
scene :: C -> Seen -> Vec 3 Word4 -> Scene
scene c i (took :> lost :> margin :> Nil) = Scene
  { cursor = if menu c /= Nothing || testBit (flash c) 2 then (31, 31) else at' c, lastMove = case newest' c of { Just (At p) -> p; _ -> (31, 31) }
  , whiteNext = whiteNow, thinking = not finished && (force c || whiteNow /= (you c == White) && board c == total c), byBlack = took, byWhite = lost
  , movesShown = satSucc SatBound (total c), viewing = board c, wordsOn = on, chosen = maybe 15 (\m -> resize m `shiftL` 1 + 1) (menu c), says = lines' }
 where
  s = shown' i; whiteNow = toMove s == White; finished = isOver s || board c == maxBound
  on = menu c /= Nothing || notice c /= 0 || finished && look c == Known
  lines' | menu c /= Nothing = rows $(lift' "PASS") $(lift' "GO") $(lift' "NEW*") $(lift' "NEWo")
         | notice c /= 0 && not finished = rows $(lift' "PASS") $(lift' "") $(lift' "") $(lift' "")
         | otherwise = rows (if blackWins c then $(lift' " *  ") else $(lift' " o  ")) $(lift' "WINS") margin $(lift' "")
  rows a b d e = blank :> a :> blank :> b :> blank :> d :> blank :> e :> repeat blank :: Vec 16 Word4
  blank = $(lift' "")

-- | Points owned, less a point for every stone Black played beyond White's, less 6.5: in half points, for Black.
result :: C -> Signed 12
result c = shiftL (much (ownB c) - much (ownW c) - much (playedB c) + much (playedW c)) 1 - 13 where much v = bitCoerce (resize v :: Unsigned 12)
blackWins :: C -> Bool
blackWins c = result c > 0

-- | Three numbers for the screen, one after the other through one small table: stones Black took, stones White took, the margin.
numbers :: HiddenClockResetEnable dom => Signal dom C -> Signal dom (Vec 3 Word4)
numbers c = bundle (map (\k -> regEn (repeat 11) ((== k) <$> register 0 turn) (put k <$> digits)) (0 :> 1 :> 2 :> Nil))
 where
  turn = register (0 :: Index 3) (satSucc SatWrap <$> turn)
  digits = rom table (pick' <$> turn <*> c)
  pick' t x = case t of { 0 -> satSub SatZero (playedW x) (onW x); 1 -> satSub SatZero (playedB x) (onB x); _ -> resize (bitCoerce (abs (result x) `shiftR` 1) :: Unsigned 12) } :: Unsigned 9
  table = $(listToVecTH [ (P.fromIntegral (P.div n 100), P.fromIntegral (P.mod (P.div n 10) 10), P.fromIntegral (P.mod n 10)) :: (Unsigned 4, Unsigned 4, Unsigned 4) | n <- [0 .. 511 :: Int] ])
  put :: Index 3 -> (Unsigned 4, Unsigned 4, Unsigned 4) -> Word4
  put k (h, t, o) | k == 2, h == 0 = (if t == 0 then 11 else resize t) :> resize o :> 10 :> 5 :> Nil                -- 12.5
                  | h /= 0         = resize h :> resize t :> resize o :> 11 :> Nil
                  | otherwise      = 11 :> (if t == 0 then resize o else resize t) :> (if t == 0 then 11 else resize o) :> 11 :> Nil

-- | The game without its network and its screen: buttons and the network's numbers in, pictures for both out.
game
  :: forall dom. HiddenClockResetEnable dom
  => Signal dom (BitVector 16) -> Signal dom Bool -> Signal dom (Maybe Net.Place) -> Signal dom Bool
  -> (Signal dom (Maybe Out3), Signal dom Bool, Signal dom Scene, Signal dom Does, Signal dom C, Signal dom Bool)     -- the position, look now; the screen; what it does; its state; nothing left to do
game buttons frame writes done = (put, sent, scene <$> c <*> seen <*> numbers c, does, c, quiet <$> c <*> seen)
 where
  c = register begin c'
  (c', does) = unbundle (console <$> c <*> seen)
  (shown, put, sent, refused', _) = judge (asks <$> does) (sLine . sweep <$> c)
  seen = Seen <$> shown <*> register False refused' <*>      -- a tick later, so that no wire runs from the game through the rules back into the game
     frame <*> isRising False done <*> buttons <*> list <*> policy <*> owner <*> passing <*> odds
  list = ram (SNat @512) (board <$> c) (lists <$> does)
  -- the network's answers, caught as they are written to picture T
  heard k = (\w -> case w of { Just (T, b, r, v) | (b, r) == k -> Just v; _ -> Nothing }) <$> writes
  one' k = regMaybe 0 (heard k) :: Signal dom Value
  points3 from = ram (SNat @Points) (spotNow <$> c') ((\w -> case w of
              { Just (T, 0, r, v) | r >= from && r < from + points -> Just (truncateB (r - from) :: Unsigned (CLog 2 Points), v); _ -> Nothing }) <$> writes) :: Signal dom Value
  spotNow = truncateB . sSpot . sweep :: C -> Unsigned (CLog 2 Points)
  passing = one' (0, 0); policy = points3 points; owner = points3 (2 * points)
  odds = chance (satTo10 <$> (sub <$> one' (0, 3 * points) <*> one' (1, 3 * points)))
  satTo10 x = if x > 511 then 511 else if x < -512 then -512 else resize x :: Signed 10
  quiet x i = job x == Rest && goal x == board x && want x == Nothing' && (look x == Known || look x == Asked || look x == Unseen && still x /= maxBound) && ready (shown' i)

topEntity
  :: Clock Pocket -> Reset Pocket -> Signal Pocket (BitVector 16) -> Signal Pocket Bool
  -> Signal Pocket Bool -> Signal Pocket (Index 6) -> Signal Pocket Row -> Signal Pocket Value -> Signal Pocket Bool
  -> Signal Pocket ((Bool, Index 6, Row, Value, Bool, Bool), Scene, (Bool, Unsigned 9, Display.Point), (Bool, Turn, Unsigned 7), (Turn, Turn, Bool, Bool, Bool))
topEntity clk rst b f av ab ar ax d = withClockResetEnable clk rst enableGen (told (game b f ((\ok k r x -> if ok then Just (T, k, r, x) else Nothing) <$> av <*> ab <*> ar <*> ax) d))
 where
  told (p, go, sc, o, c, q) = (\p' g' s' o' c' q' -> (maybe (False, 0, 0, 0, False, g') (\(k, r, v, pic) -> (True, k, r, v, pic, g')) p', s', flat (0, Display.Point 0 0) (paints o'), flat (0, 0) (pasts o')
                                                    , (board c', total c', q', look c' == Known, you c' == White))) <$> p <*> go <*> sc <*> o <*> c <*> q
  flat (z, w) m = case m of { Just (a, v) -> (True, a, v); Nothing -> (False, z, w) }
{-# ANN topEntity (Synthesize
  { t_name = "console"
  , t_inputs = [ PortName "clk", PortName "rst", PortName "buttons", PortName "frame", PortName "answer", PortName "answer_bank", PortName "answer_row", PortName "answer_value", PortName "look_done" ]
  , t_output = PortProduct "" [ PortProduct "" [ PortName "show", PortName "show_bank", PortName "show_row", PortName "show_value", PortName "show_picture", PortName "look" ]
                              , PortProduct "" [ PortName "cursor", PortName "last", PortName "white_next", PortName "thinking", PortName "by_black", PortName "by_white", PortName "moves", PortName "viewing", PortName "words_on", PortName "chosen", PortName "words" ]
                              , PortProduct "" [ PortName "put", PortName "spot", PortName "point" ], PortProduct "" [ PortName "past", PortName "past_move", PortName "past_chance" ]
                              , PortProduct "" [ PortName "board", PortName "total", PortName "quiet", PortName "known", PortName "you_white" ] ] }) #-}
{-# OPAQUE topEntity #-}

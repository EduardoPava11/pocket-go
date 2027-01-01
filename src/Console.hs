-- | The game itself: the Pocket's buttons and the memory chips with the maze and the thoughts on one side, the screen on the other, the rules inside and the network beside it.
--
-- What happens when a button is pressed, how the maze is kept and its map laid out, and what stands on the screen is a program ("Maze") for a small machine ("Walker"). Here is what it can ask and what it can tell,
-- each under a number of its own, and the three things that are too much work for it: the rules, the ear for the network's answer, and the ranking of all 361 points.
module Console where

import Clash.Prelude
import Conv3x3 (Pocket)
import Display (Scene (..))
import qualified Display
import Field (surely)
import qualified Field
import qualified Levels
import Levels (levels)
import Map (Page)
import Net (Pic (..), Row, points)
import qualified Net (Place)
import Pages (Wires, pages)
import Parts
import Screens (Paint (..), Told (..), nothing', untold)
import Umpire (Colour (..), Do (..), Line, Out3, Shown (..), judge, spot')
import Walker (Number, Port, walker)

type Point = Unsigned 9                                       -- 0 to 360, and 361 for none
none :: Point
none = natToNum @(19 * 19)

-- | One round over the board for each of the five moves the network likes best, 22 ticks a line. In the first one the points are counted too, and the computer's level makes its choice.
data Sweep = Sweep { line, col :: Unsigned 5, waits' :: Unsigned 2, point :: Point, blacks, whites, allowed :: Line, turn' :: Index 5, bestAt, bestNo, lastNo :: Point, bestV, lastV :: Value }
  deriving stock (Generic, Show) deriving anyclass NFDataX

data C = C
  { pictures :: Unsigned 8, fresh, ranked, refusal, forBlack :: Bool                                -- pictures so far; what the network and the rules have said since they were asked; the network speaks for Black
  , shown' :: Told, pair :: Unsigned 8, second :: Maybe (Point, (Field.Level, Field.Level)), level :: Levels.Level
  , sweep :: Maybe Sweep, five :: Vec 5 Point, passes :: Bool, ownB, ownW :: Point, rests :: (Bool, Number, Number) } deriving stock (Generic, Show) deriving anyclass NFDataX

-- | What the network has said about a point: how surely it is whose, is it as good as settled, is it more than nothing.
data Owner = Owner { sure :: Field.Level, settled, some' :: Bool } deriving stock (Generic, Show) deriving anyclass (NFDataX, BitPack)

data Hears = Hears { rules :: Shown, no, picture, over :: Bool, told :: Maybe (Port, Number, Number), likes, pass :: Value, owner :: Owner, weaker :: Maybe Point }

console :: C -> Hears -> (C, (Maybe Do, Paint))
console c h = (c'' { pictures = if picture h then pictures c + 1 else pictures c, fresh = over h || fresh c'' }, (ask, paint))
 where
  s = rules h
  -- 1. WHAT THE PROGRAM TELLS
  low x = truncateB (pack x); byte n x = unpack (truncateB (pack (x `shiftR` n))) :: Field.Level
  place x = unpack (low x) :: (Unsigned 5, Unsigned 5)
  flat p = nothing' { piece = p }; none' = Display.nothing'; sees f = c0 { shown' = f (shown' c) }
  c0 = c { second = Nothing, refusal = no h || refusal c, rests = (False, 0, 0) }
  (c', ask, paint') = case told h of
    Just (0, what', v) -> case low what' :: BitVector 3 of
      0 -> (c0 { refusal = no h }, Just (NewGame (unpack (low v))), nothing')
      1 -> (c0 { refusal = no h }, Just (Play (spot v)), nothing')
      2 -> (c0 { refusal = no h }, Just (Hurry (spot v)), nothing')
      3 -> (c0 { fresh = False, forBlack = toMove s == Black }, Just Show, nothing')
      _ -> (c0 { fresh = False, forBlack = toMove s == White }, Just ShowOther, nothing')
    Just (1, a, v) -> (c0, Nothing, flat none' { Display.puts = Just (place a, unpack (pack v)) })
    Just (2, a, _) -> (c0, Nothing, flat none' { Display.turn = Just (a /= 0) })
    Just (3, a, v) -> (sees (\t -> t { board = (board t) { you = place a, when = place v } }), Nothing, nothing')
    Just (4, a, _) -> (sees (\t -> t { board = (board t) { whiteYou = testBit a 0, thinking = testBit a 1 }, onMap = testBit a 2 }), Nothing, nothing')
    -- two points at once: the second one goes to the screen a tick later
    Just (5, a, v) -> (c0 { pair = pair c + 1, second = Just (unpack (pack (pair c, 1 :: Bit)), (byte 8 a, byte 8 v)) }, Nothing, flat none' { Display.lands = Just (unpack (pack (pair c, 0 :: Bit)), (byte 0 a, byte 0 v)) })
    Just (7, a, _) -> (c0 { pair = 0 }, Nothing, flat none' { Display.heard = Just (place a) })
    Just (8, a, _) -> (c0 { ranked = False, level = unpack (low a), sweep = Just start, five = repeat none }, Nothing, nothing')
    Just (9, a, v) -> (c0 { rests = (True, a, v) }, Nothing, nothing')
    -- a row of one of the two sides; a tile of the map, its first twenty bits and then the place and the last ten; and how the map is looked at
    Just (10, a, v) -> (c0, Nothing, flat none' { Display.cut = Just (unpack (low a), unpack (low v)) })
    Just (11, a, v) -> (c0, Nothing, nothing' { tile = Just (unpack (slice d19 d10 v), unpack (pack a ++# slice d9 d0 v)) })
    Just (12, a, v) -> (sees (\t -> t { view = unpack (slice d11 d0 v ++# slice d17 d0 a) }), Nothing, nothing')
    _              -> (c0, Nothing, nothing')
  spot v = let (l, k) = place v in if l == 31 then Nothing else Just (spot' (l, k))
  paint = case second c of { Just q -> paint' { piece = (piece paint') { Display.lands = Just q } }; Nothing -> paint' }

  -- 2. THE RANKING
  start = Sweep 0 0 0 0 0 0 0 0 none 0 0 0 0
  c'' = case sweep c of
    Nothing -> c'
    Just w
      | waits' w == 0 -> next w { waits' = 1 }
      | waits' w == 1 -> next w { waits' = 2, blacks = lineBlack s, whites = lineWhite s, allowed = lineAllowed s }
      | col w /= 18   -> count (next (seen w) { col = col w + 1, point = point w + 1 })
      | line w /= 18  -> count (next (seen w) { col = 0, waits' = 0, line = line w + 1, point = point w + 1 })
      | otherwise     -> let v = seen w; done = turn' w == 4 in count c' { five = replace (turn' w) (bestAt v) (five c'), ranked = done, passes = if turn' w == 0 then bestAt v == none || bestV v < pass h else passes c'
                                   , sweep = if done then Nothing else Just start { turn' = turn' w + 1, lastNo = bestNo v, lastV = bestV v } }
     where
      next v = c' { sweep = Just v }
      bit' v = testBit v (fromIntegral (col w)) :: Bool
      after = turn' w == 0 || likes h < lastV w || (likes h == lastV w && point w > lastNo w)
      seen v | bit' (allowed w) && after && (bestAt w == none || likes h > bestV w) = v { bestAt = point w, bestNo = point w, bestV = likes h }
             | otherwise = v
      -- a point with a stone on it always belongs to somebody, so there the side the network leans to is enough. An empty point can be nobody's
      count v | turn' w /= 0 = v
              | otherwise = let o = owner h; stone = bit' (blacks w) || bit' (whites w); his = sure o < 0; counts = if stone then some' o else settled o; one b = if b then 1 else 0
                                zero = waits' w == 2 && point w == 0; b' = if zero then 0 else ownB c; w' = if zero then 0 else ownW c in
                            v { ownB = b' + one (counts && his /= forBlack c), ownW = w' + one (counts && his == forBlack c) }

-- | The game without its network and its screen.
game
  :: forall dom. HiddenClockResetEnable dom
  => Signal dom (BitVector 16) -> Signal dom Bool -> Signal dom (Maybe Net.Place) -> Signal dom Bool -> Signal dom Bool -> Signal dom (BitVector 16) -> Signal dom (BitVector 16)
     -- the buttons; a new picture begins; what the network writes, and is it done; the screen has not shown the last page yet; what the two memory chips say
  -> ( Signal dom (Maybe Out3), Signal dom Bool, Signal dom Told, Signal dom Paint, Signal dom Wires, Signal dom (Bool, Number, Number) )
     -- the position, look now; the screen; the wires; how much is left to do
game buttons frame writes done showing wire wire' = (put, sent, shown' <$> c, paint, wires, rests <$> c)
 where
  c = register begin c'
  begin = C 0 False False False False untold 0 Nothing 1 Nothing (repeat none) False 0 0 (False, 0, 0)
  (c', does) = unbundle (console <$> c <*> hears)
  (ask, paint) = unbundle does
  hears = Hears <$> shown <*> refused' <*> frame <*> isRising False done <*> gives <*> likes' <*> passing <*> (choose <$> odd' <*> owners) <*> (Levels.at <$> choice)

  -- THE MACHINE, its memory chips, and what it can ask
  (toChip, asked, gives) = theWalker fromChip answer
  (fromChip, wires) = pages toChip wire wire'
  arg = truncateB . pack . snd <$> asked :: Signal dom (BitVector 9)
  answer = register 0 (says <$> asked <*> c <*> shown <*> bundle (buttons, showing, choice, sure') <*> bundle (owners, win, loss, lead))
  says (p, x) k s (b, busy, w, l) (o, v, q, z) = case p of
    0  -> number (pictures k)
    1  -> bits b
    2  -> bits (pack (refusal k, ready s))
    3  -> bits (pack (ranked k, fresh k))
    4  -> bits (lineBlack s)
    5  -> bits (lineWhite s)
    6  -> number (five k !! (unpack (truncateB (pack x)) :: Unsigned 3))
    7  -> number (maybe none id (Levels.at w))
    8  -> if passes k then 1 else 0
    9  -> number (if testBit x 0 then ownW k else ownB k)
    -- of two points how surely they are whose, as Black sees it: bit 8 says that the network speaks for White
    10 -> let turn'' u = pack (if testBit x 8 then complement (sure u) else sure u); (a, d) = o in resize (unpack (turn'' d ++# turn'' a) :: Signed 16)
    11 -> resize z
    12 -> let d = resize v - resize q :: Signed 17 in resize (if d > 511 then 511 else if d < -512 then -512 else d)
    13 -> resize l
    _  -> if busy then 1 else 0
  number u = unpack (resize (pack u)) :: Number
  bits u = unpack (resize u) :: Number

  -- THE RULES
  (shown, put, sent, refused') = theRules ask (lineOf <$> c <*> arg)
  lineOf k a = maybe (unpack (slice d4 d0 a)) line (sweep k)

  -- THE EAR: the network's answers, caught as it writes them to its last picture
  one' k = regMaybe 0 ((\w -> case w of { Just (T, b, r, v) | (b, r) == k -> Just v; _ -> Nothing }) <$> writes) :: Signal dom Value
  passing = one' (0, 0); win = one' (0, 3 * points); loss = one' (1, 3 * points); lead = one' (4, 3 * points)
  from f = (\w -> case w of { Just (T, 0, r, v) | r >= f && r < f + points -> Just (truncateB (r - f) :: Point, v); _ -> Nothing }) <$> writes
  likes' = ram (SNat @512) (pointOf <$> c') (from points)
  pointOf = maybe 0 point . sweep
  -- two points side by side, for the machine takes both at once
  owns   = register Nothing (from (2 * points))
  sureOf = register 0 ((\o a -> maybe (truncateB (snd a)) snd o) <$> owns <*> asked) :: Signal dom Value       -- the one table for "how surely" serves both of them
  sure'  = register 0 (surely <$> sureOf)
  heard' = register Nothing (register Nothing owns) 
  half b = ram (SNat @256) (pairOf <$> c' <*> arg) ((\o l -> case o of { Just (p, v) | testBit p 0 == b -> Just (truncateB (p `shiftR` 1) :: Unsigned 8, Owner l (v > 256 || v < -256) (v /= 0)); _ -> Nothing }) <$> heard' <*> sure')
  owners = bundle (half False, half True) :: Signal dom (Owner, Owner)
  pairOf k a = maybe (unpack (slice d7 d0 a)) (truncateB . (`shiftR` 1) . point) (sweep k)
  odd'   = register False ((`testBit` 0) . pointOf <$> c')
  choose o (a, b) = if o then b else a

  -- THE COMPUTER'S LEVEL listens to the first round, in which every allowed point goes by with its liking
  choice = levels (level <$> c) (starts <$> c) (offer <$> c <*> likes')
  starts k = case sweep k of { Just w -> turn' w == 0 && point w == 0 && waits' w == 0; _ -> False }
  offer k v = case sweep k of { Just w | waits' w == 2, turn' w == 0, testBit (allowed w) (fromIntegral (col w)) -> Just (point w, v); _ -> Nothing }

-- | The rules and the machine, each a module of its own in the Verilog.
theRules :: HiddenClockResetEnable dom => Signal dom (Maybe Do) -> Signal dom (Unsigned 5) -> (Signal dom Shown, Signal dom (Maybe Out3), Signal dom Bool, Signal dom Bool)
theRules ask l = let (shown, put, sent, refused', _) = judge ask l in (shown, put, sent, refused')
{-# OPAQUE theRules #-}
theWalker :: HiddenClockResetEnable dom => Signal dom (Maybe (BitVector 16)) -> Signal dom Number -> (Signal dom (Maybe (Page, Unsigned 9, Maybe (BitVector 16))), Signal dom (Port, Number), Signal dom (Maybe (Port, Number, Number)))
theWalker = walker
{-# OPAQUE theWalker #-}

topEntity
  :: Clock Pocket -> Reset Pocket -> Signal Pocket (BitVector 16) -> Signal Pocket Bool
  -> Signal Pocket Bool -> Signal Pocket (Index 6) -> Signal Pocket Row -> Signal Pocket Value -> Signal Pocket Bool -> Signal Pocket Bool -> Signal Pocket (BitVector 16) -> Signal Pocket (BitVector 16)
  -> Signal Pocket ((Bool, Index 6, Row, Value, Bool, Bool), Scene, (Bool, (Unsigned 5, Unsigned 5), BitVector 20), (Bool, Point, (Field.Level, Field.Level)), (Bool, (Unsigned 5, Unsigned 5)), (Bool, Bool)
                   , ((Bool, BitVector 11, Unsigned 2), (Bool, Unsigned 10, BitVector 30), (Bool, BitVector 30)), Wires, (Bool, Number, Number))
topEntity clk rst b f av ab ar ax d w q q2 = withClockResetEnable clk rst enableGen (told' (game b f ((\ok k r x -> if ok then Just (T, k, r, x) else Nothing) <$> av <*> ab <*> ar <*> ax) d w q q2))
 where
  told' (p, go, sc, o, wires, r) = (\p' g' s' o' w' r' -> let t = piece o' in (maybe (False, 0, 0, 0, False, g') (\(k, y, v, pic) -> (True, k, y, v, pic, g')) p', board s'
      , maybe (False, (0, 0), 0) (\(a, v) -> (True, a, pack v)) (Display.puts t), maybe (False, 0, (0, 0)) (\(a, v) -> (True, a, v)) (Display.lands t), maybe (False, (0, 0)) (True,) (Display.heard t), maybe (False, False) (True,) (Display.turn t)
      , (maybe (False, 0, 0) (\(a, v) -> (True, pack a, v)) (Display.cut t), maybe (False, 0, 0) (\(a, v) -> (True, a, pack v)) (tile o'), (onMap s', pack (view s'))), w', r')) <$> p <*> go <*> sc <*> o <*> wires <*> r
{-# ANN topEntity (Synthesize
  { t_name = "console"
  , t_inputs = [ PortName "clk", PortName "rst", PortName "buttons", PortName "frame", PortName "answer", PortName "answer_bank", PortName "answer_row", PortName "answer_value", PortName "look_done", PortName "showing", PortName "maze_dq_in", PortName "maze2_dq_in" ]
  , t_output = PortProduct "" [ PortProduct "" [ PortName "show", PortName "show_bank", PortName "show_row", PortName "show_value", PortName "show_picture", PortName "look" ]
                              , PortName "scene", PortProduct "" [ PortName "put", PortName "spot", PortName "place" ], PortProduct "" [ PortName "land", PortName "point", PortName "levels" ]
                              , PortProduct "" [ PortName "heard", PortName "source" ], PortProduct "" [ PortName "turn", PortName "with_page" ]
                              , PortProduct "" [ PortProduct "" [ PortName "cut", PortName "where", PortName "row" ], PortProduct "" [ PortName "lays", PortName "floor", PortName "tile" ], PortProduct "" [ PortName "on_map", PortName "view" ] ]
                              , PortProduct "maze" [ PortName "a", PortName "dq_out", PortName "dq_drive", PortName "adv", PortName "ce0", PortName "ce1", PortName "ce2", PortName "ce3", PortName "oe", PortName "we" ]
                              , PortProduct "" [ PortName "rests", PortName "open", PortName "still" ] ] }) #-}
{-# OPAQUE topEntity #-}

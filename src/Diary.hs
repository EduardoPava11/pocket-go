-- | THE SAVE as a circuit: a diary of the one game, a line of 8 bytes for every board of the maze. What stands in a line, and why nothing gets lost when the power goes, is written in
-- design/forks/save.js. This circuit has to match it word for word: tools/diary.mjs.
--
-- The lines lie in the Pocket's quick memory (src/Map.hs), twice, just as they lie on the card. The card takes them in pieces of 512 bytes: what has changed in the first copy, then in the second.
-- Everything here is done one thing after the other. So no line ever changes while the card takes the piece it stands in: that would be the one way to break it in both copies.
module Diary where

import Clash.Prelude hiding (at)
import Data.Maybe (isJust, isNothing)
import Conv3x3 (Pocket)
import Map (Board)
import qualified Map
import Parts (ram)

type Half  = BitVector 16
type Three = Vec 3 Half                          -- a line without its check
type Piece = Unsigned 9                          -- a copy, and which 64 of its lines

-- | The last line. It says where you stand, whose side you sit on, the levels, and the number of the game.
cover :: Board
cover = maxBound

data Ask
  = Open                                         -- switched on: what does the card hold?
  | Taken | Refused                              -- the maze has made the board of the line that was offered; or the rules do not allow it
  | Fresh                                        -- a new game: it gets the next number, and no line of the old one counts any more
  | Keep Board Three                             -- this line is new, or may have changed
  | Save                                         -- the button is done: what has changed goes to the card
  | Written                                      -- the card has the piece
  deriving stock (Generic, Show, Eq) deriving anyclass NFDataX

data Tell
  = Cover Three                                  -- there is a game. Its lines come next
  | Blank Bool                                   -- there is none that can be read. Did anything stand there? Then it is wiped by now: no line of an old game may count in the new one
  | Offer Board Three                            -- this line passed its check. Can its board be made?
  | Opened Board Board Board                     -- how many boards are back; how many lines came from the second copy; how many whole ones stand behind the end, where nothing leads any more
  | Give Piece                                   -- these 512 bytes go to the card now
  | Saved
  deriving stock (Generic, Show, Eq) deriving anyclass NFDataX

data Doing = Free | Wipe | Fetch | Sum | Judge | Offered | Match | Write | Done | Look | Given
  deriving stock (Generic, Show, Eq) deriving anyclass NFDataX

-- | Why a line is at hand: it is the cover; to be wiped; to see which copy is broken; to be offered; the first board, broken twice, begins again; to see what stands behind the end; the game wants it
-- kept.
data Why = TheCover | Clear | Scan | Take | Begin | Behind | Kept
  deriving stock (Generic, Show, Eq) deriving anyclass NFDataX

data D = D
  { doing :: Doing, why :: Why, at :: Board, copy, first :: Bit, second, whole, one, two, differs :: Bool
  , word :: Unsigned 2, step :: Unsigned 3, line :: Vec 4 Half, check, number :: Half, boards, mended, behind :: Board, piece :: Piece }
  deriving stock (Generic, Show) deriving anyclass NFDataX

start :: D
start = D { doing = Free, why = Kept, at = 0, copy = 0, first = 0, second = False, whole = False, one = False, two = False, differs = False
          , word = 0, step = 0, line = repeat 0, check = 0, number = 1, boards = 0, mended = 0, behind = 0, piece = 0 }

-- | The check: a sum of 16 bits (CRC-16, the high bit first), a word a tick.
summed :: Half -> Half -> Half
summed s w = foldl (\c b -> shiftL c 1 `xor` (if msb c /= b then 0x1021 else 0)) s (unpack w :: Vec 16 Bit)

type Want = Maybe (Unsigned 17, Maybe Half)      -- a place in the quick memory, and a word to write there. It is held until the memory has answered

data Does = Does { want :: Want, tell :: Maybe Tell, mark :: Maybe (Piece, Bool) } deriving stock (Generic, Show) deriving anyclass NFDataX

-- | One tick. Given: what the game asks, the quick memory's answer, and whether the piece at hand has changed.
tick :: D -> (Maybe Ask, Maybe Half, Bool) -> (D, Does)
tick t (ask, got, changed) = case doing t of
  Free -> case ask of
    Just Open       -> quiet t { doing = Wipe, piece = 0 }
    Just Fresh      -> quiet t { number = number t + 1 }
    Just (Keep b l) -> quiet t { doing = Sum, why = Kept, at = b, line = (if b == cover then replace (2 :: Index 3) (number t) l else l) :< 0, step = 0, check = maxBound }
    Just Save       -> quiet t { doing = Look, why = Kept, piece = 0 }
    _               -> quiet t
  Wipe              -> (if piece t == maxBound then fetch TheCover 0 cover t { boards = 0, mended = 0, behind = 0 } else t { piece = piece t + 1 }, none { mark = Just (piece t, False) })

  -- four words, then the sum over the game's number, the line's number, and three of the words
  Fetch             -> ( case got of { Nothing -> t; Just v -> t { line = replace (word t) v (line t), word = word t + 1, doing = if word t == 3 then Sum else Fetch, step = 0, check = maxBound } }
                       , none { want = here Nothing } )
  Sum               -> let c = summed (check t) $ case step t of { 0 -> if at t == cover then line t !! (2 :: Index 4) else number t; 1 -> resize (pack (at t)); n -> line t !! (n - 2) } in
                       quiet $ if step t < 4 then t { check = c, step = step t + 1 } else case why t of
                         Kept  -> matched t { line = replace (3 :: Index 4) c (line t) }
                         Begin -> matched t { line = replace (3 :: Index 4) c (line t) }
                         _     -> t { check = c, doing = Judge }
  Judge             -> case why t of
    TheCover
      | good        -> (scan 0 t { number = line t !! (2 :: Index 4) }, none { tell = Just (Cover three) })
      | copy t == 0 -> quiet (fetch TheCover 1 cover t)
      | otherwise   -> quiet (matched t { why = Clear, at = 0, line = repeat maxBound, number = 1 })
    Scan
      | copy t == 0 -> quiet (fetch Scan 1 (at t) t { whole = good })
      | ends        -> quiet (fetch Take order (at t .&. complement 63) t { first = order, second = False })
      | otherwise   -> quiet (fetch Scan 0 (at t + 1) t { one = one', two = two' })
    Take
      | good, sane  -> (t { doing = Offered }, none { tell = Just (Offer (at t) three) })
      | otherwise   -> quiet other
    _ -- behind the end
      | good        -> quiet t { doing = Match, copy = 1, word = 0 }
      | otherwise   -> quiet farther
  Offered           -> case ask of { Just Taken -> quiet (matched t); Just Refused -> quiet other; _ -> quiet t }

  -- the line at hand and the one in the memory, word by word, in both copies. Where they differ, it is written, and the card will get that piece
  Match             -> ( case got of { Nothing -> t; Just v | v == line t !! word t -> nextWord t | why t == Behind -> farther | otherwise -> t { doing = Write, differs = differs t || copy t == 0 || why t == Clear } }
                       , none { want = here Nothing } )
  Write             -> (if isJust got then nextWord t { doing = Match } else t, none { want = here (Just (line t !! word t)), mark = Just (bitCoerce (copy t, slice d13 d6 (at t)), True) })

  Done              -> (t { doing = Free }, none { tell = Just (Opened (boards t) (mended t) (behind t)) })

  -- the pieces that have changed, from the first to the last
  Look
    | changed       -> (t { doing = Given }, none { tell = Just (Give (piece t)), mark = Just (piece t, False) })
    | otherwise     -> nextPiece
  Given             -> if ask == Just Written then nextPiece else quiet t
 where
  none    = Does Nothing Nothing Nothing
  quiet s = (s, none)
  three   = init (line t)
  here w  = Just (Map.line (copy t) (at t) (word t), w)
  fetch w c b s = s { doing = Fetch, why = w, copy = c, at = b, word = 0 }
  scan b s      = fetch Scan 0 b s { one = False, two = False }
  matched s     = s { doing = Match, copy = 0, word = 0, differs = False }

  -- a line is good if its check is right, and if it is what it has to be: a line, or the cover of this kind of diary
  good | at t == cover = right && msb (head three) == 1 && slice d15 d13 (three !! (1 :: Index 3)) == 2
       | otherwise     = right && msb (head three) == 0 && msb (last three) == 0
  right = check t == last (line t)
  -- even with a right check no line gets through that names a board that is not there yet, a point that does not exist, or no hand
  sane | at t == 0 = spot == 511
       | otherwise = unpack (slice d13 d0 (head three)) < at t && spot <= 361 && slice d14 d13 (last three) /= 0
  spot = unpack (slice d8 d0 (three !! (1 :: Index 3))) :: Unsigned 9

  -- of every 64 lines, first the copy in which nothing is broken
  ends  = slice d5 d0 (at t) == maxBound || at t == cover - 1
  one'  = one t || (good && not (whole t))
  two'  = two t || (whole t && not good)
  order = if one' && not two' then 1 else 0 :: Bit

  -- this copy will not do: the other one. Neither: the first board begins again without a reading, and any other is the end
  other | not (second t) = fetch Take (complement (copy t)) (at t) t { second = True }
        | at t == 0      = t { doing = Sum, why = Begin, line = 0 :> 511 :> 4096 :> 0 :> Nil, step = 0, check = maxBound }
        | otherwise      = beyond t { boards = at t }
  farther  = beyond t
  beyond s = if at s + 1 == cover then s { doing = Done } else fetch Behind 0 (at s + 1) s
  nextWord s
    | word s /= 3   = s { word = word s + 1 }
    | copy s == 0   = s { copy = 1, word = 0 }
    | otherwise     = case why s of
        Kept   -> s { doing = Free }
        Clear  -> if at s == cover then s { doing = Look, piece = 0 } else (matched s { at = at s + 1 }) { differs = differs s }
        Behind -> beyond s { behind = behind s + 1 }
        w      -> onward s { mended = if w == Take && differs s then mended s + 1 else mended s }
  onward s
    | at s + 1 == cover              = s { doing = Done, boards = cover }
    | slice d5 d0 (at s) == maxBound = scan (at s + 1) s
    | otherwise                      = fetch Take (first s) (at s + 1) s { second = False }
  nextPiece = if piece t == maxBound then (t { doing = Free }, none { tell = Just (if why t == Clear then Blank (differs t) else Saved) }) else quiet t { doing = Look, piece = piece t + 1 }

-- | The wires to the quick chip (AS6C2016-55). A word takes 8 ticks of 13.5 ns, read or written, and all the while its address stands still. Reading: the chip has 6 ticks, 80 ns, to show the word;
-- it needs 55. Writing: the address stands for 2 ticks before the writing begins, the writing lasts 4, 54 ns, and address and word stay for one more. And our side drives the wires for the word only
-- from the third tick on, when the chip has let go of them.
data Wires = Wires { place :: Unsigned 17, writing, showing, driving :: Bool, out :: Half } deriving stock (Generic, Show) deriving anyclass NFDataX

chip :: HiddenClockResetEnable dom => Signal dom Want -> Signal dom Half -> (Signal dom (Maybe Half), Signal dom Wires)
chip wants wire = (answer <$> t <*> wants <*> register 0 wire, register (Wires 0 False False False 0) (wires <$> t <*> wants))
 where
  t = register (0 :: Index 8) ((\i w -> if isNothing w || i == 7 then 0 else i + 1) <$> t <*> wants)
  answer i w v = if i == 7 && isJust w then Just v else Nothing
  wires i w = case w of
    Nothing          -> Wires 0 False False False 0
    Just (p, Nothing) -> Wires p False (i < 7) False 0
    Just (p, Just v)  -> Wires p (i >= 2 && i < 6) False (i >= 2 && i < 7) v

-- | What the game asks, and the wires of the quick chip. Back: is there time for a question, what the diary tells, and the wires.
diary :: HiddenClockResetEnable dom => Signal dom (Maybe Ask) -> Signal dom Half -> (Signal dom Bool, Signal dom (Maybe Tell), Signal dom Wires)
diary ask wire = ((== Free) . doing <$> t, register Nothing (tell <$> does), wires)
 where
  (t', does)   = unbundle (tick <$> t <*> bundle (ask, got, changed))
  t            = register start t'
  changed      = ram d512 (piece <$> t') (mark <$> does)      -- which pieces have changed since the card got them
  (got, wires) = chip (want <$> does) wire

-- | For the tests, with plain numbers. A question: 1 Open, 2 Taken, 3 Refused, 4 Fresh, 5 Keep, 6 Save, 7 Written. What is told: 1 Cover, 2 Blank, 3 Offer, 4 Opened, 5 Give, 6 Saved.
topEntity :: Clock Pocket -> Reset Pocket -> Signal Pocket (Unsigned 3) -> Signal Pocket Board -> Signal Pocket (BitVector 48) -> Signal Pocket Half
          -> (Signal Pocket Bool, Signal Pocket (Unsigned 3, Board, BitVector 48), Signal Pocket (Unsigned 17, Bool, Bool, Bool, Half))
topEntity clk rst kind at' three wire = (free, plain <$> told, (\(Wires p w s d o) -> (p, w, s, d, o)) <$> wires)
 where
  (free, told, wires) = withClockResetEnable clk rst enableGen (diary (asked <$> kind <*> at' <*> three) wire)
  asked k b l = case k of { 0 -> Nothing; 1 -> Just Open; 2 -> Just Taken; 3 -> Just Refused; 4 -> Just Fresh; 5 -> Just (Keep b (unpack l)); 6 -> Just Save; _ -> Just Written }
  plain = \case
    Nothing             -> (0, 0, 0)
    Just (Cover l)      -> (1, 0, pack l)
    Just (Blank b)      -> (2, 0, resize (pack b))
    Just (Offer b l)    -> (3, b, pack l)
    Just (Opened b m l) -> (4, b, resize (pack (m, l)))
    Just (Give p)       -> (5, resize p, 0)
    Just Saved          -> (6, 0, 0)
{-# ANN topEntity (Synthesize { t_name = "diary", t_inputs = [ PortName "clk", PortName "rst", PortName "ask", PortName "board", PortName "three", PortName "wire_in" ]
  , t_output = PortProduct "" [ PortName "free", PortProduct "" [ PortName "told", PortName "line", PortName "words" ]
                              , PortProduct "" [ PortName "place", PortName "writing", PortName "showing", PortName "driving", PortName "wire_out" ] ] }) #-}
{-# OPAQUE topEntity #-}

-- | The game's own small machine. It walks through the tree of all boards that were tried, page by page in the Pocket's memory chip, and lays the maze out of it; it reads the buttons, gives the
-- rules their orders, and paints the board, the maze and the menu, place by place. What it does stands in "Maze", in the language of "Steps".
--
-- One step takes three ticks: the step comes out of its memory, its two registers come out of theirs, and then it is done. Whoever has to wait for something takes longer.
-- No multiplier: the network has them all.
module Walker (Number, Port, walker) where

import Clash.Prelude hiding (at)
import Clash.Prelude.ROM.Blob (MemBlob, memBlobTH, romBlob)
import qualified Prelude as P
import qualified Maze
import Map (Board)
import Parts (ram)

type Number = Signed 20
type Port   = Unsigned 5
type Place  = Unsigned 12                                       -- 4,096 steps

data Phase = Read | Take | Do | Late Late' (Unsigned 5) | Chip (Unsigned 5) | Asked (Unsigned 2) (Unsigned 5) deriving stock (Generic, Show, Eq) deriving anyclass NFDataX
data Late' = FromMemory | FromSteps deriving stock (Generic, Show, Eq) deriving anyclass NFDataX

data W = W { at, from :: Place, phase :: Phase, a, b :: Number, pile :: Vec 4 Place, next :: Unsigned 9 } deriving stock (Generic, Show) deriving anyclass NFDataX

-- | What it does to the rest of the world in a tick.
data Does = Does
  { toRegister :: Maybe (Unsigned 5, Number), toMemory :: Maybe (Unsigned 10, Number), looks :: Unsigned 10
  , toChip :: Maybe (Board, Unsigned 9, Maybe (BitVector 16)), gives :: Maybe (Port, Number, Number) } deriving stock (Generic, Show) deriving anyclass NFDataX

walker
  :: forall dom. HiddenClockResetEnable dom
  => Signal dom (Maybe (BitVector 16))                          -- the memory chip is done with what it was asked, and this is what it read
  -> Signal dom Number                                          -- the answer to the port and number that were asked: it has three ticks
  -> ( Signal dom (Maybe (Board, Unsigned 9, Maybe (BitVector 16)))      -- a word of a page: to read, or to write
     , Signal dom (Port, Number)                                -- what is asked
     , Signal dom (Maybe (Port, Number, Number)) )              -- what is given
walker chip answer = (register Nothing (toChip <$> does), asked, register Nothing (gives <$> does))
 where
  s = register (W 0 0 Read 0 0 (repeat 0) 0) s'
  (s', does) = unbundle (tick <$> s <*> bundle (now, bundle (left, right), memory, chip, answer))
  now    = romBlob program (from <$> s') :: Signal dom (BitVector 20)
  left   = ram (SNat @32) (fst . wants <$> now) (toRegister <$> does)
  right  = ram (SNat @32) (snd . wants <$> now) (toRegister <$> does)
  memory = ram (SNat @1024) (looks <$> does) (toMemory <$> does)
  asked  = regEn (0, 0) ((\x -> case phase x of { Do -> True; _ -> False }) <$> s) ((\x i -> (unpack (slice d4 d0 i), a x)) <$> s <*> now)

program :: MemBlob 4096 20
program = $(let n = P.length Maze.program in if n P.> 4096 then P.error ("the program has " P.++ P.show n P.++ " steps") else memBlobTH Nothing (P.map P.fromIntegral (P.take 4096 (Maze.program P.++ P.repeat 0)) :: [BitVector 20]))

-- | Which registers a step wants to see. Most name theirs where the first and second one stand; one that asks whether, or puts something somewhere, names it first of all.
wants :: BitVector 20 -> (Unsigned 5, Unsigned 5)
wants i = (if op >= 16 && op < 20 || op == 9 || op == 27 then d else unpack (slice d9 d5 i), if op == 11 || op == 13 || op == 15 || op == 27 then d else unpack (slice d4 d0 i))
 where op = unpack (slice d19 d15 i) :: Unsigned 5; d = unpack (slice d14 d10 i)

tick :: W -> (BitVector 20, (Number, Number), Number, Maybe (BitVector 16), Number) -> (W, Does)
tick w (i, (l, r), memory, chip, answer) = case phase w of
  Read       -> (w { phase = Take }, none)
  Take       -> (w { phase = Do, a = l, b = r }, none)
  Do         -> act
  Late f d   -> (on w, none { toRegister = Just (d, case f of { FromMemory -> memory; FromSteps -> unpack i }) })
  Chip d     -> case chip of { Nothing -> (w, none); Just v -> (on w, none { toRegister = if d == 0 then Nothing else Just (d, resize (unpack v :: Signed 16)) }) }
  Asked 0 d  -> (on w, none { toRegister = Just (d, answer) })
  Asked n d  -> (w { phase = Asked (n - 1) d }, none)
 where
  none = Does Nothing Nothing 0 Nothing Nothing
  op = unpack (slice d19 d15 i) :: Unsigned 5; d' = unpack (slice d14 d10 i) :: Unsigned 5; small = unpack (slice d4 d0 i) :: Unsigned 5; ten = slice d9 d0 i
  after = at w + 1
  to p x = x { at = p, from = p, phase = Read }
  on = to after
  put v = (on w, none { toRegister = Just (d', v) })
  jumps c = (to (if c then after + bitCoerce (resize (unpack ten :: Signed 10) :: Signed 12) else after) w, none)
  page = truncateB (bitCoerce (a w) :: Unsigned 20) :: Board
  half = truncateB (pack (b w)) :: BitVector 16
  here = truncateB (bitCoerce (a w) :: Unsigned 20) + resize small :: Unsigned 10
  act = case op of
    0  -> put (a w + b w)
    1  -> put (a w - b w)
    2  -> put (a w .&. b w)
    3  -> put (a w .|. b w)
    4  -> put (a w + resize (unpack (pack small) :: Signed 5))
    5  -> put (a w .&. bitCoerce (resize small :: Unsigned 20))
    6  -> put (a w `shiftL` fromIntegral small)
    7  -> put (a w `shiftR` fromIntegral small)
    8  -> put (resize (unpack ten :: Signed 10))
    9  -> put (unpack (slice d9 d0 (a w) ++# ten))
    10 -> (w { phase = Chip d' }, none { toChip = Just (page, resize small, Nothing) })
    11 -> (w { phase = Chip 0 }, none { toChip = Just (page, resize small, Just half) })
    12 -> (w { phase = Chip d', next = next w + 1 }, none { toChip = Just (page, next w, Nothing) })
    13 -> (w { phase = Chip 0, next = next w + 1 }, none { toChip = Just (page, next w, Just half) })
    14 -> (w { phase = Late FromMemory d' }, none { looks = here })
    15 -> (on w, none { toMemory = Just (here, b w) })
    16 -> jumps (a w == 0)
    17 -> jumps (a w /= 0)
    18 -> jumps (a w < 0)
    19 -> jumps (a w >= 0)
    20 -> (to (unpack (slice d11 d0 i)) w, none)
    21 -> (to (unpack (slice d11 d0 i)) w { pile = after +>> pile w }, none)
    22 -> (to (head (pile w)) w { pile = pile w <<+ 0 }, none)
    23 -> (on w { next = if d' == 31 then truncateB (bitCoerce (a w) :: Unsigned 20) else next w }, none { gives = Just (d', a w, b w) })
    24 -> (w { phase = Asked 3 d' }, none)
    25 -> (w { phase = Late FromSteps d', from = truncateB (bitCoerce (a w) :: Unsigned 20) }, none)
    26 -> (w { phase = Late FromMemory d' }, none { looks = unpack ten })
    27 -> (on w, none { toMemory = Just (unpack ten, b w) })
    _  -> (w, none)

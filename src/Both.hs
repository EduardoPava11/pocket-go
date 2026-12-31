{-# LANGUAGE MultiWayIf #-}
-- | The rules of Go and KataGo's network in one circuit, side by side, for the board in "Board".
--
-- The rules hand the network 22 pictures and 19 numbers. From then on they are free: while the network looks at that board,
-- the rules play on, read ladders and have the next board ready. A Show that comes too early waits for the look to end.
-- When a look ends, the network's favourite among the moves the rules allowed on THAT board is picked.
module Both where

import Clash.Prelude
import Board
import Conv3x3 (Pocket, Points)
import Net hiding (topEntity, next)
import Parts
import Pictures (Order, Pair)
import Umpire hiding (topEntity, Row, start, both)

-- | Going through the 361 answers: the point, its line and column, the best so far (Nothing: pass) and how much the network likes it.
data Pick = Pick { spot :: Index (Points + 1), inLine :: Unsigned 5, inCol :: Unsigned 5, best :: Maybe Place', liked :: Value, going, picked' :: Bool }
  deriving stock (Generic, Show) deriving anyclass NFDataX

type Policy = Unsigned (CLog 2 Points)

both
  :: forall dom. HiddenClockResetEnable dom
  => Signal dom (Maybe Do) -> Signal dom Y -> Memory dom
  -> ( Asks dom, Signal dom Shown, Signal dom Bool, Signal dom Bool, Signal dom Bool   -- pull; the board; the rules are free; refused; the network looks
     , Signal dom (Maybe Net.Place), Signal dom Bool, Signal dom (Maybe Place'), Signal dom Bool )   -- its numbers; the look is over; the move it picks; the rules had to wait
both ask peek memory = (pull, board', (\b w -> ready b && not w) <$> board' <*> waiting, no, looking, writes, picked' <$> pick, best <$> pick, waiting)
 where
  -- the rules
  (board', put, sent, no, free') = judge order peek
  order = (\a w l -> if w then (if l then Nothing else Just Show) else case a of { Just Show | l -> Nothing; _ -> a }) <$> ask <*> waiting <*> looking
  waiting = register False ((\a w l -> l && (w || isShow a)) <$> ask <*> waiting <*> looking)
  isShow a = case a of { Just Show -> True; _ -> False }
  -- the network
  (pull, writes, done) = net (register False (register False sent)) (fmap toPlace <$> put) memory
  toPlace (b, r, v, isPicture) = (if isPicture then M else V, b, r, v)
  looking = register False ((\l o p -> if l then not (picked' p) else isShow o) <$> looking <*> order <*> pick)
  -- the pick
  allowedThen = asyncRam (SNat @32) (inLine <$> pick) free' :: Signal dom Line
  passing = regMaybe 0 ((\w -> case w of { Just (T, 0, 0, v) -> Just v; _ -> Nothing }) <$> writes) :: Signal dom Value
  policy  = ram (SNat @Points) (policyAt . spot <$> pick') ((\w -> case w of
              { Just (T, 0, r, v) | r >= points && r < 2 * points -> Just (truncateB (r - points), v); _ -> Nothing }) <$> writes) :: Signal dom Value
  policyAt i = truncateB (bitCoerce i :: Unsigned (CLog 2 (Points + 1))) :: Policy
  pick  = register (Pick 0 0 0 Nothing 0 False False) pick'
  pick' = (\p d a w v -> if
    | going p, spot p == maxBound -> p { going = False, picked' = True, spot = 0 }
    | going p -> let end = inCol p == natToNum @(Side - 1); on = p { spot = spot p + 1, inLine = if end then inLine p + 1 else inLine p, inCol = if end then 0 else inCol p + 1 }
                 in if testBit a (fromIntegral (inCol p)) && (v > liked p || best p == Nothing && v == liked p) then on { best = Just (inLine p, inCol p), liked = v } else on
    | d         -> Pick 0 0 0 Nothing w True False
    | otherwise -> p { picked' = False }) <$> pick <*> isRising True done <*> allowedThen <*> passing <*> policy

topEntity
  :: Clock Pocket -> Reset Pocket -> Signal Pocket (Unsigned 2) -> Signal Pocket Bool -> Signal Pocket (Unsigned 5) -> Signal Pocket (Unsigned 5) -> Signal Pocket Y
  -> Signal Pocket Bool -> Signal Pocket Word48 -> Signal Pocket Bool -> Signal Pocket Bool -> Signal Pocket Pair
  -> Signal Pocket ((Bool, Order), (Bool, Bool, Bool, Bool, Bool), (Bool, Line, Line, Line, Line), (Bool, Pic, Index 6, Net.Row, Value), (Bool, Bool, Unsigned 5, Unsigned 5))
topEntity clk rst what pass l c peek tv t fu bv b0 = withClockResetEnable clk rst enableGen
  (told (both (command <$> what <*> pass <*> l <*> c) peek (Memory (some <$> tv <*> t) fu (some <$> bv <*> b0))))
 where
  some ok x = if ok then Just x else Nothing
  told ((u, o), b, r, n, k, w, e, m, h) = (\u' b' r' n' k' w' e' m' h' o' ->
    (maybe (False, 0) (True,) o', (u', r', n', k', h'), (toMove b' == White, lineBlack b', lineWhite b', lineAllowed b', lineKo b')
    , maybe (False, X, 0, 0, 0) (\(p, q, y', v) -> (True, p, q, y', v)) w', maybe (e', True, 0, 0) (\(i, j) -> (e', False, i, j)) m')) <$> u <*> b <*> r <*> n <*> k <*> w <*> e <*> m <*> h <*> o
  command w q a b = case w of { 1 -> Just (NewGame 0); 2 -> Just (Play (if q then Nothing else Just (spot' (a, b)))); 3 -> Just Show; _ -> Nothing }
{-# ANN topEntity (Synthesize
  { t_name = "both"
  , t_inputs = [ PortName "clk", PortName "rst", PortName "what", PortName "pass", PortName "to_line", PortName "to_col", PortName "peek", PortName "tape_valid", PortName "tape", PortName "order_full", PortName "back_valid", PortName "back" ]
  , t_output = PortProduct "" [ PortProduct "" [ PortName "order_valid", PortName "order" ], PortProduct "" [ PortName "pull", PortName "ready", PortName "refused", PortName "looking", PortName "waiting" ]
                              , PortProduct "" [ PortName "white_next", PortName "black", PortName "white", PortName "allowed", PortName "ko" ]
                              , PortProduct "" [ PortName "write_valid", PortName "write_pic", PortName "write_bank", PortName "write_row", PortName "write_value" ]
                              , PortProduct "" [ PortName "picked", PortName "pick_pass", PortName "pick_line", PortName "pick_col" ] ] }) #-}
{-# OPAQUE topEntity #-}

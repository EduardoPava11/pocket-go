{-# OPTIONS_GHC -Wno-incomplete-uni-patterns #-}       -- a list that is too long or too short ends the making of the circuit
-- | THE GAME, AS A MAZE: the program of the small machine ("Walker"), in the language of "Steps".
--
-- The tree of all boards that were tried lies in the Pocket's memory chip, a page for each ("Map"). A maze is a tree on a grid, so it is laid on the 19 x 19 points of the board:
--
--   A try is a row, from the empty board on the left to where it ended. The boards on it are a corridor, a line of the grid; where nobody went there is no line, and that is a wall.
--   Where tries part there is a fork. The first one goes straight on, the others go down from it. The way you are on is one straight row.
--   Every try ends in a stone: whose it is says who leads there, its number by how many points. These stones shine along the corridors, as stones do on the board.
--   A try that your side has won leaves the maze through its wall on the right.
--   A door is the last board on a lost way where it was your turn and you still had a chance: one in four, or what you had when the game began. Behind it the way out can still lie.
--
-- The computer's answers are the walls: on the same board it always gives the same one. So the tries form a maze, and the way out is a way to beat it.
--
-- The model that all of this is held to, word for word, is design/forks/cells.js, and for the buttons design/forks/pocket.js.
module Maze (program, listing) where

import Prelude hiding (last)
import qualified Map
import Steps

program :: [Int]
program = steps game
listing :: [(Int, String)]
listing = places game

-- THE PAGES
word :: Map.Word -> E -> E
word w b = Page b (fromIntegral (Map.wordIn w))
move, up, beside, on, deep, lead, other, best, chance, try, above, last, need, least, hope, door, left, right, lastTry :: E -> E
move = word Map.Move; up = word Map.Up; beside = word Map.Beside; on = word Map.On; deep = word Map.Deep; lead = word Map.Lead; other = word Map.Other; best = word Map.Best; chance = word Map.Chance
try = word Map.Try; above = word Map.Above; last = word Map.End; need = word Map.Need; least = word Map.Least; hope = word Map.Hope; door = word Map.Door; left = word Map.From; right = word Map.To; lastTry = word Map.LastTry
idea :: Int -> E -> E
idea k = word (Map.Idea (fromIntegral k))

-- the first word of a page: the point, and above it whose stone it is, which of its lands are known, and whose hand laid it
pass, start :: Int
pass = 361; start = 511
white, readOnce, readBoth, yours, its, unknown, boards, longest :: E
white = 512; readOnce = 1024; readBoth = 2048; yours = 4096; its = 8192
unknown = -32768; boards = 16383; longest = 510
-- | Leads never go beyond 4,095 tenths of a point; only what nobody knows does.
known :: E -> C
known l = no (((l .>> 14) + 2) ==. 0)
-- | Who moves on a board: 1 Black, 2 White.
next :: E -> E
next b = 2 - ((move b .>> 9) .& 1)

-- OUR MEMORY: the line from the start through your board to its end, the picture that is painted, and what the game has to remember
line, cell :: E -> E
line = Mem
cell = Mem
picture :: Int
picture = 512
count, at, end, you, level, open', given, view, menu, pick, hand, stand, asking, askedFor, ranked, looks, frames, old, holds, spent, still, flash, stale, dirty, moved, fire, dx, dy, cameAt, cameEnd, you', level', given' :: E
tries, deepest, wide, chanceAtStart, hereCol, herePath, mineRow, mineCol, leftmost, topmost, whenRow, heard :: E
[ count, at, end, you, level, open', given, view, menu, pick, hand, stand, asking, askedFor, ranked, looks, frames, old, holds, spent, still, flash, stale, dirty, moved, fire, dx, dy, cameAt, cameEnd, you', level', given'
  , tries, deepest, wide, chanceAtStart, hereCol, herePath, mineRow, mineCol, leftmost, topmost, whenRow, heard ] = map Var [960 .. 1004]

-- A PLACE OF THE SCREEN ("Display")
goLeft, goRight, goUp, goDown, across, along, fog, star, ring, small, see, faint, letter, even' :: E
goLeft = 8; goRight = 4; goUp = 2; goDown = 1; across = 32; along = 16
star = 64; fog = 128; ring = N (176 * 64); small = N (160 * 64); see = N 0x4000; faint = N 0x8000; letter = N 0x30000; even' = N 0x80000

-- THE OUTSIDE ("Console")
frame, buttons, rules, answers, blackLine, whiteLine, liked, chosen, passes, counted, owners, itsLead, odds, surely, showing :: E -> E
[frame, buttons, rules, answers, blackLine, whiteLine, liked, chosen, passes, counted, owners, itsLead, odds, surely, showing] = map Ask [0 .. 14]
order, paint, turn, corners, who, landPair, landAt, hears, rank, rests, from' :: E -> E -> Code ()
[order, paint, turn, corners, who, landPair, landAt, hears, rank, rests] = map give [0 .. 9]
from' = give 31

-- | The line of a point: 27/512 is a nineteenth, for every one of the 361.
rowOf :: E -> E
rowOf p = ((p .<< 5) - (p .<< 2) - p) .>> 9

smaller, larger :: E -> E -> Code ()
smaller x m = when' (x >. m) (x =: m)
larger x m = when' (x <. m) (x =: m)

game :: Code ()
game = do
  begin <- label
  go begin
  -- words of the menu, three letters in a step: 0 to 9, A to Z, 62 a gap, 63 the end
  let text s = do { l <- label; mark l; mapM_ word' (three (map code s ++ [63])); pure (At l) }
      three c = case c of { [] -> []; _ -> let (a, b) = splitAt 3 c in sum (zipWith (\n k -> n * 64 ^ (k :: Int)) (take 3 (a ++ repeat 63)) [0 ..]) : three b }
      code c | c >= '0' && c <= '9' = fromEnum c - 48 | c >= 'A' && c <= 'Z' = fromEnum c - 55 | otherwise = 62
  [tContinue, tPlay, tBlack, tWhite, tPass, tNew, tBoards, tTries, tTry, tYou, tLevel, tHandicap, tStart, tOld]
    <- mapM text ["CONTINUE", "PLAY ", "BLACK", "WHITE", "PASS", "NEW GAME", " BOARDS", " TRIES", " TRY", "YOU", "LEVEL", "HANDICAP", "START", "THE OLD GAME GOES"]
  tens <- label; mark tens; mapM_ word' [10000, 1000, 100, 10, 1]

  ------------------------------------------------------------------------------------------ THE SMALLEST PARTS
  -- a times b, in c parts, to the nearest: the only place where anything is multiplied. a has ten bits
  share <- part "share" 0 3 $ \[a, b, c] -> do
    q <- new 0; s <- new 0; i <- new 10
    a =: a .<< 10
    while (i /=. 0) $ do
      q =: q + q; s =: s + s; when' (a <. 0) (s =: s + b); a =: a + a
      while (s >=. c) $ do { s =: s - c; q =: q + 1 }
      i =: i - 1
    when' (s + (c .>> 1) >=. c) (q =: q + 1)
    back q
  -- tenths of a point as a number on a stone, tens and ones. One point more or less means nothing: there is no number 1
  number <- part "number" 0 1 $ \[p] -> do
    t <- new 0
    when' (p <. 0) (p =: 0 - p)
    p =: p + 5
    when' (p >=. 1000) (p =: 995)
    when' (p <. 20) (back 0)
    while (p >=. 100) $ do { p =: p - 100; t =: t + 16 }
    while (p >=. 10) $ do { p =: p - 10; t =: t + 1 }
    back t
  -- where a lead stands on the ruler at the right: the middle is an even game, up is Black's. The lines stand for 0, 3, 7, 12, 18, 25, 33, 42, 52 and 63 points
  ruler <- part "ruler" 0 1 $ \[l] -> do
    k <- new 0; t <- new 14; d <- new 35; a <- new l
    when' (a <. 0) (a =: 0 - a)
    while (a >=. t &&. k <. 9) $ do { k =: k + 1; t =: t + d; d =: d + 10 }
    when' (l >. 0) (back (9 - k))
    back (k + 9)
  -- the branches of a board stand in a ring, in the order in which they were tried; the board knows the one that was taken last. This finds the last one that was tried; after it comes the first
  lastWay <- part "lastWay" 0 1 $ \[b] -> do
    k <- new (on b); when' (k ==. 0) (back 0)
    n <- new (beside k); while (n >. k) $ do { k =: n; n =: beside k }
    back k
  -- the branch with this stone, or nothing
  wayTo <- part "wayTo" 0 2 $ \[b, m] -> do
    k <- new (on b); f <- new k
    loop $ \_ out -> do { when' (k ==. 0) out; when' ((move k .& N 511) ==. m) (back k); k =: beside k; when' (k ==. f) out }
    back 0
  -- the answer that the computer has given on this board before: the one taken last, or the newest
  answer <- part "answer" 0 1 $ \[b] -> do
    k <- new (on b); f <- new k; a <- new 0
    loop $ \_ out -> do
      when' (k ==. 0) out
      when' ((move k .& its) /=. 0) $ do { when' (k ==. f) (back k); larger a k }
      k =: beside k; when' (k ==. f) out
    back a
  -- the line from here on, always along the branch taken last
  lay <- part "lay" 0 2 $ \[k, b] -> do { while (b /=. 0) $ do { k =: k + 1; line k =: b; b =: on b }; end =: k }
  -- two passes, one after the other
  over <- part "over" 0 1 $ \[b] -> do
    u <- new (up b)
    when' (b /=. 0 &&. u /=. 0 &&. (move b .& N 511) ==. N pass &&. (move u .& N 511) ==. N pass) (back 1)
    back 0
  -- a point of the picture, and of the screen: 32 for every line
  cellOf <- part "cellOf" 0 1 $ \[p] -> back (p + (rowOf p .<< 1) + N (picture + 1))
  placeOf <- part "placeOf" 0 1 $ \[p] -> do { r <- new (rowOf p); back (p + (r .<< 3) + (r .<< 2) + r) }
  -- something on a point of the maze, if it is in the window; and if b is a board: whose chance shines there
  put <- part "put" 0 4 $ \[x, y, w, b] -> do
    x =: x - leftmost; y =: y - topmost
    when' (x <. 0 ||. x >. 18 ||. y <. 0 ||. y >. 18) (back 0)
    x =: x + (y .<< 4) + (y .<< 1) + y
    when' (b >=. 0) $ do { l <- new 0; when' (known (lead b)) (l =: chance b); landAt x l }
    x =: x + (y .<< 1) + N (picture + 1)
    y =: cell x; when' (y ==. fog) (y =: 0); cell x =: (y .| w)
  -- a word, or a number, from a place of the picture on
  say <- part "say" 0 3 $ \[q, a, v] -> do
    w <- reg; c <- reg; n <- reg
    loop $ \_ _ -> do
      w =: Rom a; a =: a + 1; n =: 3
      while (n /=. 0) $ do { c =: w .& N 63; when' (c ==. N 63) (back q); when' (c /=. N 62) (cell q =: v + (c .<< 6)); q =: q + 1; w =: w .>> 6; n =: n - 1 }
  sayNumber <- part "sayNumber" 0 3 $ \[q, n, v] -> do
    t <- new (At tens); d <- reg; c <- reg; f <- new 0
    loop $ \_ _ -> do
      d =: Rom t; t =: t + 1; c =: 0
      while (n >=. d) $ do { n =: n - d; c =: c + 1; f =: 1 }
      when' (f /=. 0 ||. d ==. 1) $ do { cell q =: v + (c .<< 6); q =: q + 1 }
      when' (d ==. 1) (back q)
  -- the corners go to where the line goes on; at its end they stay on the newest stone
  rest <- part "rest" 0 0 $ \[] -> do
    k <- new at; when' (k <. end) (k =: k + 1); k =: move (line k) .& N 511
    when' (k <. N pass) (hand =: k)
    still =: 0; dirty =: 1

  ------------------------------------------------------------------------------------------ THE TREE
  -- an order to the rules, and has the stone been refused. A move is a point of the board, or a pass
  tell <- part "tell" 0 2 $ \[what, p] -> do
    let wait = while ((rules 0 .& 1) ==. 0) (pure ())
    when' (what ==. 1 ||. what ==. 2) $ ifElse (p ==. N pass) (p =: 992) $ do { r <- new (rowOf p); p =: p + (r .<< 3) + (r .<< 2) + r }
    wait; order what p; wait; back (rules 0 .& 2)
  -- the rules go to the board you stand on: along the line, from where they are if that lies on it, else from the start. While more than three stones are missing, in a hurry
  catch <- part "catch" 1 0 $ \[] -> do
    h <- new (line at); k <- new 0; m <- reg; when' (stand ==. h) (back 0)
    block $ \found -> do
      when' (stand >=. 0) $ do { k =: deep stand; when' (k <. at) (when' (line k ==. stand) found) }
      k =: 0; run (tell [0, given])
    while (k <. at) $ do
      m =: 1; when' (at - k >. 3) (m =: 2); k =: k + 1
      run (tell [m, move (line k) .& N 511])
    stand =: h
  -- a stone that was laid here before: along that branch
  follow <- part "follow" 1 2 $ \[m, whose] -> do
    h <- new (line at); w <- new (wayTo [h, m]); when' (w ==. 0) (back 0)
    when' (on h /=. w) (on h =: w)
    run (lay [at, w]); at =: at + 1; move w =: (move w .| whose); back w
  -- a new board, on the next free page
  grow <- part "grow" 1 2 $ \[m, whose] -> do
    h <- new (line at); b <- new count; l <- new (lastWay [h])
    count =: b + 1; move b =: m + white - (move h .& white) + whose; up b =: h; on b =: 0; deep b =: at + 1
    lead b =: unknown; other b =: unknown; best b =: unknown
    ifElse (l ==. 0) (beside b =: b) (do { beside b =: beside l; beside l =: b })
    on h =: b; at =: at + 1; line at =: b; end =: at; stale =: 1; back b
  -- to any board: every board on the way to it learns which branch leads there
  goto <- part "goto" 1 1 $ \[b] -> do
    k <- new b; u <- reg
    while (k /=. 0) $ do { u =: up k; when' (on u /=. k) (on u =: k); k =: u }
    run (lay [0, on 0]); at =: deep b
  -- the best that is known from a board on: the one who moves there takes the best for himself. If that changes, it may change for the board before too, and so on up
  climb <- part "climb" 1 1 $ \[b] -> loop $ \_ _ -> do
    v <- new (lead b); f <- new (on b); k <- new f; w <- reg
    loop $ \_ out -> do
      when' (k ==. 0) out
      w =: best k
      when' (known w) $ ifElse (known v) (ifElse (next b ==. 1) (larger v w) (smaller v w)) (v =: w)
      k =: beside k; when' (k ==. f) out
    when' (v ==. best b) (back 0)
    best b =: v; when' (b ==. 0) (back 0); b =: up b
  -- has your side won on this board; and is every stone on the way to it from the right hand: yours for your side, the computer's for the other
  won <- part "won" 1 1 $ \[b] -> do
    when' (over [b] ==. 0) (back 0)
    l <- new (lead b); when' (no (known l)) (back 0)
    when' (you ==. 2) (l =: 0 - l); when' (l >. 0) (back 1); back 0
  alone <- part "alone" 1 1 $ \[b] -> do
    while (b /=. 0) $ do { h <- new yours; when' (next b ==. you) (h =: its); when' ((move b .& h) ==. 0) (back 0); b =: up b }
    back 1
  -- is there still a chance on this board, seen from your side
  open <- part "open" 1 1 $ \[b] -> do
    when' (no (known (lead b))) (back 0)
    c <- new (chance b); when' (you ==. 2) (c =: 0 - c); when' (c <. chanceAtStart) (back 0); back 1
  -- so many points more could be had on this board than any stone has brought that was tried
  hidden <- part "hidden" 1 1 $ \[b] -> do
    v <- new (best b); f <- new (on b); k <- new f; m <- new 0; t <- new unknown
    when' (next b ==. 2) (m =: 1)
    when' (k ==. 0 ||. no (known v)) (back 0)
    loop $ \_ out -> do
      w <- new (best k); when' (known w) $ do { when' (m /=. 0) (w =: 0 - w); larger t w }
      k =: beside k; when' (k ==. f) out
    when' (no (known t)) (back 0)
    when' (m /=. 0) (v =: 0 - v); v =: v - t; when' (v <. 0) (back 0); back (number [v])

  ------------------------------------------------------------------------------------------ THE MAZE IS LAID OUT
  -- every way of the maze has its first board, and what is known of it stands on that board's page. First once through all of them: how many tries are there, how long is the longest, how many
  -- columns does a way need at least for everything that forks off behind it, and where are the doors
  survey <- part "survey" 2 0 $ \[] -> do
    p <- new 0; f <- new 0; b <- reg; k <- reg; h <- reg
    tries =: 0; deepest =: 18; chanceAtStart =: -64
    when' (known (lead 0)) $ do { h =: chance 0; when' (you ==. 2) (h =: 0 - h); when' (h <. chanceAtStart) (chanceAtStart =: h) }
    loop $ \enter leave -> do
      try p =: tries; above p =: f; need p =: 0; hope p =: 0; door p =: -1; least p =: 1
      b =: p; k =: on b
      while (k /=. 0 &&. beside k ==. k) $ do { b =: k; k =: on b }
      last p =: b
      when' (k /=. 0) $ do { f =: p; p =: beside (lastWay [b]); enter }
      tries =: tries + 1; k =: deep b; when' (k >. deepest) (deepest =: k)
      -- back again, and what it was worth
      loop $ \more _ -> do
        b =: last p; h =: hope p
        block $ \done -> do
          when' (on b ==. 0) $ do
            need p =: 1 - won [b]
            ifElse (known (lead b)) (h =: open [b]) (h =: 1)
            when' (b ==. p) done
            b =: up b
          while (h ==. 0) $ do
            ifElse (next b ==. you &&. open [b] /=. 0) (do { door p =: b; h =: 1 }) (do { when' (b ==. p) done; b =: up b })
        when' (door p >=. 0 &&. on (last p) ==. 0 &&. p /=. 0) (least p =: 2)
        lastTry p =: tries - 1
        when' (p ==. 0) leave
        f =: above p; k =: need p + least p; when' (k >. need f) (need f =: k)
        when' (h /=. 0) (hope f =: 1)
        k =: beside p; when' (k >. p) $ do { p =: k; enter }
        p =: f; more
    wide =: need 0; when' (wide <. 18) (wide =: 18)
    stale =: 0
  -- from which column to which a way goes
  spread <- part "spread" 1 2 $ \[p, x] -> do
    left p =: x; n <- new (need p)
    when' (n ==. 0) $ do { right p =: wide; back 0 }
    v <- new (share [deep (last p), wide, deepest]); smaller v (wide - n); x =: x + least p - 1; larger v x; right p =: v
  -- the column of a step on a way, and which step stands in a column
  column <- part "column" 1 2 $ \[p, k] -> do
    a <- new (deep (last p) - deep p); when' (a ==. 0) (back (left p))
    back (left p + share [k - deep p, right p - left p, a])
  stepAt <- part "stepAt" 1 2 $ \[p, x] -> do
    a <- new (deep (last p) - deep p); w <- new (right p - left p)
    when' (w /=. 0) (a =: share [x - left p, a, w])
    back (deep p + a)
  let tryRow i = do { r <- new 9; when' (tries >=. 2) (ifElse (tries >. 19) (r =: i) (r =: share [i, 18, tries - 1])); pure r }
  -- the row of a way: its own, or, if it is on the way you are on, yours
  rowOfWay <- part "rowOfWay" 1 1 $ \[p] -> do
    d <- new (deep p); when' (d <=. end) (when' (line d ==. p) (back mineRow))
    r <- tryRow (try p); back r
  -- the ways along your line: the column you are in, and the row and the column where it ends
  chain <- part "chain" 2 0 $ \[] -> do
    p <- new 0; x <- new 0; b <- reg
    loop $ \_ out -> do
      run (spread [p, x]); b =: deep (last p)
      when' (at >=. deep p &&. at <=. b) $ do { herePath =: p; hereCol =: column [p, at] }
      when' (b >=. end) $ do { r <- tryRow (try p); mineRow =: r; mineCol =: right p; out }
      x =: right p + 1; p =: on (last p)
  -- the way of your line that goes through a column
  wayAt <- part "wayAt" 0 1 $ \[x] -> do { p <- new 0; while (right p <. x) (p =: on (last p)); back p }

  ------------------------------------------------------------------------------------------ THE PAINTING
  show' <- part "show" 0 0 $ \[] -> do
    q <- new (N picture); r <- new 0; c <- reg
    while (r <. N (19 * 32)) $ do { c =: 0; while (c <. 21) $ do { paint (r + c) (cell q); q =: q + 1; c =: c + 1 }; r =: r + N 32 }
  -- the whole picture: something in the strips, something on the points
  clear <- part "clear" 0 2 $ \[s, v] -> do
    q <- new (N picture); r <- new 19; c <- reg
    while (r /=. 0) $ do { cell q =: s; q =: q + 1; c =: 19; while (c /=. 0) $ do { cell q =: v; q =: q + 1; c =: c - 1 }; cell q =: s; q =: q + 1; r =: r - 1 }
  -- a cell of a strip, in the row y
  let strip y side = N (picture + side) + (y .<< 4) + (y .<< 2) + y

  maze <- part "maze" 2 0 $ \[] -> do
    p <- reg; x <- reg; y <- reg; b <- reg; w <- reg; i <- reg
    -- the window goes with you
    x =: hereCol - 9; smaller x (wide - 18); larger x 0; leftmost =: x
    y =: tries - 19; larger y 0; x =: mineRow - 9; smaller x y; larger x 0; topmost =: x
    run (clear [even', fog]); i =: 181; while (i /=. 0) $ do { landPair 0 0; i =: i - 1 }
    p =: 0
    loop $ \enter out -> do
      when' (try p >. topmost + 18) out
      ifElse (p ==. 0) (run (spread [0, 0])) (run (spread [p, right (above p) + 1]))
      block $ \unseen -> do
        when' (lastTry p <. topmost) unseen
        y =: rowOfWay [p]
        i =: 0; when' (deep p <=. end) (when' (line (deep p) ==. p) (i =: 1))                    -- is it on your line
        -- the corridor, column by column
        x =: left p; b =: p
        while (x <=. right p) $ do
          w =: stepAt [p, x]; while (deep b <. w) (b =: on b)
          w =: goLeft; when' (x <. right p ||. need p ==. 0) (w =: w + goRight); when' (i /=. 0 &&. x <. hereCol) (w =: w + across)
          run (put [x, y, w, b]); x =: x + 1
        -- its door: the last place of a try is for its stone
        b =: door p
        when' (b >=. 0) $ do
          x =: column [p, deep b]; when' (on (last p) ==. 0 &&. x ==. right p &&. x >. left p) (x =: x - 1)
          w =: hidden [b] .<< 6; run (put [x, y, w + see + (you .<< 16), -1])
        b =: last p
        ifElse (on b ==. 0)
          (do  -- its end
             when' (known (lead b)) $ do { w =: number [lead b] .<< 6; ifElse (lead b >. 0) (w =: w + N 0x10000) (w =: w + N 0x20000); run (put [right p, y, w, -1]) }
             when' (need p ==. 0 &&. leftmost ==. wide - 18 &&. y >=. topmost &&. y <=. topmost + 18) $ do
               w =: even' + goLeft + goRight; when' (i /=. 0 &&. hereCol ==. wide) (w =: w + across)
               x =: y - topmost; cell (strip x 20) =: w)
          (do  -- the fork: from its first branch down to its last
             x =: right p; w =: beside (lastWay [b]); y =: rowOfWay [w]; run (put [x, y, goRight, b])
             while (beside w >. w) $ do
               w =: beside w; i =: rowOfWay [w]
               while (y <. i) $ do { run (put [x, y, goDown, b]); y =: y + 1; run (put [x, y, goUp, b]) }
               run (put [x, y, goRight, b]))
        when' (on b /=. 0) $ do { p =: beside (lastWay [b]); enter }
      while (beside p <=. p) $ do { when' (p ==. 0) out; p =: above p }
      p =: beside p
    -- the wall opens where you came in
    when' (leftmost ==. 0) $ do { w =: even' + goLeft + goRight; when' (hereCol >. 0) (w =: w + across); x =: mineRow - topmost; cell (strip x 0) =: w }
    x =: mineRow - topmost; hears ((x .<< 5) + hereCol - leftmost) 0

  -- something of a player that is still to come, on a point of the board
  let coming p v = do { q <- new (cellOf [p]); cell q =: (cell q .& N 63) + see + (next (line at) .<< 16) + v }
  board <- part "board" 2 0 $ \[] -> do
    r <- new 0; q <- new (N (picture + 1)); bl <- reg; wh <- reg; c <- reg; v <- reg
    while (r <. 19) $ do
      bl =: blackLine r; wh =: whiteLine r; c =: 0
      while (c <. 19) $ do
        v =: 0; when' (c /=. 0) (v =: goLeft); when' (c /=. 18) (v =: v + goRight); when' (r /=. 0) (v =: v + goUp); when' (r /=. 18) (v =: v + goDown)
        when' ((bl .& 1) /=. 0) (v =: v + N 0x10000); when' ((wh .& 1) /=. 0) (v =: v + N 0x20000)
        cell q =: v; q =: q + 1; c =: c + 1; bl =: bl .>> 1; wh =: wh .>> 1
      q =: q + 2; r =: r + 1
    -- the nine stars, and the ring on the newest stone
    r =: 3
    while (r <. 18) $ do { c =: 3; while (c <. 18) $ do { q =: strip r 1 + c; when' (cell q <. 64) (cell q =: cell q + star); c =: c + 6 }; r =: r + 6 }
    v =: move (line at) .& N 511
    when' (v <. N pass) $ do { q =: cellOf [v]; cell q =: cell q + ring }
  tried <- part "tried" 2 0 $ \[] -> do
    h <- new (line at); r <- reg; q <- reg; bl <- reg; wh <- reg; c <- reg; v <- reg
    -- the five moves that the computer likes, while Y is held; and the branches that go on from here, with what each gave away
    let hinted = (old .& N 128) /=. 0 &&. (move h .& readOnce) /=. 0 &&. over [h] ==. 0
    bl =: 0
    when' hinted $ do { bl =: 1; mapM_ (\k -> do { v =: idea k h; when' (v <. N pass) (coming v (small + N (k * 64))) }) [0 .. 4] }
    r =: on h; c =: r
    block $ \none -> loop $ \_ _ -> do
      when' (c ==. 0) none
      wh =: move c .& N 511; q =: 1
      when' (bl /=. 0) $ do { q =: 0; mapM_ (\k -> when' (wh ==. idea k h) (q =: 1)) [0 .. 4] }
      when' (wh <. N pass &&. q /=. 0) $ do
        v =: 0; when' (known (best c) &&. known (best h)) $ do { v =: best h - best c; when' (next h ==. 2) (v =: 0 - v); larger v 0; v =: number [v] .<< 6 }
        coming wh v
      c =: beside c; when' (c ==. r) none
    -- somebody has passed: no stone says so
    when' ((move h .& N 511) ==. N pass &&. over [h] ==. 0) $ mapM_ (\(k, l) -> do { q =: N (picture + 9 * 21 + 9 + k); cell q =: (cell q .& N 63) + letter + see + N (l * 64) }) [(0, 25), (1, 10), (2, 28), (3, 28)]
  -- the ruler: how the game stands if Black has the next move, and if White has it. The room between them is what this move is worth
  gauge <- part "gauge" 2 0 $ \[] -> do
    h <- new (line at); r <- new 0; q <- reg; bl <- reg; wh <- reg; c <- reg; v <- reg
    while (r <. 19) $ do
      v =: N 0x40000; when' (r >=. 9) (v =: v + N 0x40000); when' (r >. 9) (v =: v + N 0x40000)
      when' (r /=. 0) (v =: v + goUp); when' (r /=. 18) (v =: v + goDown); when' (r ==. 9) (v =: v + goLeft + goRight)
      cell (strip r 20) =: v; r =: r + 1
    c =: h; while (c /=. 0 &&. no (known (lead c))) (c =: up c)
    v =: lead c
    when' (known v) $ ifElse (over [h] /=. 0 &&. c ==. h)
      (do { bl =: N 0x20000; when' (v >. 0) (bl =: N 0x10000); r =: ruler [v]; q =: strip r 20; cell q =: cell q + bl + (number [v] .<< 6) })
      (do
        r =: ruler [v]; q =: strip r 20; cell q =: cell q + see + (next h .<< 16) + (number [v] .<< 6)
        v =: other c
        when' (c ==. h &&. known v) $ do
          c =: 3 - next h; wh =: ruler [v]
          when' (wh ==. r) $ ifElse (c ==. 1) (ifElse (wh ==. 0) (wh =: 1) (wh =: wh - 1)) (ifElse (wh ==. 18) (wh =: 17) (wh =: wh + 1))
          q =: strip wh 20; cell q =: cell q + faint + (c .<< 16) + (number [v] .<< 6))
  -- the strip on the left: your own corridor, turned upright, from the start on top to its end; where you are, where it forks, and its door. The ground says who was leading
  corridor <- part "corridor" 2 0 $ \[] -> do
    y <- new 0; v <- reg; whenRow =: share [hereCol, 18, wide]
    scope $ do
     e <- new (share [mineCol, 18, wide]); h <- new whenRow
     while (y <. 19) $ do
      v =: even'; ifElse (y >. e) (v =: v + fog) (do { when' (y /=. 0) (v =: v + goUp); when' (y <. e) (v =: v + goDown) }); when' (y <. h) (v =: v + along)
      cell (strip y 0) =: v; y =: y + 1
    k <- new 0; p <- new 0; b <- reg; q <- reg
    while (k <=. end) $ do
      b =: line k; when' (k >. deep (last p)) (p =: b)
      y =: share [column [p, k], 18, wide]; q =: strip y 0
      v =: lead b
      when' (known v) $ do { y =: number [v]; ifElse (y ==. 0) (y =: 2) (ifElse (v >. 0) (y =: 1) (y =: 3)); cell q =: (cell q .& N 0x3ffff) + (y .<< 18) }
      y =: on b; when' (y /=. 0) (when' (beside y /=. y) (cell q =: (cell q .| goRight)))
      when' (door p ==. b) $ do { y =: hidden [b]; cell q =: (cell q .| ((y .<< 6) + see + (you .<< 16))) }
      k =: k + 1
  -- whose land: of this board, or of the last one before it that the network has read
  lands <- part "lands" 1 0 $ \[] -> do
    b <- new (line at); a <- reg; c <- reg; i <- new 0; m <- reg
    while (b /=. 0 &&. (move b .& readOnce) ==. 0) (b =: up b)
    m =: move b
    -- if the screen shows this land already, there is no news
    c =: (b .<< 2) + ((m .>> 10) .& 3)
    when' (c ==. heard) (back 0)
    heard =: c
    while (i <. 181) $ do
      a =: 0; c =: 0
      when' ((m .& readOnce) /=. 0) $ do { from' (i + 32) 0; a =: Next b; c =: a; when' ((m .& readBoth) /=. 0) $ do { from' (i + 256) 0; c =: Next b } }
      landPair a c; i =: i + 1
    a =: move (line at) .& N 511; when' (a >=. N pass) (a =: 180); hears (placeOf [a]) 0

  -- the menu: one letter to a point, in your colour. The first page is about this game, the second one about a new one
  choices <- part "choices" 1 0 $ \[] -> do
    q <- reg; v <- new (even' + letter); w <- new (even' + letter + see); i <- reg; n <- reg
    let at' r c = N (picture + 21 * r + 1 + c); says r t = run (say [at' r 1, t, v])
    run (clear [even', even'])
    ifElse (menu ==. 1)
      (do says 3 tContinue; q =: say [at' 6 1, tPlay, v]; ifElse (you ==. 1) (run (say [q, tWhite, v])) (run (say [q, tBlack, v])); says 9 tPass; says 12 tNew
          q =: sayNumber [at' 16 1, count, w]; run (say [q, tBoards, w]); q =: sayNumber [at' 17 1, tries, w]; ifElse (tries ==. 1) (run (say [q, tTry, w])) (run (say [q, tTries, w])))
      (do says 3 tYou; says 6 tLevel; says 9 tHandicap; says 12 tStart; run (say [at' 16 1, tOld, w])
          v =: even' + N 0x10000; w =: even' + N 0x20000; ifElse (you' ==. 1) (w =: w + see) (v =: v + see); cell (at' 3 10) =: v; cell (at' 3 11) =: w
          i =: 1; q =: at' 6 10
          while (i <. 10) $ do
            v =: even' + star
            when' (i <=. open') $ do { v =: even' + ((3 - you') .<< 16) + (i .<< 6); when' (i /=. level') (v =: v + see) }
            cell q =: v; q =: q + 1; i =: i + 1
          i =: 0; q =: at' 9 10
          while (i <. 9) $ do
            n =: i; when' (n /=. 0) (n =: n + 1)
            v =: even' + N 0x10000 + (n .<< 6); when' (n /=. given') (v =: v + see)
            cell q =: v; q =: q + 1; i =: i + 1)

  ------------------------------------------------------------------------------------------ WALKING
  -- along your line, to the next column that has another board
  walk <- part "walk" 2 1 $ \[d] -> do
    x <- new hereCol; h <- new (line at); k <- reg
    loop $ \_ out -> do
      x =: x + d; when' (x <. 0 ||. x >. mineCol) out
      k =: wayAt [x]; k =: stepAt [k, x]; when' (line k /=. h) $ do { at =: k; out }
  -- to the try above yours or below it: only the line goes there, you yourself follow in "arrive"
  neighbour <- part "neighbour" 2 1 $ \[d] -> do
    p <- new 0; q <- reg
    while (on (last p) /=. 0) (p =: on (last p))
    ifElse (d >. 0)
      (do while (beside p <=. p) $ do { when' (p ==. 0) (back 0); p =: above p }
          p =: beside p; while (on (last p) /=. 0) (p =: beside (lastWay [last p])))
      (do loop $ \_ out -> do
            when' (p ==. 0) (back 0)
            q =: beside (lastWay [last (above p)])
            ifElse (q ==. p) (p =: above p) (do { while (beside q /=. p) (q =: beside q); p =: q; out })
          while (on (last p) /=. 0) (p =: lastWay [last p]))
    run (goto [last p]); back 1
  -- on the new line: the same board, if it lies there too, or else the one in the same column
  arrive <- part "arrive" 2 2 $ \[h, x] -> do
    d <- new (deep h)
    when' (d <=. end) (when' (line d ==. h) $ do { at =: d; back 0 })
    smaller x mineCol; d =: wayAt [x]; at =: stepAt [d, x]
  -- to the next door, in the order of the tries, and from the last one to the first
  toDoor <- part "toDoor" 2 0 $ \[] -> do
    p <- new herePath; s <- new p
    loop $ \_ out -> do
      ifElse (on (last p) /=. 0) (p =: beside (lastWay [last p])) $
        block $ \found -> loop $ \_ _ -> do { when' (p ==. 0) found; when' (beside p >. p) $ do { p =: beside p; found }; p =: above p }
      when' (door p >=. 0 &&. door p /=. line at) $ do { run (goto [door p]); out }
      when' (p ==. s) out
  -- the last fork or door before you, or the next one after you
  stop <- part "stop" 1 1 $ \[d] -> do
    k <- new 0; p <- new 0; f <- new 0; b <- reg; n <- reg
    loop $ \_ _ -> do
      b =: line k; when' (k >. deep (last p)) (p =: b)
      n =: on b
      when' (door p ==. b ||. (n /=. 0 &&. beside n /=. n)) $ ifElse (d /=. 0) (when' (k >. at) (back k)) (when' (k <. at) (f =: k))
      when' (k ==. end) $ do { when' (d /=. 0) (back k); back f }
      k =: k + 1

  ------------------------------------------------------------------------------------------ THE TWO SEATS
  -- is it the computer's turn to play: where nobody has gone on; or, after a stone of yours or a change of seats, anywhere. When the memory is full it only has its old answers
  due <- part "due" 1 0 $ \[] -> do
    h <- new (line at)
    when' (view + menu /=. 0 ||. next h ==. you ||. over [h] /=. 0) (back 0)
    when' (asking ==. 0 &&. on h /=. 0) (back 0)
    when' ((count ==. boards ||. at ==. longest) &&. answer [h] ==. 0) (back 0)
    back 1
  -- where the corners are, and who you are
  aim <- part "aim" 2 0 $ \[] -> do
    c <- reg; w <- new (N 992); t <- new 0
    when' (you ==. 2) (t =: 1)
    ifElse (menu /=. 0) (do { c =: pick + 1; c =: (((c .<< 1) + c) .<< 5) + 1 }) $
      ifElse (view /=. 0) (c =: ((mineRow - topmost) .<< 5) + hereCol - leftmost + 1) $ do
        c =: placeOf [hand] + 1; w =: whenRow .<< 5
        when' ((flash .& 4) /=. 0) (c =: N 992)
        when' (due [] /=. 0) (t =: t + 2)
    corners c w; who t 0

  -- along this branch, and there it is your turn
  onward <- part "onward" 1 1 $ \[w] -> do { h <- new (line at); when' (on h /=. w) (on h =: w); run (lay [at, w]); at =: at + 1; asking =: 0; run (rest []) }
  -- a stone by your hand. Where somebody has gone on already you may also lay one for the computer: what if it had answered there? If it cannot be laid, the corners blink
  stone <- part "stone" 2 1 $ \[m] -> do
    h <- new (line at)
    block $ \cannot -> do
      when' (over [h] /=. 0) cannot
      when' (follow [m, yours] /=. 0) $ do { asking =: 1; run (rest []); back 0 }
      when' (next h /=. you &&. on h ==. 0) cannot
      when' (count ==. boards ||. at ==. longest) cannot
      run (catch []); when' (tell [1, m] /=. 0) cannot
      run (grow [m, yours]); stand =: line at; asking =: 1; run (rest []); back 0
    flash =: 24; moved =: 1
  -- the computer's stone: it passes if it likes that best, else it takes what its level has chosen
  plays <- part "plays" 2 0 $ \[] -> do
    m <- new (N pass); when' (passes 0 ==. 0) (m =: chosen 0)
    -- you may have laid the same stone for it before
    when' (follow [m, its] ==. 0) $ do { run (catch []); run (tell [1, m]); run (grow [m, its]); stand =: line at }
    asking =: 0; run (rest [])
  -- the network reads the board you stand on, or (2) reads it as if the other side were next
  look <- part "look" 2 1 $ \[n] -> do { run (catch []); run (tell [n + 2, 0]); askedFor =: line at; looks =: n }
  -- what it has said goes to the page of the board it was asked about. The five ideas and the count need the rules, so if they stand elsewhere by now, it is asked again another time
  told <- part "told" 2 0 $ \[] -> do
    b <- new askedFor; n <- new looks; i <- new 0; l <- reg; d <- reg; t <- new 0; s <- reg
    looks =: 0; when' (b <. 0) (back 0)
    s =: next b; ifElse (n ==. 2) (s =: 3 - s) $ do
      when' (stand /=. b) (back 0)
      rank level 0; while ((answers 0 .& 2) ==. 0) (pure ())
      mapM_ (\k -> idea k b =: liked (N k)) [0 .. 4]
    -- it speaks for the side that is next: we keep everything as Black sees it
    l =: itsLead 0; d =: odds 0; when' (s ==. 2) $ do { l =: 0 - l; d =: 0 - d; t =: 256 }
    s =: 32; when' (n ==. 2) (s =: 256); from' s 0
    while (i <. 181) $ do { Next b =: owners (t + i); i =: i + 1 }
    stale =: 1; dirty =: 1
    ifElse (n ==. 2) (do { smaller l 4095; larger l (-4095); other b =: l; move b =: (move b .| readBoth) }) $ do
      -- a game that is over is counted: the points of both, less a point for every stone that one side has played more, less 6.5. Given stones count as played, and then it is only half a point
      when' (over [b] /=. 0) $ do
        l =: counted 0 - counted 1 - given; i =: b
        while (i /=. 0) $ do { when' ((move i .& N 511) <. N pass) $ do { l =: l - 1; when' (next i ==. 1) (l =: l + 2) }; i =: up i }
        l =: (l .<< 3) + (l .<< 1); ifElse (given ==. 0) (l =: l - 65) (l =: l - 5)
      smaller l 4095; larger l (-4095)
      lead b =: l; chance b =: surely ((d .<< 2) - (d .>> 2) - (d .>> 3)); move b =: (move b .| readOnce); ranked =: b; run (climb [b])
      -- found the way out alone, and without given stones: the next level is open
      when' (given ==. 0 &&. won [b] /=. 0) $ when' (alone [b] /=. 0) $ do { l =: level + 1; smaller l 9; larger open' l }
  -- one game at a time: a new one takes the place of the old one, with its whole maze
  fresh <- part "fresh" 0 0 $ \[] -> do
    you =: you'; level =: level'; given =: given'
    ifElse (given ==. 0) (move 0 =: N (start + 512)) (move 0 =: N start)
    mapM_ (\w -> w 0 =: 0) [up, beside, on, deep, chance]; mapM_ (\w -> w 0 =: unknown) [lead, other, best]
    count =: 1; mapM_ (=: 0) [at, end, line 0, view, menu, pick, asking, flash, still]; mapM_ (=: (-1)) [stand, ranked, askedFor, heard]
    hand =: 180; stale =: 1; dirty =: 1

  ------------------------------------------------------------------------------------------ THE GAME
  let hit n c = when' ((fire .& N (2 ^ (n :: Int))) /=. 0) c
      big = (old .& N 32) /=. 0
      fit = do { when' (stale /=. 0) (run (survey [])); run (chain []) }
      swap = do { you =: 3 - you; asking =: 1; still =: 0; stale =: 1; dirty =: 1 }
      between lo hi x = do { smaller x hi; larger x lo }
      go' far near = do { ifElse big (fit >> far) near; asking =: 0; run (rest []) }
      often c = do { n <- new 1; when' big (n =: 6); while (n /=. 0) $ do { fit; c; n =: n - 1 } }
      goes c out = c >> out
  mark begin
  you' =: 1; level' =: 1; given' =: 0; open' =: 1; looks =: 0; old =: 0; holds =: 0; spent =: 1; moved =: 0; frames =: frame 0; run (fresh [])
  loop $ \_ _ -> do
    -- 1. THE BUTTONS, once a picture. The pad, L and R go on while they are held: after 17 pictures, then every fourth
    whenFar (frame 0 /=. frames) $ do
      frames =: frame 0; when' (still <. 16) (still =: still + 1); when' (flash /=. 0) $ do { flash =: flash - 1; moved =: 1 }
      scope $ do
        b <- new (buttons 0); n <- new (b - (b .& old))
        ifElse ((n .& N 783) /=. 0 ||. (b .& N 783) ==. 0) (holds =: 0) $ do { holds =: holds + 1; when' (holds ==. 17) $ do { holds =: 13; n =: (n .| (b .& N 783)) } }
        -- B acts when it is let go, unless it was held to make the steps bigger
        when' ((n .& N 32) /=. 0) $ do { spent =: 0; n =: n - 32 }
        when' (n /=. 0) (spent =: 1)
        when' (spent ==. 0 &&. (b .& N 32) ==. 0) $ do { n =: n + 32; spent =: 1 }
        fire =: n; when' (view + menu ==. 0 &&. ((b .>> 7) .& 1) /=. ((old .>> 7) .& 1)) (dirty =: 1); old =: b
      whenFar (fire /=. 0) $ block $ \out -> do
        whenFar (menu /=. 0) $ do
          dirty =: 1
          hit 14 (goes (menu =: 0) out)
          hit 15 (goes (ifElse (menu ==. 2) (run (fresh [])) (do { menu =: 0; swap })) out)
          hit 5 (goes (ifElse (menu ==. 2) (do { menu =: 1; pick =: 3 }) (menu =: 0)) out)
          hit 0 (pick =: pick - 1); hit 1 (pick =: pick + 1); between 0 3 pick
          when' (menu ==. 2) $ do
            when' (pick ==. 0) $ do { hit 2 (you' =: 1); hit 3 (you' =: 2) }
            when' (pick ==. 1) $ do { hit 2 (level' =: level' - 1); hit 3 (level' =: level' + 1); between 1 open' level' }
            -- no stones, or 2 to 9
            when' (pick ==. 2) $ do { hit 2 (do { given' =: given' - 1; when' (given' ==. 1) (given' =: 0) }); hit 3 (do { given' =: given' + 1; when' (given' ==. 1) (given' =: 2) }); between 0 9 given' }
          hit 4 $ ifElse (menu ==. 2) (ifElse (pick ==. 3) (run (fresh [])) (pick =: pick + 1)) $ do
            when' (pick ==. 3) $ goes (menu =: 2) out
            menu =: 0; when' (pick ==. 1) swap; when' (pick ==. 2) $ do { view =: 0; run (stone [N pass]) }
          out
        hit 14 (goes (do { menu =: 1; pick =: 0; you' =: you; level' =: open'; given' =: given; dirty =: 1 }) out)
        hit 15 (goes swap out)
        hit 6 (goes (do { dirty =: 1; ifElse (view ==. 0) (do { view =: 1; cameAt =: at; cameEnd =: line end }) (view =: 0) }) out)
        hit 7 $ ifElse (view /=. 0) (do { fit; run (toDoor []); asking =: 0; run (rest []) }) $
          when' ((move (line at) .& readOnce) /=. 0 &&. over [line at] ==. 0) $ do { h <- new (idea 0 (line at)); when' (h <. N pass) (hand =: h) }
        hit 8 (go' (at =: stop [0]) (when' (at /=. 0) (at =: at - 1)))
        hit 9 $ go' (at =: stop [1]) $ do
          when' (view ==. 0) $ do { w <- new (wayTo [line at, hand]); when' (w /=. 0) $ do { when' (on (line at) /=. w) (on (line at) =: w); run (lay [at, w]) } }
          when' (at <. end) (at =: at + 1)
        whenFar ((fire .& 15) /=. 0) $ do
          dx =: 0; dy =: 0; hit 2 (dx =: -1); hit 3 (dx =: dx + 1); hit 0 (dy =: -1); hit 1 (dy =: dy + 1); moved =: 1
          ifElse (view /=. 0)
            (do -- in the maze: along your way, and to the try above or below
               when' (dx /=. 0) $ often (run (walk [dx]))
               when' (dy /=. 0) $ often $ do { h <- new (line at); x <- new hereCol; when' (neighbour [dy] /=. 0) $ do { run (chain []); run (arrive [h, x]) } }
               asking =: 0; run (rest [])) $
            ifElse ((old .& N 128) /=. 0 &&. (move (line at) .& readOnce) /=. 0 &&. over [line at] ==. 0)
              (do -- from one of the five ideas to the next
                 k <- new (-1); mapM_ (\i -> when' (idea i (line at) ==. hand) (k =: N (fromIntegral i))) [0 .. 4]
                 k =: k + dx + dy; between 0 4 k
                 block $ \found -> loop $ \_ _ -> do { from' (k + 9) 0; v <- new (Next (line at)); when' (v <. N pass) $ do { hand =: v; found }; when' (k ==. 0) found; k =: k - 1 })
              (do when' big $ do { dx =: (dx .<< 2) + (dx .<< 1); dy =: (dy .<< 2) + (dy .<< 1) }
                  r <- new (rowOf hand); c <- new (hand - (r .<< 4) - (r .<< 1) - r)
                  r =: r + dy; between 0 18 r; c =: c + dx; between 0 18 c; hand =: (r .<< 4) + (r .<< 1) + r + c)
        hit 4 (goes (ifElse (view /=. 0) (do { view =: 0; dirty =: 1 }) (run (stone [hand]))) out)
        hit 5 $ ifElse (view /=. 0) (do { run (goto [cameEnd]); at =: cameAt; view =: 0; asking =: 0; run (rest []) }) $ do { v <- new (move (line at) .& N 511); when' (v <. N pass) (hand =: v); moved =: 1 }

    -- 2. THE NETWORK. Its answer first; then the computer's stone; and when you think, it reads the board you stand on, once for each side
    when' (looks /=. 0) $ when' ((answers 0 .& 1) /=. 0) (run (told []))
    ifElse (due [] /=. 0)
      (do w <- new (answer [line at])
          ifElse (w /=. 0) (when' (still >=. 16) (run (onward [w]))) $ ifElse (ranked ==. line at) (run (plays [])) (when' (looks ==. 0) (run (look [1]))))
      (when' (looks ==. 0 &&. still >=. 16) $
          ifElse ((move (line at) .& readOnce) ==. 0) (run (look [1])) (when' ((move (line at) .& readBoth) ==. 0 &&. over [line at] ==. 0) (run (look [2]))))

    -- 3. THE SCREEN, as soon as it has shown the last page
    when' (showing 0 ==. 0) $ do
      ifElse (dirty /=. 0)
        (do dirty =: 0; moved =: 0; fit
            ifElse (menu /=. 0) (run (choices [])) $ ifElse (view /=. 0) (do { run (maze []); heard =: -1 }) $ do { run (catch []); run (board []); run (tried []); run (gauge []); run (corridor []); run (lands []) }
            run (aim []); run (show' []); turn 1 0) $
        when' (moved /=. 0) $ do { moved =: 0; run (aim []); turn 0 0 }
    rests (dirty + moved + looks + flash) still

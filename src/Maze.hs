{-# OPTIONS_GHC -Wno-incomplete-uni-patterns #-}       -- a list that is too long or too short ends the making of the circuit
-- | THE GAME, AS A MAZE OF TRIES: the program of the small machine ("Walker"), in the language of "Steps".
--
-- The tree of all boards that were tried lies in the Pocket's memory chip, a page for each ("Map"), and what the computer has read ahead lies in the chip beside it. Out of them this program makes what is on the screen:
--
--   the board     the 19 x 19 points, and beside them the two sides: what every turn has cost each player ("Display", "Sides")
--   the map       every turn of every try as a tile, seen from the side ("Hill"): the next turn lies beside it, other tries leave it where another stone was played, and up is who leads
--   the menu      a letter on a point
--
-- The model that all of this is held to, word for word, is design/forks: cells.js for the board and the menu, hill.js for the map, and for the buttons pocket.js.
module Maze (program, listing) where

import Prelude hiding (last)
import Data.List (elemIndex)
import Letters (abc)
import qualified Map
import Steps

program :: [Int]
program = steps game
listing :: [(Int, String)]
listing = places game

-- THE PAGES
word :: Map.Word -> E -> E
word w b = Page b (fromIntegral (Map.wordIn w))
move, up, beside, on, deep, lead, other, best, chance, choice, follows, lane, reach, straight :: E -> E
move = word Map.Move; up = word Map.Up; beside = word Map.Beside; on = word Map.On; deep = word Map.Deep; lead = word Map.Lead; other = word Map.Other; best = word Map.Best; chance = word Map.Chance
choice = word Map.Choice; follows = word Map.Follows; lane = word Map.Lane; reach = word Map.Reach; straight = word Map.Straight
idea, ahead :: Int -> E -> E
idea k = word (Map.Idea (fromIntegral k))
ahead k = word (Map.Ahead (fromIntegral k))

-- the first word of a page: the point, and above it whose stone it is, which of its lands are known, and whose hand laid it
pass, start :: Int
pass = 361; start = 511
white, readOnce, readBoth, yours, its, unknown, boards, longest :: E
white = 512; readOnce = 1024; readBoth = 2048; yours = 4096; its = 8192
unknown = -32768; boards = 16383; longest = 510
-- | The second chip begins with this page: what the computer has read ahead. And the last page of the first one, which no board ever gets, holds for every turn the last lane of the map that is taken there.
second, notes :: E
second = 16384; notes = 16383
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
count, at, end, you, level, open', given, view, menu, pick, hand, stand, asking, askedFor, looks, frames, old, holds, spent, still, flash, stale, dirty, moved, fire, dx, dy, cameAt, cameEnd, you', level', given', tries, heard :: E
aloft, ring, link, guess, sees, better, played, now, hereC, hereD, overC, overD, camX, camY, glides, slid, till :: E
[ count, at, end, you, level, open', given, view, menu, pick, hand, stand, asking, askedFor, looks, frames, old, holds, spent, still, flash, stale, dirty, moved, fire, dx, dy, cameAt, cameEnd, you', level', given', tries, heard
  , aloft, ring, link, guess, sees, better, played, now, hereC, hereD, overC, overD, camX, camY, glides, slid, till ] = map Var [960 .. 1010]

-- A PLACE OF THE SCREEN ("Display")
goLeft, goRight, goUp, goDown, star, newest, small, see, faint, letter :: E
goLeft = 8; goRight = 4; goUp = 2; goDown = 1
star = 64; newest = N (176 * 64); small = N (160 * 64); see = N 0x4000; faint = N 0x8000; letter = N 0x30000

-- THE OUTSIDE ("Console")
frame, buttons, rules, answers, blackLine, whiteLine, liked, chosen, passes, counted, owners, itsLead, odds, surely, showing :: E -> E
[frame, buttons, rules, answers, blackLine, whiteLine, liked, chosen, passes, counted, owners, itsLead, odds, surely, showing] = map Ask [0 .. 14]
order, paint, turn, corners, who, landPair, hears, rank, rests, row, tile, sight, from' :: E -> E -> Code ()
order = give 0; paint = give 1; turn = give 2; corners = give 3; who = give 4; landPair = give 5; hears = give 7; rank = give 8; rests = give 9; row = give 10; tile = give 11; sight = give 12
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
  -- words of the menu, three signs in a step; 62 is a gap, 63 the end
  let text s = do { l <- label; mark l; mapM_ word' (three (map code s ++ [63])); pure (At l) }
      three c = case c of { [] -> []; _ -> let (a, b) = splitAt 3 c in sum (zipWith (\n k -> n * 64 ^ (k :: Int)) (take 3 (a ++ repeat 63)) [0 ..]) : three b }
      code c = maybe 62 id (elemIndex c abc)
  [tPlay, tBlack, tWhite, tPass, tNew, tTries, tTry, tYou, tLevel, tHandicap, tStart, tEnds]
    <- mapM text ["PLAY ", "BLACK", "WHITE", "PASS", "NEW GAME", " TRIES", " TRY", "YOU", "LEVEL", "HANDICAP", "START", "ENDS THIS GAME"]
  tens <- label; mark tens; mapM_ word' [10000, 1000, 100, 10, 1]

  ------------------------------------------------------------------------------------------ THE SMALLEST PARTS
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
  -- tenths of a point as whole points, and half a point is nothing
  whole <- part "whole" 0 1 $ \[p] -> do
    n <- new 0; a <- new p; when' (a <. 0) (a =: 0 - a); a =: a + 4
    while (a >=. 100) $ do { a =: a - 100; n =: n + 10 }
    while (a >=. 10) $ do { a =: a - 10; n =: n + 1 }
    when' (p <. 0) (n =: 0 - n); back n
  -- how high a lead stands on the map: 18 pixels for every line of the ruler, and between two of them in proportion. The lines stand for 0, 3, 7, 12, 18, 25, 33, 42, 52 and 63 points
  height <- part "height" 0 1 $ \[l] -> do
    a <- new l; h <- new 0; d <- new 30
    when' (a <. 0) (a =: 0 - a); smaller a 630
    while (a >. d &&. d <. 110) $ do { a =: a - d; d =: d + 10; h =: h + 18 }
    a =: (a .<< 4) + (a .<< 1) + (d .>> 1)
    while (a >=. d) $ do { a =: a - d; h =: h + 1 }
    when' (l <. 0) (h =: 0 - h); back h
  -- who leads on a board, as you see it. If the network has not read it yet: on the last one before it that it has read
  leads <- part "leads" 0 1 $ \[b] -> do
    l <- new (lead b)
    while (b /=. 0 &&. no (known l)) $ do { b =: up b; l =: lead b }
    when' (no (known l)) (back 0)
    when' (you ==. 2) (l =: 0 - l); back l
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
  -- what the computer has read ahead: the page of the board after this stone, if this word of a board's page leads there. Each thought names the board it came from and its stone; if they are others, its page has been given away since
  thought <- part "thought" 0 3 $ \[b, w, m] -> do
    from' w 0; a <- new (Next b); when' (a ==. 0) (back 0)
    when' (up a /=. b) (back 0); when' ((move a .& N 511) /=. m) (back 0); back a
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
  -- the best that is known from a board on: the one who moves there takes the best for himself. If that changes, it may change for the board before too, and so on up
  climb <- part "climb" 0 1 $ \[b] -> loop $ \_ _ -> do
    v <- new (lead b); f <- new (on b); k <- new f; w <- reg
    loop $ \_ out -> do
      when' (k ==. 0) out
      w =: best k
      when' (known w) $ ifElse (known v) (ifElse (next b ==. 1) (larger v w) (smaller v w)) (v =: w)
      k =: beside k; when' (k ==. f) out
    when' (v ==. best b) (back 0)
    best b =: v; when' (b ==. 0) (back 0); b =: up b

  ------------------------------------------------------------------------------------------ THE TREE
  -- an order to the rules, and has the stone been refused. A move is a point of the board, or a pass
  tell <- part "tell" 0 2 $ \[what, p] -> do
    let wait = while ((rules 0 .& 1) ==. 0) (pure ())
    when' (what ==. 1 ||. what ==. 2) $ ifElse (p ==. N pass) (p =: 992) $ do { r <- new (rowOf p); p =: p + (r .<< 3) + (r .<< 2) + r }
    wait; order what p; wait; back (rules 0 .& 2)
  -- the rules go to this board of your line, from where they are if that lies before it, else from the start. While more than three stones are missing, in a hurry.
  -- And if it is about a board that could come (3), one or two stones further: then they stand on no board of the game any more
  catch <- part "catch" 1 2 $ \[t, n] -> do
    k <- new 0; m <- reg
    when' (stand /=. line t) $ do
      block $ \found -> do
        when' (stand >=. 0) $ do { k =: deep stand; when' (k <. t) (when' (line k ==. stand) found) }
        k =: 0; run (tell [0, given])
      while (k <. t) $ do
        m =: 1; when' (t - k >. 3) (m =: 2); k =: k + 1
        run (tell [m, move (line k) .& N 511])
      stand =: line t
    when' (n ==. 3) $ do { m =: askedFor; when' (m >=. second) (run (tell [1, move m .& N 511])); run (tell [1, guess]); stand =: -1 }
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
  -- a stone has been laid. Has the computer thought of it? Then the board takes over all that was read, and the thought that follows from it. And if the network reads that one right now, it reads it for this board
  adopt <- part "adopt" 1 1 $ \[b] -> do
    h <- new (up b); a <- new 15; k <- new 15; x <- reg
    when' ((move b .& readOnce) /=. 0 ||. (move h .& readOnce) ==. 0) (back 0)
    block $ \found -> loop $ \_ _ -> do
      a =: thought [h, k, move b .& N 511]; when' (a /=. 0) found
      when' (k ==. 15) (k =: 25); k =: k + 1; when' (k ==. 31) (back 0)
    k =: 9; while (k /=. 213) $ do { from' k 0; x =: Next a; from' k 0; Next b =: x; k =: k + 1; when' (k ==. 15) (k =: 32) }
    lead b =: lead a; chance b =: chance a; move b =: (move b .| readOnce); mapM_ (\i -> ahead i b =: 0) [0 .. 4]
    x =: thought [a, 15, choice a]; follows b =: x; when' (x /=. 0) (up x =: b)
    when' (askedFor ==. a) (askedFor =: b)
    run (climb [b]); stale =: 1; dirty =: 1
  -- to any board: every board on the way to it learns which branch leads there
  goto <- part "goto" 1 1 $ \[b] -> do
    k <- new b; u <- reg
    while (k /=. 0) $ do { u =: up k; when' (on u /=. k) (on u =: k); k =: u }
    run (lay [0, on 0]); at =: deep b
  -- has your side won on this board; and is every stone on the way to it from the right hand: yours for your side, the computer's for the other
  won <- part "won" 1 1 $ \[b] -> do
    when' (over [b] ==. 0) (back 0)
    l <- new (lead b); when' (no (known l)) (back 0)
    when' (you ==. 2) (l =: 0 - l); when' (l >. 0) (back 1); back 0
  alone <- part "alone" 1 1 $ \[b] -> do
    while (b /=. 0) $ do { h <- new yours; when' (next b ==. you) (h =: its); when' ((move b .& h) ==. 0) (back 0); b =: up b }
    back 1
  -- A BETTER STONE that nobody has tried, on a board of yours from which somebody has gone on: which of the computer's ideas it is, from 1 on. It has to lead two points further than the best that was tried.
  -- Its own lead and the one of the stone that was played stay in "better" and "played"
  hangs <- part "hangs" 1 1 $ \[b] -> do
    k <- new (on b); when' (k ==. 0) (back 0)
    when' (next b /=. you) (back 0); when' ((move b .& readOnce) ==. 0) (back 0)
    i <- new 0; h <- new 0; a <- reg
    scope $ do { f <- new k; h =: leads [k]; loop $ \_ out -> do { k =: beside k; when' (k ==. f) out; a =: leads [k]; larger h a } }
    played =: h; h =: 0; k =: 0
    while (k <. 5) $ do
      block $ \no' -> do
        from' (k + 9) 0; a =: Next b; when' (a >=. N pass) no'; when' (wayTo [b, a] /=. 0) no'
        a =: thought [b, k + 26, a]; when' (a ==. 0) no'
        a =: leads [a]; when' (i ==. 0 ||. a >. h) $ do { i =: k + 1; h =: a }
      k =: k + 1
    when' (i ==. 0 ||. h - played <. 20) (back 0)
    when' (height [h] - height [played] <. 10) (back 0)
    better =: h; back i
  -- your turn: what has the computer not thought through yet? The boards after its five ideas, and then the ones after its own answers to them. A board that was tried is read when you stand on it
  ponder <- part "ponder" 1 0 $ \[] -> do
    b <- new (line at); when' (next b /=. you ||. over [b] /=. 0 ||. at >. longest - 3) (back 0)
    k <- reg; v <- reg; a <- reg; r <- new 0
    while (r <. 2) $ do
      k =: 26
      while (k <. 31) $ do
        block $ \nothing -> do
          from' (k - 17) 0; v =: Next b; when' (v >=. N pass) nothing
          a =: wayTo [b, v]; when' (a /=. 0) (when' ((move a .& readOnce) /=. 0) nothing)
          a =: thought [b, k, v]
          ifElse (r ==. 0) (when' (a ==. 0) $ do { askedFor =: b; link =: k; guess =: v; back 1 }) $ do
            v =: choice a; when' (thought [a, 15, v] ==. 0) $ do { askedFor =: a; link =: 15; guess =: v; back 1 }
        k =: k + 1
      r =: r + 1
    back 0

  ------------------------------------------------------------------------------------------ THE MAP (design/forks/hill.js)
  -- the ways that go on from a board, the best for you first, and of two that are worth the same the older one: which one comes after k? After 0 the best of all. 0: there is none
  way <- part "way" 1 2 $ \[b, k] -> do
    f <- new (on b); when' (f ==. 0) (back 0)
    when' (beside f ==. f) $ do { when' (k /=. 0) (f =: 0); back f }
    m <- new 0; w <- new 0; h <- new 0; l <- reg
    when' (k /=. 0) (h =: leads [k])
    b =: f
    loop $ \_ out -> do
      block $ \no' -> do
        l =: leads [b]
        when' (k /=. 0) $ do { when' (b ==. k ||. l >. h) no'; when' (l ==. h &&. b <. k) no' }
        when' (m /=. 0) $ do { when' (l <. w) no'; when' (l ==. w &&. b >. m) no' }
        m =: b; w =: l
      b =: beside b; when' (b ==. f) out
    back m
  -- WHERE A WAY LIES. The best stone goes straight on, the others leave to the front, the better ones first. Every way has a lane of its own, the first one that is free on all its turns, and the last one that leaves is laid
  -- first: so no two ways ever cross, and one number for every turn is enough, the last lane that is taken there. Every board learns its lane, and how far it reaches to the front where ways part
  layout <- part "layout" 2 0 $ \[] -> do
    p <- new 0; x <- reg; k <- reg; v <- new 0; u <- reg
    from' 0 0; k =: 511; while (k /=. 0) $ do { Next notes =: -2; k =: k - 1 }
    tries =: 0; stale =: 0
    loop $ \again leave -> do
      -- a way begins at board p, in lane v or further to the front
      x =: p; loop $ \_ out -> do { from' (deep x) 0; u =: Next notes + 2; larger v u; k =: way [x, 0]; straight x =: k; when' (k ==. 0) out; x =: k }
      x =: p; loop $ \_ out -> do { lane x =: v; reach x =: v; from' (deep x) 0; Next notes =: v; k =: straight x; when' (k ==. 0) out; x =: k }
      tries =: tries + 1; k =: 0
      -- and from its end back to its start: what leaves it?
      loop $ \more _ -> do
        when' (k ==. 0) (k =: straight x)
        when' (k /=. 0) (k =: way [x, k])
        when' (k /=. 0) $ do { p =: k; v =: lane x + 2; again }
        when' (x ==. 0) leave
        u =: up x
        ifElse (straight u ==. x) (k =: 0) $ do { k =: lane x; reach u =: k; from' (deep u) 0; Next notes =: k; k =: x }
        x =: u; more

  -- THE TILES. The next turn lies to the right and to the front, the other tries to the left and to the front: turn minus lane is the column, turn plus lane how far to the front, and both are counted from the corner of the window.
  -- Every board puts its own tile where it belongs, if that can be seen; so once through all of them, and nobody has to be looked for
  let onFloor c d = c >=. 0 &&. c <=. 26 &&. d >=. 0 &&. d <=. 63
      put c d t low = tile t (((((c .<< 6) + d) .>> 1) .<< 10) + low)
      -- what lies in front of you may not hide you; every other stone on your way stays whole, whatever is in front of it
      near c d yes = block $ \no' -> do { when' (d >. hereD) (when' (hereC - c <. 2 &&. no (hereC - c <. -1)) no'); yes }
  hill <- part "hill" 2 0 $ \[] -> do
    b <- new (line at); x <- new 0; y <- new (lane b); c <- reg; d <- reg; t <- reg; l <- reg
    -- you: on a turn, or on the better stone that hangs right behind the next one
    when' (aloft /=. 0) $ ifElse (hangs [b] /=. 0) (do { y =: y - 1; x =: 1 }) (aloft =: 0)
    hereC =: at - y; hereD =: at + y
    ifElse (aloft /=. 0) (t =: height [better]) (t =: height [leads [b]])
    c =: hereC .<< 5; d =: (hereD .<< 4) - t
    -- what the camera looks at: that is you, and only near the ends of your way you walk over the screen. However steep it is there, you never leave the screen
    x =: x + at; t =: end - 10; smaller x t; larger x 10; t =: end; smaller x t
    b =: line x; y =: lane b; t =: (x - y) .<< 5; y =: ((x + y) .<< 4) - height [leads [b]]; x =: t
    t =: c + 320; smaller x t; t =: c - 320; larger x t
    t =: d + 152; smaller y t; t =: d - 432; larger y t
    -- it goes there in steps, every time a quarter of the way that is left
    ifElse (glides ==. 0) (do { camX =: x; camY =: y }) $ do
      c =: x - camX; when' (c >. 0) (c =: c + 3); camX =: camX + (c .>> 2)
      d =: y - camY; when' (d >. 0) (d =: d + 3); camY =: camY + (d .>> 2)
      when' (camX /=. x ||. camY /=. y) (dirty =: 1)
    glides =: 1
    -- the corner of the window, and the turn that would lie there
    x =: 400 - camX; y =: 208 - camY; c =: (x + 31) .>> 5; d =: (y + 240) .>> 4; d =: d + ((c + d) .& 1)
    t =: ((((c .<< 5) - x) .<< 10) + (d .<< 4) - y + 16) .<< 3; when' (you ==. 2) (t =: t + 4)
    l =: (0 - c - d) .>> 1; when' (l <. 0) (l =: l + 1000)
    x =: 0; while (l >=. 100) $ do { l =: l - 100; x =: x + 256 }; while (l >=. 10) $ do { l =: l - 10; x =: x + 16 }
    sight t (x + l)
    overC =: c; overD =: d; hereC =: hereC + c; hereD =: hereD + d
    x =: 0; while (x <. 1024) $ do { tile 0 (x .<< 10); x =: x + 1 }
    -- the turns that were played
    b =: 0
    while (b <. count) $ do
      x =: deep b; y =: lane b; c =: overC + x - y; d =: overD + x + y; l =: reach b - y
      when' (c >=. 0 &&. d <=. 63 &&. c - l <=. 26 &&. d + l >=. 0) $ do
        t =: N 0x80000 + ((height [leads [b]] .& 511) .<< 9)
        y =: 0; when' (x <=. end) (when' (line x ==. b) (do { y =: 1; when' (x >. at) (t =: t + 64) }))           -- on your line; and is it still to come
        scope $ do
          -- its own tile, with its stone: on your line every one has one, and so has the end of every other try
          s <- new t; h <- new 0
          when' (b /=. 0) $ do { h =: y; when' (on b ==. 0) (h =: 1); when' (h /=. 0) (s =: s + ((3 - next b) .<< 7)); h =: 0 }
          ifElse (at ==. x &&. y /=. 0 &&. aloft ==. 0) (do { h =: 2; s =: s + N 0x40000 }) (when' (y /=. 0) (near c d (s =: s + N 0x40000)))
          when' (onFloor c d) (put c d s h)
        -- where ways part it reaches to the front, as far as they lie
        while (l /=. 0 &&. c >. 0 &&. d <. 63) $ do { l =: l - 1; c =: c - 1; d =: d + 1; when' (onFloor c d) (put c d t 0) }
      b =: b + 1
    -- the better stones along your way, on glass in your colour
    x =: 0
    while (x <=. end) $ do
      b =: line x; y =: lane b - 1; c =: overC + x - y; d =: overD + x + y
      when' (onFloor c d) $ when' (hangs [b] /=. 0) $ do
        t =: height [played]; y =: height [better] - t + 32; smaller y 255
        t =: (((t - 32) .& 511) .<< 9) + (you .<< 7) + 64
        l =: better - played; smaller l 630; l =: l + 5; while (l >=. 10) $ do { l =: l - 10; t =: t + 1 }
        y =: y .<< 2
        ifElse (aloft /=. 0 &&. x ==. at) (do { y =: y + 2; t =: t + N 0x40000 }) (near c d (t =: t + N 0x40000))
        put c d t y
      x =: x + 1
  -- THE PAD ON THE MAP. Right and left: along your way to the next turn where something was decided. Another stone was tried there too, or there is a better one; and the way begins or ends there
  along <- part "along" 2 1 $ \[d] -> do
    when' (aloft /=. 0) $ do { when' (d <. 0) (aloft =: 0); back 0 }
    k <- new at; b <- reg
    loop $ \_ _ -> do
      k =: k + d; when' (k <. 0 ||. k >. end) (back 0)
      b =: line k
      block $ \on' -> do
        when' (b /=. 0 &&. on b /=. 0) $ when' (beside b ==. b) $ when' (hangs [up b] ==. 0) on'
        at =: k; back 0
  -- up and down: the same turn in the next lane that has one, or the better stone that hangs there
  across <- part "across" 2 1 $ \[d] -> do
    u <- new at; v <- new (lane (line at)); q <- new 0; n <- new 9999; b <- new 0; w <- reg
    let closer = do { w =: w - v; when' (d <. 0) (w =: 0 - w) }
    when' (aloft /=. 0) $ do { u =: u + 1; v =: v - 1 }
    while (b <. count) $ do
      when' (deep b ==. u) $ do { w =: lane b; closer; when' (w >. 0 &&. w <. n) $ do { n =: w; q =: b } }
      b =: b + 1
    when' (u /=. 0 &&. u - 1 <=. end) $ do
      b =: line (u - 1); w =: lane b - 1; closer
      when' (w >. 0 &&. w <. n) $ when' (hangs [b] /=. 0) $ do { at =: u - 1; aloft =: 1; back 0 }
    when' (n ==. 9999) (back 0)
    aloft =: 0; when' (u <=. end) (when' (line u ==. q) $ do { at =: u; back 0 })
    run (goto [q])
  -- to the next better stone along your way, and after the last one to the first
  search <- part "search" 2 0 $ \[] -> do
    k <- new at; n <- new end
    when' (aloft /=. 0) (k =: k + 1)
    while (n >=. 0) $ do
      when' (k >. end) (k =: 0)
      when' (hangs [line k] /=. 0) $ do { at =: k; aloft =: 1; back 0 }
      k =: k + 1; n =: n - 1
  -- the last turn before you, or the next one after you, where it pays to fork or somebody did
  stop <- part "stop" 2 1 $ \[d] -> do
    k <- new at; n <- reg
    loop $ \_ _ -> do
      k =: k + d; when' (k >. end) (back end); when' (k <=. 0) (back 0)
      n =: on (line k); when' (n /=. 0) $ do { when' (beside n /=. n) (back k); when' (hangs [line k] /=. 0) (back k) }

  ------------------------------------------------------------------------------------------ THE BOARD (design/forks/cells.js)
  show' <- part "show" 0 0 $ \[] -> do
    q <- new (N picture); r <- new 0; c <- reg
    while (r <. N (19 * 32)) $ do { c =: 0; while (c <. 21) $ do { paint (r + c) (cell q); q =: q + 1; c =: c + 1 }; r =: r + N 32 }
  clear <- part "clear" 0 0 $ \[] -> do { q <- new (N picture); while (q <. N (picture + 399)) $ do { cell q =: 0; q =: q + 1 } }
  -- the two sides as one colour, or as nothing: then the places show there
  plain <- part "plain" 0 1 $ \[what] -> do { r <- new 0; while (r <. 720) $ do { row r what; row (r + 1024) what; r =: r + 1 } }
  let placeIn y side = N (picture + side) + (y .<< 4) + (y .<< 2) + y
      -- something of a player that is still to come, on a point of the board
      coming p v = do { q <- new (cellOf [p]); cell q =: (cell q .& 63) + see + (next (line at) .<< 16) + v }
  board <- part "board" 2 0 $ \[] -> do
    run (clear [])
    r <- new 0; q <- new (N (picture + 1)); bl <- reg; wh <- reg; c <- reg; v <- reg
    while (r <. 19) $ do
      bl =: blackLine r; wh =: whiteLine r; c =: 0
      while (c <. 19) $ do
        v =: 0; when' (c /=. 0) (v =: goLeft); when' (c /=. 18) (v =: v + goRight); when' (r /=. 0) (v =: v + goUp); when' (r /=. 18) (v =: v + goDown)
        when' ((bl .& 1) /=. 0) (v =: v + N 0x10000); when' ((wh .& 1) /=. 0) (v =: v + N 0x20000)
        cell q =: v; q =: q + 1; c =: c + 1; bl =: bl .>> 1; wh =: wh .>> 1
      q =: q + 2; r =: r + 1
    -- the nine stars, and the newest stone
    r =: 3
    while (r <. 18) $ do { c =: 3; while (c <. 18) $ do { q =: placeIn r 1 + c; when' (cell q <. 64) (cell q =: cell q + star); c =: c + 6 }; r =: r + 6 }
    v =: move (line at) .& N 511
    when' (v <. N pass) $ do { q =: cellOf [v]; cell q =: cell q + newest }
  -- is Y held on a board whose five ideas are known
  let hinted = (old .& N 128) /=. 0 &&. (move (line at) .& readOnce) /=. 0 &&. over [line at] ==. 0
  -- the board after one of them, as the network sees it: it was tried and read, or read ahead. Else 0
  after <- part "after" 1 1 $ \[k] -> do
    b <- new (line at); from' (k + 9) 0; m <- new (Next b); a <- reg; when' (m >=. N pass) (back 0)
    a =: wayTo [b, m]; when' (a /=. 0) (when' ((move a .& readOnce) /=. 0) (back a))
    back (thought [b, k + 26, m])
  -- what could be played next. The stones that were tried here, with what each of them gave away. Or, while Y is held, the computer's five ideas, with what each gives away against the best of them as far as it has looked; and
  -- after the one under the corners: where it would answer. "sees" is the page of that board
  ideas <- part "ideas" 2 0 $ \[] -> do
    k <- new 0; h <- new (line at); m <- reg; a <- reg; v <- reg; t <- new unknown
    let value = do { ifElse (a <. second) (v =: best a) (v =: lead a); when' (next h ==. 2) (v =: 0 - v) }
    sees =: 0
    ifElse hinted
      (do while (k <. 5) $ do { a =: after [k]; when' (a /=. 0) $ do { value; larger t v }; k =: k + 1 }
          k =: 0
          while (k <. 5) $ do
            from' (k + 9) 0; m =: Next h
            when' (m <. N pass) $ do
              a =: after [k]; v =: small + (k .<< 6)
              when' (a /=. 0) $ do { value; v =: number [t - v] .<< 6; when' (m ==. hand) (sees =: a) }
              coming m v
            k =: k + 1
          when' (sees /=. 0) $ do
            m =: choice sees
            when' (m <. N pass) $ do
              m =: cellOf [m]; v =: cell m; a =: v .& N 0x3c000; v =: v .& 63                 -- what stands there already: a stone, or only an idea
              when' (a <. N 0x4000 ||. (a .& N 0xc000) /=. 0) (cell m =: v + faint + ((3 - next h) .<< 16)))
      (do k =: on h; a =: k
          block $ \none -> loop $ \_ _ -> do
            when' (a ==. 0) none
            m =: move a .& N 511
            when' (m <. N pass) $ do
              v =: 0; when' (known (best a) &&. known (best h)) $ do { v =: best h - best a; when' (next h ==. 2) (v =: 0 - v); larger v 0; v =: number [v] .<< 6 }
              coming m v
            a =: beside a; when' (a ==. k) none)
    -- somebody has passed: no stone says so
    when' ((move h .& N 511) ==. N pass &&. over [h] ==. 0) $ mapM_ (\(i, l) -> do { m =: N (picture + 9 * 21 + 9 + i); cell m =: (cell m .& 63) + letter + see + N (64 * maybe 0 id (elemIndex l abc)) }) (zip [0 ..] "PASS")
  -- THE SIDES ("Sides"). A strip is a player, and a turn that costs a player points cuts a line out of it, two rows for a point. Twice along the line: first how deep the deeper one is cut, and who leads; then the lines.
  -- While Y is held, the board after the idea takes the place of what is still to come. Beyond 341 points both move up, by whole rows of the board
  sides <- part "sides" 2 0 $ \[] -> do
    yo <- reg; it <- reg; l <- reg; k <- reg; d <- reg; r <- reg; w <- reg
    slid =: -1; run (plain [1]); till =: at; when' (sees /=. 0) (till =: till + 1)
    loop $ \again leave -> do
      yo =: 0; it =: 0; l =: 0; k =: 0
      loop $ \_ out -> do
        d =: line k; when' (at <. k) (when' (sees /=. 0) (d =: sees))
        d =: lead d
        when' (known d) $ do
          d =: whole [d] - l; l =: l + d
          -- whom it costs: if the lead falls, Black
          r =: 0; when' (d <. 0) $ do { r =: 1; d =: 0 - d }
          when' (you ==. 2) (r =: 1 - r)
          ifElse (r /=. 0) (do { r =: yo; yo =: yo + d; w =: 0 }) (do { r =: it; it =: it + d; w =: 1024 })
          when' (slid >=. 0 &&. d /=. 0) $ do
            d =: (r + d - slid) .<< 1; smaller d 682; d =: d + w                                -- before this row it ends,
            r =: (r - slid) .<< 1; ifElse (r <. 0) (r =: 0) (r =: r + 1); r =: r + w          -- and with this one it begins: the one before is the gap
            w =: 2; when' (at <. k) (w =: 3)
            while (r <. d) $ do { row r w; r =: r + 1 }
        when' (k ==. till) out
        k =: k + 1
      when' (slid >=. 0) leave
      now =: l; larger yo it; yo =: yo - 341; w =: 0; while (yo >. 0) $ do { yo =: yo - 19; w =: w + 19 }
      slid =: w; when' (sees ==. 0) (till =: end); again
    -- by how many points the one who leads is ahead, at the foot of that strip. You can look through the number while it is not known, or not so
    d =: now; r =: 0; when' (d <. 0) $ do { d =: 0 - d; r =: 1 }
    d =: number [(d .<< 3) + (d .<< 1)]
    when' (d /=. 0) $ do
      d =: d .<< 6; when' (sees /=. 0 ||. no (known (lead (line at)))) (d =: d + see)
      when' (you ==. 2) (r =: 1 - r)
      ifElse (r ==. 0) (cell (N (picture + 18 * 21)) =: d) (cell (N (picture + 18 * 21 + 20)) =: d)
  -- whose land: of the board after the idea under the corners; or of this board; or of the last one before it that the network has read
  lands <- part "lands" 1 0 $ \[] -> do
    b <- new (line at); a <- reg; c <- reg; i <- new 0; m <- reg; p <- reg
    while (b /=. 0 &&. (move b .& readOnce) ==. 0) (b =: up b)
    p =: move (line at) .& N 511; when' (p >=. N pass) (p =: 180)
    when' (sees /=. 0) $ do { b =: sees; p =: hand }
    m =: move b
    -- if the screen shows this land already, there is no news
    c =: (b .<< 2) + ((m .>> 10) .& 3)
    when' (c ==. heard) (back 0)
    heard =: c
    while (i <. 181) $ do
      a =: 0; c =: 0
      when' ((m .& readOnce) /=. 0) $ do { from' (i + 32) 0; a =: Next b; c =: a; when' ((m .& readBoth) /=. 0) $ do { from' (i + 256) 0; c =: Next b } }
      landPair a c; i =: i + 1
    hears (placeOf [p]) 0
  -- the menu: one letter to a point, in your colour, over the land. The first page is about this game, the second one about a new one
  choices <- part "choices" 1 0 $ \[] -> do
    q <- reg; v <- new letter; w <- new (letter + see); i <- reg; n <- reg
    let at' r c = N (picture + 21 * r + 1 + c); says r t u = run (say [at' r 2, t, u])
    run (clear []); run (plain [0])
    ifElse (menu ==. 1)
      (do says 4 tPass v; q =: say [at' 7 2, tPlay, v]; ifElse (you ==. 1) (run (say [q, tWhite, v])) (run (say [q, tBlack, v])); says 10 tNew v
          q =: sayNumber [at' 16 2, tries, w]; ifElse (tries ==. 1) (run (say [q, tTry, w])) (run (say [q, tTries, w])))
      (do says 4 tYou v; says 7 tLevel v; says 10 tHandicap v; says 13 tStart v; says 16 tEnds w
          v =: N 0x10000; w =: N 0x20000; ifElse (you' ==. 1) (w =: w + see) (v =: v + see); cell (at' 4 10) =: v; cell (at' 4 11) =: w
          i =: 1; q =: at' 7 10
          while (i <. 10) $ do
            v =: star
            when' (i <=. open') $ do { v =: ((3 - you') .<< 16) + (i .<< 6); when' (i /=. level') (v =: v + see) }
            cell q =: v; q =: q + 1; i =: i + 1
          i =: 0; q =: at' 10 10
          while (i <. 9) $ do
            n =: i; when' (n /=. 0) (n =: n + 1)
            v =: N 0x10000 + (n .<< 6); when' (n /=. given') (v =: v + see)
            cell q =: v; q =: q + 1; i =: i + 1)

  ------------------------------------------------------------------------------------------ THE TWO SEATS
  -- is it the computer's turn to play: where nobody has gone on; or, after a stone of yours or a change of seats, anywhere. When the memory is full it only has its old answers
  due <- part "due" 1 0 $ \[] -> do
    h <- new (line at)
    when' (view + menu /=. 0 ||. next h ==. you ||. over [h] /=. 0) (back 0)
    when' (asking ==. 0 &&. on h /=. 0) (back 0)
    when' ((count ==. boards ||. at ==. longest) &&. answer [h] ==. 0) (back 0)
    back 1
  -- where the corners are, who you are, and which of the two views the screen shows
  aim <- part "aim" 2 0 $ \[] -> do
    c <- reg; t <- new 0
    when' (you ==. 2) (t =: 1)
    ifElse (menu /=. 0) (do { c =: pick + 1; c =: (((c .<< 1) + c) .<< 5) + 34 }) $
      ifElse (view /=. 0) (do { c =: N 992; t =: t + 4 }) $ do
        c =: placeOf [hand] + 1
        when' ((flash .& 4) /=. 0) (c =: N 992)
        when' (due [] /=. 0) (t =: t + 2)
    corners c (N 992); who t 0
  -- along this branch, and there it is your turn
  onward <- part "onward" 1 1 $ \[w] -> do { h <- new (line at); when' (on h /=. w) (on h =: w); run (lay [at, w]); at =: at + 1; asking =: 0; run (rest []) }
  -- a stone by your hand. Where somebody has gone on already you may also lay one for the computer: what if it had answered there? If it cannot be laid, the corners blink
  stone <- part "stone" 2 1 $ \[m] -> do
    h <- new (line at)
    block $ \cannot -> do
      when' (over [h] /=. 0) cannot
      when' (follow [m, yours] ==. 0) $ do
        when' (next h /=. you &&. on h ==. 0) cannot
        when' (count ==. boards ||. at ==. longest) cannot
        run (catch [at, 1]); when' (tell [1, m] /=. 0) cannot
        run (grow [m, yours]); stand =: line at
      run (adopt [line at]); asking =: 1; run (rest []); back 0
    flash =: 24; moved =: 1
  -- the computer's stone: what its level has chosen here when the board was read. You may have laid the same one for it before
  plays <- part "plays" 2 0 $ \[] -> do
    m <- new (choice (line at))
    when' (follow [m, its] ==. 0) $ do { run (catch [at, 1]); run (tell [1, m]); run (grow [m, its]); stand =: line at }
    run (adopt [line at]); asking =: 0; run (rest [])
  -- the network reads the board you stand on (1), or reads it as if the other side were next (2), or a board that could come (3)
  look <- part "look" 2 1 $ \[n] -> do { when' (n /=. 3) (askedFor =: line at); run (catch [at, n]); d <- new 3; when' (n ==. 2) (d =: 4); run (tell [d, 0]); looks =: n }
  -- what it has said goes to the page of the board it was asked about. The five ideas, the level's choice and the count need the rules, and these can only go to a board of your line, and one or two stones beyond it.
  -- If you have gone elsewhere by now, it is asked again another time
  told <- part "told" 2 0 $ \[] -> do
    b <- new askedFor; n <- new looks; i <- reg; l <- reg; d <- reg; t <- new 0
    looks =: 0; when' (b <. 0) (back 0)
    when' (n /=. 2) $ do
      i =: b; when' (b >=. second) (i =: up b)
      d =: deep i; when' (end <. d) (back 0); when' (line d /=. i) (back 0)
      run (catch [d, n])
      rank level 0; while ((answers 0 .& 2) ==. 0) (pure ())
      -- a thought gets the next page of the ring; the oldest one makes room
      when' (n ==. 3) $ do
        i =: second + ring; ring =: ring + 1; when' (ring ==. boards) (ring =: 0)
        move i =: guess + readOnce + white - (move b .& white); up i =: b; from' link 0; Next b =: i; b =: i
        when' ((heard .>> 2) ==. i) (heard =: -1)
      mapM_ (\k -> idea k b =: liked (N k)) [0 .. 4]
      l =: N pass; when' (passes 0 ==. 0) (l =: chosen 0)
      choice b =: l; follows b =: 0
    -- it speaks for the side that is next: we keep everything as Black sees it
    i =: next b; when' (n ==. 2) (i =: 3 - i)
    l =: itsLead 0; d =: odds 0; when' (i ==. 2) $ do { l =: 0 - l; d =: 0 - d; t =: 256 }
    i =: 32; when' (n ==. 2) (i =: 256); from' i 0
    i =: 0; while (i <. 181) $ do { Next b =: owners (t + i); i =: i + 1 }
    dirty =: 1
    when' (n ==. 2) $ do { smaller l 4095; larger l (-4095); other b =: l; move b =: (move b .| readBoth); back 0 }
    -- a game that is over is counted: the points of both, less a point for every stone that one side has played more, less 6.5. Given stones count as played, and then it is only half a point
    when' (n ==. 1) $ when' (over [b] /=. 0) $ do
      l =: counted 0 - counted 1 - given; i =: b
      while (i /=. 0) $ do { when' ((move i .& N 511) <. N pass) $ do { l =: l - 1; when' (next i ==. 1) (l =: l + 2) }; i =: up i }
      l =: (l .<< 3) + (l .<< 1); ifElse (given ==. 0) (l =: l - 65) (l =: l - 5)
    smaller l 4095; larger l (-4095)
    lead b =: l; chance b =: surely ((d .<< 2) - (d .>> 2) - (d .>> 3))
    -- has somebody gone there in the meantime? Then that board knows it at once
    when' (n ==. 3) $ do
      when' (askedFor <. second) $ do { i =: wayTo [askedFor, guess]; when' (i /=. 0) (run (adopt [i])) }
      back 0
    mapM_ (\k -> ahead k b =: 0) [0 .. 4]; move b =: (move b .| readOnce); stale =: 1; run (climb [b])
    -- won alone, and without given stones: the next level is open
    when' (given ==. 0 &&. won [b] /=. 0) $ when' (alone [b] /=. 0) $ do { l =: level + 1; smaller l 9; larger open' l }
  -- one game at a time: a new one takes the place of the old one, with all its tries and thoughts
  fresh <- part "fresh" 0 0 $ \[] -> do
    you =: you'; level =: level'; given =: given'
    ifElse (given ==. 0) (move 0 =: N (start + 512)) (move 0 =: N start)
    mapM_ (\w -> w 0 =: 0) [up, beside, on, deep]; mapM_ (\w -> w 0 =: unknown) [lead, other, best]
    count =: 1; mapM_ (=: 0) [at, end, line 0, view, menu, pick, asking, flash, still, aloft, ring, sees, glides]; mapM_ (=: (-1)) [stand, askedFor, heard]
    hand =: 180; stale =: 1; dirty =: 1

  ------------------------------------------------------------------------------------------ THE GAME
  let hit n c = when' ((fire .& N (2 ^ (n :: Int))) /=. 0) c
      big = (old .& N 32) /=. 0
      swap = do { you =: 3 - you; asking =: 1; aloft =: 0; still =: 0; stale =: 1; dirty =: 1 }
      lies = when' (stale /=. 0) (run (layout []))
      between lo hi x = do { smaller x hi; larger x lo }
      rests' = do { asking =: 0; run (rest []) }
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
        dx =: 0; dy =: 0; hit 2 (dx =: -1); hit 3 (dx =: dx + 1); hit 0 (dy =: -1); hit 1 (dy =: dy + 1)
        -- THE MENU
        whenFar (menu /=. 0) $ do
          dirty =: 1
          hit 14 (goes (menu =: 0) out)
          hit 15 (goes (ifElse (menu ==. 2) (run (fresh [])) (do { menu =: 0; swap })) out)
          hit 5 (goes (ifElse (menu ==. 2) (do { menu =: 1; pick =: 2 }) (menu =: 0)) out)
          pick =: pick + dy; between 0 (menu + 1) pick
          when' (menu ==. 2 &&. dx /=. 0) $ do
            when' (pick ==. 0) $ do { you' =: 1; when' (dx >. 0) (you' =: 2) }
            when' (pick ==. 1) $ do { level' =: level' + dx; between 1 open' level' }
            -- no stones, or 2 to 9
            when' (pick ==. 2) $ do { given' =: given' + dx; when' (given' ==. 1) (given' =: dx + 1); between 0 9 given' }
          hit 4 $ ifElse (menu ==. 2) (ifElse (pick ==. 3) (run (fresh [])) (pick =: pick + 1)) $ do
            when' (pick ==. 2) $ goes (do { menu =: 2; pick =: 3 }) out
            menu =: 0; ifElse (pick ==. 1) swap (do { view =: 0; aloft =: 0; run (stone [N pass]) })
          out
        hit 14 (goes (do { menu =: 1; pick =: 0; you' =: you; level' =: open'; given' =: given; dirty =: 1 }) out)
        hit 15 (goes swap out)
        -- THE MAP
        whenFar (view /=. 0) $ do
          dirty =: 1; lies
          when' ((fire .& N 80) /=. 0) $ do
            when' (aloft /=. 0) $ do { i <- new (hangs [line at]); when' (i /=. 0) $ do { from' (i + 8) 0; hand =: Next (line at) } }
            aloft =: 0; view =: 0; out
          hit 5 $ do { run (goto [cameEnd]); at =: cameAt; view =: 0; aloft =: 0; rests'; out }
          hit 7 (run (search []))
          ifElse (aloft /=. 0 &&. (fire .& N 768) /=. 0) (hit 8 (aloft =: 0)) $ do
            hit 8 (ifElse big (at =: stop [-1]) (when' (at /=. 0) (at =: at - 1)))
            hit 9 (ifElse big (at =: stop [1]) (when' (at <. end) (at =: at + 1)))
          i <- new 1; when' big (i =: 6)
          while (i /=. 0) $ do
            when' (aloft /=. 0) (when' (hangs [line at] ==. 0) (aloft =: 0))
            when' (dx /=. 0) (run (along [dx])); when' (dy /=. 0) (run (across [dy]))
            i =: i - 1
          rests'; out
        -- THE BOARD
        hit 6 (goes (do { view =: 1; cameAt =: at; cameEnd =: line end; glides =: 0; dirty =: 1 }) out)
        hit 7 $ when' ((move (line at) .& readOnce) /=. 0 &&. over [line at] ==. 0) $ do { h <- new (idea 0 (line at)); when' (h <. N pass) (hand =: h); dirty =: 1 }
        hit 8 (do { ifElse big (at =: stop [-1]) (when' (at /=. 0) (at =: at - 1)); rests' })
        hit 9 $ do
          ifElse big (at =: stop [1]) $ do
            scope $ do { w <- new (wayTo [line at, hand]); when' (w /=. 0) $ do { when' (on (line at) /=. w) (on (line at) =: w); run (lay [at, w]) } }
            when' (at <. end) (at =: at + 1)
          rests'
        when' ((dx .| dy) /=. 0) $ do
          moved =: 1
          ifElse hinted
            (do -- from one of the five ideas to the next: for that the board after it is shown
               dirty =: 1
               k <- new (-1); mapM_ (\i -> when' (idea i (line at) ==. hand) (k =: N (fromIntegral i))) [4, 3 .. 0]
               k =: k + dx + dy; between 0 4 k
               block $ \found -> loop $ \_ _ -> do { from' (k + 9) 0; v <- new (Next (line at)); when' (v <. N pass) $ do { hand =: v; found }; when' (k ==. 0) found; k =: k - 1 })
            (do when' big $ do { dx =: (dx .<< 2) + (dx .<< 1); dy =: (dy .<< 2) + (dy .<< 1) }
                r <- new (rowOf hand); c <- new (hand - (r .<< 4) - (r .<< 1) - r)
                r =: r + dy; between 0 18 r; c =: c + dx; between 0 18 c; hand =: (r .<< 4) + (r .<< 1) + r + c)
        hit 4 (goes (run (stone [hand])) out)
        hit 5 $ do { v <- new (move (line at) .& N 511); when' (v <. N pass) (hand =: v); moved =: 1 }

    -- 2. THE NETWORK. Its answer first; then the computer's stone; and when you think, it reads the board you stand on, once for each side, and then the boards that could come
    when' (looks /=. 0) $ when' ((answers 0 .& 1) /=. 0) (run (told []))
    when' (still >=. 16) $
      ifElse (due [] /=. 0)
        (do w <- new (answer [line at])
            ifElse (w /=. 0) (run (onward [w])) $ ifElse ((move (line at) .& readOnce) /=. 0) (run (plays [])) (when' (looks ==. 0) (run (look [1]))))
        (when' (looks ==. 0) $
            ifElse ((move (line at) .& readOnce) ==. 0) (run (look [1])) $
              ifElse ((move (line at) .& readBoth) ==. 0 &&. over [line at] ==. 0) (run (look [2])) (when' (ponder [] /=. 0) (run (look [3]))))

    -- 3. THE SCREEN, as soon as it has shown the last page
    when' (showing 0 ==. 0) $ do
      ifElse (dirty /=. 0)
        (do dirty =: 0; moved =: 0
            ifElse (menu /=. 0) (do { lies; sees =: 0; run (choices []); run (lands []); run (show' []) }) $
              ifElse (view /=. 0) (do { lies; run (hill []) }) (do { run (catch [at, 1]); run (board []); run (ideas []); run (sides []); run (lands []); run (show' []) })
            run (aim []); turn 1 0) $
        when' (moved /=. 0) $ do { moved =: 0; run (aim []); turn 0 0 }
    rests (((dirty + moved + flash) .<< 2) + looks) still

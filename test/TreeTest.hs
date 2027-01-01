-- | The circuit's tree of moves ("Tree"), held to a plain one: a tree as you would draw it on paper, and a finger on one of its boards.
-- Both get the same walks, made up at random: stones played, L, R, a jump to a fork, the next way, a chance to win from the network. After every step
-- everything the circuit tells and keeps must be what the plain tree says. The circuit's memory starts full of rubbish, as on the chip.
--   TreeTest [games] [steps a game]
module Main (main) where

import Control.Exception (IOException, try)
import Control.Monad
import Data.Array.IO
import Data.Bits
import Data.IORef
import Data.List (elemIndex, findIndex, foldl')
import System.Environment (getArgs)
import System.Exit
import Prelude hiding (last)
import Tree

-- THE PLAIN TREE ---------------------------------------------------------------------------------------------------------------------------------
-- | A board: the move that made it, Black's chance, which way on was taken last, and the ways on in the order they were played.
data Rose = Rose { made :: Move, chance :: Sight, lately :: Int, ways :: [Rose] }
-- | The finger: the board under it, and all boards above it, each with the number of the way that leads down.
data Finger = Finger { under :: Rose, above :: [(Rose, Int)] }

up, down :: Finger -> Finger
up (Finger r ((p, i) : a)) = Finger p { lately = i, ways = [ if k == i then r else q | (k, q) <- zip [0 ..] (ways p) ] } a
up f = f
down f = into (lately (under f)) f
into :: Int -> Finger -> Finger
into i (Finger r a) = Finger (ways r !! i) ((r { lately = i }, i) : a)

deep :: Finger -> Int
deep = length . above

-- | The line: from the start through this board, and then always the way taken last.
line :: Finger -> [Rose]
line f = reverse (map fst (tail' (scanUp f))) ++ onwards (under f)
 where
  scanUp g = (under g, ()) : if null (above g) then [] else scanUp (up g)
  tail' = drop 1
  onwards r = r : if null (ways r) then [] else onwards (ways r !! lately r)

isFork :: Rose -> Bool
isFork r = length (ways r) > 1

grow :: Move -> Finger -> Finger
grow m f = let r = under f; r' = r { ways = ways r ++ [Rose m (chance r) 0 []] } in into (length (ways r)) f { under = r' }

forkBefore, forkAfter :: Finger -> Int
forkBefore f = maximum (0 : [ k | (k, r) <- zip [0 .. deep f - 1] (line f), isFork r ])
forkAfter f = let l = line f in minimum (length l - 1 : [ k | (k, r) <- zip [0 ..] l, k > deep f, isFork r ])

-- THE CIRCUIT, with its memory --------------------------------------------------------------------------------------------------------------------
data Chip = Chip { state :: IORef T, shows' :: IORef Sees, mBy :: IOArray Int Move, mBeside, mWay :: IOArray Int Node, mSight :: IOArray Int Sight
                 , mLine :: IOArray Int (Node, Move), mMark :: IOArray Int (Node, Nr), mRow :: IOArray Int (Sight, Bool), spent :: IORef Int, slowest :: IORef Int }

-- | One tick: the memory is read where the next state looks, before this tick's writing.
clock :: Chip -> Maybe Ask -> IO ()
clock c a = do
  t <- readIORef (state c); s <- readIORef (shows' c)
  let (t', w) = tick t (a, s); (n, k) = looks 0 t'; n' = fromIntegral n
  s' <- Sees <$> readArray (mBy c) n' <*> readArray (mBeside c) n' <*> readArray (mWay c) n' <*> readArray (mSight c) n' <*> readArray (mLine c) (fromIntegral k)
  let put :: IOArray Int a -> Maybe (Int, a) -> IO ()
      put m = mapM_ (uncurry (writeArray m)); at' (i, v) = (fromIntegral i, v)
  put (mBy c) (at' <$> toBy w); put (mBeside c) (at' <$> toBeside w); put (mWay c) (at' <$> toWay w); put (mSight c) (at' <$> toSight w)
  put (mLine c) (at' <$> toLine w); put (mMark c) (at' <$> toMark w); put (mRow c) (at' <$> toRow w)
  writeIORef (state c) t'; writeIORef (shows' c) s'; modifyIORef' (spent c) (+ 1)

told :: Chip -> IO Told
told c = tells <$> readIORef (state c) <*> readIORef (shows' c)

-- | Ask, and wait until it is free again.
asks :: Chip -> Ask -> IO Told
asks c a = do
  from <- readIORef (spent c); clock c (Just a)
  let wait n = do { x <- told c; if free x then pure x else if n > (5000 :: Int) then fail ("no answer to " ++ show a) else clock c Nothing >> wait (n + 1) }
  x <- wait 0; to <- readIORef (spent c); modifyIORef' (slowest c) (max (to - from)); pure x

-- CHANCE -----------------------------------------------------------------------------------------------------------------------------------------
type Dice = IORef Word
roll :: Dice -> Int -> IO Int
roll d n = do { x0 <- readIORef d; let { x1 = x0 `xor` (x0 `shiftL` 13); x2 = x1 `xor` (x1 `shiftR` 7); x3 = x2 `xor` (x2 `shiftL` 17) }; writeIORef d x3; pure (fromIntegral ((x3 `shiftR` 11) `mod` fromIntegral n)) }

main :: IO ()
main = do
  a <- getArgs
  let (games, steps) = case map read a of { [g, s] -> (g, s); [g] -> (g, 4000); _ -> (40, 4000) } :: (Int, Int)
  dice <- newIORef 88172645463325252
  let junk :: Num b => IO (IOArray Int b)
      junk = newListArray (0, 1023) =<< replicateM 1024 (fromIntegral <$> roll dice 1024)
      pairs :: (Num b) => Int -> (Int -> d) -> IO (IOArray Int (b, d))
      pairs n f = newListArray (0, 511) =<< replicateM 512 ((\x y -> (fromIntegral x, f y)) <$> roll dice 1024 <*> roll dice n)
  chip <- Chip <$> newIORef start <*> newIORef (Sees pass 0 0 0 (0, pass)) <*> (newListArray (0, 1023) =<< replicateM 1024 ((\x y -> (fromIntegral x, fromIntegral y)) <$> roll dice 19 <*> roll dice 19)) <*> junk <*> junk <*> junk
               <*> pairs 19 (\y -> (fromIntegral y, 3)) <*> pairs 16 fromIntegral <*> pairs 2 (== 1) <*> newIORef 0 <*> newIORef 0
  wrong <- newIORef []; tally <- newIORef (replicate 9 0 :: [Int])
  let count k = modifyIORef' tally (\l -> [ if i == k then v + 1 else v | (i, v) <- zip [0 ..] l ])
      say what = modifyIORef' wrong (what :)
      same :: (Eq b, Show b) => String -> b -> b -> IO ()
      same what got want = unless (got == want) (say (what ++ ": " ++ show got ++ ", wanted " ++ show want))
      -- the finger is on a board: the circuit goes there too, and then everything is compared
      arrive f = do
        x <- asks chip (Arrive (fromIntegral (deep f))); t <- readIORef (state chip)
        let l = line f; r = under f; n = length l - 1
        same "the end of the line" (fromIntegral (end x)) n; same "a fork here" (many x) (isFork r); same "its chance" (mine t) (chance r)
        got <- forM [1 .. n] (fmap snd . readArray (mLine chip)); same "the moves of the line" got (map made (drop 1 l))
        rows <- forM [0 .. n] (readArray (mRow chip)); same "the chances beside the board" rows [ (chance q, isFork q) | q <- l ]
        marks <- filter ((/= 0) . snd) <$> forM [0 .. 360] (\p -> (\(k, v) -> (p, if k == node t then v else 0)) <$> readArray (mMark chip) p)
        let want = [ (fromIntegral (spotOf (made q)), fromIntegral (min 15 k)) | (k, q) <- zip [1 :: Int ..] (filter ((/= pass) . made) (ways r)) ]
        same "the ways on the board" marks (sortOn' want)
        when (length (ways r) > 1) (count 0); when (length (ways r) > 14) (count 1); when (n == 511) (count 2)
      sortOn' = foldl' (\acc e -> takeWhile (< e) acc ++ [e] ++ dropWhile (< e) acc) []
      anyMove = do { k <- roll dice 30; if k == 0 then pure pass else (\x y -> (fromIntegral x, fromIntegral y)) <$> roll dice 19 <*> roll dice 19 }
      -- one step of a walk. "Deep" is how much this game likes to go on rather than back
      go deepness f = do
        bad <- readIORef wrong; k <- roll dice 100
        if not (null bad) then pure f else if
          k < deepness then stone f =<< anyMove else if
          k < deepness + 12 then (if deep f == 0 then pure f else let g = up f in g <$ arrive g) else if
          k < deepness + 20 then (if null (ways (under f)) then pure f else let g = down f in g <$ arrive g) else if
          k < deepness + 26 then (case ways (under f) of { [] -> pure f; w -> do { i <- roll dice (length w); stone f (made (w !! i)) } }) else if
          k < deepness + 32 then nextWay f else if
          k < deepness + 40 then toFork f else do
            v <- fromIntegral <$> roll dice 57; void (asks chip (Saw v)); let { g = f { under = (under f) { chance = v } } }; count 5; g <$ arrive g
      -- the next stone: from one of the ways, or from a point where none goes. A pass is passed over
      nextWay f = do
        let w = map made (ways (under f)); n = length w
        if n < 2 then pure f else do
          i <- roll dice (n + 1)
          let from = if i < n then w !! i else (30, 30); to = head (filter (/= pass) [ w !! (k `mod` n) | k <- [if i < n then i + 1 else 0 ..] ])
          x <- asks chip (Turn from); same "the next way" (turned x) to; count 3; pure f
      toFork f = do
        on <- (== 0) <$> roll dice 2; x <- asks chip (Fork on)
        let to = if on then forkAfter f else forkBefore f
            g = if on then iterate down f !! (to - deep f) else iterate up f !! (deep f - to)
        same (if on then "the next fork" else "the last fork") (fromIntegral (there x)) to; count 4; g <$ arrive g
      -- a stone: along a way that is there already, or a new way, if there is room
      stone f m = do
        x <- asks chip (Follow m)
        case findIndex ((== m) . made) (ways (under f)) of
          Just i  -> do { same "there is such a way" (found x) True; count 6; let { g = into i f }; g <$ arrive g }
          Nothing -> do
            same "there is no such way" (found x) False; n <- count' f
            same "no room for another board" (crowded x) (n == 1024)
            if crowded x then f <$ count 7 else if deep f == 511 then pure f else do { void (asks chip (Grow m)); count 8; let { g = grow m f }; g <$ arrive g }
      count' f = let top = under (iterate up f !! deep f); size r = 1 + sum (map size (ways r)) in pure (size top)
  forM_ [1 .. games] $ \g -> do
    bad <- readIORef wrong
    when (null bad) $ do
      void (asks chip Fresh); let { f0 = Finger (Rose pass even' 0 []) [] }; arrive f0
      deepness <- (\r -> [25, 40, 55, 58] !! (r `mod` 4)) <$> pure g
      r <- try (foldM (\f _ -> go deepness f) f0 [1 .. steps])
      either (\e -> say (show (e :: IOException))) (const (pure ())) r
  bad <- readIORef wrong; t <- readIORef tally; n <- readIORef (spent chip); s <- readIORef (slowest chip)
  let [forks, crowdedForks, longest, turns, jumps, looksSeen, followed, noRoom, grown] = t
  putStrLn ("tree of moves: " ++ show games ++ " games, " ++ show grown ++ " new boards, " ++ show followed ++ " ways followed, " ++ show turns ++ " times the next way, " ++ show jumps ++ " jumps to a fork, " ++ show looksSeen ++ " chances; "
            ++ show forks ++ " times at a fork, " ++ show crowdedForks ++ " at one with 15 ways or more, " ++ show longest ++ " times on a line of 511 moves, " ++ show noRoom ++ " times no room; " ++ show n ++ " ticks, the slowest answer " ++ show s)
  mapM_ (putStrLn . ("WRONG: " ++) . take 300) (reverse bad)
  let enough = and [forks > 0, crowdedForks > 0, longest > 0, noRoom > 0]
  unless enough (putStrLn "WRONG: a case never came up")
  if null bad && enough then putStrLn "PASS" else putStrLn "FAIL" >> exitWith (ExitFailure 1)
 where _ = elemIndex (0 :: Int) []

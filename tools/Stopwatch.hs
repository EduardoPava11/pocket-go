-- | How long one look of the network takes: not simulated, but reckoned from its instructions (katago19.asm) and from the way the circuit works them off
-- (src/Net.hs, src/Pictures.hs, src/Sdram.hs). So a change to the design can be judged in a second, before anybody builds it.
--   runghc-9.8.4 -package-env - tools/Stopwatch.hs
-- It is held to three designs that were built and simulated, tick by tick: within 6 in 100 of each.
module Main (main) where

import Data.List (sortOn)
import qualified Data.Map.Strict as M
import System.Environment (getArgs)
import Text.Printf

-- | An instruction has two halves: a layer's input is read, through its curve; and the multipliers run, once for every channel that comes out.
data Read' = Read' { from :: Char, channels :: Int }                       -- which picture, how many channels
data Run   = Run { wide :: Bool, ins, outs :: Int, adds :: Bool }          -- 1 x 1 or 3 x 3, channels in and out, added to what is there already
type Ins   = (Maybe Read', Maybe Run)

parse :: String -> [Ins]
parse t = [ go (words a) | l <- drop 2 (lines t), let a = takeWhile (/= ';') l, not (null (words a)), take 4 l /= "halt" ]
 where
  go ("curve" : (p : _) : n : r) = (Just (Read' p (read n)), runs (dropWhile (== "pool") r))
  go r                           = (Nothing, runs r)
  runs (k : i : ">" : o : how : _) = Just (Run (k == "run1") (read i) (read o) (how == "add"))
  runs _                           = Nothing

-- | A design: how much quicker the multipliers run than the core's clock of 74.25 MHz; how many numbers of 16 bits the memory chip moves in a tick of
-- that clock; how many a memory of the pictures' own moves, if they have one; and whether the pictures stay inside our chip.
data Design = Design { title :: String, speed, memory :: Double, apart :: Maybe Double, inside :: Bool }

points :: Double
points = 361

-- | What an instruction costs, in ticks of 74.25 MHz. Multipliers and memory work side by side, so the slower of the two counts.
cost :: Design -> Ins -> [(String, Double)]
cost d (r, q) = ("instructions, curves, ratios", header) : ("waiting for the last answers", 61) : maybe [] reading r ++ maybe [] running q
 where
  moved n    = n / memory d
  refreshing = 1 + 12 / 825 + 6 / 512                                      -- the memory's refresh, and a new row every 1,024 numbers
  word       = moved 3 * refreshing                                        -- a word of the tape: 48 bits
  header     = max 1 word * (2 + maybe 0 ((+ 256) . fromIntegral . channels) r + maybe 0 (fromIntegral . outs) q)
  fetch      = maybe (moved (3 + 368 + 3) * refreshing) ((368 + 20) /) (apart d)         -- a channel of a picture: open its row, the points, close it
  store      = maybe (moved (3 + 362 + 7) * refreshing) ((362 + 20) /) (apart d)
  -- two channels at a time. The board itself never leaves the chip
  reading h  = let quick = points / speed d; board = from h == 'V' || maybe False ((== 22) . ins) q
               in [("reading a layer's input", fromIntegral ((channels h + 1) `div` 2) * (if board || inside d then quick else max quick (2 * fetch)))]
  running l  = let page = if wide l then 198 else 22                       -- so many inputs at a time: 198 multipliers, 9 for each input of a 3 x 3 layer
                   passes = fromIntegral ((ins l + page - 1) `div` page); weights = 33 * word * passes
                   pictures = if inside d then 0 else store + (if adds l then fetch else 0)
                   carrying = maybe (weights + pictures) (const (max weights pictures)) (apart d)
               in [(if wide l then "multiplying, 1 x 1 layers" else "multiplying, 3 x 3 layers", fromIntegral (outs l) * max (passes * points / speed d) carrying)]

total :: Design -> [Ins] -> Double
total d = sum . map snd . concatMap (cost d)

main :: IO ()
main = do
  a <- getArgs; is <- parse <$> readFile (case a of { f : _ -> f; _ -> "katago19.asm" })
  let today = Design "today: weights and pictures in one memory, at 111.375 MHz" 1 1.5 Nothing False
      million d = total d is / 1e6
      built = [ (today { title = "pictures inside the chip, memory at 148.5 MHz", memory = 2, inside = True }, 51.4), (today { title = "pictures outside, memory at 148.5 MHz", memory = 2 }, 56.5), (today, 60.0) ]
      off = [ 100 * (million d / m - 1) | (d, m) <- built ]
  putStrLn "RECKONED AND SIMULATED, millions of ticks a look"
  sequence_ [ printf "  %-60s %5.1f  %5.1f  %+.1f in 100\n" (title d) (million d) m o | ((d, m), o) <- zip built off ]
  putStrLn "WHERE A LOOK GOES TODAY"
  sequence_ [ printf "  %-60s %5.1f million, %2.0f in 100\n" n (t / 1e6) (100 * t / total today is) | (n, t) <- sortOn (negate . snd) (M.toList (M.fromListWith (+) (concatMap (cost today) is))) ]
  let products = sum [ fromIntegral (ins q * outs q * (if wide q then 1 else 9)) * points | (_, Just q) <- is ] :: Double
  printf "  %.2f billion multiplications, 198 at a time: the multipliers are busy %.0f in 100 of the time\n" (products / 1e9) (100 * products / 198 / total today is)
  putStrLn "WHAT IF"
  sequence_ [ printf "  %-60s %5.1f million, %.2f seconds a look\n" (title d) (million d) (million d / 74.25)
            | d <- [ today, today { title = "the pictures in the two idle memories, all else as today", apart = Just 1.8 }, today { title = "the multipliers at twice the clock", speed = 2 }
                   , today { title = "both", speed = 2, apart = Just 1.8 } ] ]
  putStrLn (if all ((< 6) . abs) off then "PASS" else "FAIL: it no longer agrees with the simulator")

-- | The machine for twice the clock (src/Quick3x3.hs) gives the sums of the one in the game (src/Conv3x3.hs): five passes of one channel, then three of another,
-- back to back, and in those three every number is as big as it can be. Then once more with one weight one higher: that must be seen.
module Main (main) where

import Prelude
import Clash.Prelude (HiddenClockResetEnable, Index, Signal, System, Vec (..), clockGen, enableGen, fromList, iterateI, resetGen, sampleN, withClockResetEnable)
import qualified Clash.Prelude as C
import Data.List (elemIndex)
import qualified Conv3x3 as Game
import qualified Quick3x3 as Quick

type Machine = forall dom. HiddenClockResetEnable dom => Signal dom (Maybe (Bool, Bool, Vec Game.Lanes Game.Pixel)) -> Signal dom (Maybe (Vec 3 Game.Weight)) -> Signal dom (Maybe (Index Game.Points, Game.Total))

chance :: Int -> [Int]
chance = drop 5 . map (`div` 65536) . iterate (\s -> (s * 1103515245 + 12345) `mod` 2147483648)

passes, size :: Int
passes = 8
size   = C.natToNum @Game.Points

weights :: Int -> Int -> [Maybe (Vec 3 Game.Weight)]
weights more k = threes (zipWith (\i x -> if k >= 5 then minBound else fromIntegral (x `mod` 255 - 128 + (if i == 100 && k == 2 then more else 0))) [0 :: Int ..] (take 198 (chance (k * 77 + 5))))
 where threes (a : b : c : r) = Just (a :> b :> c :> Nil) : threes r
       threes _               = []

points :: Int -> [Maybe (Bool, Bool, Vec Game.Lanes Game.Pixel)]
points k = [ Just (k == 0 || k == 5, k == 4 || k == 7, C.map (\l -> if k >= 5 then minBound else fromIntegral (head (chance (k * 1000003 + i * 101 + l)) `mod` 512 - 256)) (iterateI (+ 1) 0)) | i <- [0 .. size - 1] ]

run :: Int -> Machine -> [Maybe (Int, Integer)]
run more m = fmap (\(i, t) -> (fromIntegral i, fromIntegral t)) <$> sampleN (length ps + 60) (withClockResetEnable (clockGen @System) resetGen enableGen (m (fromList (ps ++ repeat Nothing)) (fromList (ws ++ repeat Nothing))))
 where
  ps = replicate 80 Nothing ++ concatMap points [0 .. passes - 1]
  ws = replicate 5 Nothing ++ weights more 0 ++ replicate (80 + 60 - 71) Nothing ++ concat [ weights more k ++ replicate (size - 66) Nothing | k <- [1 .. passes - 1] ]

main :: IO ()
main = do
  let game = run 0 Game.conv3x3; quick = run 0 Quick.conv3x3; other = run 1 Quick.conv3x3
      sums l = [ s | Just s <- l ]; first l = elemIndex True (map (/= Nothing) l); late = (-) <$> first quick <*> first game
      ok = length (sums game) == 2 * size && sums game == sums quick; seen = sums other /= sums game
  putStrLn ("the machine for twice the clock: " ++ show (length (sums game)) ++ " sums, from " ++ show (minimum (map snd (sums game))) ++ " to " ++ show (maximum (map snd (sums game)))
    ++ (if ok then ", all the same, " else ", DIFFERENT, ") ++ maybe "?" show late ++ " ticks later; one weight one higher is " ++ (if seen then "seen" else "NOT SEEN"))
  putStrLn (if ok && seen && late == Just 2 then "PASS" else "FAIL")

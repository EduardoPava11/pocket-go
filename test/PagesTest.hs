-- | The way to the two memory chips (src/Pages.hs) leads to every one of their 32,768 pages. Words are written all over both of them, some twice, and read back in another order; the chips are played by a plain table.
-- How fast they are, and everything else that their data sheet asks for, is the matter of the strict models (game/chip.h, test/maze_model.v). Whole games only ever come to the first pages of each chip, so this is the only test
-- of the last ones. Then the same with three faults on the wires: those must be seen.
module Main (main) where

import Prelude
import Clash.Prelude (BitVector, NFDataX (..), Signal, System, clockGen, enableGen, fromList, resetGen, sampleN, unbundle, withClockResetEnable)
import qualified Clash.Prelude as C
import Data.Bits (shiftL, xor)
import qualified Data.Map.Strict as M
import Map (Page)
import Pages

-- | What lies in the chips: half and address, and the word. And the address that each half took in last
data Chips = Chips (M.Map (Int, Integer) (BitVector 16)) (M.Map Int Integer)
instance NFDataX Chips where { deepErrorX = C.errorX; rnfX c = c `seq` (); hasUndefined _ = False; ensureSpine = id }

-- | One tick: who is awake takes in the address and the word, and who shall speak does. Everybody else says rubbish
step :: Chips -> Wires -> (Chips, (BitVector 16, BitVector 16))
step (Chips mem took) w = (Chips mem' took', (from 0, from 2))
 where
  awake = [ k | (k, True) <- zip [0 ..] [half0 w, half1 w, half2 w, half3 w] ]
  took' = if takeAddress w then foldr (\k -> M.insert k (toInteger (upper w) * 65536 + toInteger (says w))) took awake else took
  mem'  = if write w then foldr (\k -> M.insert (k, M.findWithDefault 0 k took) (says w)) mem awake else mem
  from c = case [ k | answer w, k <- awake, k == c || k == c + 1 ] of { [k] -> M.findWithDefault 0xDEAD (k, M.findWithDefault 0 k took') mem'; _ -> 0xDEAD }

type Order = (Page, C.Unsigned 9, Maybe (BitVector 16))

-- | What is read, order by order, through wires that somebody may have changed
run :: (Wires -> Wires) -> ((BitVector 16, BitVector 16) -> (BitVector 16, BitVector 16)) -> [Order] -> [BitVector 16]
run out back orders = [ r | (Just r, (_, _, Nothing)) <- zip (filter (/= Nothing) (sampleN (16 * length orders + 20) done)) orders ]
 where
  done = withClockResetEnable (clockGen @System) resetGen enableGen circuit :: Signal System (Maybe (BitVector 16))
  circuit :: C.HiddenClockResetEnable dom => Signal dom (Maybe (BitVector 16))
  circuit = r where { (r, wires) = pages (fromList (replicate 4 Nothing ++ concatMap (\o -> Just o : replicate 15 Nothing) orders ++ repeat Nothing)) a b; (a, b) = unbundle (back <$> C.mealy step (Chips M.empty M.empty) (out <$> wires)) }

chance :: Int -> [Int]
chance = drop 5 . map (`div` 65536) . iterate (\s -> (s * 1103515245 + 12345) `mod` 2147483648)

main :: IO ()
main = do
  -- every place is written together with the 24 that differ from it in a single wire of the address: if one of those wires is dead, two of them are the same place
  let bases = [0, 8191 * 512, 16383 * 512, 16384 * 512, 32766 * 512] ++ zipWith (\p w -> p * 512 + w) (map (`mod` 32767) (take 95 (chance 3))) (map (`mod` 437) (chance 5)) :: [Int]
      writes = zip (concat [ b : [ b `xor` (1 `shiftL` k) | k <- [0 .. 23] ] | b <- bases ]) (map (`mod` 32768) (chance 7)); again = [ (x, 65535 - v) | (i, (x, v)) <- zip [0 :: Int ..] writes, i `mod` 7 == 2 ]; told = writes ++ again
      table = M.fromList told; asked = reverse (M.keys table); place x = (fromIntegral (x `div` 512), fromIntegral (x `mod` 512))
      orders = [ (p, w, Just (fromIntegral v)) | (x, v) <- told, let (p, w) = place x ] ++ [ (p, w, Nothing) | (p, w) <- map place asked ]
      must = [ fromIntegral (table M.! k) | k <- asked ]; same = run id id orders == must
      faults = [ run (\w -> w { half2 = half2 w || half3 w, half3 = False }) id orders, run id (\(a, _) -> (a, a)) orders, run (\w -> w { upper = upper w C..&. 31 }) id orders ]; seen = length (filter (/= must) faults)
      halves = [ length (filter ((== h) . (`div` 4194304)) asked) | h <- [0 .. 3] ]
  putStrLn ("the two memory chips: " ++ show (length told) ++ " words written, " ++ show (length asked) ++ " read back, from the four halves " ++ show halves ++ "; " ++ show seen ++ " of 3 faults on the wires seen")
  putStrLn (if same && seen == 3 then "PASS" else "FAIL")

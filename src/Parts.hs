-- | Small pieces every circuit here uses.
module Parts where

import Clash.Prelude

type Value = Signed 16                      -- one number of a picture

clampT :: Signed 48 -> Unsigned 10
clampT t | t < 0 = 0 | t > 1023 = 1023 | otherwise = bitCoerce (truncateB t :: Signed 10)

satTo16 :: Signed 28 -> Value
satTo16 = truncateB . max (-32768) . min 32767

-- | A multiplier made of plain logic, because the machine keeps all 198 built-in ones. It takes two ticks.
-- One shifted copy of a for every bit of b; the top bit of a signed number counts as negative.
times :: forall dom. HiddenClockResetEnable dom => Signal dom (Signed 28) -> Signal dom (Signed 20) -> Signal dom (Signed 48)
times a b = register 0 (fold (+) <$> fives)
 where
  fives = register (repeat 0) ((\x y -> map (fold (+)) (unconcat d5 (imap (copy x) (reverse (bitCoerce y))))) <$> a <*> b) :: Signal dom (Vec 4 (Signed 48))
  copy :: Signed 28 -> Index 20 -> Bool -> Signed 48
  copy x i on | not on = 0 | i == 19 = negate moved | otherwise = moved
   where moved = resize x `shiftL` fromIntegral i

-- | A memory whose first content does not matter: it is always written before it is read.
ram :: (HiddenClockResetEnable dom, NFDataX a, KnownNat n, KnownNat k, 1 <= n)
    => SNat n -> Signal dom (Unsigned k) -> Signal dom (Maybe (Unsigned k, a)) -> Signal dom a
ram = blockRamU NoClearOnReset
{-# OPAQUE ram #-}       -- a circuit of its own in the Verilog: written out 198 times in one file, Quartus needed more than 7 GB just to read it

delays :: (HiddenClockResetEnable dom, NFDataX a) => SNat n -> a -> Signal dom a -> Signal dom a
delays n z = last . iterate (addSNat n d1) (register z)

-- | From win minus loss, in 64ths, to wins in 1,000. The table holds one half, the other half is its mirror.
chance :: HiddenClockResetEnable dom => Signal dom (Signed 10) -> Signal dom (Unsigned 10)
chance d = register 0 ((\n x -> if n then 1000 - x else x) <$> register False ((< 0) <$> d) <*> rom half (size' <$> d))
 where
  size' x = truncateB (bitCoerce (if x < 0 then negate (max x (-511)) else x) :: Unsigned 10) :: Unsigned 9
  half = $(listToVecTH [ round (1000 / (1 + exp (negate (fromIntegral i) / 64)) :: Double) :: Unsigned 10 | i <- [0 .. 127 :: Int] ])
      ++ $(listToVecTH [ round (1000 / (1 + exp (negate (fromIntegral i) / 64)) :: Double) :: Unsigned 10 | i <- [128 .. 255 :: Int] ])
      ++ $(listToVecTH [ round (1000 / (1 + exp (negate (fromIntegral i) / 64)) :: Double) :: Unsigned 10 | i <- [256 .. 383 :: Int] ])
      ++ $(listToVecTH [ round (1000 / (1 + exp (negate (fromIntegral i) / 64)) :: Double) :: Unsigned 10 | i <- [384 .. 511 :: Int] ])

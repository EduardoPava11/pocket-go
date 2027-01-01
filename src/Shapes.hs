-- | The small drawings of the screen, worked out by Haskell before the circuit is made.
module Shapes where

import Prelude
import qualified Clash.Prelude as C

-- | A stone in a square of n x n pixels, a row at a time, two bits a pixel, left pixel lowest: 0 nothing, 1 rim, 2 body.
stone :: Int -> [Integer]
stone n = [ sum [ v x y * 4 ^ x | x <- [0 .. n - 1] ] | y <- [0 .. n - 1] ] ++ replicate (16 - n) 0
 where
  far x y = (2 * x - n + 1) ^ (2 :: Int) + (2 * y - n + 1) ^ (2 :: Int)
  size = n * n - (if n < 10 then 0 else n)                    -- a little smaller than its square when there is room
  inside x y = x >= 0 && y >= 0 && x < n && y < n && far x y <= size - 8 + (if n < 10 then 0 else 6)
  v :: Int -> Int -> Integer
  v x y | not (inside x y) = 0
        | all (uncurry inside) [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] = 2
        | otherwise = 1

-- | Digits 0 to 9, three pixels wide and five high, top row first, left pixel lowest.
digits :: [Integer]
digits = map glyph [ "###|#.#|#.#|#.#|###", ".#.|##.|.#.|.#.|###", "###|..#|###|#..|###", "###|..#|.##|..#|###", "#.#|#.#|###|..#|..#", "###|#..|###|..#|###"
                   , "###|#..|###|#.#|###", "###|..#|..#|..#|..#", "###|#.#|###|#.#|###", "###|#.#|###|..#|###" ] ++ replicate 6 0
 where glyph s = sum [ 2 ^ i | (i, c) <- zip [0 :: Int ..] (filter (/= '|') s), c == '#' ]

-- | A stone in n x n pixels (n odd) for the full screen, two bits a pixel: 0 nothing, 1 rim, 2 body, 3 the light on a black stone,
-- upper left. Turned half round it is the shadow of a white one.
bigStone :: Int -> [Integer]
bigStone n = [ sum [ v (x - m) (y - m) * 4 ^ x | x <- [0 .. n - 1] ] | y <- [0 .. n - 1] ]
 where
  m = n `div` 2
  within r x y = 4 * (x * x + y * y) <= r * r                 -- r: twice the radius
  v :: Int -> Int -> Integer
  v x y | not (within (n - 1) x y)                               = 0
        | not (within (n - 4) x y)                               = 1
        | within (n - 9) x y && not (within (n - 6) (x - 3) (y - 3)) = 3
        | otherwise                                              = 2

-- | The letters of the full screen, five dots wide and seven high, top row first, left dot lowest. 0 to 9, a point, a space, then letters.
alphabet :: [Integer]
alphabet = map glyph
  [ ".###.|#...#|#..##|#.#.#|##..#|#...#|.###.", "..#..|.##..|..#..|..#..|..#..|..#..|.###.", ".###.|#...#|....#|...#.|..#..|.#...|#####", "#####|...#.|..#..|...#.|....#|#...#|.###."
  , "...#.|..##.|.#.#.|#..#.|#####|...#.|...#.", "#####|#....|####.|....#|....#|#...#|.###.", "..##.|.#...|#....|####.|#...#|#...#|.###.", "#####|....#|...#.|..#..|.#...|.#...|.#..."
  , ".###.|#...#|#...#|.###.|#...#|#...#|.###.", ".###.|#...#|#...#|.####|....#|...#.|.##..", ".....|.....|.....|.....|.....|.##..|.##..", ".....|.....|.....|.....|.....|.....|....."
  , ".###.|#...#|#...#|#####|#...#|#...#|#...#", "#...#|#...#|#...#|#...#|#...#|.#.#.|..#..", ".###.|#...#|#....|#....|#....|#...#|.###.", "#####|#....|#....|####.|#....|#....|#####"
  , ".###.|..#..|..#..|..#..|..#..|..#..|.###.", "#...#|#..#.|#.#..|##...|#.#..|#..#.|#...#", "#....|#....|#....|#....|#....|#....|#####", "#...#|##..#|#.#.#|#..##|#...#|#...#|#...#"
  , ".###.|#...#|#...#|#...#|#...#|#...#|.###.", "####.|#...#|#...#|####.|#....|#....|#....", "####.|#...#|#...#|####.|#.#..|#..#.|#...#", ".####|#....|#....|.###.|....#|....#|####."
  , "#####|..#..|..#..|..#..|..#..|..#..|..#..", "#...#|#...#|#...#|#...#|#...#|#...#|.###.", "#...#|#...#|#...#|#.#.#|#.#.#|#.#.#|.#.#.", "#...#|#...#|.#.#.|..#..|..#..|..#..|..#.."
  , ".....|.###.|#####|#####|#####|.###.|.....", ".....|.###.|#...#|#...#|#...#|.###.|.....", ".###.|#...#|#....|#.###|#...#|#...#|.####", ".....|.....|.....|#####|.....|.....|....." ]

glyph :: String -> Integer
glyph s = sum [ 2 ^ i | (i, c) <- zip [0 :: Int ..] (filter (/= '|') s), c == '#' ]

-- | A line of text as eight rows of dots, six dots a letter, left dot lowest. F and M are only needed here.
sentence :: Int -> String -> [Integer]
sentence n w = [ sum [ (d `div` 2 ^ (5 * row) `mod` 32) * 2 ^ (6 * i) | (i, d) <- zip [0 :: Int ..] dots ] | row <- [0 .. 7 :: Int] ]
 where
  dots = map one (take n (w ++ repeat ' '))
  one 'F' = glyph "#####|#....|#....|####.|#....|#....|#...."
  one 'M' = glyph "#...#|##.##|#.#.#|#.#.#|#...#|#...#|#...#"
  one c   = alphabet !! fromIntegral (head (word [c]))

-- | A word of at most four letters. * is a black stone, o a white one.
word :: String -> [Integer]
word w = map (\c -> maybe 11 fst (lookup' c)) (take 4 (w ++ repeat ' '))
 where lookup' c = case [ (i, d) | (i, d) <- zip [0 ..] "0123456789. AVCEIKLNOPRSTUWY*oG-", d == c ] of { (h : _) -> Just h; _ -> Nothing }

-- | The same, ready for a circuit: a vector of four letters.
lift' w = C.listToVecTH (map fromInteger (word w) :: [C.Unsigned 5])

-- | 128 steps from the middle of the cube of light, a grey, to this colour. They are worked out for the eye (in the colour space OKLab): the hue comes early and
-- says whose, the depth comes evenly and says how surely.
towards :: Integer -> [Integer]
towards c = [ sum (zipWith (*) [65536, 256, 1] (map (max 0 . min 255 . round . coded) (from (map (^ (3 :: Int)) (at (fromIntegral m / 127)))))) | m <- [0 .. 127 :: Int] ]
 where
  at :: Double -> [Double]
  at t = [ grey + t * (light - grey) + 5 * t / (2 + 3 * t) * (e - light) | e <- eye ]
  grey = linear 127 ** (1 / 3)
  eye = map (** (1 / 3)) (into (map (linear . fromIntegral) [c `div` 65536, c `div` 256 `mod` 256, c `mod` 256]))
  light = sum (zipWith (*) [0.2104542553, 0.7936177850, -0.0040720468] eye)
  linear v = let x = v / 255 in if x <= 0.04045 then x / 12.92 else ((x + 0.055) / 1.055) ** 2.4 :: Double
  coded x = 255 * (if x <= 0.0031308 then 12.92 * x else 1.055 * x ** (1 / 2.4) - 0.055)
  into = by [[0.4122214708, 0.5363325363, 0.0514459929], [0.2119034982, 0.6806995451, 0.1073969566], [0.0883024619, 0.2817188376, 0.6299787005]]
  from = by [[4.0767416621, -3.3077115913, 0.2309699292], [-1.2684380046, 2.6097574011, -0.3413193965], [-0.0041960863, -0.7034186147, 1.7076147010]]
  by rows v = [ sum (zipWith (*) r v) | r <- rows ]

-- | The smooth curve through the numbers of the points (a cubic B-spline): at each of the 38 pixels between two points, how much the two points before it and
-- the two after it count. In 255ths: every row adds up to 255, and what rounding leaves over goes to the largest remainders.
curveAt :: [[Integer]]
curveAt = map row [0 .. 37 :: Int]
 where
  row k = [ l + (if length (filter (before i) (zip [0 :: Int ..] rest)) < fromIntegral (255 - sum low) then 1 else 0) | (i, l) <- zip [0 ..] low ]
   where
    f = fromIntegral k / 38 :: Double
    exact = map (* (255 / 6)) [(1 - f) ^ (3 :: Int), 3 * f ^ (3 :: Int) - 6 * f * f + 4, 3 * f + 3 * f * f - 3 * f ^ (3 :: Int) + 1, f ^ (3 :: Int)]
    low = map floor exact; rest = zipWith (\e l -> e - fromIntegral l) exact low
    before i (j, r) = r > rest !! i || (r == rest !! i && j < i)

-- | The digits on a stone, four dots wide and seven high, top row first, left dot lowest.
slim :: [Integer]
slim = map glyph [ ".##.|#..#|#..#|#..#|#..#|#..#|.##.", "..#.|.##.|..#.|..#.|..#.|..#.|.###", ".##.|#..#|...#|..#.|.#..|#...|####", "###.|...#|...#|.##.|...#|...#|###.", "#..#|#..#|#..#|####|...#|...#|...#"
                 , "####|#...|###.|...#|...#|#..#|.##.", ".##.|#...|#...|###.|#..#|#..#|.##.", "####|...#|..#.|..#.|.#..|.#..|.#..", ".##.|#..#|#..#|.##.|#..#|#..#|.##.", ".##.|#..#|#..#|.###|...#|...#|.##." ]

-- | The letters of the menu, five dots wide and seven high: 0 to 9, A to Z, and what is left stays empty.
letters :: [Integer]
letters = take 64 (map glyph
  [ ".###.|#...#|#..##|#.#.#|##..#|#...#|.###.", "..#..|.##..|..#..|..#..|..#..|..#..|.###.", ".###.|#...#|....#|...#.|..#..|.#...|#####", "#####|...#.|..#..|...#.|....#|#...#|.###.", "...#.|..##.|.#.#.|#..#.|#####|...#.|...#."
  , "#####|#....|####.|....#|....#|#...#|.###.", "..##.|.#...|#....|####.|#...#|#...#|.###.", "#####|....#|...#.|..#..|.#...|.#...|.#...", ".###.|#...#|#...#|.###.|#...#|#...#|.###.", ".###.|#...#|#...#|.####|....#|...#.|.##.."
  , ".###.|#...#|#...#|#####|#...#|#...#|#...#", "####.|#...#|#...#|####.|#...#|#...#|####.", ".###.|#...#|#....|#....|#....|#...#|.###.", "####.|#...#|#...#|#...#|#...#|#...#|####.", "#####|#....|#....|####.|#....|#....|#####"
  , "#####|#....|#....|####.|#....|#....|#....", ".###.|#...#|#....|#.###|#...#|#...#|.####", "#...#|#...#|#...#|#####|#...#|#...#|#...#", ".###.|..#..|..#..|..#..|..#..|..#..|.###.", "..###|...#.|...#.|...#.|...#.|#..#.|.##.."
  , "#...#|#..#.|#.#..|##...|#.#..|#..#.|#...#", "#....|#....|#....|#....|#....|#....|#####", "#...#|##.##|#.#.#|#.#.#|#...#|#...#|#...#", "#...#|##..#|#.#.#|#..##|#...#|#...#|#...#", ".###.|#...#|#...#|#...#|#...#|#...#|.###."
  , "####.|#...#|#...#|####.|#....|#....|#....", ".###.|#...#|#...#|#...#|#.#.#|#..#.|.##.#", "####.|#...#|#...#|####.|#.#..|#..#.|#...#", ".####|#....|#....|.###.|....#|....#|####.", "#####|..#..|..#..|..#..|..#..|..#..|..#.."
  , "#...#|#...#|#...#|#...#|#...#|#...#|.###.", "#...#|#...#|#...#|#...#|#...#|.#.#.|..#..", "#...#|#...#|#...#|#.#.#|#.#.#|#.#.#|.#.#.", "#...#|#...#|.#.#.|..#..|.#.#.|#...#|#...#", "#...#|#...#|.#.#.|..#..|..#..|..#..|..#.."
  , "#####|....#|...#.|..#..|.#...|#....|#####" ] ++ repeat 0)

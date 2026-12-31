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
  , ".###.|#...#|#...#|#####|#...#|#...#|#...#", "####.|#...#|#...#|####.|#...#|#...#|####.", ".###.|#...#|#....|#....|#....|#...#|.###.", "#####|#....|#....|####.|#....|#....|#####"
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
 where lookup' c = case [ (i, d) | (i, d) <- zip [0 ..] "0123456789. ABCEIKLNOPRSTUWY*oG-", d == c ] of { (h : _) -> Just h; _ -> Nothing }

-- | The same, ready for a circuit: a vector of four letters.
lift' w = C.listToVecTH (map fromInteger (word w) :: [C.Unsigned 5])

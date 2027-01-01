-- | THE MAP OF THE POCKET'S MEMORIES: what lies where, all of it in this one place.
--
--   64 MB    the big chip           the network's file from the start; the network's pictures in the last 32nd
--   16 MB    the first of a pair    the maze: a page of 512 words for each of 16,384 boards
--   16 MB    the second             free
--   256 KB   the quick chip         the save, word for word as it lies on the card: two copies of 16,384 lines of 4 words
--
-- How memory errors are kept out:
--   Two things in one place, or a place that does not exist: an address is made of numbers put side by side. A board's number has 14 bits and the word in its page 9, so no board can
--   reach into another one's page, and there is no address outside of the chip.
--   Two things that grow into each other: nothing here grows. What has to fit, "holds" says, and the compiler checks it: if one of the numbers below is wrong, there is no circuit.
--   Something read before it was written: that is a matter of order, and is tested (design/forks/test.mjs, tools/diary.mjs).
-- What the chips are: https://www.analogue.co/developer/docs/external-hardware
module Map where

import Clash.Prelude hiding (Word)

type Board = Unsigned 14                         -- a board of the maze, in the order in which they were made: also its page, and its line in the save

-- THE BIG CHIP, in words of 16 bits
type Big        = 2 ^ 25
type Tape       = 13841664                       -- the network's file (pocket/tape.vh)
type Pictures   = 2 ^ 20                         -- 4 pictures of 512 channels, 512 words each: a channel is half a row of the chip
type PicturesAt = Big - Pictures

-- | A point of a channel of a picture. The pictures are the last of 32 equal parts, so what stands before it is always the number 31.
picture :: BitVector 11 -> Unsigned 9 -> Unsigned 25
picture channel point = bitCoerce (natToNum @(Div PicturesAt Pictures) :: Unsigned 5, channel, point)

-- THE MAZE. A chip has two halves, each with an enable of its own: the first bit of the board's number says which half, so never are both awake.
-- In each half the last word of all is a door to the chip's settings: a core that uses it can lose data. No page uses its last word.
data Word
  = Move | Up | Beside | On | Deep | Lead | Other | Best | Chance | Idea (Index 5)
  | Try | Above | End | Need | Least | Hope | Door | From | To | LastTry      -- a way of the maze, on the page of its first board: written down anew whenever the maze is laid out ("Maze")
  | Land (Index 181) | Then (Index 181)          -- two of the 361 numbers in a word: whose land, with the side to move next, and if the other side were next
  deriving stock (Generic, Show, Eq) deriving anyclass NFDataX
type WayAt  = 16
type LandAt = 32
type ThenAt = 256

wordIn :: Word -> Unsigned 9
wordIn = \case
  Move -> 0; Up -> 1; Beside -> 2; On -> 3; Deep -> 4; Lead -> 5; Other -> 6; Best -> 7; Chance -> 8; Idea i -> 9 + resize (bitCoerce i)
  Try -> way 0; Above -> way 1; End -> way 2; Need -> way 3; Least -> way 4; Hope -> way 5; Door -> way 6; From -> way 7; To -> way 8; LastTry -> way 9
  Land i -> natToNum @LandAt + resize (bitCoerce i); Then i -> natToNum @ThenAt + resize (bitCoerce i)
 where way n = natToNum @WayAt + n

-- | Which half of the chip, and where in it.
page :: Board -> Word -> (Bit, Unsigned 22)
page board word = bitCoerce (board, wordIn word)

-- THE SAVE. The last line is the cover, so there is a line for every board but the last: page 16,383 stays empty.
type Lines = 2 ^ 14
type Piece = 256                                 -- the card is written 512 bytes at a time

line :: Bit -> Board -> Unsigned 2 -> Unsigned 17
line copy board word = bitCoerce (copy, board, word)

-- | What has to fit.
holds :: ( Tape <= PicturesAt                    -- the network's file ends before its pictures begin
         , 14 <= WayAt, WayAt + 10 <= LandAt, LandAt + 181 <= ThenAt     -- in a page the board's own words, the way's, and the two lands lie one behind the other
         , ThenAt + 181 <= 511                   -- and nothing is ever kept in the last word
         , 2 * Lines * 4 ~ 2 ^ 17                -- the two copies fill the quick chip exactly
         , Mod (Lines * 4) Piece ~ 0 ) => ()     -- and no piece of 512 bytes holds lines of both of them
holds = ()

checked :: ()
checked = holds

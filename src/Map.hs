-- | THE MAP OF THE POCKET'S MEMORIES: what lies where, all of it in this one place.
--
--   64 MB    the big chip           the network's file from the start; the network's pictures in the last 32nd
--   16 MB    the first of a pair    the maze: a page of 512 words for each of 16,384 boards
--   16 MB    the second             what the computer has thought: pages like those of the maze, for 16,383 boards that could come, read ahead while you think. When all are taken, the oldest makes room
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
type Page  = Unsigned 15                         -- a page of either of the pair: the first bit says which chip, the next one which half of it

-- THE BIG CHIP, in words of 16 bits
type Big        = 2 ^ 25
type Tape       = 13841664                       -- the network's file (pocket/tape.vh)
type Pictures   = 2 ^ 20                         -- 4 pictures of 512 channels, 512 words each: a channel is half a row of the chip
type PicturesAt = Big - Pictures

-- | A point of a channel of a picture. The pictures are the last of 32 equal parts, so what stands before it is always the number 31.
picture :: BitVector 11 -> Unsigned 9 -> Unsigned 25
picture channel point = bitCoerce (natToNum @(Div PicturesAt Pictures) :: Unsigned 5, channel, point)

-- THE MAZE, AND THE THOUGHTS. Both chips of the pair have the same pages. A chip has two halves, each with an enable of its own, and the first two bits of a page's number say which of the four: so never are two awake.
-- In each half the last word of all is a door to the chip's settings: a core that uses it can lose data. No page uses its last word.
-- The last page of the first chip, which no board ever gets, holds a number for every turn of a game: how many lanes of the map are taken there ("Maze").
data Word
  = Move | Up | Beside | On | Deep | Lead | Other | Best | Chance | Idea (Index 5)
  | Choice | Follows                             -- the stone that the computer's level plays here; and a thought: the page of the board after it
  | Lane | Reach | Straight                      -- where the map lays this board, how far it reaches to the front where ways part, and the best stone that was tried: written down anew when something new lies on it ("Maze")
  | Ahead (Index 5)                              -- thoughts: the pages of the boards after each of the five ideas
  | Land (Index 181) | Then (Index 181)          -- two of the 361 numbers in a word: whose land, with the side to move next, and if the other side were next
  deriving stock (Generic, Show, Eq) deriving anyclass NFDataX
type WayAt  = 16
type AheadAt = 26
type LandAt = 32
type ThenAt = 256

wordIn :: Word -> Unsigned 9
wordIn = \case
  Move -> 0; Up -> 1; Beside -> 2; On -> 3; Deep -> 4; Lead -> 5; Other -> 6; Best -> 7; Chance -> 8; Idea i -> 9 + resize (bitCoerce i)
  Choice -> 14; Follows -> 15; Lane -> way 0; Reach -> way 1; Straight -> way 2; Ahead i -> natToNum @AheadAt + resize (bitCoerce i)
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
         , 16 <= WayAt, WayAt + 3 <= AheadAt, AheadAt + 5 <= LandAt, LandAt + 181 <= ThenAt     -- in a page the board's own words, the map's, the thoughts and the two lands lie one behind the other
         , ThenAt + 181 <= 511                   -- and nothing is ever kept in the last word
         , 2 * Lines * 4 ~ 2 ^ 17                -- the two copies fill the quick chip exactly
         , Mod (Lines * 4) Piece ~ 0 ) => ()     -- and no piece of 512 bytes holds lines of both of them
holds = ()

checked :: ()
checked = holds

-- | The words of the chip's program (src/Maze.hs), a line each, for the emulator in tools/maze.mjs: sh tools/words.sh. Without an argument: how many steps each of its parts has
module Main where
import Prelude
import Maze (listing, program)
import System.Environment

main :: IO ()
main = do
  a <- getArgs
  case a of
    ["words"] -> mapM_ print program
    _         -> do { let { l = listing }; mapM_ (\((p, n), (q, _)) -> putStrLn (show (q - p) ++ "\t" ++ show p ++ "\t" ++ n)) (zip l (drop 1 l)); print (length program) }

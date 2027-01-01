-- | A small language for the game's own small machine ("Walker"), and what turns it into the machine's steps while the circuit is made.
--
-- There is nothing here but numbers of 20 bits, in 32 registers, in 1,024 places of a memory in our chip, and in the pages of the Pocket's own memory chip. A step is 20 bits too:
-- five say what to do, and three times five name registers, or hold a small number.
--
-- A part ("part") is a piece of the program that is used from several places. Nobody calls himself here, so no pile is needed: every part has registers of its own by how deep it lies,
-- and may only call parts that lie deeper. This is checked while the circuit is made, like everything else that can go wrong in here.
module Steps
  ( Code, E (..), C, Label, steps, places
  , (=:), (.&), (.|), (.<<), (.>>), (==.), (/=.), (<.), (>.), (<=.), (>=.), (&&.), (||.), no
  , new, reg, when', whenFar, ifElse, while, loop, block, part, back, run, give, label, mark, go, word', scope
  ) where

import Prelude
import Data.Bits (shiftL, shiftR, (.&.), (.|.))
import Data.List (sortOn)

type Label = Int
-- | What a step can work out: a register, a number, where something lies in the program; two of these put together; something moved by so many bits; a word of a page, the next word of a page (port 31 says from where on), a place of our memory,
-- a named place of it; something from outside ("Ask" port argument); a word of the program itself; what a part gives back.
data E = R Int | N Int | At Label | Two Int E E | Up' E Int | Down' E Int | Page E Int | Next E | Mem E | Var Int | Ask Int E | Rom E | Run Part [E]
data Part = Part { begins :: Label, takes :: [Int], gives :: Int, level :: Int, called :: String }

instance Num E where
  N a + N b = N (a + b)
  a + N 0 = a
  a + b = Two 0 a b
  N a - N b = N (a - b)
  a - N 0 = a
  a - b = Two 1 a b
  fromInteger = N . fromInteger
  _ * _ = error "there is no multiplier"; abs = error "abs"; signum = error "signum"

infixl 7 .<<, .>>
infixl 5 .&
infixl 4 .|
infix  3 ==., /=., <., >., <=., >=.
infixr 2 &&.
infixr 1 ||.
infix  0 =:
(.&), (.|) :: E -> E -> E
(.&) = Two 2
(.|) = Two 3
(.<<), (.>>) :: E -> Int -> E
(.<<) = Up'
(.>>) = Down'

-- | What can be asked: is it nothing, is it below nothing, and what follows from that.
data C = Nought E | Below E | No C | Both C C
(==.), (/=.), (<.), (>.), (<=.), (>=.) :: E -> E -> C
a ==. b = Nought (a - b)
a /=. b = No (a ==. b)
a <. b = Below (a - b)
a >. b = b <. a
a <=. b = No (b <. a)
a >=. b = No (a <. b)
(&&.), (||.) :: C -> C -> C
(&&.) = Both
a ||. b = No (Both (No a) (No b))
no :: C -> C
no = No

type Step = Int -> (Label -> Int) -> Int                    -- a step, once it is known where it lies and where everything else does
data S = S { out :: [Step], at :: !Int, fresh :: !Label, marks :: [(Label, Int)], names :: [(Int, String)], free :: [Int], inside :: (Int, String) }
newtype Code a = Code (S -> (a, S))
instance Functor Code where fmap f (Code g) = Code (\s -> let (a, s') = g s in (f a, s'))
instance Applicative Code where { pure a = Code (a,); Code f <*> Code g = Code (\s -> let { (h, s') = f s; (a, s'') = g s' } in (h a, s'')) }
instance MonadFail Code where fail = error
instance Monad Code where Code g >>= f = Code (\s -> let { (a, s') = g s; Code h = f a } in h s')

get' :: Code S
get' = Code (\s -> (s, s))
change :: (S -> S) -> Code ()
change f = Code (\s -> ((), f s))

emit :: Step -> Code ()
emit x = change (\s -> s { out = x : out s, at = at s + 1 })

-- | A number that has to fit into so many bits.
fits :: String -> Int -> Int -> Int
fits what n x | x >= 0 && x < shiftL 1 n = x | otherwise = error (what ++ " does not fit: " ++ show x)

step :: Int -> Int -> Int -> Int -> Code ()
step op d a b = emit (\_ _ -> shiftL op 15 .|. shiftL (fits "d" 5 d) 10 .|. shiftL (fits "a" 5 a) 5 .|. fits "b" 5 b)
long :: Int -> Int -> (Int -> (Label -> Int) -> Int) -> Code ()
long op d f = emit (\p w -> shiftL op 15 .|. shiftL (fits "d" 5 d) 10 .|. fits "a long number" 10 (f p w))

label :: Code Label
label = Code (\s -> (fresh s, s { fresh = fresh s + 1 }))
mark :: Label -> Code ()
mark l = change (\s -> s { marks = (l, at s) : marks s })
go :: Label -> Code ()
go l = emit (\_ w -> shiftL 20 15 .|. w l)

-- | Registers taken in here are given back at its end.
scope :: Code a -> Code a
scope c = do { s <- get'; a <- c; change (\t -> t { free = free s }); pure a }
reg :: Code E
reg = R <$> taken
taken :: Code Int
taken = Code (\s -> case free s of { r : rs -> (r, s { free = rs }); [] -> error ("no register left in " ++ snd (inside s)) })
new :: E -> Code E
new e = do { r <- taken; scope (into r e); pure (R r) }

(=:) :: E -> E -> Code ()
R d =: e = scope (into d e)
Page a w =: e = scope (do { x <- eval a; v <- eval e; if w < 32 then step 11 v x w else error "a page's word" })
Next a =: e = scope (do { x <- eval a; v <- eval e; step 13 v x 0 })
Mem a =: e = scope (do { (x, n) <- near a; v <- eval e; step 15 v x n })
Var n =: e = scope (do { v <- eval e; long 27 v (\_ _ -> n) })
_ =: _ = error "nothing can be put there"

near :: E -> Code (Int, Int)
near (Two 0 a (N n)) | n >= 0 && n < 32 = (, n) <$> eval a
near a = (, 0) <$> eval a

eval :: E -> Code Int
eval (R r) = pure r
eval (N 0) = pure 0
eval e = do { t <- taken; into t e; pure t }

into :: Int -> E -> Code ()
into d e = case e of
  R r | r == d -> pure ()
      | otherwise -> step 4 d r 0
  N n | n >= -512 && n < 512 -> long 8 d (\_ _ -> n .&. 1023)
      | otherwise -> long 8 d (\_ _ -> shiftR n 10 .&. 1023) >> long 9 d (\_ _ -> n .&. 1023)
  At l -> long 8 d (\_ w -> shiftR (w l) 10) >> long 9 d (\_ w -> w l .&. 1023)
  Two 0 a (N n) | n >= -16 && n < 16 -> keep a (\x -> step 4 d x (n .&. 31))
  Two 0 (N n) a -> into d (Two 0 a (N n))
  Two 1 a (N n) | n > -16 && n <= 16 -> keep a (\x -> step 4 d x (negate n .&. 31))
  Two 1 (N n) a | n > 0 && n < 16 -> keep a (\x -> step 1 d 0 x >> step 4 d d n)
  Two 2 a (N n) | n >= 0 && n < 32 -> keep a (\x -> step 5 d x n)
  Two op a b | easy a || b `sees` d -> scope (do { x <- eval a; y <- eval b; step op d x y })
             | otherwise -> scope (do { into d a; y <- eval b; step op d d y })       -- the first one is worked out where the answer goes
  Up' a n -> keep a (\x -> step 6 d x n)
  Down' a n -> keep a (\x -> step 7 d x n)
  Page a w | w < 32 -> keep a (\x -> step 10 d x w)
           | otherwise -> error "a page's word"
  Next a -> keep a (\x -> step 12 d x 0)
  Mem (Two 0 a (N n)) | n >= 0 && n < 32 -> keep a (\x -> step 14 d x n)
  Mem a -> keep a (\x -> step 14 d x 0)
  Var n -> long 26 d (\_ _ -> n)
  Ask p a -> keep a (\x -> step 24 d x p)
  Rom a -> keep a (\x -> step 25 d x 0)
  Run p as -> call p as >> step 4 d (gives p) 0
 where
  keep a f | easy a = eval a >>= f
           | otherwise = into d a >> f d
  easy a = case a of { R _ -> True; N 0 -> True; _ -> False }
  sees a r = case a of { R q -> q == r; N _ -> False; At _ -> False; Two _ x y -> sees x r || sees y r; Up' x _ -> sees x r; Down' x _ -> sees x r; Page x _ -> sees x r; Next x -> sees x r; Mem x -> sees x r; Var _ -> False; Ask _ x -> sees x r; Rom x -> sees x r; Run _ xs -> any (`sees` r) xs }

call :: Part -> [E] -> Code ()
call p as = scope $ do
  s <- get'
  if level p >= fst (inside s) then error (snd (inside s) ++ " may not call " ++ called p) else pure ()
  -- every number is worked out where the part takes it; only those before one that runs a part itself have to wait beside
  let (late, now) = span (\(_, a) -> not (runs a)) (reverse (zip (takes p) as))
  early <- mapM (\(r, a) -> case a of { R _ -> pure (r, a); N _ -> pure (r, a); _ -> (r,) . R <$> eval a }) (reverse (drop 1 now))
  mapM_ (uncurry into) (take 1 now ++ early ++ reverse late)
  emit (\_ w -> shiftL 21 15 .|. w (begins p))
 where runs a = case a of { Run _ _ -> True; Two _ x y -> runs x || runs y; Up' x _ -> runs x; Down' x _ -> runs x; Page x _ -> runs x; Next x -> runs x; Mem x -> runs x; Ask _ x -> runs x; Rom x -> runs x; _ -> False }

-- | Work something out for what it does, not for what it gives back.
run :: E -> Code ()
run (Run p as) = call p as
run _ = error "only a part can be run"

-- | To the outside: a port and two numbers.
give :: Int -> E -> E -> Code ()
give p a b = scope (do { x <- eval a; y <- eval b; step 23 p x y })

-- | Go there if the condition holds (or, False, if it does not).
jump :: Bool -> C -> Label -> Code ()
jump w c l = case c of
  Nought e -> test (if w then 16 else 17) e
  Below e -> test (if w then 18 else 19) e
  No d -> jump (not w) d l
  Both a b | w -> do { k <- label; jump False a k; jump True b l; mark k }
           | otherwise -> jump False a l >> jump False b l
 where test op e = scope (do { r <- eval e; long op r (\p f -> let n = f l - p - 1 in if n < -512 || n > 511 then error ("a jump over " ++ show n) else n .&. 1023) })

when' :: C -> Code () -> Code ()
when' c b = do { l <- label; jump False c l; scope b; mark l }
-- | The same around a long piece: its own jumps reach 512 steps, not more.
whenFar :: C -> Code () -> Code ()
whenFar c b = do { l <- label; m <- label; jump True c l; go m; mark l; scope b; mark m }
ifElse :: C -> Code () -> Code () -> Code ()
ifElse c a b = do { l <- label; m <- label; jump False c l; scope a; go m; mark l; scope b; mark m }
while :: C -> Code () -> Code ()
while c b = do { l <- label; t <- label; go t; mark l; scope b; mark t; jump True c l }
-- | Again and again, until somebody leaves: it gets a way back to its start, and a way out.
loop :: (Code () -> Code () -> Code ()) -> Code ()
loop f = do { l <- label; m <- label; mark l; scope (f (go l) (go m)); go l; mark m }
-- | Once, with a way out.
block :: (Code () -> Code ()) -> Code ()
block f = do { m <- label; scope (f (go m)); mark m }

-- | The registers of the parts, by how deep they lie. Register 0 is always nothing.
first :: Int -> Int
first n = case pool n of { r : _ -> r; [] -> 0 }
pool :: Int -> [Int]
pool n = case n of { 0 -> [1 .. 9]; 1 -> [10 .. 17]; 2 -> [18 .. 27]; _ -> [28 .. 31] }

-- | A part: its name, how deep it lies (0: it calls nobody), how many numbers it takes. What it gives back lies in its first register.
part :: String -> Int -> Int -> ([E] -> Code ()) -> Code ([E] -> E)
part name lv n body = do
  l <- label; s <- get'
  let rs = pool lv; p = Part l (take n rs) (first lv) lv name
  change (\t -> t { free = drop n rs, inside = (lv, name), names = (at t, name) : names t }); mark l
  body (map R (take n rs)); emit (\_ _ -> shiftL 22 15)
  change (\t -> t { free = free s, inside = inside s })
  pure (\as -> if length as == n then Run p as else error (name ++ " takes " ++ show n))
-- | Leave the part, and give this back.
back :: E -> Code ()
back e = do { s <- get'; scope (into (first (fst (inside s))) e); emit (\_ _ -> shiftL 22 15) }

-- | A word that is no step, only read.
word' :: Int -> Code ()
word' v = emit (\_ _ -> v)

finish :: Code () -> S
finish (Code f) = snd (f (S [] 0 0 [] [] (pool 3) (3, "the game")))

-- | The program, word by word.
steps :: Code () -> [Int]
steps c = zipWith (\p x -> let v = x p w in if v >= 0 && v < shiftL 1 20 then v else error ("step " ++ show p)) [0 ..] (reverse (out s))
 where s = finish c; w l = maybe (error "a place that is not there") id (lookup l (marks s))

-- | Where its parts begin, to see how long they are.
places :: Code () -> [(Int, String)]
places c = let s = finish c in sortOn fst ((at s, "the end") : names s)

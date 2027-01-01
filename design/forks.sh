#!/bin/sh
# Fork anywhere, with any stone, against the computer of the game: sh design/forks.sh      (Ctrl C ends it; your boards stay in the browser)
cd "$(dirname "$0")" && node forks/make.mjs && exec python3 forks/forks.py ${1---open}

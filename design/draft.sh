#!/bin/sh
# A draft of the buttons and the menu, to try in the browser: sh design/draft.sh      (Ctrl C ends it; your own games stay in the browser)
cd "$(dirname "$0")" && exec python3 draft/draft.py ${1---open}

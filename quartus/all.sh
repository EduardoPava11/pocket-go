#!/bin/sh
# Waits until the Quartus files are in Downloads, installs them, then runs the 19 x 19 core: first two parts of it, then the whole.
# Usage: sh all.sh [folder with the files]
cd "$(dirname "$0")" || exit 1
DIR=${1:-$HOME/Downloads}; echo "waiting for the Quartus files in $DIR"
until { [ -f "$DIR/QuartusLiteSetup-25.1std.0.1129-linux.run" ] && [ -f "$DIR/cyclonev-25.1std.0.1129.qdz" ]; } || [ -f "$DIR/Quartus-lite-25.1std.0.1129-linux.tar" ]; do sleep 5; done
date "+%H:%M:%S the files are here"; sh setup.sh "$DIR" > setup.log 2>&1 || { echo "INSTALLING FAILED"; tail -15 setup.log; exit 1; }
tail -4 setup.log
for n in ${POCKET_PARTS:-conv3x3 pocket_system pocket_core}; do date "+%H:%M:%S == $n"; sh compile.sh "$n"; done; date "+%H:%M:%S all three have run"

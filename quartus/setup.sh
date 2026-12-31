#!/bin/sh
# Puts Quartus Prime Lite 25.1 into Docker, once, from files that Altera gives to anyone signed in (a free account):
#   https://www.altera.com/downloads/fpga-development-tools/quartus-prime-lite-edition-design-software-version-25-1-linux
#   tab "Individual Files": QuartusLiteSetup-25.1std.0.1129-linux.run (1.9 GB) and cyclonev-25.1std.0.1129.qdz (1.3 GB)
#   or, instead of the two, the complete Quartus-lite-25.1std.0.1129-linux.tar (8.9 GB)
# Running this tells the installer that you accept Altera's licence.
# Usage: sh setup.sh [folder with the files]     (without a folder it looks in Downloads)
set -e
cd "$(dirname "$0")"
VOL=${POCKET_VOLUME:-pocket-quartus}; DIR=${1:-$HOME/Downloads}
RUN=QuartusLiteSetup-25.1std.0.1129-linux.run; CHIP=cyclonev-25.1std.0.1129.qdz; TAR=Quartus-lite-25.1std.0.1129-linux.tar
docker info >/dev/null 2>&1 || { echo "Docker is not running: open Docker Desktop first."; exit 1; }
if docker run --rm --platform linux/amd64 -v "$VOL":/opt/altera ubuntu:22.04 test -x /opt/altera/quartus/bin/quartus_map; then
  echo "Quartus is already in Docker (volume $VOL)."; exit 0; fi
# The sums as Altera shows them on that page, read 2026-12-30. POCKET_SUMS is only for the rehearsal with stand-in files.
SUMS=${POCKET_SUMS:-"ce0773469eacab5b7035c175484625f4ec3737d1  $RUN
a7225ec1bd36ccfd6826ea6273df5d21dd95633b  $CHIP
833c96461eb55e0124f358c8ec9322ba1fbd5286  $TAR"}
right() { echo "checking $1 against Altera's sum"; echo "$SUMS" | grep -F "  $1" | (cd "$DIR" && shasum -a 1 -c -) || { echo "$1 is not the file Altera describes: not installed."; exit 1; }; }
if [ -f "$DIR/$RUN" ] && [ -f "$DIR/$CHIP" ]; then right "$RUN"; right "$CHIP"; give() { COPYFILE_DISABLE=1 tar -cf - -C "$DIR" "$RUN" "$CHIP"; }
elif [ -f "$DIR/$TAR" ]; then right "$TAR"; give() { cat "$DIR/$TAR"; }
else echo "The Quartus files are not in $DIR. Get them from the page named at the top of this script."; exit 1; fi
docker build -q --platform linux/amd64 -t pocket-quartus-base . >/dev/null
echo "Installing. Only the parts for the Pocket's chip family are unpacked."
# The files are piped in, so Docker never needs to open your Downloads folder and no second copy is made on the Mac.
give | docker run --rm -i --network none --platform linux/amd64 -v "$VOL":/opt/altera pocket-quartus-base bash -ec '
  mkdir -p /opt/altera/.src && cd /opt/altera/.src
  tar -xf - --wildcards --exclude="*arria*" --exclude="*cyclone10*" --exclude="*cyclone-[0-9]*" --exclude="*max-[0-9]*" \
      --exclude="*max10*" --exclude="*uesta*" --exclude="*QuartusHelp*" --exclude="*iscfree*" --exclude="*iscFree*"
  R=$(find . -name "QuartusLiteSetup-*.run"); C=$(find . -name "cyclonev-*.qdz"); ls -l "$R" "$C"
  [ "$(dirname "$R")" = "$(dirname "$C")" ] || { echo "Quartus and the Cyclone V part are not side by side."; exit 1; }
  chmod +x "$R"; "$R" --mode unattended --unattendedmodeui none --installdir /opt/altera --accept_eula 1
  cd / && rm -rf /opt/altera/.src
  test -x /opt/altera/quartus/bin/quartus_map
  ls /opt/altera/quartus/common/devinfo | grep -qi cyclonev || { echo "The Cyclone V part did not go in."; exit 1; }
  # One old Intel instruction (df c0) was missing in Apple Rosetta and stopped Quartus at start; dd d8 does the same job.
  # Found by openfpgaOS: github.com/openfpgaOS/openfpgaCore, tools/docker/Dockerfile.quartus-full
  F=/opt/altera/quartus/linux64/libccl_sqlite3.so
  perl -0777 -pi -e "BEGIN{binmode STDIN;binmode STDOUT} \$n = s/\xdf\xc0/\xdd\xd8/g; END{print STDERR \"mended \".(\$n||0).\" places in libccl_sqlite3.so\n\"}" "$F"
'
docker run --rm --network none --platform linux/amd64 -v "$VOL":/opt/altera pocket-quartus-base quartus_sh --version
echo "DONE. Next: sh compile.sh"

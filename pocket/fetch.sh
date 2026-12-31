#!/bin/sh
# Analogue's own files for a core (https://github.com/open-fpga/core-template) stay as they are and are taken from Analogue, always the same version
cd "$(dirname "$0")" || exit 1; COMMIT=da3a021b1eaf742604d86d8dc9b33a6666263e6a
[ -d analogue/.git ] || git clone -q https://github.com/open-fpga/core-template.git analogue || exit 1
[ "$(git -C analogue rev-parse HEAD)" = $COMMIT ] || git -C analogue checkout -q $COMMIT || exit 1

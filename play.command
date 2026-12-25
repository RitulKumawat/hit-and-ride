#!/bin/bash
# Double-click to play HIT & RIDE.
cd "$(dirname "$0")" || exit 1
[ "$(uname)" = Linux ] && exec linux/play.sh
if [ ! -f assets/.complete ] || [ ! -f assets/models/cars/saloon.glb ]; then
  echo "Fetching the free models and photos (once, about 1 GB)..."
  [ -x .venv/bin/python ] || python3 -m venv .venv || exit 1
  .venv/bin/pip install -q --disable-pip-version-check numpy scipy pillow && .venv/bin/python fetch_assets.py && touch assets/.complete || exit 1
fi
if [ ! -x rash ] || [ -n "$(find src third_party -newer rash -name '*.[hmc]*' ! -name '*.metal' | head -1)" ]; then echo "Building..."; ./build.sh || exit 1; fi
cat <<'KEYS'

  HIT & RIDE

  Menus     arrow keys to choose, ENTER to select, ESC to go back
  Ride      UP throttle     DOWN brake, then reverse     LEFT / RIGHT steer
  Fight     SPACE hit       X kick       N nitro
  Other     C camera        R back on the road       M music       ESC pause
  Screen    F window or full screen
  After     V watch the best moments of your race again
  Pad       Xbox, DualShock 4 and DualSense work as soon as they are connected

KEYS
exec ./rash

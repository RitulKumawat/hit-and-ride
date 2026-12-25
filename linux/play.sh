#!/bin/bash
# Everything in one go on Linux: fetches the models and photos (once), builds what has changed, plays. play.command calls this.
cd "$(dirname "$0")/.." || exit 1
if [ ! -f assets/.complete ] || [ ! -f assets/models/cars/saloon.glb ]; then
  echo "Fetching the free models and photos (once, about 1 GB)..."
  PY=python3          # the system's Python, if it has what the script needs; otherwise one of our own in .venv
  if ! python3 -I -c 'import numpy, scipy, PIL' 2>/dev/null; then
    [ -x .venv/bin/python ] || python3 -m venv .venv || exit 1
    .venv/bin/pip install -q --disable-pip-version-check numpy scipy pillow || exit 1
    PY=.venv/bin/python
  fi
  "$PY" -I fetch_assets.py && touch assets/.complete || exit 1
fi
mkdir -p build; LOG=build/linux.log
cmake -S linux -B build/linux -G Ninja > "$LOG" 2>&1 && cmake --build build/linux -j "${JOBS:-4}" >> "$LOG" 2>&1 || { tail -n 30 "$LOG"; echo "The build stopped. README.md lists the packages it needs."; exit 1; }
exec build/linux/hit-and-ride "$@"

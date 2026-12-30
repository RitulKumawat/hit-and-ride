#!/bin/sh
# Makes android/assets-out from the downloaded ../assets (python3 fetch_assets.py): what goes into the APK
cd "$(dirname "$0")" || exit 1
[ -f ../assets/.complete ] || { echo "first: python3 -I fetch_assets.py && touch assets/.complete"; exit 1; }
rm -rf assets-out && mkdir -p assets-out/assets/sky build || exit 1
g++ -O2 hdrhalf.cpp -o build/hdrhalf || exit 1
for d in cards fonts models tex; do cp -r ../assets/$d assets-out/assets/; done
for f in ../assets/sky/*.hdr; do ./build/hdrhalf "$f" assets-out/assets/sky/"$(basename "$f")" || exit 1; done
cd assets-out && find assets -type f -printf '%s %p\n' | sort -k2 > files.txt && du -sh .

#!/bin/bash
# Makes dist/HitAndRide.dmg: the game as a normal Mac app, to be dragged into Applications. Only on a Mac with an Apple chip:
#   ./play.command        once, so that everything is downloaded
#   mac/make_dmg.sh
# SIGN="Developer ID Application: ..." signs with a certificate of your own; without it the app is only signed for itself, and macOS asks before the first start.
set -euo pipefail
cd "$(dirname "$0")/.."
[ -f assets/.complete ] || { echo "Start play.command once, it downloads the models and pictures."; exit 1; }
VERSION=$(tr -d ' \r\n' < version.txt); APP="dist/Hit and Ride.app"; IN="$APP/Contents"; R="$IN/Resources"
./build.sh
echo "Preparing the four roads..."; ./rash --prepare; [ -f assets/cache/.prepared ]
rm -rf "$APP" dist/dmg dist/HitAndRide.dmg; mkdir -p "$IN/MacOS" "$R/src"
cp rash "$IN/MacOS/HitAndRide"; strip -x "$IN/MacOS/HitAndRide"
sed "s/VERSION/$VERSION/" mac/Info.plist > "$IN/Info.plist"; plutil -lint -s "$IN/Info.plist"; printf 'APPL????' > "$IN/PkgInfo"
iconutil -c icns mac/icon.iconset -o "$R/icon.icns"
cp src/shared.h "$R/src/"; cp -R src/shaders "$R/src/"; cp CREDITS.md "$R/"; cp third_party/licences.txt "$R/Licences.txt"
# everything except what was only needed to prepare the roads: the original skies, cars, bikes and plants
SKIP=(--exclude='*.hdr' --exclude='*.part' --exclude='.DS_Store' --exclude='/assets/cache/cars' --exclude='/assets/cache/shaders' --exclude='/assets/models/bikes/*-[0-3].geo' --exclude='/assets/models/bikes/*.glb' --exclude='bike_naked.glb')
for p in searsia_burchellii searsia_lucida fir_sapling_medium quiver_tree_01 quiver_tree_02 wild_rooibos_bush; do SKIP+=(--exclude="$p.bin" --exclude="$p.gltf" --exclude="${p}_*arm_*.jpg" --exclude="${p}_*nor_gl_*.jpg"); done
rsync -a "${SKIP[@]}" assets "$R/"; du -sh "$R"
xattr -cr "$APP"; codesign --force --options runtime --timestamp=none --sign "${SIGN:--}" "$APP"; codesign --verify --strict "$APP"
# does the finished app find everything? One picture of every road, taken by the app itself
mkdir -p dist/check; for t in coast desert alpine city; do SAVES="$PWD/dist/check/saves" MUTE=1 "$IN/MacOS/HitAndRide" --track $t --demo x --size 1280x720 --shot "dist/check/$t.png" --script "w2 enter w1 enter w9 #" > "dist/check/$t.txt" 2>&1 && echo "$t: ok" || { echo "$t: the app stopped"; tail -5 "dist/check/$t.txt"; exit 1; }; done
# and does it open its window? The computer rides for half a minute, then the app is asked to quit
SAVES="$PWD/dist/check/saves" MUTE=1 WINDOW=1 DEMO=1 LOG=1 "$IN/MacOS/HitAndRide" > dist/check/window.txt 2>&1 & P=$!; sleep 30; screencapture -x dist/check/window.png || true
kill -0 $P || { echo "the window closed by itself"; tail -20 dist/check/window.txt; exit 1; }; grep fps dist/check/window.txt | tail -3; grep -q fps dist/check/window.txt || { echo "the window draws nothing"; tail -20 dist/check/window.txt; kill $P; exit 1; }
osascript -e 'with timeout of 15 seconds' -e 'tell application id "io.github.ritulkumawat.hitandride" to quit' -e 'end timeout' || true; sleep 3; kill $P 2>/dev/null && echo "the app did not quit when asked" || echo "the app quits when asked"; ls -l dist/check/saves
codesign --verify --strict "$APP"          # it must not have written into itself
mkdir dist/dmg; cp -R "$APP" dist/dmg/; ln -s /Applications dist/dmg/Applications; for try in 1 2 3; do hdiutil create -volname "Hit and Ride" -srcfolder dist/dmg -fs HFS+ -format ULMO -ov dist/HitAndRide.dmg && break; sleep 10; done; rm -rf dist/dmg
hdiutil verify dist/HitAndRide.dmg; ls -lh dist/HitAndRide.dmg; shasum -a 256 dist/HitAndRide.dmg

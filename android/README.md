# Android port (work in progress)

arm64, Android 13+, Vulkan 1.3. It builds on the Linux version (`../linux/`).

```bash
python3 -I fetch_assets.py && touch assets/.complete   # in the folder of the game, about 1 GB
android/fetch_deps.sh                                  # SDL3, HarfBuzz, zstd
android/prepare_assets.sh                              # half-size skies, the list of files
cd android && JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64 ./gradlew assembleDebug
```

`./gradlew assembleDebug -PnoAssets` makes a small APK to install over one that has already unpacked its files.

The first start unpacks the files (about 750 MB). Log: `files/log.txt` in the app's folder under `/sdcard/Android/data`.
Words for the game go in one string with `;` between them:

```bash
adb shell "am start -n io.github.hitandride/.GameActivity --es args 'LOG=1;PROFILE=1;LINES=1080'"
```

## State (tested on one phone, Adreno 810)

- A race in the window: about 24 pictures a second (world drawn at 624x288, shown at 1560x720). The aim is 60.
- Two driver faults are worked around: compute group sizes (`--target-env=vulkan1.2`) and `vkCmdFillBuffer` doing nothing (`linux/metal.cpp`, clearBuffer).
- Android draws fewer plants and smaller shadow pictures. `PLANT_LOD=1;PLANT_REACH=1;SHD=1536` gives the full look (about 18 a second).
- Measuring: `SKIP=` bits 1 grass, 2 terrain, 4 roadside, 8 road, 16 plants, 32 plant shadows; `PROFILE=1;LOG=1` prints a table of passes.
- Touch controls are written but not tried by hand. The sound thread is sometimes over its time (crackling likely).
- Seen running on the coast and desert roads. Not tried: the other two, coming back from another app, a phone with Vulkan 1.1 (needs its own work).
- Touch buttons overlap the minimap and the speedometer.
- Balance needs work on phones: at high speed it is hard to see what is ahead on a small screen.

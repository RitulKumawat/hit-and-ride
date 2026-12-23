#!/bin/bash
# Compiles only what changed, several files at once. Needs nothing but Apple's command line tools.
cd "$(dirname "$0")" && mkdir -p build
F="-std=c++20 -O2 -Wno-deprecated-declarations -Wno-unused -ferror-limit=8 -mmacosx-version-min=15.0"
newest=$(ls -t src/*.h third_party/*.h | head -1); fail=0; pids=()
for s in src/*.mm src/*.cpp third_party/*.cpp; do
  o=build/$(basename "$s").o
  if [ ! -f "$o" ] || [ "$s" -nt "$o" ] || { [[ $s == src/* ]] && [ "$newest" -nt "$o" ]; }; then
    a=""; [[ $s == *.mm ]] && a="-fobjc-arc"
    clang++ $F $a -c "$s" -o "$o" & pids+=($!)
  fi
done
for p in "${pids[@]}"; do wait $p || fail=1; done; [ $fail = 1 ] && { echo "build stopped"; exit 1; }
clang++ build/*.o -framework Cocoa -framework Metal -framework MetalFX -framework QuartzCore -framework CoreText -framework AVFoundation -framework GameController -framework CoreHaptics -lcompression -o build/rash && mv -f build/rash rash          # swapped in one go: a running game is not disturbed

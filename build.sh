#!/bin/sh
cd "$(dirname "$0")" && clang++ -std=c++20 -O2 -fobjc-arc -Wno-deprecated-declarations -ferror-limit=8 src/*.mm src/*.cpp -framework Cocoa -framework Metal -framework MetalFX -framework QuartzCore -o rash

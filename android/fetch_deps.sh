#!/bin/sh
# The libraries the game needs, as source, built together with it
mkdir -p "$(dirname "$0")/deps" && cd "$(dirname "$0")/deps" || exit 1
get(){ [ -d "$1" ] || git clone -q --depth 1 -b "$2" "$3" "$1"; }
get SDL release-3.4.22 https://github.com/libsdl-org/SDL
get harfbuzz 15.2.0 https://github.com/harfbuzz/harfbuzz
get zstd v1.6.0 https://github.com/facebook/zstd

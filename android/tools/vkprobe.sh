#!/bin/sh
# android/tools/vkprobe.sh [adb serial]
cd "$(dirname "$0")" || exit 1
S=${1:+-s $1}
B=$(ls -d ~/Android/Sdk/ndk/28*/toolchains/llvm/prebuilt/linux-x86_64/bin)
T=aarch64; [ "$(adb $S shell getprop ro.product.cpu.abi)" = x86_64 ] && T=x86_64
"$B/$T-linux-android29-clang" vkprobe.c -o ${TMPDIR:-/tmp}/vkprobe -lvulkan || exit 1
adb $S push ${TMPDIR:-/tmp}/vkprobe /data/local/tmp/ >/dev/null && adb $S shell /data/local/tmp/vkprobe

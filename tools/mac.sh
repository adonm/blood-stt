#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# mac.sh out [entry point] : the program for a Mac with an Apple processor, made on Linux with clang, lld and llvm-nm.
set -e
out=$(realpath -m "$1")
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cc=${BLOOD_CC:-clang}
v=${cc#clang}
sed -i "s/VNNI: bool = .*/VNNI: bool = false/; s/SDOT: bool = .*/SDOT: bool = true/" pkg/ears/ears/cpu.blood
BLOOD_CPU=apple-m1 blood build "${2:-ears.main.main}" --target macos-arm64 --emit ir -o "$tmp/ll"
cd "$tmp"
sed -n 's/^\([0-9]*-[^ ]*\.ll\) [0-9].*/\1/p' ll/MANIFEST.txt > list
xargs -P4 -I{} "$cc" -c $(sed -n 's/^cflags: //p' ll/MANIFEST.txt) ll/{} -o {}.o < list
sed 's/$/.o/' list > objs
xargs llvm-nm$v -u < objs | grep -v ":$" | awk 'NF{print $NF}' | sort -u > wanted
xargs llvm-nm$v --defined-only < objs | awk 'NF==3{print $3}' | sort -u > made
# lib file path names : one library of the system, described by the names the program takes from it.
lib() {
    cat > "$1" <<T
--- !tapi-tbd
tbd-version:     4
targets:         [ arm64-macos ]
install-name:    '$2'
current-version: 1351
exports:
  - targets:     [ arm64-macos ]
    symbols:     [ $(paste -sd, "$3" | sed 's/,/, /g') ]
...
T
}
(comm -23 wanted made; echo dyld_stub_binder) > names
objc='^_+(objc_|OBJC_|sel_)'
grep -E "$objc" names > of-objc || true
grep '^_MTL' names > of-metal || true
grep -vE "$objc|^_MTL" names > of-system
lib libSystem.tbd /usr/lib/libSystem.B.dylib of-system
libs=libSystem.tbd
if [ -s of-metal ]; then
    lib libobjc.tbd /usr/lib/libobjc.A.dylib of-objc
    lib Metal.tbd /System/Library/Frameworks/Metal.framework/Versions/A/Metal of-metal
    libs="$libs libobjc.tbd Metal.tbd"
elif [ -s of-objc ]; then
    lib libobjc.tbd /usr/lib/libobjc.A.dylib of-objc
    libs="$libs libobjc.tbd"
fi
ld64.lld$v -arch arm64 -platform_version macos 15.0 15.0 -dead_strip -o "$out" -filelist objs $libs

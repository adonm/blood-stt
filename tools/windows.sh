#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# windows.sh out.exe [entry point] : the program for 64-bit Windows (AVX2), made on Linux with clang, lld and mingw-w64.
set -e
out=$(realpath -m "$1")
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cc=${BLOOD_CC:-clang}
sed -i "s/\(VNNI\|SDOT\): bool = .*/\1: bool = false/" pkg/ears/ears/cpu.blood
BLOOD_CPU=x86-64-v3 blood build "${2:-ears.main.main}" --target x86_64-pc-windows-msvc --emit ir -o "$tmp/ll"
sed -n 's/^\([0-9]*-[^ ]*\.ll\) [0-9].*/\1/p' "$tmp/ll/MANIFEST.txt" > "$tmp/list"
xargs -P4 -I{} "$cc" -c --target=x86_64-w64-windows-gnu -O3 -march=x86-64-v3 -ffp-contract=off -Wno-override-module \
    -ffunction-sections -fdata-sections "$tmp/ll/{}" -o "$tmp/{}.o" < "$tmp/list"
# Blood puts the terminal back as it was when a program stops; this one has none.
printf 'void blood_restore_abnormal_exit(void){}\nvoid blood_restore_abnormal_exit_async(void){}\n' > "$tmp/stub.c"
x86_64-w64-mingw32-gcc -c -O2 "$tmp/stub.c" -o "$tmp/stub.o"
sed "s#.*#$tmp/&.o#" "$tmp/list" > "$tmp/objs"
"$cc" --target=x86_64-w64-mingw32 -fuse-ld=lld -static @"$tmp/objs" "$tmp/stub.o" -o "$out" \
    -Wl,--gc-sections -Wl,--stack,8388608 -lntdll -ladvapi32 -lsynchronization -lbcrypt -lws2_32 -lucrt

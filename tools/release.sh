#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# release.sh folder : what install.sh downloads, and the Windows program, made on Linux. Needs what mac.sh and windows.sh need, and zip.
set -eo pipefail
out=$(realpath -m "$1")
cd "$(dirname "$0")/.."
here=$PWD
[ -z "$(git status --porcelain)" ] || { echo "Commit first: the programs must be made from what is in the repository." >&2; exit 1; }
when=$(git log -1 --format=%ct)
blood=$(dirname "$(realpath "$(command -v blood)")")
[ -f "$blood/LICENSE" ] || blood=$HOME/.blood/default
tmp=$(mktemp -d)
trap 'git -C "$here" checkout -q pkg/ears/ears/cpu.blood; rm -rf "$tmp"' EXIT
mkdir -p "$out" "$tmp"/blood-stt-{linux-x64,linux-x64-avx512,mac-arm64,windows-x64}
./build.sh any
cp out/blood-stt "$tmp/blood-stt-linux-x64/"
./build.sh avx512
cp out/blood-stt "$tmp/blood-stt-linux-x64-avx512/"
git checkout -q pkg/ears/ears/cpu.blood
tools/mac.sh "$tmp/blood-stt-mac-arm64/blood-stt"
tools/windows.sh "$tmp/blood-stt-windows-x64/blood-stt.exe"
for d in "$tmp"/blood-stt-*; do
    cp LICENSE NOTICE README.md "$d/"
    { cat THIRD-PARTY.md; printf '\n\nBlood\n\n'; cat "$blood/LICENSE" "$blood/THIRD-PARTY-NOTICES.md"; } > "$d/THIRD-PARTY.md"
done
find "$tmp" -exec touch -d "@$when" {} +
cd "$tmp"
for n in blood-stt-linux-x64 blood-stt-linux-x64-avx512 blood-stt-mac-arm64; do
    tar --sort=name --owner=0 --group=0 --numeric-owner --mtime="@$when" -c $n | gzip -n9 > "$out/$n.tar.gz"
done
rm -f "$out/blood-stt-windows-x64.zip"
zip -qrX9 "$out/blood-stt-windows-x64.zip" blood-stt-windows-x64
cd "$out"
sha256sum blood-stt-*.tar.gz blood-stt-*.zip > SHA256SUMS
cat SHA256SUMS

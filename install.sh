#!/bin/sh
# SPDX-License-Identifier: Apache-2.0
# Puts blood-stt in ~/.local/bin, ready made, on Linux (64-bit Intel or AMD) or a Mac with an Apple processor:
#   curl -fsSL https://raw.githubusercontent.com/forktheseguys/blood-stt/main/install.sh | sh
# TO=/some/folder chooses another place. To take it away, delete the file.
set -eu
from=${FROM:-https://github.com/forktheseguys/blood-stt/releases/latest/download}
to=${TO:-$HOME/.local/bin}

main() {
    case "$(uname -s) $(uname -m)" in
        "Linux x86_64")
            grep -qw avx2 /proc/cpuinfo || stop "this processor has no AVX2."
            name=blood-stt-linux-x64
            # two thirds of the time, where the processor can
            fast=yes
            for f in avx512f avx512bw avx512cd avx512dq avx512vl avx512ifma avx512vbmi avx512_vbmi2 avx512_vnni avx512_bitalg avx512_vpopcntdq gfni vaes vpclmulqdq sha_ni; do
                grep -qw $f /proc/cpuinfo || fast=no
            done
            [ $fast = no ] || name=$name-avx512 ;;
        "Darwin arm64") name=blood-stt-mac-arm64 ;;
        *) stop "nothing ready made for $(uname -s) $(uname -m)." ;;
    esac
    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT
    get "$from/SHA256SUMS" "$tmp/SHA256SUMS"
    # a version without the faster program: the one that every processor runs
    grep -q " $name.tar.gz\$" "$tmp/SHA256SUMS" || name=${name%-avx512}
    get "$from/$name.tar.gz" "$tmp/$name.tar.gz"
    (cd "$tmp" && grep " $name.tar.gz\$" SHA256SUMS > this && check this) > /dev/null || stop "the download is damaged."
    tar -xzf "$tmp/$name.tar.gz" -C "$tmp"
    mkdir -p "$to"
    # beside it, then in its place: a copy that is running is left alone
    cp "$tmp/$name/blood-stt" "$to/.blood-stt.new"
    chmod 755 "$to/.blood-stt.new"
    mv -f "$to/.blood-stt.new" "$to/blood-stt"
    "$to/blood-stt" --version > /dev/null || stop "the program does not start here. It needs glibc 2.34 on Linux, macOS 15 on a Mac."
    run=blood-stt
    case ":$PATH:" in *":$to:"*) ;; *) run=$to/blood-stt ;; esac
    cat <<T
$("$to/blood-stt" --version) is in $to

Next, a voice detector and a model, here TinyASR's English:

  curl -fLO https://huggingface.co/TelegramMessenger/TinyASR/resolve/main/models/silero_vad.onnx.gz
  curl -fLO https://huggingface.co/TelegramMessenger/TinyASR/resolve/main/models/en-es-it-pt.tzf.gz
  $run file en-es-it-pt.tzf.gz silero_vad.onnx.gz language=en voice.wav

The other engines: https://github.com/forktheseguys/blood-stt#use-it
T
}

stop() {
    echo "blood-stt: $1 See https://github.com/forktheseguys/blood-stt" >&2
    exit 1
}

get() {
    if command -v curl > /dev/null; then curl -fsSL "$1" -o "$2"; else wget -qO "$2" "$1"; fi || stop "could not download $1."
}

check() {
    if command -v sha256sum > /dev/null; then sha256sum -c "$1"; else shasum -a 256 -c "$1"; fi
}

# read whole before anything runs
main

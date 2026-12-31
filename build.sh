#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# build.sh        out/blood-stt for this computer's processor
# build.sh any    out/blood-stt for any 64-bit Intel or AMD processor since about 2015 (AVX2), slower on recent ones
# build.sh avx512 the same for those with all of the AVX-512 of Ice Lake: Intel servers since 2021, AMD since Zen 4
#
# Blood picks the processor when it builds: the program does not choose its code as it starts.
set -e
cd "$(dirname "$0")"
vnni=false
sdot=false
if [ "$1" = any ]; then
    export BLOOD_CPU=x86-64-v3
elif [ "$1" = avx512 ]; then
    export BLOOD_CPU=icelake-client
    vnni=true
else
    export BLOOD_CPU=${BLOOD_CPU:-native}
    if [ "$BLOOD_CPU" = native ] && grep -qw avx512_vnni /proc/cpuinfo 2>/dev/null; then vnni=true; fi
    if [ "$(uname -sm)" = "Darwin arm64" ]; then sdot=true; export BLOOD_CPU=apple-m1; fi
fi
sed -i.old "s/VNNI: bool = .*/VNNI: bool = $vnni/; s/SDOT: bool = .*/SDOT: bool = $sdot/" pkg/ears/ears/cpu.blood && rm pkg/ears/ears/cpu.blood.old
mkdir -p out
blood build ears.main.main -o out/blood-stt
blood build bench.measure.main -o out/measure
blood build bench.whole.main -o out/whole
blood build bench.release.main -o out/release
blood build bench.big.main -o out/big
blood build bench.pause.main -o out/pause

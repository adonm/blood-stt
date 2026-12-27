#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""The program as an app sees it: `python3 tests/program.py <blood-stt> [folder of the models]`.

The folder has `fr-de.tzf.gz`, `silero_vad.onnx.gz` and `tinylid.bin.gz`; without it, what needs them is left out.
"""
import struct, subprocess, sys

PROGRAM = sys.argv[1]


def run(files, said=b""):
    p = subprocess.run([PROGRAM, *files], input=said, capture_output=True, timeout=60)
    return p.returncode, p.stdout.decode(), p.stderr.decode()


def message(kind, body=b""):
    return kind + struct.pack("<I", len(body)) + body


def voice(n, language):
    return message(b"v", struct.pack("<I", n) + language)


def check(name, right, got):
    print("ok" if right else "WRONG", name, "" if right else got)
    if not right:
        check.wrong += 1


check.wrong = 0
o = run([])
check("says how it is started", o[0] == 2 and o[2].startswith("blood-stt <recognizer>"), o)
o = run(['a "b"', "none", "none"])
check("a file that is not there is told", o[0] == 1 and o[1].startswith('{"voice":0,"wrong":"none: ') and o[1].endswith('"}\n'), o)
o = run([sys.argv[0], sys.argv[0], sys.argv[0]])
check("a file that is no model is told", o[0] == 1 and '"wrong"' in o[1], o)
if len(sys.argv) > 2:
    files = [f"{sys.argv[2]}/{f}" for f in ("fr-de.tzf.gz", "silero_vad.onnx.gz", "tinylid.bin.gz")]
    # A language this file does not have, then a second of silence in one it has.
    said = voice(1, b"ja") + message(b"e") + voice(2, b"fr") + message(b"s", bytes(32000)) + message(b"e")
    want = ['{"voice":0,"ready":true}', '{"voice":1,"wrong":"no ja in this file"}', '{"voice":2,"end":true}']
    o = run(files, said)
    check("hears with its models", o[0] == 0 and o[1].splitlines() == want, o)
    # Half a message, then nothing; a kind that does not exist; a name that JSON must escape.
    o = run(files, voice(3, b"fr")[:-1])
    check("half a message ends it", o[0] == 0 and o[1].splitlines() == want[:1], o)
    o = run(files, message(b"x") + voice(4, b"ja"))
    check("a message that makes no sense ends it", o[0] == 0 and o[1].splitlines() == want[:1], o)
    o = run(files, voice(5, b'a"\n\xc3\xa9'))
    check("text is escaped", o[1].splitlines()[1:] == ['{"voice":5,"wrong":"no a\\"\\u000a\u00e9 in this file"}'], o)
sys.exit(check.wrong > 0)

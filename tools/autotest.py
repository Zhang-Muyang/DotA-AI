#!/usr/bin/env python3
"""Autotest variant of the map: every hero slot is a computer and the script runs in autotest mode.

The autotest map is built from the same src/ tree; only two files differ inside the archive:
  - war3map.j:   AutoTestEnabled=true  (telemetry on, mode auto-applied, experiments on one random side)
  - war3map.w3i: all player slots are Computer, so the host only has to join as an observer
"""
import struct

LABEL = "autotest"
SCRIPT_FLAG_OFF = b"constant boolean AutoTestEnabled=false"
SCRIPT_FLAG_ON = b"constant boolean AutoTestEnabled=true"
PLAYER_HUMAN, PLAYER_COMPUTER = 1, 2


def _player_type_offsets(w3i):
    """Byte offsets of each player's controller field in a TFT (version 25) war3map.w3i."""
    p = 0

    def i32():
        nonlocal p
        p += 4
        return struct.unpack_from("<i", w3i, p - 4)[0]

    def skip(n):
        nonlocal p
        p += n

    def cstr():
        nonlocal p
        p = w3i.index(b"\0", p) + 1

    version = i32()
    if version != 25:
        raise ValueError(f"war3map.w3i: unsupported format version {version} (expected 25)")
    skip(8)                                   # map saves, editor version
    for _ in range(4):
        cstr()                                # name, author, description, recommended players
    skip(8 * 4 + 4 * 4 + 2 * 4 + 4 + 1)       # camera bounds, complements, playable size, flags, ground type
    skip(4); cstr(); cstr(); cstr(); cstr()   # loading screen number, model, text, title, subtitle
    skip(4); cstr(); cstr(); cstr(); cstr()   # game data set, prologue path, text, title, subtitle
    skip(4 + 4 * 3 + 4 + 4)                   # fog style, start/end/density, colour, weather id
    cstr(); skip(1 + 4)                       # sound environment, light environment, water colour
    offsets = []
    for _ in range(i32()):
        skip(4)                               # player number
        offsets.append(p)
        skip(4 * 3); cstr(); skip(4 * 4)      # type, race, fixed start, name, start x/y, ally priorities
    return offsets


def player_types(w3i):
    return [struct.unpack_from("<i", w3i, o)[0] for o in _player_type_offsets(w3i)]


def patch_w3i(w3i):
    """Turn every human slot into a computer slot."""
    out = bytearray(w3i)
    for o in _player_type_offsets(w3i):
        if struct.unpack_from("<i", out, o)[0] == PLAYER_HUMAN:
            struct.pack_into("<i", out, o, PLAYER_COMPUTER)
    return bytes(out)


def patch_script(script):
    if script.count(SCRIPT_FLAG_OFF) != 1:
        raise ValueError("war3map.j: AutoTestEnabled flag not found exactly once")
    return script.replace(SCRIPT_FLAG_OFF, SCRIPT_FLAG_ON)


def transform(name, data):
    """Per-file hook for build.build(): rewrite the two autotest files, pass everything else through."""
    base = name.replace("\\", "/").rsplit("/", 1)[-1].lower()
    if base == "war3map.j":
        return patch_script(data)
    if base == "war3map.w3i":
        return patch_w3i(data)
    return data


def check(archive):
    """Problems found in a built autotest map (empty list = OK)."""
    names = {f.lower(): f for f in archive.list()}
    problems = []
    script = archive.read(names["scripts\\war3map.j"]) if "scripts\\war3map.j" in names else archive.read(names["war3map.j"])
    if SCRIPT_FLAG_ON not in script:
        problems.append("war3map.j is not in autotest mode")
    types = player_types(archive.read(names["war3map.w3i"]))
    if any(t != PLAYER_COMPUTER for t in types):
        problems.append(f"war3map.w3i has non-computer slots: {types}")
    return problems

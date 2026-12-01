#!/usr/bin/env python3
"""Autotest variant of the map: an unattended 4v4 computer game that runs in single-player.

The autotest map is built from the same src/ tree; only two files differ inside the archive:
  - war3map.j:   AutoTestEnabled=true (telemetry on, mode auto-applied, experiments on one random side,
                 full map vision for the human slot) and the matching slot controllers in config()
  - war3map.w3i: slot 1 (Sentinel, blue) stays the only human slot: the host sits there without a hero;
                 slot 11 (last Scourge slot) is neutral (no player) so it is 4 computers vs 4 computers;
                 every other slot is a computer.
Single-player games need one human slot and have no observers, hence the hero-less human slot.
"""
import struct

LABEL = "autotest"
SCRIPT_FLAG_OFF = b"constant boolean AutoTestEnabled=false"
SCRIPT_FLAG_ON = b"constant boolean AutoTestEnabled=true"
PLAYER_HUMAN, PLAYER_COMPUTER, PLAYER_NEUTRAL = 1, 2, 3
HUMAN_SLOT = 1          # Player(1): must match AutoTestHumanPlayerId in war3map.j
EMPTY_SLOT = 11         # Player(11)
SCRIPT_CONTROLLER = {PLAYER_HUMAN: b"MAP_CONTROL_USER", PLAYER_COMPUTER: b"MAP_CONTROL_COMPUTER",
                     PLAYER_NEUTRAL: b"MAP_CONTROL_NEUTRAL"}


def slot_type(player):
    if player == HUMAN_SLOT:
        return PLAYER_HUMAN
    if player == EMPTY_SLOT:
        return PLAYER_NEUTRAL
    return PLAYER_COMPUTER


def _player_type_offsets(w3i):
    """[(player number, byte offset of its controller field)] in a TFT (version 25) war3map.w3i."""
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
        number = i32()
        offsets.append((number, p))
        skip(4 * 3); cstr(); skip(4 * 4)      # type, race, fixed start, name, start x/y, ally priorities
    return offsets


def player_types(w3i):
    """{player number: controller type}."""
    return {n: struct.unpack_from("<i", w3i, o)[0] for n, o in _player_type_offsets(w3i)}


def patch_w3i(w3i):
    out = bytearray(w3i)
    for number, o in _player_type_offsets(w3i):
        struct.pack_into("<i", out, o, slot_type(number))
    return bytes(out)


def _controller_line(player, kind):
    return b"call SetPlayerController(Player(%d),%s)" % (player, SCRIPT_CONTROLLER[kind])


def patch_script(script, players):
    """Enable autotest mode and give config() the same slot controllers as the patched w3i."""
    if script.count(SCRIPT_FLAG_OFF) != 1:
        raise ValueError("war3map.j: AutoTestEnabled flag not found exactly once")
    script = script.replace(SCRIPT_FLAG_OFF, SCRIPT_FLAG_ON)
    for player in players:
        old = _controller_line(player, PLAYER_HUMAN)
        if script.count(old) != 1:
            raise ValueError(f"war3map.j: config() controller line for Player({player}) not found exactly once")
        script = script.replace(old, _controller_line(player, slot_type(player)))
    return script


def make_transform(w3i):
    """Per-file hook for build.build(), given the source war3map.w3i (to know the slot list)."""
    players = sorted(player_types(w3i))

    def transform(name, data):
        base = name.replace("\\", "/").rsplit("/", 1)[-1].lower()
        if base == "war3map.j":
            return patch_script(data, players)
        if base == "war3map.w3i":
            return patch_w3i(data)
        return data
    return transform


def check(archive):
    """Problems found in a built autotest map (empty list = OK)."""
    names = {f.lower(): f for f in archive.list()}
    problems = []
    script = archive.read(names["scripts\\war3map.j"])
    if SCRIPT_FLAG_ON not in script:
        problems.append("war3map.j is not in autotest mode")
    types = player_types(archive.read(names["war3map.w3i"]))
    want = {n: slot_type(n) for n in types}
    if types != want:
        problems.append(f"war3map.w3i slots {types}, expected {want}")
    for n, kind in want.items():
        if _controller_line(n, kind) not in script:
            problems.append(f"war3map.j config() does not set Player({n}) to {SCRIPT_CONTROLLER[kind].decode()}")
    return problems

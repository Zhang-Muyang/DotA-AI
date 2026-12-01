#!/usr/bin/env python3
"""Replace the script of an existing, working .w3x map without rebuilding the archive.

Usage:
  python3 tools/mpq_patch.py extract MAP.w3x out.j            # dump scripts\\war3map.j
  python3 tools/mpq_patch.py replace MAP.w3x new.j OUT.w3x    # copy MAP with only the script swapped
  python3 tools/mpq_patch.py verify MAP.w3x OUT.w3x           # check that every other file is unchanged

Only the script's block is rewritten: every other file keeps its exact encrypted bytes and position,
and the hash table is copied verbatim; only the block-table entry of the script and the MPQ header
sizes change. This requires the script to be the last file in the archive (true for maps saved by
the World Editor and most optimizers); anything else is refused rather than risked.
The new block uses the original file's flags (compression, encryption, fixed key).
"""
import os, struct, sys, zlib

HEADER_SIZE = 512                      # HM3W map header in front of the MPQ
MAX_MAP_BYTES = 8 * 1024 * 1024        # Warcraft III 1.26 refuses larger maps
SCRIPT_NAMES = ("scripts\\war3map.j", "war3map.j")

FILE_IMPLODE, FILE_COMPRESS = 0x100, 0x200
FILE_ENCRYPTED, FILE_FIX_KEY = 0x10000, 0x20000
FILE_SINGLE_UNIT, FILE_EXISTS = 0x1000000, 0x80000000
HASH_OFFSET, HASH_NAME_A, HASH_NAME_B, HASH_FILE_KEY = 0, 1, 2, 3
COMPRESSION_ZLIB = 0x02


def _crypt_table():
    table, seed = [0] * 0x500, 0x00100001
    for i in range(0x100):
        index = i
        for _ in range(5):
            seed = (seed * 125 + 3) % 0x2AAAAB
            high = (seed & 0xFFFF) << 16
            seed = (seed * 125 + 3) % 0x2AAAAB
            table[index] = high | (seed & 0xFFFF)
            index += 0x100
    return table


_T = _crypt_table()


def hash_string(name, hash_type):
    seed1, seed2 = 0x7FED7FED, 0xEEEEEEEE
    for ch in name.upper().encode("latin-1"):
        seed1 = (_T[hash_type * 0x100 + ch] ^ (seed1 + seed2)) & 0xFFFFFFFF
        seed2 = (ch + seed1 + seed2 + (seed2 << 5) + 3) & 0xFFFFFFFF
    return seed1


def _crypt(data, key, decrypt):
    out, seed = bytearray(data), 0xEEEEEEEE
    for i in range(len(data) // 4):
        seed = (seed + _T[0x400 + (key & 0xFF)]) & 0xFFFFFFFF
        value = struct.unpack_from("<I", data, i * 4)[0]
        result = value ^ ((key + seed) & 0xFFFFFFFF)
        plain = result if decrypt else value
        struct.pack_into("<I", out, i * 4, result)
        key = ((((~key) << 21) + 0x11111111) | (key >> 11)) & 0xFFFFFFFF
        seed = (plain + seed + (seed << 5) + 3) & 0xFFFFFFFF
    return bytes(out)


def decrypt(data, key):
    return _crypt(data, key, True)


def encrypt(data, key):
    return _crypt(data, key, False)


class Mpq:
    """Read-only view of an MPQ v1 archive that sits after the 512-byte map header."""

    def __init__(self, data):
        self.data = data
        if data[:4] != b"HM3W" or data[HEADER_SIZE:HEADER_SIZE + 4] != b"MPQ\x1a":
            raise ValueError("not a .w3x with an MPQ at offset 512")
        (self.header_size, self.archive_size, self.version, self.block_shift,
         self.hash_offset, self.block_offset, self.hash_count, self.block_count) = \
            struct.unpack_from("<IIHHIIII", data, HEADER_SIZE + 4)
        if self.version != 0:
            raise ValueError(f"MPQ format version {self.version} not supported (Warcraft III maps use 0)")
        self.sector_size = 512 << self.block_shift
        hashes = decrypt(self.raw(self.hash_offset, self.hash_count * 16), hash_string("(hash table)", HASH_FILE_KEY))
        self.hashes = [struct.unpack_from("<IIHHI", hashes, i * 16) for i in range(self.hash_count)]
        blocks = decrypt(self.raw(self.block_offset, self.block_count * 16), hash_string("(block table)", HASH_FILE_KEY))
        self.blocks = [list(struct.unpack_from("<4I", blocks, i * 16)) for i in range(self.block_count)]

    def raw(self, offset, size):
        return self.data[HEADER_SIZE + offset:HEADER_SIZE + offset + size]

    def find(self, name):
        a, b = hash_string(name, HASH_NAME_A), hash_string(name, HASH_NAME_B)
        start = hash_string(name, HASH_OFFSET) % self.hash_count
        for step in range(self.hash_count):
            ha, hb, _, _, block = self.hashes[(start + step) % self.hash_count]
            if block == 0xFFFFFFFF:
                return None
            if ha == a and hb == b and block < self.block_count:
                return block
        return None

    def script_name(self):
        for name in SCRIPT_NAMES:
            if self.find(name) is not None:
                return name
        raise ValueError("map has no war3map.j")

    @staticmethod
    def file_key(name, offset, size, flags):
        key = hash_string(name.replace("/", "\\").rsplit("\\", 1)[-1], HASH_FILE_KEY)
        if flags & FILE_FIX_KEY:
            key = ((key + offset) ^ size) & 0xFFFFFFFF
        return key

    def read(self, name):
        offset, csize, size, flags = self.blocks[self.find(name)]
        raw = self.raw(offset, csize)
        key = self.file_key(name, offset, size, flags) if flags & FILE_ENCRYPTED else None
        if flags & FILE_SINGLE_UNIT:
            sectors = [(raw, size)]
        else:
            n = (size + self.sector_size - 1) // self.sector_size
            table = raw[:(n + 1) * 4]
            if key is not None and flags & (FILE_COMPRESS | FILE_IMPLODE):
                table = decrypt(table, (key - 1) & 0xFFFFFFFF)
            if flags & (FILE_COMPRESS | FILE_IMPLODE):
                offs = struct.unpack(f"<{n + 1}I", table)
            else:
                offs = [i * self.sector_size for i in range(n + 1)]
                offs[-1] = csize
            sectors = [(raw[offs[i]:offs[i + 1]], min(self.sector_size, size - i * self.sector_size)) for i in range(n)]
        out = bytearray()
        for i, (sector, want) in enumerate(sectors):
            if key is not None:
                sector = decrypt(sector, (key + i) & 0xFFFFFFFF)
            if len(sector) < want:
                if flags & FILE_IMPLODE or sector[0] != COMPRESSION_ZLIB:
                    raise ValueError(f"{name}: only zlib-compressed files are supported")
                sector = zlib.decompress(sector[1:])
            out += sector
        return bytes(out)


def encode_block(name, data, offset, flags, sector_size):
    """Encode data as an MPQ block at `offset` with the given flags (zlib, optional encryption)."""
    if flags & (FILE_IMPLODE | FILE_SINGLE_UNIT) or not flags & FILE_COMPRESS:
        raise ValueError(f"{name}: unsupported block flags {flags:#x}")
    key = Mpq.file_key(name, offset, len(data), flags) if flags & FILE_ENCRYPTED else None
    sectors = []
    for i in range(0, len(data), sector_size):
        chunk = data[i:i + sector_size]
        packed = bytes([COMPRESSION_ZLIB]) + zlib.compress(chunk, 9)
        sectors.append(packed if len(packed) < len(chunk) else chunk)
    offs, pos = [], (len(sectors) + 1) * 4
    for s in sectors:
        offs.append(pos)
        pos += len(s)
    offs.append(pos)
    table = struct.pack(f"<{len(offs)}I", *offs)
    if key is not None:
        table = encrypt(table, (key - 1) & 0xFFFFFFFF)
        sectors = [encrypt(s, (key + i) & 0xFFFFFFFF) for i, s in enumerate(sectors)]
    return table + b"".join(sectors)


def replace_script(map_bytes, script):
    """Bytes of the map with only its war3map.j replaced."""
    mpq = Mpq(map_bytes)
    name = mpq.script_name()
    index = mpq.find(name)
    offset, csize, _, flags = mpq.blocks[index]
    data_end = max(o + c for o, c, _, _ in mpq.blocks)
    if offset + csize != data_end or mpq.hash_offset != data_end or mpq.block_offset != data_end + mpq.hash_count * 16:
        raise ValueError("the script is not the last file before the hash/block tables; refusing to rewrite this map")
    block = encode_block(name, script, offset, flags, mpq.sector_size)
    blocks = [list(b) for b in mpq.blocks]
    blocks[index] = [offset, len(block), len(script), flags]
    hash_offset = offset + len(block)
    block_offset = hash_offset + mpq.hash_count * 16
    archive_size = block_offset + mpq.block_count * 16
    block_table = encrypt(b"".join(struct.pack("<4I", *b) for b in blocks), hash_string("(block table)", HASH_FILE_KEY))
    header = bytearray(map_bytes[HEADER_SIZE:HEADER_SIZE + mpq.header_size])
    struct.pack_into("<I", header, 8, archive_size)
    struct.pack_into("<II", header, 16, hash_offset, block_offset)
    return (map_bytes[:HEADER_SIZE] + bytes(header) + map_bytes[HEADER_SIZE + mpq.header_size:HEADER_SIZE + offset]
            + block + mpq.raw(mpq.hash_offset, mpq.hash_count * 16) + block_table)


def verify(original, patched):
    """Problems found comparing a patched map with its original (empty list = OK)."""
    a, b = Mpq(original), Mpq(patched)
    problems = []
    if original[:HEADER_SIZE] != patched[:HEADER_SIZE]:
        problems.append("map header changed")
    if a.hashes != b.hashes:
        problems.append("hash table changed")
    if len(a.blocks) != len(b.blocks):
        problems.append("block count changed")
    script = a.find(a.script_name())
    for i, (old, new) in enumerate(zip(a.blocks, b.blocks)):
        if i != script and (old != new or a.raw(old[0], old[1]) != b.raw(new[0], new[1])):
            problems.append(f"block {i} changed")
    if len(patched) > MAX_MAP_BYTES:
        problems.append(f"map is {len(patched):,} bytes, over the 8 MiB limit of Warcraft III 1.26")
    try:
        b.read(b.script_name())
    except Exception as e:  # noqa: BLE001 - report any decode failure as a problem
        problems.append(f"new script does not decode: {e}")
    return problems


def main(argv):
    if len(argv) == 3 and argv[0] == "extract":
        mpq = Mpq(open(argv[1], "rb").read())
        open(argv[2], "wb").write(mpq.read(mpq.script_name()))
    elif len(argv) == 4 and argv[0] == "replace":
        original = open(argv[1], "rb").read()
        patched = replace_script(original, open(argv[2], "rb").read())
        problems = verify(original, patched)
        if problems:
            sys.exit("not written: " + "; ".join(problems))
        open(argv[3], "wb").write(patched)
        print(f"wrote {argv[3]} ({len(patched):,} bytes; only the script changed)")
    elif len(argv) == 3 and argv[0] == "verify":
        problems = verify(open(argv[1], "rb").read(), open(argv[2], "rb").read())
        print("OK" if not problems else "\n".join(problems))
        sys.exit(1 if problems else 0)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])

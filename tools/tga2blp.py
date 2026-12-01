#!/usr/bin/env python3
"""Convert images to Warcraft III BLP1 (JPEG-compressed, with mipmaps), the format the game expects.

Usage (needs Pillow, e.g. in a repo-local venv: python3 -m venv .venv && .venv/bin/pip install pillow):
  .venv/bin/python tools/tga2blp.py [--quality 90] in.tga [more.tga ...]   # writes in.blp next to each input
  .venv/bin/python tools/tga2blp.py --decode in.blp out.png                  # decode a BLP1 JPEG for checking

BLP1 JPEG stores a 4-channel JPEG whose raw channels are B, G, R, A with no colour transform.
Every mip level is a full JPEG; their common leading bytes are stored once as the shared header.
"""
import io, struct, sys

from PIL import Image
from PIL.JpegImagePlugin import JpegImageFile

MAX_SHARED_HEADER = 624      # what the game's own tools emit; keep the shared header no larger
ADOBE_APP14 = 0xEE


def _strip_segment(jpeg, marker):
    """Remove all APPn/COM segments with the given marker byte (before the first SOS)."""
    out, i = bytearray(jpeg[:2]), 2
    while i < len(jpeg):
        m = jpeg[i + 1]
        if m == 0xDA:                                    # start of scan: copy the rest verbatim
            out += jpeg[i:]
            break
        length = struct.unpack_from(">H", jpeg, i + 2)[0]
        if m != marker:
            out += jpeg[i:i + 2 + length]
        i += 2 + length
    return bytes(out)


def _encode_mip(rgba, quality):
    """One mip level as a JPEG whose raw (untransformed) channels are B, G, R, A."""
    r, g, b, a = rgba.split()
    # Pillow writes CMYK JPEGs inverted (Adobe convention) and tags them with an APP14 marker.
    # Feed it inverted channels and drop the marker, so the stored samples are plain B, G, R, A.
    inv = [ch.point(lambda v: 255 - v) for ch in (b, g, r, a)]
    buf = io.BytesIO()
    Image.merge("CMYK", inv).save(buf, "JPEG", quality=quality, subsampling=0, optimize=False, progressive=False)
    return _strip_segment(buf.getvalue(), ADOBE_APP14)


def encode(img, quality=90):
    img = img.convert("RGBA")
    w, h = img.size
    if w & (w - 1) or h & (h - 1):
        raise ValueError(f"BLP needs power-of-two sizes, got {w}x{h}")
    mips, level = [], img
    while True:
        mips.append(_encode_mip(level, quality))
        if level.size == (1, 1) or len(mips) == 16:
            break
        level = level.resize((max(1, level.width // 2), max(1, level.height // 2)), Image.LANCZOS)
    shared = 0
    while shared < MAX_SHARED_HEADER and all(len(m) > shared and m[shared] == mips[0][shared] for m in mips):
        shared += 1
    header = mips[0][:shared]
    body = [m[shared:] for m in mips]
    has_alpha = img.getextrema()[3][0] < 255
    offsets, sizes, pos = [], [], 4 * 7 + 16 * 4 * 2 + 4 + len(header)
    for b in body:
        offsets.append(pos); sizes.append(len(b)); pos += len(b)
    out = struct.pack("<4s6I", b"BLP1", 0, 8 if has_alpha else 0, w, h, 4 if has_alpha else 5, 1)
    out += struct.pack("<16I", *(offsets + [0] * (16 - len(offsets))))
    out += struct.pack("<16I", *(sizes + [0] * (16 - len(sizes))))
    out += struct.pack("<I", len(header)) + header + b"".join(body)
    return out


def decode(blp, level=0):
    """Mip level of a BLP1 JPEG as an RGBA image (reads raw B, G, R, A samples)."""
    magic, comp, _, w, h, _, _ = struct.unpack_from("<4s6I", blp, 0)
    if magic != b"BLP1" or comp != 0:
        raise ValueError("not a BLP1 JPEG file")
    off = struct.unpack_from("<16I", blp, 28)[level]
    size = struct.unpack_from("<16I", blp, 92)[level]
    hsize = struct.unpack_from("<I", blp, 156)[0]
    jpeg = JpegImageFile(io.BytesIO(blp[160:160 + hsize] + blp[off:off + size]))
    # Pillow hands back 4-channel JPEG samples inverted; undo that to get the stored B, G, R, A.
    b, g, r, a = (ch.point(lambda v: 255 - v) for ch in jpeg.split())
    return Image.merge("RGBA", (r, g, b, a))


def main(argv):
    if argv[:1] == ["--decode"]:
        decode(open(argv[1], "rb").read()).save(argv[2])
        return
    quality = 90
    if argv[:1] == ["--quality"]:
        quality, argv = int(argv[1]), argv[2:]
    for path in argv:
        out = path.rsplit(".", 1)[0] + ".blp"
        data = encode(Image.open(path), quality)
        open(out, "wb").write(data)
        print(f"{path} -> {out}: {len(data)} bytes")


if __name__ == "__main__":
    main(sys.argv[1:])

#!/usr/bin/env python3
"""Pack the source tree in src/ into a playable Warcraft III (.w3x) map.

Usage:
  python3 build.py                     # build src/ -> build/<map name>.w3x
  python3 build.py <src_dir> <out.w3x> # build a source tree to a specific path
  python3 build.py --verify            # build twice and check output integrity
  python3 build.py --autotest          # build the 4v4 computer autotest map -> build/<map name>-autotest.w3x

Set DOTA_AI_BUILD_LABEL to tag a test build, e.g. DOTA_AI_BUILD_LABEL=t1 -> "DotA v6.83d AI 1.57-t1".
"""
import sys, os, tempfile

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "tools"))
from w3x import Archive, LARGE_SECTOR_SIZE
import release
import autotest

# Warcraft III 1.26 refuses maps over 8 MB: LAN/Battle.net reports "too large", single-player
# silently returns to the lobby when Start is pressed.
MAX_MAP_BYTES = 8 * 1024 * 1024


def size_problem(path):
    size = os.path.getsize(path)
    if size > MAX_MAP_BYTES:
        return f"{os.path.basename(path)} is {size:,} bytes, over the {MAX_MAP_BYTES:,}-byte limit of Warcraft III 1.26"
    return None


def build(src_dir, out_w3x, transform=None):
    """Pack src_dir into the .w3x archive at out_w3x; transform(name, data) may rewrite individual files."""
    files = [l for l in open(os.path.join(src_dir, "_filelist.txt")).read().splitlines() if l.strip()]
    hdr = open(os.path.join(src_dir, "_hm3w.bin"), "rb").read()
    if len(hdr) != 512 or hdr[:4] != b"HM3W":
        raise ValueError(f"{src_dir}/_hm3w.bin: expected a 512-byte HM3W map header")
    tmp_mpq = out_w3x + ".mpqtmp"
    a = Archive.create(tmp_mpq, max_files=len(files) + 16, sector_size=LARGE_SECTOR_SIZE)
    written = 0
    for f in files:
        disk = os.path.join(src_dir, f.replace("\\", "/"))
        if not os.path.exists(disk):
            raise FileNotFoundError(f"src missing {f}")
        data = release.inject(f, open(disk, "rb").read())
        a.write(f, transform(f, data) if transform else data)
        written += 1
    a.close()
    with open(out_w3x, "wb") as o:            # [512-byte header][MPQ]
        o.write(hdr)
        with open(tmp_mpq, "rb") as m:
            o.write(m.read())
    os.remove(tmp_mpq)
    release.patch_hm3w(out_w3x)
    return written


def _find(src_dir, target):
    tl = target.lower()
    for root, _, fs in os.walk(src_dir):
        for f in fs:
            if f.lower() == tl:
                return os.path.join(root, f)
    return None


def check_name(src_dir):
    """Sanity-check the source name-files before building."""
    problems = []
    tok = release.PLACEHOLDER.encode()
    wtsf, skinf = _find(src_dir, "war3map.wts"), _find(src_dir, "war3mapskin.txt")
    if not wtsf or (b"DotA v6.83d |c00dd8dffAI " + tok + b"|r") not in open(wtsf, "rb").read():
        problems.append("war3map.wts is missing the coloured title token")
    if not skinf or (b"v6.83d |c00dd8dffAI|r |c00fff864" + tok) not in open(skinf, "rb").read():
        problems.append("war3mapskin.txt is missing the upkeep label token")
    return problems


def verify():
    """Build src/ twice and check: every archived file matches its source, the file set is
    complete, the two builds match, and the map name resolves correctly."""
    here = os.path.dirname(__file__)
    src = os.path.join(here, "src")
    name_problems = check_name(src)
    if name_problems:
        print("NAME:", "; ".join(name_problems)); return False
    want_list = [l.strip() for l in open(os.path.join(src, "_filelist.txt")) if l.strip()]
    want = {w.lower() for w in want_list}
    with tempfile.TemporaryDirectory(prefix="dota_build_verify_") as tmp:
        return _verify_in(src, want_list, want, os.path.join(tmp, "a.w3x"), os.path.join(tmp, "b.w3x"))


def _verify_in(src, want_list, want, out1, out2):
    n = build(src, out1); build(src, out2)
    a1, a2 = Archive(out1), Archive(out2)
    s1 = {f.lower(): f for f in a1.list() if f.lower() != "(listfile)"}
    s2 = {f.lower(): f for f in a2.list() if f.lower() != "(listfile)"}
    set_ok = set(s1.keys()) == want
    deterministic = s1.keys() == s2.keys() and all(a1.read(s1[k]) == a2.read(s2[k]) for k in s1)
    faithful = True
    for w in want_list:
        disk = os.path.join(src, w.replace("\\", "/"))
        if a1.read(s1[w.lower()]) != release.inject(w, open(disk, "rb").read()):
            faithful = False; break
    wtsf = _find(src, "war3map.wts")
    wts_built = a1.read(s1[[k for k in s1 if k.endswith("war3map.wts")][0]])
    name_ok = release.wts_title().encode() in wts_built and release.PLACEHOLDER.encode() not in wts_built
    a1.close(); a2.close()
    hdr = release.read_hm3w_name(out1)
    hdr_ok = hdr == release.header_name()
    too_big = size_problem(out1)
    ok = faithful and set_ok and deterministic and name_ok and hdr_ok and not too_big
    extra = sorted(set(s1.keys()) - want); missing = sorted(want - set(s1.keys()))
    print(f"built {n} files; faithful={faithful} complete={set_ok} deterministic={deterministic} "
          f"named={name_ok and hdr_ok} size_ok={not too_big} ({os.path.getsize(out1):,} bytes, {release.release_name()})"
          + (f" extra={extra} missing={missing}" if not set_ok else ""))
    return ok


if __name__ == "__main__":
    args = sys.argv[1:]
    here = os.path.dirname(__file__)
    src = os.path.join(here, "src")
    if args == ["--verify"]:
        sys.exit(0 if verify() else 1)
    elif args == ["--autotest"]:
        label = os.environ.get(release.BUILD_LABEL_ENV, "").strip()
        os.environ[release.BUILD_LABEL_ENV] = f"{label}-{autotest.LABEL}" if label else autotest.LABEL
        os.makedirs(os.path.join(here, "build"), exist_ok=True)
        out = os.path.join(here, "build", f"{release.release_name()}.w3x")
        n = build(src, out, autotest.make_transform(open(os.path.join(src, "War3map.w3i"), "rb").read()))
        arc = Archive(out)
        problems = autotest.check(arc)
        arc.close()
        problems += [p for p in [size_problem(out)] if p]
        if problems:
            print("AUTOTEST:", "; ".join(problems)); sys.exit(1)
        print(f"built {out}: {n} files (autotest; in-game name: {release.release_name()})")
    elif len(args) == 2:
        n = build(args[0], args[1])
        print(f"built {args[1]}: {n} files")
    elif not args:
        problems = check_name(src)
        if problems:
            print("NAME:", "; ".join(problems)); sys.exit(1)
        os.makedirs(os.path.join(here, "build"), exist_ok=True)
        out = os.path.join(here, "build", f"{release.release_name()}.w3x")
        n = build(src, out)
        print(f"built {out}: {n} files (in-game name: {release.release_name()})")
        if size_problem(out):
            print("SIZE:", size_problem(out)); sys.exit(1)
    else:
        print(__doc__); sys.exit(1)

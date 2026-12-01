#!/usr/bin/env python3
"""Map identifiers between two versions of the same JASS script (e.g. readable <-> obfuscated).

Usage:
  python3 tools/jassmap.py A.j B.j map.json     # write {"functions": {a: b}, "globals": {a: b}}

Functions whose bodies have the same token structure (user identifiers abstracted, natives,
Blizzard.j names, literals and keywords kept) and whose structure is unique on both sides are
paired; identifiers at the same token positions in each pair vote for a mapping. A name is mapped
only when its votes agree, so ambiguous names are left out rather than guessed.
"""
import json, os, re, sys
from collections import Counter, defaultdict

_HERE = os.path.dirname(os.path.abspath(__file__))
KEYWORDS = set("""function takes returns nothing local set call if then else elseif endif loop exitwhen
endloop return endfunction and or not true false null array constant globals endglobals native type
extends integer real boolean string handle code""".split())
TOKEN = re.compile(r"//[^\r\n]*|'[^']*'|\"(?:[^\"\\]|\\.)*\"|\d+\.\d*|\.\d+|\$[0-9A-Fa-f]+|0x[0-9A-Fa-f]+|\d+|\w+|[^\s\w]")
FUNC = re.compile(r"^function (\w+) takes.*?^endfunction", re.S | re.M)
GLOBAL = re.compile(r"^(?:constant )?\w+ (?:array )?(\w+)", re.M)


def builtin_names(blizzard_dir):
    names = set()
    for f in ("common.j", "Blizzard.j"):
        path = os.path.join(blizzard_dir, f)
        if os.path.exists(path):
            text = open(path, encoding="latin-1").read()
            names |= set(re.findall(r"\b(?:native|function|type)\s+(\w+)", text))
            names |= set(re.findall(r"^\s*(?:constant\s+)?\w+\s+(?:array\s+)?(\w+)\s*(?:=|$)", text, re.M))
    return names


def load(path):
    text = "\n" + open(path, encoding="latin-1").read().replace("\r\n", "\n").replace("\r", "\n")
    start, end = text.index("\nglobals\n"), text.index("\nendglobals\n")
    globals_ = set(GLOBAL.findall(text[start + 9:end + 1]))
    funcs = {m.group(1): [t for t in TOKEN.findall(m.group(0)) if not t.startswith("//")] for m in FUNC.finditer(text)}
    return globals_, funcs


def shape(tokens, builtins):
    return tuple("I" if re.match(r"[A-Za-z_]\w*$", t) and t not in KEYWORDS and t not in builtins else t for t in tokens)


def build_map(a_path, b_path, blizzard_dir):
    builtins = builtin_names(blizzard_dir)
    ga, fa = load(a_path)
    gb, fb = load(b_path)
    sa, sb = defaultdict(list), defaultdict(list)
    for name, toks in fa.items():
        sa[shape(toks, builtins)].append(name)
    for name, toks in fb.items():
        sb[shape(toks, builtins)].append(name)
    votes = defaultdict(Counter)
    pairs = 0
    for s, names in sa.items():
        if len(names) == 1 and len(sb.get(s, ())) == 1:
            pairs += 1
            for x, y in zip(fa[names[0]], fb[sb[s][0]]):
                if re.match(r"[A-Za-z_]\w*$", x) and x not in KEYWORDS and x not in builtins:
                    votes[x][y] += 1
    mapping = {x: c.most_common(1)[0][0] for x, c in votes.items() if len(c) == 1}
    back = defaultdict(set)
    for x, y in mapping.items():
        back[y].add(x)
    mapping = {x: y for x, y in mapping.items() if len(back[y]) == 1}
    return {"pairs": pairs,
            "functions": {x: y for x, y in sorted(mapping.items()) if x in fa and y in fb},
            "globals": {x: y for x, y in sorted(mapping.items()) if x in ga and y in gb},
            "locals": len([x for x in mapping if x not in fa and x not in ga])}


def local_map(a_tokens, b_tokens, builtins, known):
    """Map the local names of one function to its counterpart, from the aligned equal stretches of tokens."""
    import difflib
    sa, sb = shape(a_tokens, builtins), shape(b_tokens, builtins)
    votes = defaultdict(Counter)
    for tag, i1, i2, j1, j2 in difflib.SequenceMatcher(None, sa, sb, autojunk=False).get_opcodes():
        if tag == "equal":
            for x, y in zip(a_tokens[i1:i2], b_tokens[j1:j2]):
                if re.match(r"[A-Za-z_]\w*$", x) and x not in KEYWORDS and x not in builtins and x not in known:
                    votes[x][y] += 1
    return {x: c.most_common(1)[0][0] for x, c in votes.items() if c.most_common(1)[0][1] * 2 > sum(c.values())}


if __name__ == "__main__":
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    blizz = os.environ.get("JASS_DIR", os.path.join(_HERE, "..", "..", ".tools"))
    m = build_map(sys.argv[1], sys.argv[2], blizz)
    json.dump({"functions": m["functions"], "globals": m["globals"]}, open(sys.argv[3], "w"), indent=0, sort_keys=True)
    print(f"{m['pairs']} identical function pairs; mapped {len(m['functions'])} functions, {len(m['globals'])} globals")

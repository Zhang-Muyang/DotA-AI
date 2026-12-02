#!/usr/bin/env python3
"""Build a labelled test map and publish it as a GitHub prerelease.

Usage:
  python3 tools/publish_test.py -m "X1 stun chaining; X2 retreat fix"   # build + publish
  python3 tools/publish_test.py --dry-run                              # build only, print gh commands
  python3 tools/publish_test.py --prune 10                             # also keep only the newest 10 test releases

Each test build gets a label (default: t<MMDD>-<HHMM>) that is appended to the version,
so the lobby / in-game name and the .w3x filename are distinct, e.g. "DotA v6.83d AI 1.57-t1130-2205".
The release is tagged test/v<version>-<label> and points at the current (pushed) HEAD commit.
Both the normal map and its 4v4 computer autotest variant (build.py --autotest) are attached.
Requires the GitHub CLI (gh) logged in with push access to the target repository.
"""
import argparse, datetime, hashlib, json, os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import release

TAG_PREFIX = "test/v"


def git(*args):
    return subprocess.run(["git", "-C", ROOT, *args], check=True, capture_output=True, text=True).stdout.strip()


def origin_repo():
    url = git("remote", "get-url", "origin")
    m = re.search(r"github\.com[:/]([^/]+/[^/]+?)(?:\.git)?$", url)
    if not m:
        sys.exit(f"cannot derive GitHub repo from origin URL {url!r}; pass --repo OWNER/NAME")
    return m.group(1)


def run(cmd, dry_run):
    print("$", " ".join(f'"{c}"' if " " in c else c for c in cmd))
    if not dry_run:
        subprocess.run(cmd, check=True)


def prune(repo, keep, dry_run):
    out = subprocess.run(["gh", "release", "list", "-R", repo, "--limit", "1000",
                          "--json", "tagName,createdAt"], check=True, capture_output=True, text=True).stdout
    tests = sorted((r for r in json.loads(out) if r["tagName"].startswith(TAG_PREFIX)),
                   key=lambda r: r["createdAt"], reverse=True)
    for r in tests[keep:]:
        run(["gh", "release", "delete", r["tagName"], "-R", repo, "--yes", "--cleanup-tag"], dry_run)


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("-m", "--message", default="", help="what changed / what to test (release notes)")
    p.add_argument("--label", default=datetime.datetime.now().strftime("t%m%d-%H%M"),
                   help="test-build label appended to the version (default: t<MMDD>-<HHMM>)")
    p.add_argument("--repo", help="OWNER/NAME (default: derived from the origin remote)")
    p.add_argument("--allow-dirty", action="store_true",
                   help="publish even with uncommitted changes (notes will say so)")
    p.add_argument("--prune", type=int, metavar="N", help="after publishing, keep only the newest N test releases")
    p.add_argument("--dry-run", action="store_true", help="build, but only print the gh commands")
    a = p.parse_args()
    if not a.dry_run and not os.environ.get("GH_CONFIG_DIR"):
        sys.exit("refusing to publish: set GH_CONFIG_DIR to the personal gh profile (the default gh profile is not used here)")

    if not re.fullmatch(r"[A-Za-z0-9._-]+", a.label):
        sys.exit("--label may only contain letters, digits, '.', '_' and '-'")
    repo = a.repo or origin_repo()
    sha = git("rev-parse", "HEAD")
    dirty = bool(git("status", "--porcelain"))
    if dirty and not a.allow_dirty:
        sys.exit("working tree has uncommitted changes: commit them, or pass --allow-dirty")
    if not git("branch", "-r", "--contains", sha) and not a.dry_run:
        sys.exit(f"HEAD {sha[:7]} is not on any remote branch: push it first (the release tag must point at it)")

    os.environ[release.BUILD_LABEL_ENV] = a.label
    if subprocess.run([sys.executable, os.path.join(ROOT, "build.py"), "--verify"]).returncode:
        sys.exit("build --verify failed; not publishing")
    if subprocess.run([sys.executable, os.path.join(ROOT, "build.py")]).returncode:
        sys.exit("build failed; not publishing")
    w3x = os.path.join(ROOT, "build", f"{release.release_name()}.w3x")
    digest = hashlib.sha256(open(w3x, "rb").read()).hexdigest()
    if subprocess.run([sys.executable, os.path.join(ROOT, "build.py"), "--autotest"]).returncode:
        sys.exit("autotest build failed; not publishing")
    autotest_w3x = os.path.join(ROOT, "build", f"{release.release_name()}-autotest.w3x")

    tag = f"{TAG_PREFIX}{release.version()}"
    notes = "\n".join([
        f"Test build **{release.release_name()}** (prerelease, for in-game testing).",
        "",
        a.message or "_no notes_",
        "",
        f"- commit: `{sha}`{' + **uncommitted changes**' if dirty else ''}",
        f"- last commit: {git('log', '-1', '--format=%s')}",
        f"- sha256: `{digest}`",
        f"- `{os.path.basename(autotest_w3x)}`: 4v4 computer autotest variant (single-player; see README)",
    ])
    run(["gh", "release", "create", tag, w3x, autotest_w3x, "-R", repo, "--target", sha, "--prerelease",
         "--title", release.release_name(), "--notes", notes], a.dry_run)
    if a.prune is not None:
        prune(repo, a.prune, a.dry_run)
    print(f"\nmap: {w3x}\nrelease: https://github.com/{repo}/releases/tag/{tag}"
          + ("  (dry run: not created)" if a.dry_run else ""))


if __name__ == "__main__":
    main()

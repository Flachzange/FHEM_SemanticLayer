#!/usr/bin/env python3
"""Generate the FHEM updater manifest from committed runtime files only."""
import argparse
import datetime
import pathlib
import subprocess

ROOT = pathlib.Path(__file__).resolve().parents[1]
MODULE = "FHEM/98_SemanticLayer.pm"
LIB = "lib/FHEM/SemanticLayer"
MANIFEST = ROOT / "controls_semanticlayer.txt"


def git(*args):
    return subprocess.check_output(["git", "-C", str(ROOT), *args])


def generate():
    paths = sorted(p for p in git("ls-files", "-z", "--", MODULE, LIB)
                   .decode().split("\0") if p.endswith(".pm"))
    if MODULE not in paths or not any(p.startswith(LIB + "/") for p in paths):
        raise SystemExit("Missing runtime files")
    stamp = git("log", "-1", "--format=%ct", "HEAD", "--", MODULE, LIB).strip()
    if not stamp:
        raise SystemExit("Full runtime history required")
    timestamp = datetime.datetime.fromtimestamp(
        int(stamp), datetime.timezone.utc).strftime("%Y-%m-%d_%H:%M:%S")
    lines = ["# FHEM Controls"]
    for path in paths:
        f = ROOT / path
        if not f.is_file() or f.is_symlink() or any(c.isspace() for c in path):
            raise SystemExit(f"Invalid runtime path: {path}")
        data = f.read_bytes()
        blob = git("hash-object", "--no-filters", "--", path).decode().strip()
        if blob != git("rev-parse", f"HEAD:{path}").decode().strip():
            raise SystemExit(f"Uncommitted runtime file: {path}")
        lines.extend([f"UPD {timestamp} {len(data)} {path}",
                      f"# git-blob {blob} {path}"])
    return ("\n".join(lines) + "\n").encode("ascii")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    expected = generate()
    if args.check:
        if not MANIFEST.exists() or MANIFEST.read_bytes() != expected:
            raise SystemExit("Stale controls_semanticlayer.txt")
        print("Controls manifest matches committed runtime files")
    else:
        MANIFEST.write_bytes(expected)


if __name__ == "__main__":
    main()

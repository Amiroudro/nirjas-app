#!/usr/bin/env python3
"""Fetch the bundled-editions snapshot into assets/editions/.

The edition bundle (data-*.json + bn-*.json + index.json, ~25 MB) is
NOT stored in the nirjas-app repo: the live truth is the
Amiroudro/nirjas-editions repo, published at
https://amiroudro.github.io/nirjas-editions/editions/index.json
A clean checkout runs this once (and again to refresh the bundle
before a release build):

    python3 tools/fetch_bundle.py            # latest published bundle
    python3 tools/fetch_bundle.py --check    # verify local bundle only

Every file is downloaded over HTTPS from that one base URL. Where
index.json carries a sha256 / bn_sha256 (2026-12-20 onwards) the
download is verified against it and a mismatch aborts without
writing that file. Older editions have no hash in the index; they
are checked to be valid JSON with the expected edition_date.
Nothing is deleted: files for editions no longer in the index are
reported, not removed.
"""

import argparse
import hashlib
import json
import sys
import urllib.request
from pathlib import Path

BASE_URL = "https://amiroudro.github.io/nirjas-editions/editions/"
APP_ROOT = Path(__file__).resolve().parent.parent
DEST = APP_ROOT / "assets" / "editions"


def fetch(name: str) -> bytes:
    req = urllib.request.Request(BASE_URL + name,
                                 headers={"User-Agent": "nirjas-fetch-bundle"})
    with urllib.request.urlopen(req, timeout=60) as resp:
        return resp.read()


def verify(name: str, data: bytes, expected_sha: str | None,
           edition_date: str | None) -> str | None:
    """Return an error string, or None when the bytes are acceptable."""
    if expected_sha:
        got = hashlib.sha256(data).hexdigest()
        if got != expected_sha:
            return f"{name}: sha256 mismatch (index {expected_sha}, got {got})"
        return None
    try:
        doc = json.loads(data.decode("utf-8"))
    except Exception as exc:  # noqa: BLE001 - report and abort
        return f"{name}: not valid JSON ({exc})"
    if edition_date and doc.get("edition_date") not in (None, edition_date):
        return f"{name}: edition_date {doc.get('edition_date')} != {edition_date}"
    return None


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--check", action="store_true",
                    help="verify the local bundle against its index.json; "
                         "download nothing")
    args = ap.parse_args()

    if args.check:
        index_path = DEST / "index.json"
        if not index_path.is_file():
            print(f"FAIL no bundle at {DEST} — run without --check first.")
            return 1
        index = json.loads(index_path.read_text(encoding="utf-8"))
    else:
        raw = fetch("index.json")
        index = json.loads(raw.decode("utf-8"))
        DEST.mkdir(parents=True, exist_ok=True)
        (DEST / "index.json").write_bytes(raw)

    editions = index["editions"]
    wanted = set()
    failures = []
    for entry in editions:
        date = entry["edition_date"]
        for name, sha_key in ((entry["file"], "sha256"),
                              (f"bn-{date}.json", "bn_sha256")):
            wanted.add(name)
            path = DEST / name
            if args.check:
                if not path.is_file():
                    failures.append(f"{name}: missing")
                    continue
                data = path.read_bytes()
            else:
                data = fetch(name)
            err = verify(name, data, entry.get(sha_key), date)
            if err:
                failures.append(err)
                continue
            if not args.check:
                path.write_bytes(data)

    extra = sorted(p.name for p in DEST.glob("*.json")
                   if p.name not in wanted and p.name != "index.json")
    print(f"editions in index: {len(editions)} "
          f"({editions[0]['edition_date']} .. {editions[-1]['edition_date']})")
    if extra:
        print(f"note: {len(extra)} local file(s) not in index, left in "
              f"place: {', '.join(extra)}")
    if failures:
        for f in failures:
            print("FAIL", f)
        return 1
    print("OK bundle", "verified" if args.check else "fetched",
          f"at {DEST}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env python3
"""Fetch card images for the legacy pool onto the player's own machine.

The pictures are Konami's artwork, served by YGOPRODeck. They are not ours to
redistribute, so they are never committed, never bundled, and never fetched by
CI: this script is run once, by the person playing, and the files land in that
person's user data folder. The project rule is the same one the roadmap states:
no ripped art in Git or in a release.

What it fetches
---------------
By default the printed card, which is the whole card face: border, name, art,
type line, level and ATK/DEF, exactly as printed. CardFace draws that image as
the card and draws nothing over it.

    <user data>/cardart/full/<passcode>.jpg

With --kind art it fetches the cropped picture alone, which the fallback card
drawn in code uses for its art window when the printed card is missing:

    <user data>/cardart/<passcode>.jpg

The user data folder is ~/.local/share/godot/app_userdata/Over the Nexus -
Modern Remake/ on Linux, %APPDATA%/Godot/app_userdata/Over the Nexus - Modern
Remake/ on Windows, and ~/Library/Application Support/Godot/app_userdata/Over the
Nexus - Modern Remake/ on macOS. CardFace looks there first, then in a cardart/
folder beside the executable, so an exported build finds them too.

The two kinds live in different folders, so re-running this script picks up the
printed cards without a flag and without wiping the cropped set: nothing already
on disk is downloaded twice.

Terms of the source
-------------------
YGOPRODeck's API guide says: download and store the images yourself, do not
hotlink, do not pull at high volume, and do not scrape their deck lists. This
script requests one image at a time, sleeps between requests, skips anything
already on disk, and only touches the image endpoint.

Usage
-----
    python3 tools/fetch_card_art.py                 # printed cards, every card in the pool
    python3 tools/fetch_card_art.py --limit 40      # just the first 40
    python3 tools/fetch_card_art.py --ids 27551,89631139
    python3 tools/fetch_card_art.py --kind both     # printed cards and cropped art
    python3 tools/fetch_card_art.py --dir /some/dir # write somewhere else
"""

import argparse
import json
import os
import sys
import time
import urllib.request

# The printed card carries its own border, name, art, type line, level and
# ATK/DEF: it is the whole face, and the card draws it as it is.
FULL_URL = "https://images.ygoprodeck.com/images/cards/%d.jpg"
# The cropped picture alone, for the fallback card's art window.
ART_URL = "https://images.ygoprodeck.com/images/cards_cropped/%d.jpg"
POOL = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                    "data", "legacy", "card_pool.json")
PROJECT = "Over the Nexus - Modern Remake"
SLEEP = 0.15  # well under the 20 requests per second the API asks for


def user_data_dir() -> str:
    if sys.platform.startswith("win"):
        base = os.environ.get("APPDATA", os.path.expanduser("~"))
        return os.path.join(base, "Godot", "app_userdata", PROJECT)
    if sys.platform == "darwin":
        return os.path.join(os.path.expanduser("~"), "Library", "Application Support",
                            "Godot", "app_userdata", PROJECT)
    base = os.environ.get("XDG_DATA_HOME", os.path.join(os.path.expanduser("~"), ".local", "share"))
    return os.path.join(base, "godot", "app_userdata", PROJECT)


def pool_ids() -> list:
    with open(POOL, encoding="utf-8") as handle:
        return [int(entry["id"]) for entry in json.load(handle)]


def fetch(card_id: int, directory: str, url_template: str) -> str:
    target = os.path.join(directory, "%d.jpg" % card_id)
    if os.path.exists(target) and os.path.getsize(target) > 1024:
        return "have"
    request = urllib.request.Request(url_template % card_id,
                                     headers={"User-Agent": "over-the-nexus-local-card-art"})
    try:
        with urllib.request.urlopen(request, timeout=20) as response:
            data = response.read()
    except Exception as error:  # noqa: BLE001 - the reason matters more than the type
        return "failed: %s" % error
    if len(data) < 1024:
        return "failed: response too small"
    with open(target, "wb") as handle:
        handle.write(data)
    return "fetched"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--dir", default=None,
                        help="write here instead of the user data folder "
                             "(the printed cards go in a full/ subfolder)")
    parser.add_argument("--kind", default="full", choices=["full", "art", "both"],
                        help="printed cards (default), cropped art, or both")
    parser.add_argument("--limit", type=int, default=0, help="stop after this many cards")
    parser.add_argument("--ids", default="", help="comma separated passcodes instead of the pool")
    args = parser.parse_args()

    root = args.dir or os.path.join(user_data_dir(), "cardart")
    jobs = []
    if args.kind in ("full", "both"):
        jobs.append(("printed cards", os.path.join(root, "full"), FULL_URL))
    if args.kind in ("art", "both"):
        jobs.append(("cropped art", root, ART_URL))
    for _, directory, _url in jobs:
        os.makedirs(directory, exist_ok=True)

    ids = [int(part) for part in args.ids.split(",") if part.strip()] if args.ids else pool_ids()
    if args.limit:
        ids = ids[:args.limit]

    failed_total = 0
    for label, directory, url_template in jobs:
        print("%s -> %s" % (label, directory))
        print("%d cards to consider" % len(ids))
        counts = {"fetched": 0, "have": 0, "failed": 0}
        for index, card_id in enumerate(ids, 1):
            result = fetch(card_id, directory, url_template)
            counts["fetched" if result == "fetched" else "have" if result == "have" else "failed"] += 1
            if result.startswith("failed"):
                print("  %d: %s" % (card_id, result))
            if result == "fetched":
                time.sleep(SLEEP)
            if index % 100 == 0:
                print("  %d/%d: fetched %d, already had %d, failed %d"
                      % (index, len(ids), counts["fetched"], counts["have"], counts["failed"]))
        print("done: fetched %d, already had %d, failed %d"
              % (counts["fetched"], counts["have"], counts["failed"]))
        failed_total += counts["failed"]
    return 0 if failed_total == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())

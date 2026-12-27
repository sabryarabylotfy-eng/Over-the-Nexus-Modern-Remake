#!/usr/bin/env python3
"""Convert a BabelCDB cards.cdb into the flat table the bridge's test reads.

Format: b"OCGD", uint32 count, then count records of 50 bytes little endian:
  code u32, alias u32, type u32, level u32 (low 8 bits), attribute u32,
  race u64, atk i32, def i32, lscale u32, rscale u32, link u32, setcode u16

This exists so a test can run without SQLite at run time. The game itself
should not use this file: it feeds the bridge through the card lookup callback
from its own catalog.

  cards_bin.py --cdb cards.cdb --out cards.bin
"""
import argparse
import sqlite3
import struct

RECORD = "<IIIIIQiiIIIH"
RECORD_SIZE = struct.calcsize(RECORD)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cdb", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()

    db = sqlite3.connect(args.cdb)
    cur = db.cursor()
    cur.execute("select id, alias, setcode, type, atk, def, level, race, attribute "
                "from datas order by id")
    rows = cur.fetchall()

    with open(args.out, "wb") as f:
        f.write(b"OCGD")
        f.write(struct.pack("<I", len(rows)))
        for code, alias, setcode, ctype, atk, dfn, lvl, race, attr in rows:
            lvl = lvl or 0
            f.write(struct.pack(
                RECORD,
                code or 0, alias or 0, ctype or 0, lvl & 0xFF, attr or 0,
                race or 0, atk or 0, dfn or 0,
                (lvl >> 24) & 0xFF, (lvl >> 16) & 0xFF, 0,
                (setcode or 0) & 0xFFFF))
    print("%d cards, %d bytes each, %d bytes written" % (len(rows), RECORD_SIZE, 8 + len(rows) * RECORD_SIZE))


if __name__ == "__main__":
    main()

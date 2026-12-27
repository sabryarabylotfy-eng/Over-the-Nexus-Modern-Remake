# Open decisions on the legacy card pool

## Compatibility status update (2026-12-27)

The separate modern engine data has now been checked against the entire legacy
manifest: all 4,058 passcodes resolve in the pinned BabelCDB export, and all
3,827 entries marked as scripted have a corresponding file in the pinned
CardScripts revision; 231 entries are the legacy no-script Normal Monsters.
This closes the question of whether the modern database/scripts contain the
legacy passcodes/files. It does **not** resolve the three source-data questions
below (zero slots, alias identity, and original ROM CID conversion), nor does
file presence prove every effect has been exercised in a duel.

Read at legacy commit `626f1587dc81e4d8e3e035c576cb94c56b7fa1fc` (main of `sabryarabylotfy-eng/over-the-nexus-remake`). Three questions cannot be answered from the legacy repository. Each is written here as a decision for the owner or the team, with what is unknown, why it is unknown, and what the manifest does until it is settled. The manifest does not settle any of them.

## 1. The 761 zero slots in the deck lists

**What it is.** `app/public/decks.json` holds 305 decks. Across them, 761 of the 14,719 list entries are the value `0`: 711 inside `main` and 50 inside `side`, none in `extra`. `0` is not a card: it has no row in `cards.cdb`, no entry in `cards.json` and no image. It reads as an unfilled slot in a fixed-size list rather than padding at the end, because in 80 of the 84 affected decks the zeros form one contiguous run inside `main` (for example `rpg002_0_rd` holds ids in slots 0-21, zeros in 22-32, ids in 33-39), and in four they are scattered (`rpg007_8_mukuro_rd`, `rpg071_7_misaki_rd`, `rpg119_8_rdroid_rd`, `wrd025_kenkakuju`). 84 decks are affected, and their real `main` size falls between 25 and 40.

**What cannot be determined, and why.** Whether those 84 decks are genuinely short decks in the original game, or the `.ydc` to JSON decode dropped card ids. The `.ydc` files themselves and the conversion tables are not in the repository; only the converted `decks.json` is. There are no raw bytes to compare against. `docs/deck.md` states that every one of the 305 decks converts "with no gaps: all card numbers resolve" and that a game deck loads "as 40/4/15". Both statements are true only if `0` is read as an empty slot, and the document does not say that, so it cannot be used to decide the question either way.

**What the manifest does meanwhile.** `legacy-decks.json` keeps every `0` in place, in the same array and position it has in `decks.json`. Nothing is dropped, shifted or resolved. A test can assert 14,719 entries, 13,958 real copies, 2,033 distinct ids and 761 zero slots, and each side of this decision is still expressible from the same file.

**Decision needed.** Does the remake treat `0` as an empty slot, so 84 decks really do have fewer than 40 main cards, or as a decode defect that someone with the ROM must re-decode from the original `.ydc` files?

## 2. Passcode versus merged card identity

**What it is.** The pool has 4,058 passcodes but 4,057 distinct names. `Dark Magician` exists twice, as 36996508 and 46986414. Eight rows carry a non-zero `alias` (alternate prints): 295517 A Legendary Ocean, 13857930 Neo-Spacian Twinkle Moss, 27927359 Harpie Lady 2, 36996508 Dark Magician, 54415063 Harpie Lady 3, 78734254 Neo-Spacian Marine Dolphin, 80316585 Cyber Harpie Lady, 91932350 Harpie Lady 1. All eight alias targets are themselves in the pool. Merging aliases gives 4,050 card identities; keeping passcodes gives 4,058.

**What cannot be determined, and why.** Which key the remake's card catalog should use. The legacy code does not settle it either: the engine keeps the two Dark Magician passcodes as separate database rows, while the deck editor's legality check counts copies by name rather than by passcode (`app/public/deckeditor/rules.js`). Whether the two passcodes are two separate obtainable cards or one card printed twice is a question about the original game's own card list, which is not in this repository; `cards.cdb` is a curated database, not a ROM dump, so it cannot answer it.

**What the manifest does meanwhile.** `legacy-card-pool.json` holds all 4,058 passcodes as separate objects, sorted by passcode, with `alias` recorded per row exactly as `cards.cdb` has it and no merging, renaming or normalisation of any kind. A test can assert 4,058 ids and 4,057 distinct names, and an identity key can be layered on top later without touching the manifest.

**Decision needed.** Is the identity key the passcode (4,058, the three-copy rule applying per passcode) or the alias-merged card (4,050, the three-copy rule applying per identity)?

## 3. The ROM id conversion behind the deck lists

**What it is.** The original deck files are `.ydc` files that reference internal card CIDs, not passcodes. `docs/deck.md` records the conversion: a `u16` per CID at index `cid - 0xD48` in `bin2.pac/card_intid.bin`, bits 0-13 giving an internal id, then a `u32` passcode per internal id from `bin2.pac/card_pass.bin`. `decks.json` is the output of that conversion. Neither the `.ydc` files nor either table is in the repository; they live in the ROM.

**What cannot be determined, and why.** Whether the conversion was complete and correct for all 305 decks, and in particular whether any CID failed to map and produced a `0` rather than a passcode. That is the same `0` that decision 1 is about, seen from the other side, and it cannot be separated without the tables. For the same reason the "no gaps" claim in `docs/deck.md` cannot be verified here: the repository contains the result of the conversion, not its inputs or the tool that ran it. What can be verified, and was, is the other direction: every non-zero id in every deck resolves in `cards.cdb`, with no unresolved ids at all.

**What the manifest does meanwhile.** `legacy-decks.json` ships the converted passcode lists exactly as the legacy repository holds them. It does not re-derive anything from CIDs and does not claim to be a decode of the ROM files.

**Decision needed.** Is `decks.json` accepted as the deck source of truth for the remake, or must the decks be re-decoded from the ROM with `card_intid.bin` and `card_pass.bin` and a check that every CID resolves before the pool is treated as final?

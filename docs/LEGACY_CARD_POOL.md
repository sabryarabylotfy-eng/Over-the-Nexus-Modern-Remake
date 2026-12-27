# Legacy card pool manifest

The game's playable card pool, taken from the legacy build and committed here as
data so that the modern project can test against it without touching the legacy
repository.

**This is not the test fixture.** The 14,808-card BabelCDB database used by the
duel-engine proofs is a public test set. It is not this pool, and nothing in
this manifest was derived from it.

## What is committed

| File | What it is |
| --- | --- |
| `data/legacy/card_pool.json` | 4,058 objects, one per passcode, sorted by id: `id, name, type, atk, def, level, race, attribute, alias, has_script` |
| `data/legacy/decks.json` | 305 decks, keyed by original file stem, each with `main`, `extra`, `side` as integer arrays exactly as they appear in the source, empty slots included |
| `data/legacy/pool_facts.json` | Every number the test asserts, each with the command that produced it, plus the archive member paths and their sha256 values |
| `docs/LEGACY_CARD_POOL_UNRESOLVED.md` | The three decisions this manifest deliberately does not make |

Not committed, on purpose: card artwork, `cards.cdb` itself, the Lua scripts,
and anything from BabelCDB. The manifest is data and provenance, not a copy of
the legacy build.

## Where it came from

Legacy repository `sabryarabylotfy-eng/over-the-nexus-remake` at commit
`626f1587dc81e4d8e3e035c576cb94c56b7fa1fc`. The card database is not a plain
repository file; it ships inside the build archive:

- `app/data.tar.xz`, 3,947,876 bytes, sha256 `a7d4369efbe5d25a7f564fea241c4638848d1147bb247123b9fdbf5f676178e6`
  - `app/engine/cards.cdb`, 7,958,528 bytes, sha256 `28e6bd973d46586ce777bec18cefcd676d01ec0ac9eff0285cbd6f6b3f844bbc` - the authoritative pool
  - `app/data/cards.json`, 1,282,977 bytes, sha256 `545e9305b28067c533936c1e5f52a631bcfd552d6029fef61aa56adc682fcd67` - the front end's copy
- `app/public/decks.json` - all 305 decks

The card text and stats in that database were decoded from the owner's own ROM
copy; no generator for it exists in the legacy repository.

## Reproduce every number

```
git clone --depth 1 https://github.com/sabryarabylotfy-eng/over-the-nexus-remake otn && cd otn
mkdir -p /tmp/otn && tar -xJf app/data.tar.xz -C /tmp/otn
```

Then, with the database at `/tmp/otn/app/engine/cards.cdb` and the scripts at
`/tmp/otn/app/engine/CardScripts`, the counts are:

- 4,058 distinct ids: `sqlite3 /tmp/otn/app/engine/cards.cdb "select count(distinct id) from datas;"`
- 4,057 distinct names: `select count(distinct name) from texts;`
- 3,827 with a script: the number of pool ids that have `c<id>.lua` in
  `CardScripts/official` or `CardScripts/pre-errata`
- 305 decks: `jq '.decks | keys | length' app/public/decks.json`

`data/legacy/pool_facts.json` holds all ten numbers, each beside its exact
command.

## What the test asserts

`tests/legacy_card_pool_test.gd` runs headless and checks, from the committed
files alone:

- the pool is 4,058 ids and 4,057 distinct names
- 3,827 have a script and 231 do not
- there are 305 decks, 14,719 entries, 13,958 real copies, 761 empty slots
- 2,033 distinct ids are used by decks and 2,025 pool ids are used by none
- every non-zero deck id resolves in the manifest
- the three open decisions are still recorded as open

```
godot --headless --path . --script tests/legacy_card_pool_test.gd
```

## Why the pool is 4,058 and not more

That is what this build ships and serves. The original ROM is not in the
repository, so there is no independent second source for a larger number. If a
later check shows the ROM holds more, this manifest is wrong and should be
corrected against evidence, not extended by guesswork.

## What is deliberately unresolved

Read `docs/LEGACY_CARD_POOL_UNRESOLVED.md`. In short: 761 empty slots in 84
decks that may be unfilled slots or lost ids, one card with two passcodes, and a
ROM id numbering that cannot be converted here because the conversion tables are
not in the repository. Passcodes are the key throughout, because that is what
the build actually uses.

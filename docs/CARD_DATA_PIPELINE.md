# Offline card data pipeline

## Initial content slice

The first curated identity manifest is `data/cards/yusei_starter_pool.json`. It lists ten real card passcodes associated with Yusei/Synchron-era play. Every ID/name pair is checked against `data/legacy/card_pool.json`. The dedicated card-data workflow downloads the pinned BabelCDB and CardScripts revisions, verifies the CDB Git blob SHA, converts the CDB to the bridge's card table, and checks every starter passcode, Lua script path, and Lua script Git blob SHA.

- Main Deck candidates: Junk Synchron, Speed Warrior, Nitro Synchron, Quillbolt Hedgehog, Tuningware, Turbo Booster.
- Extra Deck candidates: Junk Warrior, Nitro Warrior, Turbo Warrior, Stardust Dragon.

This is a **starter pool**, not a complete reconstruction of the Over the Nexus card list or a playable deck. The manifest is an index of identities and intended zones only. It does not supply card text, stats, rulings, images, or executable effects.

## Source of truth at runtime

The pinned Project Ignis BabelCDB is the engine's card-data source and the matching CardScripts revision supplies Lua behavior. CI has verified all 4,058 legacy passcodes against BabelCDB and found all 3,827 expected legacy Lua script files in the pinned CardScripts revision. The native core/GDExtension has also passed a deterministic duel proof against these pins. These results establish data/file compatibility and a working engine path, but not exhaustive effect correctness for every legacy card.

- Database project: https://github.com/ProjectIgnis/BabelCDB
- Script project: https://github.com/ProjectIgnis/CardScripts
- Engine project: https://github.com/edo9300/ygopro-core
- Scripting API guide: https://projectignis.github.io/scrapi-book/getting-started/setup.html

A card is not considered integrated merely because its ID or name appears in the manifest. Acceptance requires:
1. The passcode resolves in the local CDB.
2. The returned metadata is consistent with the manifest identity.
3. Its matching Lua script is present when required.
4. The script loads through the actual engine script reader.
5. A reproducible duel exercises at least one real effect/activation/chain path.
6. The UI reads card state and legal actions from the engine, rather than simulating a successful action itself.

## Godot loader

`scripts/card_catalog.gd` validates and loads the small manifest for presentation and test discovery. It intentionally does not parse CDB files or emulate card rules. The native engine/data adapter remains responsible for card metadata, effects, and legal actions.

## Artwork and rights

No card artwork is bundled in this initial slice. Card images must be supplied through a separately reviewed, approved local asset source. Record the source, permission/license scope, and any attribution/notice requirements before adding binary assets. Repository privacy does not itself grant rights to copyrighted images, scripts, sound, or game data.

Project Ignis CardScripts is distributed under AGPL-3.0-or-later; retain its notices and comply with the license if code is copied or distributed. Review the exact license/provenance for every database and other dependency independently. The game itself is not affiliated with or endorsed by Konami or Shueisha.

## Current limitations

- The full 4,058-passcode legacy pool resolves in pinned BabelCDB, and all 3,827 entries marked as scripted have a matching official/pre-errata Lua file. The 231 entries without scripts are the legacy Normal Monsters. Individual card effects have not all been exercised in automated duels; the ten-card starter manifest is still only a presentation subset.
- No CDB or Lua script payloads are vendored by this change.
- No card images are included.
- The native GDExtension has a Linux x86_64 build/load and real-duel proof, but it is not yet connected to this player-facing Godot duel UI and Windows extension support is not claimed.
- The existing duel scene remains a presentation prototype; selecting a manifest entry is not a rules-engine summon.

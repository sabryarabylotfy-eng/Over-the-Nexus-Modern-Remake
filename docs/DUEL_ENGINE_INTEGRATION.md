# Offline duel engine integration

## Decision

Use the **Project Ignis fork of `ygopro-core` (ocgcore)** as the leading engine candidate, not the EDOPro desktop client. EDOPro is a client application; its repository explicitly says the actual rules engine is its own ocgcore fork and that the fork is incompatible with other ocgcore variants.

Upstream:
- Engine: https://github.com/edo9300/ygopro-core
- EDOPro client (reference only): https://github.com/edo9300/edopro
- Canonical scripts: https://github.com/ProjectIgnis/CardScripts
- Card database project: https://github.com/ProjectIgnis/BabelCDB

Pin exact commit hashes for the core, scripts, and database before implementation. Validated CI pins recorded on 2026-12-27:
- ocgcore (`edo9300/ygopro-core`): `e09e644dc833a73aec384355e7d2bc9187c4d329`
- CardScripts: `247f3ba97eb1e163a64d8cb7c45262254b7db6a2`
- BabelCDB: `9dca79decba18fb0cdd1fa036867945b6a5c915e`
- godot-cpp: `27d9dd23c83871e0619fca5dc2cddfbfd69e926a`

The pinned set has passed a Linux x86_64 native build, GDExtension load, wrapper validation, and a deterministic in-Godot duel. The full legacy card pool also resolves against the pinned BabelCDB (4,058/4,058), and every legacy card marked as scripted has a corresponding file in the pinned CardScripts revision (3,827/3,827). These are data/file compatibility checks, not exhaustive effect-coverage tests.

## Target architecture

```text
Godot 4.8 game
  Duel UI / card art / animations / Ace summon presentation
                  |
          DuelController (GDScript)
                  |
        DuelCore GDExtension (C++)
                  |
       Project Ignis ocgcore C API
          |                 |
   card data reader    Lua script reader
          |                 |
    local card DB      local card scripts
```

- Godot owns presentation, input, campaign state, save files, and local opponent orchestration.
- ocgcore owns official-style duel state, legal actions, card effects, chains, phases, combat calculations, and duel result.
- A C++ GDExtension wrapper owns the native duel handle and exposes safe Godot methods/signals. Do not call the core directly from GDScript.
- The wrapper copies message/query buffers immediately; the core documents that later calls invalidate returned internal buffers.
- Convert core messages into typed events for Godot. UI must never invent a successful summon, attack, or effect independently of core state.
- Keep all databases, scripts, and runtime files local so no network is required during play.

## C API lifecycle to wrap

1. Query the engine API version.
2. Create a duel with fully initialized options and data/script reader callbacks.
3. Register cards for both players.
4. Start the duel.
5. Repeatedly process until the core reports END, AWAITING, or CONTINUE.
6. Copy and decode each message buffer before another core call.
7. Send the selected response bytes back to the engine.
8. Query zones/field state for UI refresh.
9. Destroy the duel handle on exit/restart.

The upstream C API documents `OCG_CreateDuel`, `OCG_DuelNewCard`, `OCG_StartDuel`, `OCG_DuelProcess`, `OCG_DuelGetMessage`, `OCG_DuelSetResponse`, `OCG_LoadScript`, and state-query functions.

## Offline opponent

ocgcore is a rules engine, not by itself a complete campaign opponent. The first offline opponent should be a deterministic local decision layer that reads legal choices from the engine and selects responses. Improve it in stages:
- valid-response baseline;
- phase-aware summon/set/activate decisions;
- battle and chain decisions;
- deck/personality profiles per NPC.

No network service or online duel server is part of the target.

## Compatibility and content

- Use the Project Ignis core together with scripts/data intended for that exact fork. Do not mix random YGOPro forks.
- Legacy YDK files are deck lists, not complete card databases or effect scripts.
- Legacy card images are presentation assets only; they do not define rules.
- Build an adapter for the historical card pool and anime/game-exclusive cards. Where an old card is absent from the chosen database, add a separately tested local compatibility script/data entry.
- The existing four-card duel prototype is presentation-only and must remain clearly labelled as such until real core state drives it.

## Implementation status and remaining gates

Completed:
1. Pin and audit the native core, CardScripts, BabelCDB, and godot-cpp revisions and retain license/provenance notes.
2. Build the core, C bridge, and GDExtension as Linux x86_64 shared libraries in CI.
3. Load the GDExtension in Godot 4.8 and validate the wrapper.
4. Create and destroy duels headlessly using local card/script callbacks.
5. Run a deterministic real duel in the Godot GDExtension proof; it reports 1,114 messages, 12 activations, 13 summons, 13 attacks, four script-miss lookups, and `WIN player=0 reason=1`. The native-bridge workflow additionally runs three deterministic seeds (11, 22, 33); all three finish with a winner (player 0, player 1, player 0), with 1,122–1,318 messages and 10–13 activations per run. The proof decks include Dark Magician and Blue-Eyes White Dragon, both no-script Normal Monsters in the legacy pool; these lookups are not missing effect files. Full-pool verification separately confirms zero missing files for all 3,827 scripted legacy cards.

Remaining:
1. Build and test the native core/bridge/GDExtension for Windows x86_64, the first PC target. Linux proof does not imply Windows compatibility.
2. Add a local setup/build pipeline that places the pinned CDB export and CardScripts under ignored local data paths; do not commit the CDB or Lua payloads.
3. Add a Godot `DuelController` that drives the existing player-facing duel UI from native engine prompts, responses, messages, field state, and legal actions.
4. Replace the presentation-only summon/phase simulation with actual engine-driven actions.
5. Exercise legacy deck imports, real card effects/chains, and deterministic offline opponent responses.
6. Integrate the real duel into the Crash Town quest loop and prove win/loss → return → save/reload.

## Licensing note

The upstream core is AGPL-3.0-or-later. The user's personal, non-distributed goal reduces the need to prepare a public release, but it does not change the upstream license or the rights attached to card artwork, scripts, and databases. Keep third-party notices and provenance with any locally used components. Do not copy the entire EDOPro client when only the core is needed.

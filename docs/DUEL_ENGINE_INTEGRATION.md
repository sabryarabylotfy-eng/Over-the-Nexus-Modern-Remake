# Offline duel engine integration

## Decision

Use the **Project Ignis fork of `ygopro-core` (ocgcore)** as the leading engine candidate, not the EDOPro desktop client. EDOPro is a client application; its repository explicitly says the actual rules engine is its own ocgcore fork and that the fork is incompatible with other ocgcore variants.

Upstream:
- Engine: https://github.com/edo9300/ygopro-core
- EDOPro client (reference only): https://github.com/edo9300/edopro
- Canonical scripts: https://github.com/ProjectIgnis/CardScripts
- Card database project: https://github.com/ProjectIgnis/BabelCDB

Pin exact commit hashes for the core, scripts, and database before implementation. A first candidate snapshot was recorded on 2026-12-27 (not yet compiled or compatibility-validated):
- ocgcore: `e7f3e9b461c09c1aca63a291883bb33ac21d6f58`
- CardScripts: `247f3ba97eb1e163a64d8cb7c45262254b7db6a2`
- BabelCDB: `9dca79decba18fb0cdd1fa036867945b6a5c915e`

Do not treat these moving-branch snapshots as a proven compatible release. Before implementation, check the core API version, card-script syntax/API expectations, database schema, and build/test the three together. Keep the hashes fixed once that validation passes.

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

## Implementation gates

1. Pin and audit core/submodule versions and license notices.
2. Build the core as a Windows x86_64 shared library in CI.
3. Create a minimal GDExtension that loads the library and reports API version.
4. Create/destroy a duel headlessly with local data/script callbacks.
5. Run a deterministic test duel and decode at least draw, phase, summon, and LP messages.
6. Drive the Godot duel UI from core events.
7. Add local AI and campaign challenge integration.

## Licensing note

The upstream core is AGPL-3.0-or-later. The user's personal, non-distributed goal reduces the need to prepare a public release, but it does not change the upstream license or the rights attached to card artwork, scripts, and databases. Keep third-party notices and provenance with any locally used components. Do not copy the entire EDOPro client when only the core is needed.

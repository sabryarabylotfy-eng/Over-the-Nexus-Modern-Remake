# Project Direction

## Product vision
Build a personal, offline, PC-first modern fan remake inspired by *Yu-Gi-Oh! 5D's: Over the Nexus*. The original adventure and story remain the spine. Modernize exploration, presentation, interface, accessibility, and usability without losing the identity of the source experience. This is a private enjoyment/development project, not a commercial release commitment; the GitHub repository is public, but copyrighted game assets are not thereby licensed for redistribution.

## Experience pillars
1. **Adventure first:** modern third-person exploration, recognizable locations, NPCs, dialogue, quests, story progression, and meaningful travel between areas.
2. **Faithful story with controlled expansion:** implement required original story progression first. Clearly label expanded-canon and optional content; it must not contradict the original path or block required progression.
3. **Hybrid card duels:** use the authentic OCG rules engine for real rules, prompts, responses, effects, chains, battle, LP, and win/loss; present it through a modern readable card-first interface.
4. **Card identity:** monsters remain represented by cards, not 3D monster models.
5. **Signature moments:** important characters' Ace monsters may receive bespoke 2D/card-art-led summon cinematics. Ordinary summons use shorter, restrained effects that never obscure decisions.
6. **Offline ownership:** gameplay, card/deck data, saves, and opponent decisions run locally. No network connection is required at runtime.
7. **Original/licensed presentation:** use original or properly licensed art, audio, animation, and UI assets; keep provenance records.

## Platform and technical direction
- Engine: Godot 4.8.
- First player target: PC, with Windows x86_64 support required before calling the target build complete.
- Single-player/offline experience; no online client or multiplayer scope.
- The native OCG core is the rules engine, not the opponent AI. AI decision-making is a separate local system.
- Keep exploration and duel presentation in Godot; bridge to native OCG through a strict per-seat API.
- Engine seat 0 always belongs to the human player; engine seat 1 always belongs to the AI/opponent. Coin toss selects only who starts.
- The old `over-the-nexus-remake` repository is read-only source and must never be modified.

## First vertical slice and phase-one finish line
The existing Crash Town exploration prototype is not yet the full first mission. Phase 1 is complete only when this loop works in the actual game:
1. Player accepts the Crash Town NPC quest.
2. The quest starts a real OCG duel using the safe seat API.
3. Player-facing UI presents actual engine prompts and accepts validated responses.
4. The duel reaches a real win or loss outcome.
5. The player returns to the world and sees the correct quest outcome/progression.
6. Save/reload preserves the resulting state and recovery behavior.

A C harness, a Godot extension smoke test, a duel presentation prototype, or a Windows demo export alone does not satisfy this end-to-end criterion.

## Current implementation order
1. Finish Issue #83 / PR #100: strict per-seat audience boundary and safe prompt/response lifecycle.
2. Connect that safe boundary to the production Godot duel session/controller.
3. Integrate the real duel into the Crash Town NPC/quest loop and test win/loss/return/save/reload.
4. Complete Windows x86_64 native extension packaging and exported-game runtime proof.
5. Expand card/deck UI, offline AI, content, and world presentation in small validated increments.

## Presentation rules
- Card art is the primary representation of monsters.
- No 3D monster models.
- Ace monsters may receive bespoke summon cut-ins and cinematic sequences.
- Generic summons and effects remain short and readable.
- Effects must not obscure prompts, legal choices, or field state.

## Asset provenance
Use original or properly licensed assets only. Do not add ripped card art, game textures/audio/video, CDB binaries, Lua payloads, or other prohibited game-derived binaries to this public repository, CI artifacts, or releases. Record source and license for every imported asset.

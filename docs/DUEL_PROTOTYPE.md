# Duel Presentation Prototype

## Purpose
This isolated scene is a card-first presentation sandbox. It reads a curated set of real card identities from `data/cards/yusei_starter_pool.json` through `scripts/card_catalog.gd`.

## Open it
1. Open the project in Godot 4.8.
2. Open `scenes/duel/duel_prototype.tscn`.
3. Press F6 (Run Current Scene).

## Included
- Ten card identities (six Main Deck candidates, four Extra Deck candidates).
- Card passcodes in the selection UI.
- Player/rival Life Point readouts.
- Draw, Standby, Main 1, Battle, Main 2, and End phase navigation.
- Presentation-only summon slot and Stardust Dragon Ace presentation placeholder.
- Turn counter advances after each six-phase cycle; PR #103 merged 2026-12-29. Pally verified Turns 1–5 graphically at 1280×720 and 640×360 on the exact PR head.
- Return-to-Crash-Town navigation.

## Not implemented
- Real OCG duel creation or live engine state.
- Real deck/hand/grave/Extra Deck rules, summon legality, Synchro materials, effects/chains, combat damage, LP changes from rules, win/loss.
- Full CDB card text/stats, full art, or offline opponent AI.
- A selected card or demo summon in this sandbox is not an engine action.

This scene remains presentation-only. Real gameplay must be driven by the OCG controller and safe per-seat API; do not connect fake button outcomes to quest progression.

## Validation
- `tests/card_catalog_smoke.gd`: manifest parsing, passcode uniqueness, Main/Extra split, selection/presentation.
- `tests/duel_prototype_smoke.gd`: phase/turn presentation.
- Run: `godot --headless --path . --script res://tests/duel_prototype_smoke.gd`.
- Pally exact-head graphical QA for PR #103: PASS, Godot 4.8, 1280×720 and 640×360, 25/25 checks each, Turns 1–5.

## Next checks
- Safe seat controller integrated into the main game project.
- Source-derived decoder/encoder for each prompt family actually exercised.
- UI driven exclusively by sanitized engine state and legal actions.
- New graphical reviews at 1280×720 and a smaller window.

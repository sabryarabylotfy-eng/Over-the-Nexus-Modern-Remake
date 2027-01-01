# Development plan and project vision

> **Superseded (2027-01-01).** This is the original planning document, kept as a record of intent, not a statement of current state. Its "small Godot greybox prototype" framing and its Milestone 0-5 ordering have both been overtaken: most of the milestones below have landed, and the Crash Town loop this plan pointed at is done while Phase 1 itself stays open, awaiting the owner's judgement that the town matches the original. `docs/ROADMAP.md` is the phase plan; `docs/PROJECT_PROGRESS_DASHBOARD.md` is the verified baseline and `docs/PROJECT_HANDOFF.md` is the current snapshot. Where this file and those disagree, they are right and this one is history. Its claims were last read against main `77b0edfa30b401e9c0e8ea32b39a1f17d3cc727f` on 2027-01-01; anything merged after that commit is not covered, and the superseded framing above still applies to whatever it says.

## Product vision
Create an independent, modern PC fan remake inspired by Yu-Gi-Oh! 5D's: Over the Nexus. Preserve the identity of the original adventure and card duels while modernizing exploration, presentation, interface, and usability.

This is a long-term project. The repository currently contains a small Godot greybox prototype, not a complete game. A reliable schedule can only be set after the first playable slice and duel-engine strategy are validated.

## Pillars
1. **Adventure first:** explorable 3D locations, third-person movement, NPCs, dialogue, and story progression.
2. **Card-first duels:** monsters are represented by card art, not 3D monster models.
3. **Signature moments:** key characters' Ace monsters receive special 2D/card-art-led summon cinematics.
4. **Readable systems:** clear menus, duel UI, controls, and feedback.
5. **Respectful provenance:** use original or properly licensed assets; fan-project status does not automatically grant redistribution rights.

## Milestone roadmap

### Milestone 0 — Project foundation
- Godot 4 project and repository structure.
- Basic third-person controller and camera.
- Greybox Crash Town environment.
- One interactable NPC and first dialogue UI.

### Milestone 1 — Playable exploration slice
- Improve player movement, collision, camera follow, and camera obstruction.
- Build a coherent Crash Town blockout with a road, landmarks, and boundaries.
- Add reusable NPC interaction and multi-line dialogue.
- Add a simple objective and transition trigger.
- Add pause menu and basic settings.

### Milestone 2 — Duel presentation prototype
- Define the boundary between adventure and duel scenes.
- Build a modern duel board UI using placeholder card frames.
- Implement turn/phase presentation and a small scripted demonstration.
- Add a card-art-first summon sequence, with a stronger treatment for an Ace monster.

### Milestone 3 — Game systems and content pipeline
- Decide whether the duel rules engine can be independently reused, rewritten, or integrated through a clean adapter after a code/license audit.
- Create data formats for cards, characters, dialogue, and locations.
- Add save/load and progression foundations.
- Establish asset import, naming, licensing, and versioning rules.

### Milestone 4 — Content production
- Create or obtain permitted character/environment assets.
- Build locations and story content in small testable batches.
- Add animation, audio, accessibility, and localization.
- Expand duel cards and presentation only as the systems stabilize.

### Milestone 5 — Quality and release preparation
- Automated checks and repeatable test scenes.
- Performance and input testing.
- Windows packaging and clean-machine verification.
- Credits, notices, and rights review before any public distribution.

## First playable-slice acceptance criteria
- The player can move around a bounded Crash Town blockout without falling through the world.
- The camera follows smoothly and remains usable near walls.
- The player can approach an NPC, see an interaction prompt, open dialogue, advance lines, and close it.
- A simple objective can be completed and visibly acknowledged.
- The project opens and runs in the agreed Godot 4 version without parse errors.

## Current scope and expectations
- Current state: early greybox. Placeholder shapes and basic scripts only.
- Next target: a reliable exploration slice, not a full remake.
- Schedule: no honest completion date until the duel-engine strategy, asset pipeline, and content scope are validated.
- Main risks: copyrighted game assets, scope size, duel-engine compatibility, and original art/animation workload.

## Non-negotiable boundaries
- Keep this repository separate from the legacy repository.
- Do not modify the legacy repository.
- Do not add ripped game assets or redistribute proprietary content without permission.
- Keep monsters as card art; do not introduce 3D monster models.

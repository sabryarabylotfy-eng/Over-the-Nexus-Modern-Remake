# Project direction

- Engine: Godot 4.
- This is a new, independent fan project. The legacy repository is not modified or used as a dependency.
- Exploration is a modern third-person 3D experience.
- Duel monsters remain represented by card art. No 3D monster models.
- Main-character Ace monsters may receive bespoke summon cinematics; ordinary summons use restrained effects.
- Build a playable vertical slice before expanding scope.

## Ordered implementation gates
1. Finish and merge the Deck Editor; connect the Duel Field to real sanitized OCG state and legal actions through the safe seat controller.
2. Only after both are complete, implement the fully offline opponent AI for seat 1. Seat 0 is always the human; coin toss only chooses who starts.
3. Only after the AI works, copy selected legacy card records/deck definitions into this new repository. Copy only; old repository stays read-only and is never modified. Keep CDB binaries, Lua payloads, ripped card art and protected assets out of the public repository.

## First vertical slice
1. Crash Town greybox.
2. Player movement, collision, and follow camera.
3. One NPC with interaction prompt.
4. Duel transition stub.
5. Card-art-first summon presentation test.

## Asset provenance
Starter files contain original placeholder geometry and code only. Do not add copyrighted game assets unless you have the rights to use and redistribute them. Track source and license for every imported asset.

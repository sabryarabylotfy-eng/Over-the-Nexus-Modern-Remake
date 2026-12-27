# Session status — 2026-12-27

## Repository and safety boundary
- Active repository: https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake
- Work only in this repository.
- The legacy `over-the-nexus-remake` repository is a read-only source. Copying selected files is allowed; modifying, deleting, renaming, or moving anything there is not allowed.
- The modern GitHub repository is public. Do not commit legacy card scans or other game-derived binary assets; use the ignored local folder `assets/local_legacy/` instead.

## Project direction
- Personal, offline fan remake inspired by Yu-Gi-Oh! 5D's: Over the Nexus; not intended for public distribution.
- Third-person 3D exploration, NPCs, dialogue, quests, story, and card-first duels.
- Duels use card artwork; do not create 3D monster models.
- Signature Ace summons may use distinct cinematic presentation.
- User/Pally has graphically opened the Crash Town and duel prototype in Godot 4.8 and reported successful local tests and a Normal Summon presentation. This is user-reported graphical verification.

## Existing foundation
- Godot 4 project skeleton and Crash Town greybox.
- Third-person placeholder player and follow camera.
- DialogueManager autoload, NPC interaction, and dialogue UI.
- QuestManager autoload and first objective: `find_the_garage`.
- Garage destination Area3D trigger and visible objective marker.
- Standalone card-first duel presentation prototype.

## Legacy asset inventory
- The read-only legacy repository currently contains 4,058 JPG files under `app/assets/cards/`.
- Also found `app/assets/cardback.png`, `app/decks/human.ydk`, `app/decks/ai.ydk`, and `app/public/decks.json`.
- No standalone `.cdb`, `.sqlite`, or `.db` card database was found in the legacy repository tree.
- Added a PowerShell copy-only import tool. It copies selected assets into `assets/local_legacy/`, skips existing destination files, and never writes to the legacy source. Run it locally; binary assets are intentionally not committed to the public modern repository.

## Duel engine decision
- Leading candidate: Project Ignis fork `edo9300/ygopro-core` (ocgcore), not the full EDOPro desktop client.
- EDOPro's README says its client is powered by its own ocgcore fork and is incompatible with other forks; use the matching core/scripts/database set.
- Core exposes a C API for duel lifecycle, process/message/response, script loading, and state queries. GDExtension C++ wrapper is the proposed Godot integration boundary.
- ocgcore is a rules engine, not a complete offline opponent. Add a local decision-making AI layer after core-driven legal choices work.
- Exact core/scripts/database commits are not pinned yet; no core source or binaries have been integrated yet.
- Existing duel prototype remains scripted presentation only until a real core drives it.

## CI and previous validation
- Godot 4.8 CI currently covers fresh import, 120-frame main-scene smoke test, exploration functional tests, duel presentation tests, and Windows export.
- CI Run #70 passed on commit `05ec208366b05ec18e56a4b18acdbbf24ba02450`, including Windows export and artifact upload.
- Pally additionally reports local Godot 4.8 import, headless tests, and graphical Normal Summon review succeeded.
- Headless CI is not a substitute for visual playtesting.

## Next actions
1. Run `tools/import_legacy_assets.ps1` on the user's Windows checkout to populate local-only card art and decks.
2. Pin compatible Project Ignis core, scripts, and card database revisions.
3. Build a minimal Windows x86_64 core + GDExtension API-version smoke test.
4. Create a local duel headlessly, then decode real engine messages before replacing the prototype.
5. Add offline opponent decision logic after the real core is driving the duel.

## Resume instruction
Continue only in the modern repository. Treat the legacy repository as read-only. Preserve all existing exploration work and keep private legacy assets out of the public Git history.

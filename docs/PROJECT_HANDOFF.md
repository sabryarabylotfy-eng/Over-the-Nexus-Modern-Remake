# Project handoff — Over the Nexus Modern Remake
Last updated: 2026-12-27

> Read this document first when continuing work in a new ChatGPT conversation. It records the agreed creative direction, repository boundaries, current implementation, known gaps, and the next safe steps.

## 1. Repository boundary (mandatory)
- Active repository: https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake
- Work only in this repository.
- Never modify, merge from, or depend on the legacy repository named `over-the-nexus-remake`.
- Engine: Godot 4. CI currently uses Godot 4.8.0.
- Target platform for the first packaged demo: Windows x86_64.

## 2. Original project vision
Build a substantial modern PC fan remake of **Yu-Gi-Oh! 5D's: Over the Nexus**, preserving the identity and spirit of the original adventure, characters, story, and card duels while modernizing presentation and usability.

Core pillars:
1. **Adventure is a major part of the game:** explorable 3D locations, third-person movement, recognizable places, NPCs, dialogue, missions, story progression, and meaningful transitions.
2. **Duel presentation is card-first:** monsters are shown using card artwork, not persistent 3D monster models.
3. **Signature Ace summons matter:** key characters' Ace monsters should receive distinctive, dramatic summon presentation/cinematics led by card art and effects.
4. **Modern, readable UX:** clear menus, HUD, duel interface, controls, feedback, and eventually settings/accessibility.
5. **Content must be responsibly sourced:** use original work or properly licensed assets. Fan-project status does not grant permission to redistribute copyrighted game assets.

This is a long-term remake, not merely a small generic adventure prototype. Do not silently shrink the product vision to the current greybox.

## 3. Creative direction and important art correction
### The current humanoid models are temporary placeholders — NOT approved final character art.
The recently added primitive low-poly humanoids are only a technical placeholder to replace featureless capsules during prototyping. They do **not** convincingly resemble the visual identity, character designs, proportions, costume language, or overall world of Yu-Gi-Oh! 5D's.

Do not treat their current appearance as the target art style. Do not continue producing final characters by merely recoloring the same primitive humanoid.

Before accepting or expanding character art:
- Establish a coherent visual target based on the 5D's world: stronger stylized/anime-inspired silhouettes, expressive faces and hair, recognizable outfits, and a design language appropriate to the setting.
- Preserve recognizable identities when depicting established characters, subject to rights and asset provenance.
- For original/background residents, design them as believable inhabitants of the same world rather than generic fantasy/adventure NPCs.
- Prefer original modeled assets or properly licensed assets. Do not rip or redistribute game models, textures, music, card art, or other proprietary files.
- Get user approval of a visual direction/reference sheet before investing in a large character asset pipeline.
- Temporary greybox assets may remain while gameplay systems are validated, but label them as placeholders.

### Environment direction
Crash Town should become a recognizable, atmospheric 5D's location, not a collection of unrelated cubes. The current procedural dressing is a first blockout pass only. It needs a coherent architectural language, road layout, recognizable garage/workshop, signage, environmental storytelling, and consistent materials/lighting. Do not claim the current blockout is visually final.

## 4. Current gameplay foundation
The first exploration slice currently includes:
- Godot project skeleton and main scene.
- Third-person player controller and follow camera.
- Crash Town greybox.
- NPC proximity interaction and dialogue UI.
- DialogueManager autoload.
- QuestManager autoload and first objective: `find_the_garage` / "Find the old garage".
- Garage destination Area3D trigger and objective marker.
- Objective completion feedback and marker hiding.
- Pause menu with Resume / Restart Demo / Quit.
- On-screen controls hint.
- Building collision and test-area boundary collision.
- Windows export preset and GitHub Actions artifact build.

The first slice acceptance target remains:
1. Start in Crash Town and move with WASD.
2. Approach the Town Resident and see the E interaction prompt.
3. Press E to read and advance dialogue.
4. Start "Find the old garage".
5. Follow the objective marker to the garage.
6. Complete the objective; completion feedback appears, marker disappears, and stale dialogue closes.
7. Pause/resume/restart works.
8. No walking through buildings or leaving the bounded test area.

## 5. Recent implementation changes (2026-12-27)
### Quest/dialogue
- Added `QuestManager.quest_completed(quest_id)` signal.
- Connected DialogueManager to that signal and close the active dialogue on quest completion.
- Added a functional smoke-test assertion for dialogue closing when the objective completes.
- This is intended to prevent the dialogue panel remaining on-screen after the garage objective is completed.

### Crash Town environment
- Added `scripts/crash_town_dressing.gd`, a procedural dressing pass using generated primitive meshes and materials.
- It adds simple building trims/windows, garage details, street lamps, barriers, oil drum, crate, debris, and road curbs.
- Attached this script to the Crash Town prototype scene.
- Replaced the plain dark background with a procedural sky and horizon colors.
- This is an interim blockout improvement, not final environment art. Review all generated placements visually in Godot before further expansion.

### Character placeholders
- Added `scripts/stylized_humanoid.gd`, a reusable primitive-mesh humanoid generator.
- Applied it to `scenes/characters/player_placeholder.tscn` and `scenes/world/test_npc.tscn`.
- The player and Town Resident have different temporary palettes.
- **Critical art note:** these generic humanoids are not sufficiently faithful to the Yu-Gi-Oh! 5D's world and are not final. Future work should prioritize defining and approving a much more fitting art direction rather than extending this exact model style.

## 6. Important files
- `project.godot` — project config, autoloads, input map.
- `scenes/main.tscn` — main entry scene.
- `scenes/world/crash_town_prototype.tscn` — current Crash Town greybox.
- `scenes/world/test_npc.tscn` — Town Resident.
- `scenes/characters/player_placeholder.tscn` — player scene.
- `scripts/player_controller.gd` — player movement/camera behavior.
- `scripts/stylized_humanoid.gd` — temporary generic humanoid placeholder generator; not final art.
- `scripts/crash_town_dressing.gd` — temporary procedural environment dressing.
- `scripts/dialogue_manager.gd` — central dialogue UI.
- `scripts/npc_interactable.gd` — NPC interaction.
- `scripts/quest_manager.gd` — objective state/HUD.
- `scripts/quest_trigger.gd` — garage completion trigger.
- `scripts/pause_menu.gd` — pause menu.
- `tests/functional_smoke.gd` — functional smoke tests.
- `.github/workflows/godot-validation.yml` — CI validation and Windows export.
- `docs/DEVELOPMENT_PLAN.md` — product vision and milestones.
- `docs/ROADMAP.md` — milestone checklist.
- `docs/SESSION_STATUS.md` — shorter running status.
- `docs/PLAYTEST_GUIDE.md` — Windows playtest instructions.

## 7. CI and build status — do not overstate
- GitHub Actions validates with Godot 4.8.0: fresh resource import, main scene headless startup, functional smoke tests, and Windows export.
- Previous confirmed Windows export artifact: workflow Run #49, artifact name `over-the-nexus-windows-demo`, artifact ID `17942104070`. It was reported with an expiry of 2027-01-09; check current artifact availability rather than assuming it remains downloadable.
- The recent batch after the environment and humanoid changes created several workflow runs. At the time of this handoff, Runs #53–#59 were still reported as in progress or queued; no successful result for the new character/environment batch has yet been confirmed.
- Recent runs:
  - #53: https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/actions/runs/52034360165
  - #54: https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/actions/runs/52034364067
  - #55: https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/actions/runs/52034374227
  - #56: https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/actions/runs/52034989462
  - #57: https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/actions/runs/52034991572
  - #58: https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/actions/runs/52034995662
  - #59: https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/actions/runs/52035012095
- Before making more changes, check the latest Actions runs and resolve any failures. Do not infer success from queued/in-progress runs.
- Headless CI does not prove visual quality, keyboard behavior, camera feel, or full gameplay. The exported Windows EXE has not yet been independently verified in a real graphical Windows playtest.

## 8. Roadmap and next actions
### Immediate (do these in order)
1. Check the latest CI runs (#53–#59 and anything newer); identify the newest commit and fix any failures before adding more features.
2. Inspect the current Crash Town scene and procedural dressing in Godot/editor or via a verified graphical playtest. Confirm no meshes are floating, buried, overlapping incorrectly, or outside intended positions.
3. Test the full NPC → dialogue → quest → garage trigger → completion loop, including the new auto-close dialogue behavior.
4. Test player movement, camera, building collision, boundaries, pause/resume/restart in a graphical Windows build.
5. Revise the character art direction with the user. The generic humanoids are temporary and must not be presented as the target style.
6. Improve Crash Town as a coherent 5D's-inspired place using approved original/licensed art direction.
7. Once the exploration slice is stable, build a clean transition into a separate duel test scene.

### Later
- Duel board UI with placeholder card frames.
- Turn/phase loop and a small scripted duel.
- Card-art-led summon presentation, including special Ace summon treatment.
- Audit legacy duel code and licensing before deciding whether any code can be reused.
- Data-driven cards, NPCs, dialogue, locations, save/load, progression, story content, audio, animation, accessibility, and localization.
- Windows packaging and clean-machine verification.

## 9. Collaboration rules for future sessions
- The user expects implementation in the active GitHub repository, not just advice.
- Inspect current files and latest workflow status before editing.
- When editing an existing GitHub file, fetch its current SHA first and use that SHA in the update call.
- Do not claim a test, export, or visual playtest succeeded unless the actual result confirms it.
- Clearly distinguish temporary placeholders from approved final art.
- Do not start the full duel system or broad story production before the first exploration slice is stable.
- Do not invent details from reference images that have not actually been received or inspected.
- Keep the user informed in Egyptian Arabic with concise, concrete progress reports.

## 10. Resume prompt
Continue the Over-the-Nexus Modern Remake using this handoff and the latest repository state. First inspect the newest GitHub Actions runs and fix any failures. Work only in `sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake`; do not touch the legacy repository. Preserve the original 5D's remake vision. Treat the current procedural town and primitive humanoids as temporary blockout assets; the humanoid art style is explicitly not approved as final and must be redesigned to fit the Yu-Gi-Oh! 5D's world before character production expands.

# Project Review Report — 2027-01-02

Repository: [Over-the-Nexus-Modern-Remake](https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake)  
Review scope: Godot 4.8 project, OCG/GDExtension integration, CI evidence, dialogue/menu UI, Crash Town progression, and Windows export/runtime status.

## Executive summary

The real OCG duel engine is integrated with the Godot project, and CI has demonstrated real duels against the engine, seat-aware field projection, mouse-driven legal selection, opponent processing, Crash Town progression, and save/restore behaviour. The native bridge and GDExtension workflows that had failed on an earlier revision were green on the reviewed baseline.

The project is **not yet ready to call Phase 1 complete**. The remaining acceptance gaps are primarily English-only player-facing UI, prompt-family reachability/evidence, Windows exported-build extension runtime, and owner acceptance of Crash Town visual parity.

## Baselines and evidence

### Review baseline

The detailed file-level review and dialogue screenshot inspection were performed against:

`e46c2d1b50ca2d342c9a676a23cfe380095b9bf8`

[Reviewed commit](https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/commit/e46c2d1b50ca2d342c9a676a23cfe380095b9bf8)

### Repository head observed during report preparation

The `main` branch endpoint returned:

`2b0e65ac7c5d9d7447e6c25ea6cc9dd0bb538b07`

[Observed main commit](https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/commit/2b0e65ac7c5d9d7447e6c25ea6cc9dd0bb538b07)

The project dashboard's 2027-01-02 update records eight successful check-runs on that commit, including Godot validation, GDExtension, native bridge, and workflow lint. The recorded workflow run IDs are:
- Godot validation: push `53215559190`, dispatch `53215564312`
- GDExtension: push `53215559178`
- Native bridge: push `53215559171`, dispatch `53215566405`
- Workflow lint: push `53215559179`

These are CI claims for the stated Linux/CI workflows, not proof of the exported Windows runtime.

## Confirmed working

The GDExtension workflow on the reviewed baseline demonstrated:
- Loading the GDExtension from the main Godot project.
- Real duels using the real engine and cards, with multiple seeds.
- Opponent/AI processing through a duel result.
- Field projection from the real engine.
- Mouse interaction on the Duel Field producing a legal engine selection.
- Crash Town mission/duel progression.
- Saving and restoring a duel result.
- Resuming a pending duel with the same seed after restart.
- Distinct decks for the two seats.

The native bridge and GDExtension workflows were green on the reviewed baseline after the corrections in PR #157. The later project dashboard update records all eight check-runs green on the observed `2b0e65a` main revision.

## Prompt-family coverage and limitations

Do not treat a handler existing in code as proof that a real duel reaches and exercises it.

The prompt-family probe is the evidence for real-duel reachability. The project records the following important gaps:
- `21 SORT_CHAIN`: decoded, but not reached by the current probe/deck pool.
- `22 SELECT_COUNTER`: decoded, but not reached by the current probe/deck pool.
- `23 MSG_SELECT_SUM`: not reached; the current card pool appears unable to trigger it because no pinned script calls `SelectSum`. This is **not covered**; it is currently considered unreachable with this pool.
- `132 ROCK_PAPER_SCISSORS`: the controller can decode the prompt, but the audience filter refuses the frame before the controller receives it.
- `8 MSG_REQUEST_DECK`: refused by design; the pinned core has no writer for it.
- `142 ANNOUNCE_CARD`: refused by design because answering requires the core's own card database.

The three announce answer families `140 ANNOUNCE_NUMBER`, `141 ANNOUNCE_RACE`, and `143 ANNOUNCE_ATTRIB` were made seat-addressable by the audience-routing work and were reached by the reviewed probe.

A later documentation correction proposed in PR #160 clarifies the `23 MSG_SELECT_SUM` status and adds CI artifact publication for prompt-family probe logs, so reachability claims can be independently checked. Check that PR's current merge/CI state before relying on the proposed artifact.

## Player-facing UI and language

The original project language is English. In the reviewed tree, the main menu and dialogue UI still contained Arabic player-facing strings, including menu actions and controller hints. The dialogue box used Arabic labels for advance/close.

Required direction:
- Keep all default in-game UI, dialogue, prompts, and controller hints in English.
- Use English labels such as `CONTINUE` and `CLOSE`.
- Keep Arabic as a separate localization layer only if explicitly requested.
- Recheck the current `main` tree before treating the earlier string inventory as a current-head audit.

## Dialogue visual preview

A real CI artifact was downloaded and opened during the review:

- Artifact ID: `18429571662`
- Image: `dialogue-box-preview.png`
- Resolution: 1280×720

The preview showed the dialogue frame styling, character placeholder, and speaker name `Yusei Fudo`. However, the displayed dialogue was truncated to `We need to`, and the advance/close hints were Arabic.

The likely capture issue was in `tests/dialogue_visual_preview.gd`: it waited only two frames before capture even though `scripts/ui/dialogue_box.gd` exposes `complete_reveal()`. Update the visual test to call `complete_reveal()` before taking the screenshot, then regenerate and inspect the artifact.

## Crash Town main menu and duel history

PR #151 remains a separate review item in the observed PR listing:
[PR #151 — Implement Crash Town main menu and duel history](https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/pull/151)

It is a Draft PR and should not be treated as merged or accepted. Its stated scope includes the six-option menu, New Game/Continue, Duel Record, settings/about/exit, save-backed history, and a CI screenshot artifact. Its own description acknowledges that the supplied raster background, logo, and Tajawal font are not yet integrated, so its screenshot proves layout/runtime behaviour rather than full artwork parity.

Keep visual parity and owner acceptance separate from smoke-test success.

## Windows runtime and Phase 1

A successful Windows demo export is not the same as proving that the exported Windows build loads the GDExtension and completes a real duel.

Still required:
1. Build/export the Windows x86_64 game with the extension.
2. Launch that exported build.
3. Verify extension loading and a real duel inside the exported build.
4. Record the result separately from Linux CI and demo-export success.

The roadmap states that Phase 1 remains open until the owner accepts Crash Town's visual match to the original. That acceptance has not been recorded in the reviewed evidence.

## Recommended execution order

1. Re-audit and convert all default menu/dialogue/controller-hint strings to English.
2. Fix the dialogue visual test to call `complete_reveal()`; regenerate and inspect the screenshot artifact.
3. Publish and inspect prompt-family probe logs; add focused reachability tests where the current card pool can trigger the family. Do not claim 21, 22, or 23 are covered without evidence.
4. Verify the current state of PR #160 and its CI artifact publication.
5. Run the Windows exported-build GDExtension/real-duel proof.
6. Complete Crash Town visual QA and obtain explicit owner acceptance before closing Phase 1.

## Review boundaries

- This report is a status/evidence snapshot, not a claim that every item was re-tested on the latest commit.
- Linux CI success, Windows export success, Windows runtime success, and visual owner acceptance are separate evidence categories.
- No PR should be merged solely because this report was published.
- The legacy repository remains read-only; use the new repository only.

---
Prepared: 2027-01-02

# Data-driven content architecture

**Status:** proposed architecture, prepared as the replacement for the uncompleted Claude assignment (#27).  
**Scope:** content authoring and validation foundation only. This PR does not replace or rewrite the current runtime managers.

## Goals and non-goals

The content layer must represent the approved expanded remake: preserve the original story/world as the main path, connect areas progressively, and allow compatible expanded and optional material. It must remain offline, PC-first, localization-ready, deterministic, and safe to evolve alongside existing saves.

This design does not claim that any illustrative records below are original-game canon. IDs prefixed with `example.` are synthetic fixtures only. It does not add game assets, card art, CDB data, Lua scripts, or network dependencies.

## Existing project seams (inspected on 2026-12-27)

The current project already has:
- `DialogueManager` autoload in `scripts/dialogue_manager.gd`, currently a shared UI that accepts a speaker, an array of plain strings and an optional portrait, and drives the panel scene `scenes/ui/dialogue_box.tscn` (`scripts/ui/dialogue_box.gd`); the panel draws the frame, the name plate, the portrait slot and the character-by-character reveal, and the autoload owns the dialogue state and the `dialogue_closed(completed)` signal.
- `QuestManager` autoload in `scripts/quest_manager.gd`, currently tracks one active quest, its title/objective, and completed quest IDs.
- `NPCInteractable` in `scripts/npc_interactable.gd`, now references only a stable NPC ID and resolves its name, dialogue, and quest through `ContentRegistry` and the localization catalog.
- `QuestTrigger` in `scripts/quest_trigger.gd`, currently completes a quest when the player enters its area.
- `SaveManager` in `scripts/save_manager.gd`, currently persists completed quest IDs only (save schema version 1).

These are useful working prototypes. Do not create second dialogue/quest managers. Migrate incrementally by making the existing managers consume validated content definitions while preserving their public signals and first-slice behavior until each migration step is tested.

## Content taxonomy and progression contract

Every content record declares one `content_class`:
- `original_canon`: original main-story facts, required areas, key characters, and essential progression. Only source-verified material may use this label.
- `expanded_canon`: newly authored material explicitly approved as consistent with the setting and chronology.
- `optional`: side activities, challenges, optional encounters, and their rewards. Optional content must never be a prerequisite for an original-canon main quest or a required original-canon area.

A content class is metadata, not a substitute for story review. Unknown or unverified source material must not be promoted to original canon by inference.

## Package shape and stable identifiers

A content package is one UTF-8 JSON object:
- `schema_version`: integer, initially 1.
- `areas[]`: world locations and whether they are required for the main story.
- `npcs[]`: characters anchored to an area and linked to a dialogue, with an optional quest reference.
- `quests[]`: main/side title and objective localization keys, prerequisites, giver, area, completion-message keys, and reward references.
- `rewards[]`: typed reward definitions with stable IDs and localization keys.
- `dialogues[]`: localization-key-based dialogue graphs.
- `unlock_edges[]`: directed area links with optional quest prerequisites.

IDs are permanent, lowercase, namespaced strings (for example `area.crash_town`, `quest.find_the_garage`). Never recycle an ID for a different meaning. Display text is not an identifier. References use IDs, never scene paths or array positions.

Records should be split into multiple packages by story chapter/region when the library grows. The validator loads all JSON files under a content root together, so references can cross package files. Content loading order must not affect results.

## Record responsibilities

| Record | Owns | Must not own |
|---|---|---|
| Area | stable ID, display localization key, canon class, required/start flags | scene logic, quest completion code |
| NPC | stable ID, area reference, display-name key, required dialogue reference, optional quest reference | hard-coded dialogue branching or quest state |
| Quest | type, canon class, area, optional giver, prerequisite quest IDs, title/objective keys, optional completion-message keys, reward IDs | UI widgets, scene node paths |
| Reward | stable ID, reward type, display localization key | direct inventory mutation or scene logic |
| Dialogue | speaker reference, start node, node IDs, line localization keys, choice targets | direct scene mutations or save writes |
| Unlock edge | source/destination area IDs and prerequisite quest IDs | teleport implementation or player movement |

Runtime responsibilities remain separated:
1. **Content registry (implemented):** load package files atomically, require a localization catalog, reject empty/missing packages, validate references, prerequisite cycles, dialogue choice IDs, required-area reachability, and optional-content isolation, and expose defensive ID lookups.
2. **Quest manager (incrementally migrated):** own active/completed quest state, reject content-backed quests until prerequisites are complete, prevent a second simultaneous active quest, and resolve completion-toast text from quest localization keys.
3. **Dialogue manager (existing):** render sequential localized lines and close on quest completion; branching choices remain a later migration.
4. **World/area loader (future):** consume the registry's available edges, then load the target scene. No area-travel system is claimed yet.
5. **Save manager (existing):** persist stable progression IDs and schema version; the Crash Town migration maps the old garage quest ID to its stable ID while preserving unknown IDs.

Scenes reference IDs through exported fields or small adapters. They do not embed full quest/dialogue logic.

## Dialogue and localization

Store localization keys, not player-facing prose, in content records. The current offline English catalog is `data/localization/en.json`; `ContentRegistry.get_localized_text()` resolves keys and returns an empty string for missing entries. Runtime and authoring validators reject missing keys. Future languages can add parallel catalogs keyed by the same stable values such as `dialogue.example_mechanic.greeting`. A dialogue node has one line key and zero or more choices. Each choice has a stable choice ID, a label key, and a target node ID. Conditions/actions should later be represented as typed declarative operations with validation; never store executable GDScript/Lua snippets in JSON.

## Prerequisites, unlocks, and reachability

- Quest prerequisites form a directed acyclic graph.
- An unlock edge is traversable only when every listed prerequisite quest is complete.
- A start area has no incoming edge requirement.
- Every `required_for_main_story=true` area must be reachable from a start area through non-optional unlock edges. This is a structural reachability check; a later quest-solvability test must also prove that the prerequisites on each route can actually be completed.
- Optional quests may depend on earlier main/expanded quests, but a main quest may not depend on an optional quest.
- An optional unlock edge may not be the required route into a main-story area.

## Save compatibility and migration

Keep the current save schema version 1 behavior intact during the design phase. The next implementation step should introduce a migration layer before new state is persisted:
- Keep existing `completed_quest_ids` readable.
- Treat unknown saved IDs as orphaned legacy progress: preserve them during load/reporting; do not silently delete them.
- Add a save schema migration only when new durable state (unlocked areas, choice flags, quest states) is actually introduced.
- Persist IDs and small primitive flags, never localized text, array indexes, scene paths, or entire content JSON.
- Make migrations deterministic and test each old-version fixture before changing the active save version.

## Validation contract

The authoring validator in `tools/content_validate.py` checks the same package/reference/localization contract as the runtime registry:
1. JSON/package shape and supported schema version and localization catalog.
2. Duplicate IDs across all record types and missing localization keys.
3. Missing area, NPC, dialogue, quest, node, and choice references.
4. Invalid quest prerequisites and cycles in the prerequisite graph.
5. Dialogue start/choice target validity and duplicate node/choice IDs.
6. Reward type and quest reward-reference validity.
7. Reachability of every required area from a start area without optional edges.
8. Optional-content isolation: main quests cannot depend on optional quests, and optional edges cannot lead into required story areas.

Validation runs offline with Python's standard library. It is an authoring/build-time check, not a runtime game system.

## Migration plan (reviewable PRs)

1. **Architecture and authoring validation (PR #38):** complete; synthetic packages, offline validator, and automated tests are merged.
2. **Registry adapter (PR #39):** complete; read-only Godot registry, defensive lookups, and runtime smoke tests are merged.
3. **Crash Town data migration (PR #41):** complete for the existing prototype NPC, sequential dialogue, and garage side quest; old-save ID compatibility is tested.
4. **Area graph and quest prerequisites:** runtime and authoring validators now share cycle, required-area reachability, optional-edge isolation, and choice-ID checks. Content-backed quest start checks prerequisites and prevents concurrent active quests. World transition/area loading and player-facing unlock UI remain open.
5. **Progression/save migration:** add only the state required by implemented gameplay, with versioned migration tests and old-save fixtures.
6. **Content expansion:** add verified original areas/story first, then explicitly approved expanded and optional packages.

## Acceptance checklist

- [x] Existing managers and save behavior inspected; no duplicate runtime manager proposed.
- [x] Canon classes and optional isolation rules defined.
- [x] Stable ID/reference contract documented.
- [x] Synthetic area/NPC/quest/dialogue/unlock examples supplied.
- [x] Offline validator and automated tests included.
- [x] Runtime registry and Crash Town prototype migration are implemented in separate reviewed PRs.
- [x] Godot 4.8 runtime integration has dedicated registry and functional-flow tests.
- [x] Runtime content is now source-of-truth for Crash Town NPC names, dialogue lines, quest title/objective, and quest completion text; missing packages/keys fail rather than falling back to script prose.
- [ ] Area traversal, quest unlock UI, branching dialogue choices, and a complete mission-to-duel loop remain future work.

# Session Status — 2026-12-29

## Repository and scope
- Active repository: https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake (PUBLIC by owner decision, 2026-12-28).
- Old `over-the-nexus-remake` remains read-only; never modify it.
- Engine: Godot 4.8. Personal, offline, PC-first single-player fan remake.
- No ripped card art/game assets, CDB binaries, Lua payloads, credentials, or QA captures in Git history/releases/artifacts.

## Project direction
The original 5D's story/world is the spine; expansion is controlled and classified. Third-person exploration, NPCs, dialogue and quests lead into OCG-backed hybrid duels. Monsters are cards, not 3D models. Ace summons may use original 2D/card-led cinematic presentation. Runtime remains offline.

Seat identity invariant: seat 0 is always the human; seat 1 is always the AI/opponent. Coin toss only determines who starts.

## Latest merged work
- PR #100 merged: `adefc943b6b8be309059ba56f86282efa09f0ca5`. Issue #83 closed after all six exact-head workflows passed, Pally independent PASS on the exact SHA, native/GDExtension/Godot real-duel seeds 11/22/33, zero opponent draw identities exposed to seat 0, replay refusal, and removal of raw production GDScript process/respond/query_location(viewer,...) bindings. Four post-merge main workflows passed.
- PR #103 merged: `a5c4baa1870cf67d2f3a8d9c681c8a91a9da6246`. Turn counter increments at each completed six-phase cycle. Pally graphical QA on exact SHA `cf0f734...`: Godot 4.8, 1280×720 and 640×360, 25/25 checks PASS at each resolution, Turns 1–5, next-turn summon reset; no viewport overflow. This remains presentation-only.

## Current open work
- **PR #104 — Deck Editor + Duel Field**, Draft at `5d1086530ad86784af8aa32c3d0ec9d1f2039bfc`.
  - Deck Editor covers Main/Extra/Side, size/copy/alias limits, Token restrictions, saved deck persistence and legacy templates.
  - Duel Field is a 30-zone presentation preview; `set_state()` accepts state but it is not yet connected to OCG rules/state.
  - Coordinator fixes: token import reporting; validate every saved section and card ID before replacing in-memory state; reject malformed/string/fractional/negative IDs; preserve previous state on failed load; save-over-existing regression.
  - Pally's prior graphical report on `d63552e` found a short-hand preview case and stale copy counter; coordinator fixed both and added regressions.
  - Exact-head CI 4/4 PASS on `5d10865`: Deck Editor tests, Duel Field tests, Godot validation, Windows demo export, Workflow lint, Progress table, Team Room page.
  - Pally graphical re-review on this exact SHA is still pending. No banlist or card effect text. Do not merge before review.
- **DuelController integration**: PR #73 remains a code donor only; its raw `process()/respond()` API is obsolete. PR #106 is the coordinator's Draft safe-seat port on `chatgpt/seat-aware-duel-controller`, current head `4af394242df51a18e44cebebb86077d72fdbadea`. It uses `OCGDuelSession.poll_seat()/answer()`, prompt-owner and prompt_id checks, stale/replay protection, UI-safe projections, and randomized SELECT_CARD presentation mapping. The prior `809e86c` failed in Godot validation because the controller smoke test could not preload the controller script; a helper typing correction is in `4af3942`, but this exact SHA has no CI result yet. No real GDExtension duel proof or field hookup is established yet.
- **PR #79**: Draft main-project extension load path. A native extension proof in the nested harness does not prove the main game or exported Windows game loads it.
- **PR #91**: Draft mission seam/challenge/save pending marker uses a fake driver; real driver and production NPC/scene integration remain undone.
- **Windows extension**: Linux native/GDExtension proof and Windows demo export exist, but Windows x86_64 GDExtension real-duel runtime is not proven.
- Offline opponent AI is not included in ocgcore and remains a separate workstream.

## Native engine baseline
Pinned revisions:
- ocgcore: `edo9300/ygopro-core@e09e644dc833a73aec384355e7d2bc9187c4d329`
- CardScripts: `247f3ba97eb1e163a64d8cb7c45262254b7db6a2`
- BabelCDB: `9dca79decba18fb0cdd1fa036867945b6a5c915e`
- godot-cpp: `27d9dd23c83871e0619fca5dc2cddfbfd69e926a`

Full legacy data verification: 4,058 passcodes resolved; 3,827 script-marked cards have matching files; 231 no-script entries are Normal Monsters. File availability does not mean every effect has been executed/tested.

## Next execution order — owner's requested sequence
1. Finish exact-head Pally graphical/code QA and merge PR #104 (Deck Editor + field presentation).
2. Connect the Duel Field to real sanitized OCG state and legal prompts through the safe seat controller; load the extension from the main game project. Do not call it connected while it only accepts preview dictionaries.
3. **After both Deck Editor merge and field-engine connection, implement the offline opponent AI** for seat 1. Seat 0 remains human; coin toss selects first player only.
4. **After the AI is working, copy selected legacy card records and deck definitions** from the old project into the new project; validate passcodes/aliases/scripts against pinned data, and keep the old repository read-only.
5. Complete the Crash Town NPC/quest → real duel → win/loss → return → save/reload/recovery loop.
6. Separately prove Windows x86_64 GDExtension build/load/real-duel runtime; Windows demo export alone is insufficient.

## Evidence rules
Always distinguish exact-head code review, automated CI, native C harness, GDExtension load, graphical QA, and end-to-end gameplay. A request is not a completion. Never claim transactional response acceptance because pinned `OCG_DuelSetResponse` returns void.

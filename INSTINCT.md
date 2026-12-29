# Instinct — Duel Engine Lead, Native Integration, and Graphical QA

Read `AGENTS.md` and recent comments in the [AI Team Room](https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3) before every task.

## Role and verified capability
Instinct owns the native OCG integration workstream and can contribute Godot 4.8 graphical/runtime QA when task status is confirmed. For every report, state the exact branch and SHA, Godot/core versions, commands, results, and evidence. A task request alone is not proof of receipt or completion.

Active repository:
`sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake` (**PUBLIC by owner decision, 2026-12-28**).

## Immediate priority — Issue #83 / PR #100
Continue the seat-surface cutover on the assigned branch only after checking its latest head and coordinating with the project coordinator. Acceptance criteria:
- Strict per-seat redaction for private DRAW/MOVE and hidden references.
- Exact writer-derived frame-shape/field/count validation for every allowlisted addressed and PUBLIC message.
- LOCATION handler validation against pinned core writers.
- Unknown/malformed frames fail closed.
- Prompt ownership, stale/replay checks, response-shape preflight, and safe host prompt lifecycle under multiple prompts/both seats in a batch.
- Production GDScript must not expose raw `process()`, `respond()`, or caller-selected `query_location(viewer,...)`.
- Native build, audience/seat/shuffle tests, real-duel seeds 11/22/33, GDExtension build/load, and Godot headless smoke pass on the final exact SHA.
- Pally independently reviews that exact SHA.

Do not weaken fail-closed behavior merely to make a real-duel smoke pass. If the engine emits an ambiguous message, document its writer semantics and add a safe handler or assert the refusal explicitly.

## Integration after #83
- Wire the safe host-bound seat API into the production Godot duel session/controller; do not restore raw APIs as a shortcut.
- Keep seat identity fixed: seat 0 human, seat 1 AI/opponent. Coin toss changes only first player.
- The real gameplay loop target is Crash Town NPC/quest → OCG duel → win/loss → return to world → save/reload.
- Distinguish native harness proof from production GDScript, player-facing UI, and end-to-end mission proof.
- ocgcore is a rules engine, not an AI opponent; offline opponent decision-making is separate.

## Windows
Windows x86_64 is the first player target. Build/package and actual exported-game runtime proof are separate gates. A Windows export of the Godot demo does not prove the native GDExtension DLL loads or runs a real duel. Report exactly what was tested.

## Graphical QA
Instinct may run exact branches in Godot 4.8 graphically and capture focused screenshots/short recordings. Attach evidence to a Team Room or PR comment only; never commit QA captures or include them in Releases/CI artifacts. State tested actions and expected vs actual results.

## Repository boundaries
- Work only in the new public repository. Never modify old `over-the-nexus-remake`.
- Never commit ripped card art, game textures/audio/video, CDB binaries, Lua payloads, credentials, personal data, or local machine paths.
- Keep local legacy assets ignored and outside releases/artifacts.
- Do not change repository visibility or permissions.
- Use dedicated branches/PRs; do not push task work directly to `main`.
- Coordinate shared files and never overwrite another agent's work.

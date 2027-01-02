# Crash Town demo playtest

## Get the Windows build

The current build is in the shared Drive folder OverTheNexus: OverTheNexusDemo-windows.zip split into part0, part1 and part2, with README-join-the-parts.txt beside them. Join the parts in order, unzip the result into a folder of its own, and run OverTheNexusDemo.exe from inside that folder:

    copy /b OverTheNexusDemo-windows.zip.part0+OverTheNexusDemo-windows.zip.part1+OverTheNexusDemo-windows.zip.part2 OverTheNexusDemo-windows.zip

Nothing else needs installing. The build is an unsigned prototype, so Windows will warn about an unknown publisher; that is expected.

The build carries the OCG duel engine (libocgduel.dll, libocgbridge.dll, ocgcore.dll) and the pinned card table and scripts (ocg/cards.bin, ocg/scripts/). Those files and ocg/ must stay in the same folder as the executable. Duels in this build run on the real engine.

## Start the game

The demo opens on the title screen, not in the town (#153), in English. Choose
**New Game** to enter Crash Town. **Continue** is dimmed until a save exists.
**Duel Log** says plainly that duel history is not built in this version, and
**About** and **Quit** do what they say. Up and Down move the selection, Enter or
A accepts, Esc or B closes a panel; the mouse works too.

**Settings** opens the language panel. It lists **English** and **العربية**;
picking العربية turns the whole interface right to left — the menu moves to the
right edge and the dialogue box mirrors — and the choice is kept for the next
launch. Nothing else is in the settings panel yet.


## Try the first mission

1. Use **WASD** to move around Crash Town.
2. Walk close to the resident NPC.
3. Press **E** to start the conversation and receive the objective.
4. Follow the marked road toward the building labeled **OLD GARAGE**.
5. Enter the glowing objective marker to complete the mission.
6. Confirm that the objective marker disappears and the completion message remains visible.

When the street challenger's dialogue reaches its end, the duel starts on the duel field with both decks dealt. Read the engine's prompt, pick an action, and confirm the next prompt comes back.

## Check the pause menu

- Press **ESC** to pause.
- Choose **Resume** to return to the town.
- Choose **Restart Demo** to restart the scene.
- Choose **Quit Game** to close the demo.

## Feedback to report

Please report:
- Whether the game opens and runs smoothly.
- Whether WASD movement and the camera feel comfortable.
- Whether the NPC prompt and E interaction work reliably.
- Whether the garage is easy to find.
- Whether the objective completes and its marker disappears.
- Whether ESC, Resume, and Restart behave correctly.
- Any freezes, visual glitches, or error messages, with the action that caused them.

This is a first playable slice. The headless integration test covers the dialogue and quest logic, but only a real desktop playtest can confirm visual quality, camera feel, and the exported Windows build on a player's machine.

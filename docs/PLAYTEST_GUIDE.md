# Crash Town demo playtest

## Get the Windows build

1. Open the repository's **Actions** tab.
2. Open the latest successful **Godot validation** run.
3. Under **Artifacts**, download `over-the-nexus-windows-demo`.
4. Extract the downloaded artifact.
5. Run `OverTheNexusDemo.exe`.

The current build is an unsigned prototype. It is not a final release. The current artifact contains one `OverTheNexusDemo.exe`; project resources are embedded in that executable, so no separate `.pck` is required. The OCG native GDExtension DLL is not included, and the Windows artifact does not prove Windows OCG duel runtime support.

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

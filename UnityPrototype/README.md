# Over the Nexus — Unity main-menu experiment

An isolated Unity 6 prototype. This experiment does not replace or modify the Godot project.

## Purpose
- Use the exact supplied 1672×941 artwork as a full-screen UI sprite, preserving the logo, Arabic labels, character, background, glow, and footer.
- Place six transparent Unity Button hit areas over the six visible rows.
- Expose `MainMenuController.ActionInvoked` for connecting New Game, Continue, Duel History, Settings, About, and Exit to real game systems.
- Support Up/Down or W/S, Enter/Space, and Escape/Backspace.
- Use Canvas Scaler at the reference resolution for consistent layout.

## Full prototype package
The complete Unity project, including the supplied reference artwork, is provided as the downloadable `OverTheNexus_UnityMenu_Prototype.zip` attached to the conversation. The binary reference artwork is intentionally not duplicated in this source-only branch.

## Setup
1. Open the extracted `UnityMenuPrototype` folder in Unity 6.0 or later.
2. In Unity choose **Over the Nexus → Build Reference-Matched Main Menu**.
3. Press Play and click the six rows or use keyboard navigation.
4. Subscribe to `MainMenuController.ActionInvoked` to connect menu actions to the game.

## Visual trade-off
This first pass is reference-locked: artwork is one image and the buttons are separate invisible UI hit areas. That produces exact visual parity with the supplied image, but the character, logo, and Arabic text are not independently animated or editable. A layered-art pass is needed for story-dependent character swaps and animated UI.

## Validation
Unity Editor is not installed in the current execution environment. The C# source and hit-area coordinates are prepared, but this project has not been opened or played in Unity here. A real Unity screenshot and runtime validation remain outstanding.

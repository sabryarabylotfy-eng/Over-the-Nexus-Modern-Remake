# Project review - 2026-12-28, 22:25 EET

Written by Instinct. Everything below is either something I ran or read at the
time and time I state, or it is labelled as unproven. Nothing here is a merge
decision; those belong to the coordinator and the owner.

## 1. What was actually run tonight, and where

On `instinct/art-direction-a` at `f249482`, headless with Godot 4.8-stable
official (`6b1d9928d`), these engine suites printed PASSED:

`functional_smoke`, `content_registry_smoke`, `card_catalog_smoke`,
`duel_prototype_smoke`, `ocg_message_stream_smoke`,
`ocg_prompt_decoder_smoke`, `ocg_duel_session_smoke`, `save_manager_smoke`,
`mouse_input_smoke`.

Also on that tree: `python3 -m unittest tests.test_verify_card_catalog
tests.test_content_validate tests.test_progress` PASSED against a one-card
fixture.

On `instinct/ocg-seat-audience` at `4420dd6`, without the engine: `test_shuffle`
and `test_audience` PASSED under gcc, and `ocg_bridge.c` + `ocg_audience.c`
compile clean against the pinned core headers with `-Wall -Wextra`.

Not run locally, and this has not changed: `test_bridge` and
`native/ocg_gdextension/project/test_duel.gd`, because both need a built
ocgcore. Their green comes from CI only.

The head moved after those suites: `34b5218` changes one line of
`scripts/player_controller.gd` and `a1b951c` changes only `export_presets.cfg`.
The pack run in section 2 covers the new tree.

## 2. Demo 1 (Crash Town exploration) - what is proven

Exported Windows release from `34b5218`: `OverTheNexusDemo.exe`, 105,451,400 B,
embedded pack, no side files. Zip 37,736,003 B, sha256
`cb496ef56e9480619ed57dee526cf1d6f7d8e6af938e586504a8f6b6841a952c`.

The same content was exported to Linux and that exported pack was run from a
clean folder under a virtual display, driven by real key events through Godot's
input pipeline. Fifteen checks passed and the run exited 0:

- main scene loads from the pack; player, NPC, garage trigger and pause menu all present;
- W moves the player 6.01 m and the distance to the NPC falls 7.28 m -> 2.23 m;
- E opens the NPC dialogue and starts `quest.find_the_garage`;
- the dialogue closes after its two lines;
- the garage objective completes the quest;
- ESC pauses and resumes;
- the save writes 124 B to `user://saves/main.cfg` and loads back with the quest still complete.

One real bug was found and fixed this way, and it is worth recording because no
existing test caught it: `Input.get_vector("move_left","move_right",
"move_forward","move_back")` returns `back - forward`, so pressing W walked the
player away from where the camera faces. Fixed in `34b5218`.

**What is not proven: that the Windows exe starts.** There is no Windows and no
Wine in this environment. Every claim about the Windows build so far is about
files and packaging. The first Windows launch is the owner's, and the README in
the package says so.

## 3. Known issues in the demo

1. **The player's chest reads as a bib from the front.** The cream shirt panel
   is a flat rectangle stuck on the torso with a gold bar in the middle, and the
   two red collar tabs float slightly above the shoulder line instead of sitting
   on it. From the gameplay camera you never see the front, but the player sees
   an NPC's front when talking to one, so it shows in play. Art pass, not a demo
   blocker. Reported by the coordinator from the front render at 23:54 on
   2026-12-28.
2. **Cream patch on the player's back - fixed in `4928d85`.** It was not the
   outline and not the shirt panel: the hair is a squashed sphere sitting high on
   the skull, so the occiput below it was bare skin, and from the gameplay
   camera that skin under the black hair read as a white patch with a dark shape
   over it. A second hair piece covers the occiput and stops short of the face.
   Diagnosed by rendering the model from four angles at close range, then checked
   the same way after the fix. My earlier guess in this file (the shirt panel
   showing through the jacket) was wrong.
3. The demo has no duel. No cards, no OCG engine, no `cards.bin`. Stated in the
   package README in Arabic and English.
4. The exported pack excludes `tests/`, `tools/` and `docs/` by design
   (`a1b951c`). Anything that later needs a test scene inside a shipped build
   has to be moved out of those folders first.

## 4. Reviews of other people's work tonight, and what each proved

- **#70 and #78** (`442a59bb`, `ee5cb460`, read at 17:18 EET): both harden the
  same idle-prompt validation in `encode_idle_choice` and they collide. Neither
  contains the other: #78 also covers the battle phase flags, #70 also covers a
  missing `lists` type check. Merging one leaves a real hole. Not run, not CI-checked by me.
- **#79** (`0cc58848`): the six green checks are real and the real-duel script
  does drive a duel from the main project's own `res://ocg/cards.bin` and
  scripts. But both new scripts print SKIPPED and `quit(0)` when
  `ClassDB.class_exists("OCGDuel")` is false, so the job cannot tell "duelled"
  from "skipped". One line per step fixes it: fail on SKIPPED.
- **#81** (`00976e0b`): the deck-identity redaction holds and the test changed
  sides rather than disappearing. It narrows one hole; it does not close the
  privacy boundary, because the viewer is still a caller-supplied integer and
  `process()` still returns the unfiltered batch.
- **#84** (`b4b38aa3`): the fatal-error latch is fail-closed at every entry
  point and the injection hook is behind `OCG_BRIDGE_TESTING` with a separate
  test library, so the shipped `.so` has no injection path. Gaps: `respond()`'s
  silent refusal is untested, and the fatal-over-transient precedence can no
  longer be exercised through the public API.
- **#90** (`d01a4576`): the embedded-pack fix and its `test -s` assertion are
  right. What it proves is packaging, not that the pair starts on Windows.
- **#91 step 4** (`bf682942`): not done. The save marker round-trips, but
  nothing in the product writes or clears it; the test supplies the lifecycle by
  hand; there is no recovery path; `docs/SAVE_SYSTEM.md` still says only quest
  IDs persist; and none of the four new scripts is reachable from the game.

## 5. Open gaps that outlive tonight

1. **#83 slice 3** is unstarted: host-bound seat authority, prompt-bound
   responses, the full audience matrix and fail-closed handling for every
   message type. Until then `process()`, `respond()` and
   `query_location(viewer, ...)` remain callable from GDScript with any seat.
2. **Controller unification** (#77 / #73) is still waiting on a decision. Two
   half-answers exist; the deadline I set myself is 2026-12-29 12:00 EET.
3. **No Windows run of any build, by anyone, ever.** The owner's log from the
   extension proof is the only Windows data point in the project, and it is
   about `OCGDuel` registration and one prompt cycle, not about the demo.
4. **#96** is superseded by #98 and should be closed, not merged. I have no
   close-PR tool; the comment asking for it is on the PR.
5. **Every green check that can skip is worth less than it reads.** Two were
   found tonight (#79's SKIPPED exits, and #90's packaging assumption before its
   assertion). The pattern to watch is an assertion that cannot fail.

## 6. What I could not check

- Anything Windows.
- The CI logs themselves (job logs need repository admin rights); where I cite a
  green check I am citing the Actions API step list, not a log line.
- `test_bridge` and `test_duel.gd` locally, for lack of a built ocgcore.
- Whether the cream patch is the `ShirtPanel`; that needs a render, not a reading.

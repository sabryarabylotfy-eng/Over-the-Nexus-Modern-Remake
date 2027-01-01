# Crash Town: the props the original has and this town did not

The reference work in docs/crash_town_map.md and docs/crash_town_placement.md
settled the streets, the fronts, the cabin and the mine. This document is about
the small objects standing in the street: which ones the original shows, which
ones our town had, and what was built to close the gap.

The rule this pass worked to: a prop is built only when the gathered reference
puts it in the original town. A general idea of what a desert town holds is not a
source. Where the reference attests an object but not its form, the object is
built and the inferred form is named here rather than presented as measured.

## The three props

Built with Sculta 0.6.0 as low-poly flat-shaded meshes, committed in
`assets/models/crash_town_props/` beside the `.sculta` source that makes them,
and placed by `scripts/crash_town_dressing.gd` under `ReferenceProps`.

| Prop | Reference | Mesh | Triangles |
| --- | --- | --- | --- |
| `EntranceBoard`: the roadside "CRASH TOWN" board on two posts | R1 1:20-1:23 | `crash_town_signboard.glb` | 84 |
| `StreetEdgeBlocks`: the low stone/concrete blocks at the street edge | R1 1:21 | `crash_town_stone_block.glb` | 20 each |
| `CornerRail`: the wooden rail at the corner crate stack | R1 1:26 | `crash_town_rail.glb` | 48 |

The crate the previous pass built was 96 triangles; these stay in that range. All
three are flat shaded (`flat()` per part and `--smooth 0` on export), because the
flat low-poly read is the reason this town is being built with Sculta at all.

### The entrance board is a restoration, not a new object

The board is the one prop here that the town used to have. It stood at the south
entrance as a primitive node, `WelcomeSign` at (-4.9, 0, 19.4), and commit
**c83b69b** ("Crash Town: place the entrance half as the reference shows it")
deleted it when the WELCOME TO CRASH TOWN banner went in. That left the
reference's pair of objects as one: the placement pass records a wooden "CRASH
TOWN" board on two posts at the roadside **and** a white banner strung across the
street, in the same frames (R1 1:20-1:23).

It comes back as its own node under `ReferenceProps`, not folded into the banner,
so the two stay separable and the banner can be judged on its own. It now stands
at (-2.05, 0, 22.65) in the entrance plaza, past the end of the front row.

The words are on the board's north face. That is what the frame says: the walk in
meets the back of the board first and the front later, so the readable face looks
north into the street and the approach sees the battens.

**The text is a reading, not a certainty.** docs/crash_town_map.md records the
two-post entrance sign as reading "WELCOME TO CRASH TOWN";
docs/crash_town_placement.md, which is the later pass and which exists to tell
the board and the banner apart, records the board as "CRASH TOWN" and the banner
as "WELCOME TO CRASH TOWN". The board follows the placement doc. If the coarser
reading turns out to be right, it is one string in `_add_entrance_board`.

### The rail's form is inferred

R1 1:26 records "a corner with stacked wooden crates and a wooden rail". It
records that a rail is there and nothing about its form: no length, no height, no
direction, no hitching rail versus fence run. The rail built here is a plain
two-post rail, which is the least inventive reading of the line. It stands at
(5.55, 0, 5.05), along the street edge beside the `CornerCrates` stack the
previous pass built at (5.30, 0, 6.60).

### The stone blocks

R1 1:21 records "small low stone/concrete blocks sit at the street edge near the
camera". Four are placed at the entrance, along both edges of the mouth where the
front row ends, with small differences in scale and angle so they do not read as
one repeated object. They sit at the entrance plaza rather than under the
verandas, because the veranda decks and their steps already occupy the street
edge along the fronts.

## What was not built, and why

- **A water tank.** It is in no reference. It is not in the map doc, the
  placement doc or the art-direction sheet notes; the only thing like it is
  docs/VISUAL_ART_DIRECTION.md, which is a general direction brief listing utility
  poles, pipes, scrap and workshop equipment, not a record of what the original
  town has. Building it would be the guess this pass exists to remove.
- **Utility poles, wires, lamps, benches, a windmill.** Same reason: the
  direction brief, not the original.
- **Anything along the cross street's arms, the southern street past the
  entrance, or the north half between the crossroads and the hideout.** No frame
  covers them (the placement doc says so), so nothing is traced there.

Our town also carries a water trough at (-5.0, 0, -13.6) that has no reference
behind it. It was left alone: removing something is a different decision from
adding something, and it was not this pass's to make.

## Left untouched on purpose

The fronts, the cabin and the canyon were rebuilt and merged the same day this
pass ran, and their owner has not judged them yet. Nothing here restyles them.
The new props are additive: a new `ReferenceProps` container and its three
children.

## What proves it stays

`tests/crash_town_props_smoke.gd` loads the real main scene, lets the dressing
run, and fails if any of the three props is missing, if its mesh stops being the
committed Sculta file (a primitive box of the right size is not accepted), if the
board stops reading "CRASH TOWN" or stops facing north, or if a prop is moved off
the entrance or the crate corner. It is wired into
`.github/workflows/godot-validation.yml` so it runs on every pull request.

Checked here, not assumed: the meshes import in Godot 4.8, the scene builds
without errors or warnings, the test passes, and the town was rendered from the
review camera before and after with the props in.

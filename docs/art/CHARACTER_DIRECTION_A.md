# Character and environment direction — A, "Denim Duelist"

**Decision:** direction A, chosen by the project owner on 2026-12-28, in one word, replying to the direction sheet. It is the approved direction for the whole project, not a suggestion for one scene.

**Source:** `docs/art/art-direction-sheet.png` (this directory) — three directions, each with a silhouette, a palette and what it commits us to. A was picked from that sheet.

## What it commits us to

- **Palette:** denim `#2C4A7C`, cream `#E8E3D3`, red `#C8452F`, ink `#1B1B1F`, gold `#F2C14E`.
- **Look:** cel-shaded characters at three to four flat colours each, clean shapes, hard ink outlines, saturated colour.
- **Light:** bright daylight, not dusk and not night.
- **Cost:** the cheapest of the three to produce and the easiest to keep consistent across many NPCs, which is why it also sets the town's treatment.

## What is implemented so far

- `scripts/stylized_humanoid.gd` builds a direction-A stand-in: flat-colour parts, an inverted-hull ink outline, cream shirt panel, red collar, gold zip pull. The outline is an inverted hull because the Compatibility renderer has no screen-space outline pass.
- `scenes/world/crash_town_prototype.tscn` and `scripts/crash_town_dressing.gd` were moved onto the same palette and to bright daylight, so the town and the people stop reading as two different projects.

## What these characters are not

They are styled stand-ins that hold the silhouette, palette and outline treatment. They are not final character art, and replacing them with modelled characters does not change this decision — the direction stays, the models change.

## Open items this decision does not settle

- Which NPCs get bespoke silhouettes rather than palette variants.
- Whether the town's buildings get textures or stay flat-shaded.
- Ace summon presentation, which needs its own treatment inside direction A.

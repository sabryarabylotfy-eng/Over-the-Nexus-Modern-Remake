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

## The lit-band ceiling: no albedo above 0.85

Nothing that the cel shader lights may carry an albedo above **0.85**. The lit
band multiplies the surface colour by the sun, so a bright albedo has nowhere to
go: it clips to 255, and a surface that clips has no shade side, no band, and no
material left — it reads as white paper. The town went to paper twice in one day
before this rule existed.

The two numbers that taught it:

- **glass 0.30-0.51** — at 0.62-0.86 the shop's windows were the brightest thing
  on the wall and beat the sign.
- **cream 0.82** — at 0.910 the garage's door frame and the wall beside it landed
  on 255, and the white core survived every light in the scene being turned off.

The ceiling is enforced where materials are made (`_material()` in
`scripts/crash_town_dressing.gd`, `_flat()` in `scripts/stylized_humanoid.gd`),
and `tests/palette_ceiling_smoke.gd` fails if any cel material in the town
carries an albedo above it, whatever route it took to get there.

A roof also gets its own material rather than the wall's: two faces of the same
albedo cannot be parted by a lighting band, and the shop's roof and front wall
measured 210 and 208 from overhead before the roof deck was added.
